import hashlib
import math
import numpy as np
from scipy.ndimage import gaussian_filter

DISTINCT_REGION_COLORS = {
    "#3a7ca5": "#2566a8",
    "#8f5d9c": "#7b3fa0",
    "#d97724": "#d96b18",
    "#c94c4c": "#c43535",
    "#4a8f5c": "#298548",
    "#c7a328": "#cfa219",
}


def render_region_color(region_id, color):
    if region_id.startswith("region_"):
        return DISTINCT_REGION_COLORS.get(color.lower(), color)
    return color


def hex_to_rgb(hex_color):
    cleaned = hex_color.lstrip("#")
    return (
        int(cleaned[0:2], 16),
        int(cleaned[2:4], 16),
        int(cleaned[4:6], 16),
    )


def cross_product(origin, point_a, point_b):
    return (point_a[0] - origin[0]) * (point_b[1] - origin[1]) - (point_a[1] - origin[1]) * (point_b[0] - origin[0])


def convex_hull(points):
    unique = sorted(set((round(pt[0], 2), round(pt[1], 2)) for pt in points))
    if len(unique) <= 2:
        return unique
    lower = []
    for pt in unique:
        while len(lower) >= 2 and cross_product(lower[-2], lower[-1], pt) <= 0:
            lower.pop()
        lower.append(pt)
    upper = []
    for pt in reversed(unique):
        while len(upper) >= 2 and cross_product(upper[-2], upper[-1], pt) <= 0:
            upper.pop()
        upper.append(pt)
    return lower[:-1] + upper[:-1]


def expand_polygon(points, padding):
    if not points:
        return []
    cx = sum(pt[0] for pt in points) / len(points)
    cy = sum(pt[1] for pt in points) / len(points)
    if len(points) == 1:
        px, py = points[0]
        return [
            (round(px + padding * math.cos(2 * math.pi * idx / 8), 1), round(py + padding * math.sin(2 * math.pi * idx / 8), 1))
            for idx in range(8)
        ]
    expanded = []
    for px, py in points:
        dx = px - cx
        dy = py - cy
        dist = math.hypot(dx, dy)
        if dist < 1e-3:
            expanded.append((round(px, 1), round(py, 1)))
        else:
            scale = (dist + padding) / dist
            expanded.append((round(cx + dx * scale, 1), round(cy + dy * scale, 1)))
    return expanded


def _edge_hash(pt_a, pt_b, seed_int):
    ordered = sorted([(round(pt_a[0], 1), round(pt_a[1], 1)), (round(pt_b[0], 1), round(pt_b[1], 1))])
    key = f"{seed_int}:{ordered[0][0]},{ordered[0][1]}->{ordered[1][0]},{ordered[1][1]}".encode("utf-8")
    digest = hashlib.blake2b(key, digest_size=8).digest()
    val = int.from_bytes(digest, "big") / float(1 << 64)
    return val * 2.0 - 1.0


def fractalize_polygon(points, seed_int, iterations=3, roughness=0.14):
    if len(points) < 3:
        return points
    current = list(points)
    for it_idx in range(iterations):
        next_pts = []
        count = len(current)
        amp_scale = roughness * (0.58 ** it_idx)
        for idx in range(count):
            p1 = current[idx]
            p2 = current[(idx + 1) % count]
            next_pts.append(p1)
            dx = p2[0] - p1[0]
            dy = p2[1] - p1[1]
            length = math.hypot(dx, dy)
            if length > 14.0:
                nx = -dy / length
                ny = dx / length
                if (p1[0], p1[1]) > (p2[0], p2[1]):
                    nx = -nx
                    ny = -ny
                jitter = _edge_hash(p1, p2, seed_int + it_idx * 97) * length * amp_scale
                mx = (p1[0] + p2[0]) * 0.5 + nx * jitter
                my = (p1[1] + p2[1]) * 0.5 + ny * jitter
                next_pts.append((mx, my))
        current = next_pts
    return current


def chaikin_smooth(points, iterations=2):
    if len(points) < 3:
        return points
    current = list(points)
    for _ in range(iterations):
        next_pts = []
        count = len(current)
        for idx in range(count):
            p0 = current[idx]
            p1 = current[(idx + 1) % count]
            next_pts.append((0.75 * p0[0] + 0.25 * p1[0], 0.75 * p0[1] + 0.25 * p1[1]))
            next_pts.append((0.25 * p0[0] + 0.75 * p1[0], 0.25 * p0[1] + 0.75 * p1[1]))
        current = next_pts
    return current


def generate_fbm(height, width, seed, octaves, ridged=False):
    rng = np.random.default_rng(seed)
    acc = np.zeros((height, width), dtype=np.float32)
    weight_sum = 0.0
    for sigma, weight in octaves:
        noise = rng.standard_normal((height, width), dtype=np.float32)
        if sigma > 0.6:
            noise = gaussian_filter(noise, sigma=sigma, mode="reflect")
        std = float(np.std(noise))
        if std > 1e-6:
            noise = noise / std
        if ridged:
            noise = 1.0 - np.abs(np.clip(noise * 0.45, -1.0, 1.0))
        acc += noise * weight
        weight_sum += weight
    if weight_sum > 0:
        acc /= weight_sum
    acc = (acc - acc.min()) / max(1e-6, float(acc.max() - acc.min()))
    return acc


def build_organic_region_hulls(map_data, width, height):
    map_id = map_data.get("id", "map")
    seed_int = int(hashlib.blake2b(map_id.encode("utf-8"), digest_size=4).hexdigest(), 16)
    cities_by_region = {}
    for city in map_data.get("cities", []):
        region_id = city.get("region_id", "")
        norm_pos = city.get("position", [0.0, 0.0])
        px = float(norm_pos[0]) * width
        py = float(norm_pos[1]) * height
        cities_by_region.setdefault(region_id, []).append((px, py))

    regions = map_data.get("regions", {})
    hulls = {}
    for region_id in sorted(regions.keys()):
        region_info = regions[region_id]
        pts = cities_by_region.get(region_id, [])
        custom_poly = region_info.get("polygon", [])
        if len(custom_poly) >= 3:
            raw_hull = [(float(pt[0]) * width, float(pt[1]) * height) for pt in custom_poly]
        elif pts:
            raw_hull = expand_polygon(convex_hull(pts), 52.0)
        else:
            continue
        islands = [
            [(float(point[0]) * width, float(point[1]) * height) for point in polygon]
            for polygon in region_info.get("islands", [])
        ]
        polygons = []
        for outline in [raw_hull, *islands]:
            organic = chaikin_smooth(fractalize_polygon(outline, seed_int, iterations=3, roughness=0.13), iterations=2)
            polygons.append([(round(px, 1), round(py, 1)) for px, py in organic])
        hulls[region_id] = {
            "polygons": polygons,
            "color": render_region_color(region_id, region_info.get("color", "#4a6fa5")),
            "name": region_info.get("name", region_id),
            "label_pos": region_info.get("label_pos", []),
            "cities": pts,
        }
    return hulls


