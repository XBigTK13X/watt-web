import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_fill_holes, distance_transform_edt, maximum_filter

SHOW_REGION_LABELS = False
GRID = 4
LABEL_WIDTH = 132
LABEL_HEIGHT = 34
CLEARANCE = 12


def compass_position(map_data, width, height):
    return round(width * (0.145 if map_data.get("id") == "united_states" else 0.085), 1), round(height * 0.905, 1)


def title_width(map_data):
    title = map_data.get("display_name", map_data.get("id", "Map")).upper()
    return max(210, len(title) * 18 + 64)


def _land_mask(polygons, size):
    image = Image.new("L", size)
    draw = ImageDraw.Draw(image)
    for polygon in polygons:
        draw.polygon(polygon, fill=255)
    return np.asarray(image.reduce(GRID)) > 0


def _overlay_mask(map_data, width, height):
    image = Image.new("L", (width, height))
    draw = ImageDraw.Draw(image)
    compass_x, compass_y = compass_position(map_data, width, height)
    draw.rectangle((compass_x - 62, compass_y - 62, compass_x + 62, compass_y + 62), fill=255)
    banner_left = (width - title_width(map_data)) / 2
    draw.rectangle((banner_left, 0, width - banner_left, 40), fill=255)
    positions = {}
    for city in map_data.get("cities", []):
        norm_x, norm_y = city["position"]
        center_x, center_y = norm_x * width, norm_y * height
        positions[city["id"]] = (center_x, center_y)
        draw.rectangle((center_x - 54, center_y - 25, center_x + 54, center_y + 25), fill=255)
    for edge in map_data.get("connections", []):
        first, second = positions[edge["from"]], positions[edge["to"]]
        draw.line([first, second], fill=255, width=6)
        mid_x, mid_y = (first[0] + second[0]) / 2, (first[1] + second[1]) / 2
        draw.ellipse((mid_x - 24, mid_y - 24, mid_x + 24, mid_y + 24), fill=255)
    return np.asarray(image.reduce(GRID)) > 0


def _expand(mask, margin):
    half_rows = (LABEL_HEIGHT // 2 + margin + GRID - 1) // GRID
    half_columns = (LABEL_WIDTH // 2 + margin + GRID - 1) // GRID
    return maximum_filter(mask, size=(2 * half_rows + 1, 2 * half_columns + 1))


def place_region_labels(map_data, hulls, width, height):
    if not hulls:
        return {}
    land = {key: _land_mask(info["polygons"], (width, height)) for key, info in hulls.items()}
    occupied = binary_fill_holes(np.logical_or.reduce(list(land.values())))
    occupied |= _overlay_mask(map_data, width, height)
    blocked = _expand(occupied, CLEARANCE)
    columns = np.arange(blocked.shape[1]) * GRID + GRID // 2
    rows = np.arange(blocked.shape[0])[:, None] * GRID + GRID // 2
    blocked |= np.minimum(columns, width - columns) < LABEL_WIDTH / 2 + 30
    blocked |= np.minimum(rows, height - rows) < LABEL_HEIGHT / 2 + 30

    positions = {}
    for region_id, info in sorted(hulls.items()):
        if blocked.all():
            raise ValueError(f"No room outside the regions for {map_data['id']} {region_id}")
        hint = info["label_pos"]
        if len(hint) == 2:
            anchor_x, anchor_y = hint[0] * width, hint[1] * height
        else:
            anchor_x, anchor_y = np.mean(info["cities"] or info["polygons"][0], axis=0)
        distance = distance_transform_edt(~_expand(land[region_id], 0)) * GRID
        score = (columns - anchor_x) ** 2 + (rows - anchor_y) ** 2 + 4 * (distance - 32) ** 2
        score[blocked] = np.inf
        row, column = np.unravel_index(score.argmin(), score.shape)
        center_x, center_y = int(columns[column]), int(rows[row, 0])
        positions[region_id] = [round(center_x / width, 6), round(center_y / height, 6)]
        blocked |= (np.abs(columns - center_x) < LABEL_WIDTH + CLEARANCE) & (
            np.abs(rows - center_y) < LABEL_HEIGHT + CLEARANCE
        )
    return positions
