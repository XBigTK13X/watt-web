import argparse
import json
import math
import os
from itertools import combinations

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import maximum_filter, uniform_filter
from scipy.signal import fftconvolve


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCALE = 4
DIRECTIONS = ("e", "se", "s", "sw", "w", "nw", "n", "ne")


def peaks(scores, threshold, separation):
    size = 2 * (separation // SCALE) + 1
    rows, columns = np.where((scores >= threshold) & (scores == maximum_filter(scores, size)))
    return np.column_stack((columns, rows)) * SCALE + SCALE // 2


def detect_cities(gray, template, threshold):
    center_x, center_y, width, height = template
    column, row = center_x // SCALE, center_y // SCALE
    half_width, half_height = width // (2 * SCALE), height // (2 * SCALE)
    patch = gray[row - half_height:row + half_height + 1, column - half_width:column + half_width + 1]
    if patch.shape != (2 * half_height + 1, 2 * half_width + 1) or patch.std() == 0:
        raise ValueError("Invalid city template")
    variance = uniform_filter(gray ** 2, patch.shape) - uniform_filter(gray, patch.shape) ** 2
    correlation = fftconvolve(gray, patch[::-1, ::-1] - patch.mean(), mode="same")
    scores = correlation / (patch.size * patch.std() * np.sqrt(np.maximum(variance, 10)))
    scores[:half_height] = scores[-half_height:] = 0
    scores[:, :half_width] = scores[:, -half_width:] = 0
    return peaks(scores, threshold, height)


def align_city_insets(centers, insets):
    aligned = centers.astype(float)
    columns, rows = centers.T
    for inset in insets:
        left, top, width, height = inset["bounds"]
        inside = (columns >= left) & (columns < left + width) & (rows >= top) & (rows < top + height)
        transform = np.asarray(inset["transform"])
        aligned[inside] = centers[inside] @ transform[:, :2].T + transform[:, 2]
    return aligned


def detect_rings(gray, radii, threshold):
    extent = math.ceil(max(radii) * 1.4 / SCALE)
    offsets = np.arange(-extent, extent + 1) * SCALE
    distance = np.hypot(offsets[:, None], offsets)
    scores = np.zeros_like(gray)
    best_radius = np.zeros_like(gray, dtype=int)
    for index, radius in enumerate(radii, 1):
        print(f"Checking ring radius {index}/{len(radii)} ({radius}px)")
        kernel = np.zeros_like(distance)
        for factor, weight in [(1, 1), (0.86, -0.5), (1.14, -0.5)]:
            band = np.exp(-0.5 * ((distance - factor * radius) / 3) ** 2)
            kernel += band * (weight / band.sum())
        response = fftconvolve(gray, kernel, mode="same")
        best_radius[response > scores] = radius
        np.maximum(scores, response, out=scores)
    centers = peaks(scores, threshold, max(radii))
    return [(int(column), int(row), int(best_radius[row // SCALE, column // SCALE])) for column, row in centers]


def closest_ring(rings, column, row):
    distances = np.linalg.norm(np.array(rings)[:, :2] - [column, row], axis=1)
    index = int(distances.argmin())
    if distances[index] > rings[index][2] / 2:
        raise ValueError(f"No matching ring near {column}, {row}")
    return index


def read_costs(image, rings, examples, corrections=(), match_across_radii=False):
    patches = []
    for column, row, radius in rings:
        span = int(radius * 0.78)
        patch = image.crop((column - span, row - span, column + span, row + span))
        patches.append(np.asarray(patch.resize((54, 54)), dtype=float))

    samples = {}
    for cost, center in examples.items():
        index = closest_ring(rings, *center)
        reference = patches[index][5:-5, 5:-5]
        sample_group = None if match_across_radii else rings[index][2]
        samples.setdefault(sample_group, {})[int(cost)] = (reference - reference.mean()) / reference.std()

    reviewed = {closest_ring(rings, column, row): cost for column, row, cost in corrections}
    costs = []
    for index, (column, row, radius) in enumerate(rings):
        if index in reviewed:
            costs.append(reviewed[index])
            continue
        windows = np.lib.stride_tricks.sliding_window_view(patches[index], (44, 44))
        deviation = np.maximum(windows.std(axis=(-1, -2)), 1)
        matches = [
            (np.max((windows * sample).mean(axis=(-1, -2)) / deviation), cost)
            for cost, sample in samples.get(None if match_across_radii else radius, {}).items()
        ]
        matches.sort(reverse=True)
        if not matches or matches[0][0] < 0.65 or (len(matches) > 1 and matches[0][0] - matches[1][0] < 0.05):
            raise ValueError(f"Check cost label at {column}, {row}")
        costs.append(matches[0][1])
    return costs


def find_routes(centers, rings, template):
    if len(centers) < 2:
        return []
    pairs = np.array(list(combinations(range(len(centers)), 2)))
    half_size = np.array(template[2:]) / 2

    def distance(offsets):
        return np.linalg.norm(np.maximum(np.abs(offsets) - half_size, 0), axis=1)

    routes = []
    for column, row, _radius in rings:
        first, second = (centers[pairs] - [column, row]).transpose(1, 0, 2)
        imbalance = first + second
        scores = distance(first) + distance(second) + 1.5 * distance(imbalance)
        scores += 0.45 * np.linalg.norm(imbalance, axis=1)
        routes.append(pairs[scores.argmin()].tolist())
    return routes


def build_map(image, recipe, centers, rings, routes):
    with open(os.path.join(ROOT, "tools", "game_data", "maps", recipe["id"] + ".json"), encoding="utf-8") as handle:
        board = json.load(handle)
    if len(rings) != recipe["expected_rings"]:
        raise ValueError(f"Expected {recipe['expected_rings']} rings, detected {len(rings)}")

    top_padding = recipe.get("top_padding", 0)
    canvas_size = (image.width, image.height + top_padding)

    def translate(point):
        return int(point[0]), int(point[1]) + top_padding

    left, top, width, height = recipe.get("view_box", [0, -top_padding, *canvas_size])
    inset = recipe.get("inset")
    if inset:
        inset_mask = Image.new("1", canvas_size)
        ImageDraw.Draw(inset_mask).polygon([translate(point) for point in inset["outline"]], fill=1)
        transform = np.array(inset["transform"])

    def normalize(point):
        column, row = point
        if inset and inset_mask.getpixel(translate(point)):
            column, row = transform @ [column, row, 1]
        return [round(float(column - left) / width, 5), round(float(row - top) / height, 5)]

    regions = {}
    cities = {}
    for index, region in enumerate(recipe["regions"], 1):
        print(f"Assigning region {index}/{len(recipe['regions'])}")
        region_id = f"region_{index}"
        mask = Image.new("1", canvas_size)
        draw = ImageDraw.Draw(mask)
        for polygon in [region["polygon"], *region.get("islands", [])]:
            draw.polygon([translate(point) for point in polygon], fill=1)
        members = [ii for ii, point in enumerate(centers) if mask.getpixel(translate(point))]
        if len(members) != len(region["cities"]) or cities.keys() & set(members):
            raise ValueError(f"Check city labels and polygon for {region_id}")
        regions[region_id] = {
            "name": f"Region {index}",
            "color": region["color"],
            "polygon": [normalize(point) for point in region["polygon"]],
        }
        if "label" in region:
            regions[region_id]["label_pos"] = normalize(region["label"])
        if "islands" in region:
            regions[region_id]["islands"] = [
                [normalize(point) for point in polygon] for polygon in region["islands"]
            ]
        for city_index, name in zip(members, region["cities"]):
            cities[city_index] = {
                "id": name.lower(),
                "name": name,
                "region_id": region_id,
                "position": normalize(centers[city_index]),
                "max_connections": 0,
            }

    indices = {city["name"]: index for index, city in cities.items()}
    if len(indices) != len(centers):
        raise ValueError("Missing or duplicate city labels")
    for column, row, source, target in recipe["route_corrections"]:
        routes[closest_ring(rings, column, row)] = [indices[source], indices[target]]
    costs = read_costs(
        image, rings, recipe["cost_examples"], recipe.get("cost_corrections", []),
        match_across_radii=recipe.get("match_costs_across_radii", False),
    )
    for source, target, cost in recipe.get("additional_routes", []):
        routes.append([indices[source], indices[target]])
        costs.append(cost)
    for source, target in recipe["free_routes"]:
        routes.append([indices[source], indices[target]])
        costs.append(0)

    positions = np.array([cities[ii]["position"] for ii in range(len(cities))]) * recipe["render_size"]
    connections = []
    neighbors = set()
    adjacency = {index: set() for index in cities}
    for pair, cost in sorted(zip(routes, costs)):
        source, target = sorted(pair)
        if source == target or target in adjacency[source]:
            raise ValueError(f"Check route between {cities[source]['name']} and {cities[target]['name']}")
        adjacency[source].add(target)
        adjacency[target].add(source)
        first, second = cities[source], cities[target]
        if first["region_id"] != second["region_id"]:
            neighbors.add(tuple(sorted((first["region_id"], second["region_id"]))))
        delta_x, delta_y = positions[target] - positions[source]
        direction = DIRECTIONS[round(math.atan2(delta_y, delta_x) * 4 / math.pi) % 8]
        connections.append({"from": first["id"], "direction": direction, "to": second["id"], "cost": cost})

    remaining = set(cities)
    components = 0
    while remaining:
        components += 1
        pending = [remaining.pop()]
        while pending:
            new_cities = adjacency[pending.pop()] & remaining
            pending.extend(new_cities)
            remaining.difference_update(new_cities)
    expected_components = recipe.get("expected_components", 1)
    if components != expected_components:
        raise ValueError(f"Expected {expected_components} connected networks, found {components}")
    for index, city in cities.items():
        city["max_connections"] = len(adjacency[index])

    starts = {}
    for index, direction in enumerate(DIRECTIONS):
        angle = index * math.pi / 4
        projection = positions @ [round(math.cos(angle), 8), round(math.sin(angle), 8)]
        starts[direction] = cities[int(projection.argmin())]["id"]
    board.update(
        regions=regions,
        region_connections=sorted(neighbors),
        cities=[cities[ii] for ii in range(len(cities))],
        connections=connections,
        automa_start_cities=starts,
        render_size=recipe["render_size"],
    )
    return board


def main():
    parser = argparse.ArgumentParser(description="Extract a normalized board from a map photo and reviewed labels.")
    parser.add_argument("photo")
    parser.add_argument("recipe", help="Scan settings and annotations, e.g. tools/map_extraction/italy.json")
    parser.add_argument("--detect-only", action="store_true", help="List pixel centers, radii and proposed city index pairs")
    parser.add_argument("--output", required=True, help="Destination JSON for review")
    args = parser.parse_args()
    with open(args.recipe, encoding="utf-8") as handle:
        recipe = json.load(handle)
    with Image.open(args.photo) as photo:
        image = photo.convert("L")
    scale = recipe.get("scan_scale", 1)
    if scale != 1:
        image = image.resize((image.width * scale, image.height * scale))
    gray = np.asarray(image.resize((image.width // SCALE, image.height // SCALE)), dtype=np.float32)
    centers = detect_cities(gray, recipe["city_template"], recipe["city_threshold"])
    ring_image = -gray if recipe.get("dark_rings") else gray
    rings = detect_rings(ring_image, recipe["ring_radii"], recipe["ring_threshold"])
    ignored = {closest_ring(rings, *point) for point in recipe.get("ignored_rings", [])}
    rings = [ring for index, ring in enumerate(rings) if index not in ignored]
    print(f"Detected {len(centers)} cities and {len(rings)} cost labels")
    if recipe.get("additional_cities"):
        centers = np.vstack((centers, recipe["additional_cities"]))
        centers = centers[np.lexsort((centers[:, 0], centers[:, 1]))]
        print(f"Including reviewed coordinates for a total of {len(centers)} cities")
    if recipe.get("city_insets"):
        centers = align_city_insets(centers, recipe["city_insets"])
    routes = find_routes(centers, rings, recipe["city_template"])
    if args.detect_only:
        result = {"cities": centers.tolist(), "rings": rings, "routes": routes}
    else:
        if len(centers) < 2:
            raise ValueError("Check the city template and detection threshold")
        result = build_map(image, recipe, centers, rings, routes)
    with open(args.output, "w", encoding="utf-8") as handle:
        json.dump(result, handle, indent=2)


if __name__ == "__main__":
    main()
