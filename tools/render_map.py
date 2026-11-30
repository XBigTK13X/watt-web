import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import math
import os
import sys
from io import BytesIO

import numpy as np
import resvg_py
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

from graphics.svg_builder import SvgDocument, load_json, save_and_rasterize

DISTINCT_REGION_COLORS = {
    "region_1": "#2566a8",
    "region_2": "#7b3fa0",
    "region_3": "#d96b18",
    "region_4": "#c43535",
    "region_5": "#298548",
    "region_6": "#cfa219",
}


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
        organic = chaikin_smooth(fractalize_polygon(raw_hull, seed_int, iterations=3, roughness=0.13), iterations=2)
        hulls[region_id] = {
            "hull": [(round(pt[0], 1), round(pt[1], 1)) for pt in organic],
            "color": DISTINCT_REGION_COLORS.get(region_id, region_info.get("color", "#4a6fa5")),
            "name": region_info.get("name", region_id),
            "label_pos": region_info.get("label_pos", []),
            "cities": pts,
        }
    return hulls


def render_cartographic_terrain(map_data, theme, width, height, hulls):
    palette = theme["palette"]
    map_id = map_data.get("id", "map")
    seed_int = int(hashlib.blake2b(map_id.encode("utf-8"), digest_size=4).hexdigest(), 16)

    scale_work = 0.5
    w_work = max(200, int(round(width * scale_work)))
    h_work = max(200, int(round(height * scale_work)))

    region_ids = sorted(hulls.keys())
    region_mask_img = Image.new("L", (width, height), 0)
    region_draw = ImageDraw.Draw(region_mask_img)
    for idx, region_id in enumerate(region_ids, start=1):
        poly = hulls[region_id]["hull"]
        if len(poly) >= 3:
            region_draw.polygon(poly, fill=idx)

    region_mask_full = np.array(region_mask_img, dtype=np.int32)
    land_mask_full = region_mask_full > 0

    land_mask_work = np.array(
        region_mask_img.resize((w_work, h_work), Image.Resampling.NEAREST),
        dtype=np.int32,
    ) > 0

    fbm_mottle = generate_fbm(h_work, w_work, seed_int + 11, [(26.0, 1.0), (10.0, 0.8), (3.8, 0.55), (1.4, 0.32)])
    fbm_ridges = generate_fbm(h_work, w_work, seed_int + 23, [(16.0, 1.0), (6.5, 0.65), (2.6, 0.35)], ridged=True)
    fbm_grain = generate_fbm(h_work, w_work, seed_int + 37, [(2.0, 0.45), (0.7, 1.0)])
    fbm_canopy = generate_fbm(h_work, w_work, seed_int + 53, [(3.2, 0.7), (1.2, 1.0)], ridged=True)

    terrain_full = np.array(
        Image.fromarray((fbm_mottle * 255.0).astype(np.uint8)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0
    ridges_full = np.array(
        Image.fromarray((fbm_ridges * 255.0).astype(np.uint8)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0
    grain_full = np.array(
        Image.fromarray((fbm_grain * 255.0).astype(np.uint8)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0
    canopy_full = np.array(
        Image.fromarray((fbm_canopy * 255.0).astype(np.uint8)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0

    dist_sea_work = distance_transform_edt(~land_mask_work) / scale_work
    dist_land_work = distance_transform_edt(land_mask_work) / scale_work
    dist_sea = np.array(
        Image.fromarray(dist_sea_work.astype(np.float32)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    )
    dist_land = np.array(
        Image.fromarray(dist_land_work.astype(np.float32)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    )

    ocean_deep = np.array(hex_to_rgb(palette.get("map_ocean_deep", "#09121a")), dtype=np.float32)
    ocean_mid = np.array(hex_to_rgb(palette.get("map_ocean", "#101e2b")), dtype=np.float32)
    ocean_shallow = np.array(hex_to_rgb(palette.get("map_ocean_shallow", "#1d3548")), dtype=np.float32)

    shelf_t = np.exp(-dist_sea / 65.0)
    deep_t = np.clip(dist_sea / 240.0, 0.0, 1.0)
    ocean_rgb = ocean_mid[None, None, :] * (1.0 - deep_t[:, :, None]) + ocean_deep[None, None, :] * deep_t[:, :, None]
    ocean_rgb = ocean_rgb * (1.0 - 0.72 * shelf_t[:, :, None]) + ocean_shallow[None, None, :] * (0.72 * shelf_t[:, :, None])

    ripple_band = np.sin(dist_sea * 0.25) * np.exp(-dist_sea / 52.0)
    ripple_mask = np.clip(ripple_band, 0.0, 1.0) * 0.16
    ocean_rgb += ripple_mask[:, :, None] * np.array([130.0, 175.0, 205.0], dtype=np.float32)[None, None, :]
    ocean_rgb += (terrain_full[:, :, None] - 0.5) * 14.0 + (grain_full[:, :, None] - 0.5) * 12.0

    inland_elev = np.clip(dist_land / 150.0, 0.0, 1.0)
    inland_work = np.array(
        Image.fromarray(inland_elev.astype(np.float32)).resize((w_work, h_work), Image.Resampling.BILINEAR),
        dtype=np.float32,
    )
    elevation = fbm_mottle * 0.45 + fbm_ridges * 0.40 + inland_work * 0.15
    grad_y, grad_x = np.gradient(elevation)
    hillshade_work = np.clip(0.5 - (grad_x * 8.0 + grad_y * 8.0), -0.45, 0.45)
    hillshade_full = np.array(
        Image.fromarray(((hillshade_work + 0.5) * 255.0).astype(np.uint8)).resize((width, height), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0 - 0.5

    parch_light = np.array(hex_to_rgb(palette.get("parchment_light", "#dfd2b5")), dtype=np.float32)
    parch_mid = np.array(hex_to_rgb(palette.get("parchment_mid", "#cbb994")), dtype=np.float32)
    parch_dark = np.array(hex_to_rgb(palette.get("parchment_dark", "#a6926c")), dtype=np.float32)

    region_rgb_map = np.zeros((height, width, 3), dtype=np.float32)
    biome_mod_map = np.ones((height, width, 1), dtype=np.float32)
    yy_grid, xx_grid = np.mgrid[0:height, 0:width]
    contour_wave = 0.5 + 0.5 * np.sin((terrain_full * 18.0 + ridges_full * 6.0) * math.pi)
    field_hatch = 0.5 + 0.5 * np.sin((xx_grid * 0.14 + yy_grid * 0.08))

    for idx, region_id in enumerate(region_ids, start=1):
        rgb = np.array(hex_to_rgb(hulls[region_id]["color"]), dtype=np.float32)
        mask = (region_mask_full == idx)[:, :, None]
        region_rgb_map += mask * rgb[None, None, :]

        biome_style = (idx + seed_int) % 5
        if biome_style == 0:
            style_tex = 0.88 + ridges_full[:, :, None] * 0.28
        elif biome_style == 1:
            style_tex = 0.86 + canopy_full[:, :, None] * 0.28
        elif biome_style == 2:
            style_tex = 0.90 + contour_wave[:, :, None] * 0.20
        elif biome_style == 3:
            style_tex = 0.92 + field_hatch[:, :, None] * 0.12 + (terrain_full[:, :, None] - 0.5) * 0.14
        else:
            style_tex = 0.86 + (1.0 - np.abs(terrain_full[:, :, None] - 0.5) * 2.0) * 0.24
        biome_mod_map = np.where(mask, style_tex, biome_mod_map)

    mottle_factor = (0.74 + terrain_full[:, :, None] * 0.48) * biome_mod_map
    land_rgb = region_rgb_map * 0.68 + parch_mid[None, None, :] * 0.32
    land_rgb = land_rgb * mottle_factor

    ridge_highlight = np.clip((ridges_full - 0.52) * 1.8, 0.0, 1.0)[:, :, None]
    ridge_shadow = np.clip((0.46 - ridges_full) * 1.8, 0.0, 1.0)[:, :, None]
    land_rgb = land_rgb * (1.0 - ridge_shadow * 0.34) + np.array([42.0, 34.0, 24.0], dtype=np.float32)[None, None, :] * (ridge_shadow * 0.34)
    land_rgb = land_rgb * (1.0 - ridge_highlight * 0.24) + parch_light[None, None, :] * (ridge_highlight * 0.24)
    land_rgb += hillshade_full[:, :, None] * 85.0
    land_rgb += (grain_full[:, :, None] - 0.5) * 24.0

    coast_shade = np.exp(-dist_land / 18.0)
    land_rgb = land_rgb * (1.0 - 0.28 * coast_shade[:, :, None]) + parch_dark[None, None, :] * (0.28 * coast_shade[:, :, None])

    padded = np.pad(region_mask_full, 1, mode="edge")
    neighbor_diff = (
        (padded[:-2, 1:-1] != region_mask_full)
        | (padded[2:, 1:-1] != region_mask_full)
        | (padded[1:-1, :-2] != region_mask_full)
        | (padded[1:-1, 2:] != region_mask_full)
    )
    internal_border = neighbor_diff & land_mask_full & (dist_land > 2.0)
    internal_border_soft = gaussian_filter(internal_border.astype(np.float32), sigma=1.3)

    coast_line = (dist_sea <= 2.2) & (~land_mask_full)
    coast_outer_glow = np.exp(-dist_sea / 7.0) * (~land_mask_full)

    canvas = np.where(land_mask_full[:, :, None], land_rgb, ocean_rgb)

    ink_rgb = np.array(hex_to_rgb(palette.get("ink_dark", "#231c14")), dtype=np.float32)
    border_alpha = np.clip(internal_border_soft * 1.6, 0.0, 0.85)[:, :, None]
    canvas = canvas * (1.0 - border_alpha) + ink_rgb[None, None, :] * border_alpha

    coast_alpha = np.where(coast_line, 0.90, np.clip(coast_outer_glow * 0.30, 0.0, 0.30))[:, :, None]
    canvas = canvas * (1.0 - coast_alpha) + ink_rgb[None, None, :] * coast_alpha

    yy, xx = np.mgrid[0:height, 0:width]
    nx = (xx / float(width) - 0.5) * 2.0
    ny = (yy / float(height) - 0.5) * 2.0
    vignette = np.clip(1.0 - 0.20 * (nx * nx + ny * ny), 0.74, 1.0)
    canvas *= vignette[:, :, None]

    canvas = np.clip(canvas, 0, 255).astype(np.uint8)
    return Image.fromarray(canvas, mode="RGB").convert("RGBA"), region_mask_full


def _draw_compass_rose(doc, cx, cy, radius, palette):
    brass = palette["border_brass"]
    brass_bright = palette["border_brass_bright"]
    brass_dark = palette["border_brass_dark"]
    ink = palette["text_primary"]

    for angle_deg in range(0, 360, 30):
        rad = math.radians(angle_deg)
        x2 = round(cx + math.cos(rad) * radius * 5.2, 1)
        y2 = round(cy + math.sin(rad) * radius * 5.2, 1)
        doc.line(cx, cy, x2, y2, stroke=brass, stroke_width=0.9, stroke_opacity="0.14")

    doc.circle(cx, cy, radius * 0.92, fill="#0d1722", fill_opacity="0.72", stroke=brass, stroke_width=1.8, stroke_opacity="0.85")
    doc.circle(cx, cy, radius * 0.76, fill="none", stroke=brass_dark, stroke_width=1.0, stroke_opacity="0.75")

    for angle_deg, len_scale in [(45, 0.68), (135, 0.68), (225, 0.68), (315, 0.68)]:
        rad = math.radians(angle_deg)
        tip_x = round(cx + math.cos(rad) * radius * len_scale, 1)
        tip_y = round(cy + math.sin(rad) * radius * len_scale, 1)
        left_x = round(cx + math.cos(rad - 0.32) * radius * 0.18, 1)
        left_y = round(cy + math.sin(rad - 0.32) * radius * 0.18, 1)
        right_x = round(cx + math.cos(rad + 0.32) * radius * 0.18, 1)
        right_y = round(cy + math.sin(rad + 0.32) * radius * 0.18, 1)
        doc.polygon([(cx, cy), (left_x, left_y), (tip_x, tip_y)], fill=brass_dark, stroke=brass, stroke_width=0.8)
        doc.polygon([(cx, cy), (tip_x, tip_y), (right_x, right_y)], fill=brass, stroke=brass, stroke_width=0.8)

    for angle_deg in [0, 90, 180, 270]:
        rad = math.radians(angle_deg - 90)
        tip_x = round(cx + math.cos(rad) * radius * 1.02, 1)
        tip_y = round(cy + math.sin(rad) * radius * 1.02, 1)
        left_x = round(cx + math.cos(rad - 0.38) * radius * 0.22, 1)
        left_y = round(cy + math.sin(rad - 0.38) * radius * 0.22, 1)
        right_x = round(cx + math.cos(rad + 0.38) * radius * 0.22, 1)
        right_y = round(cy + math.sin(rad + 0.38) * radius * 0.22, 1)
        doc.polygon([(cx, cy), (left_x, left_y), (tip_x, tip_y)], fill=brass_bright if angle_deg == 0 else brass, stroke=brass_dark, stroke_width=0.9)
        doc.polygon([(cx, cy), (tip_x, tip_y), (right_x, right_y)], fill=brass_dark, stroke=brass_dark, stroke_width=0.9)

    doc.circle(cx, cy, radius * 0.13, fill=brass_bright, stroke=brass_dark, stroke_width=1.2)
    doc.text(cx, cy - radius * 1.12, "N", fill=brass_bright, font_size="14", font_weight="bold", text_anchor="middle", font_family="DejaVu Serif, Georgia, serif")
    doc.text(cx, cy + radius * 1.24, "S", fill=ink, font_size="11", font_weight="bold", text_anchor="middle", font_family="DejaVu Serif, Georgia, serif", fill_opacity="0.8")
    doc.text(cx + radius * 1.18, cy + 4, "E", fill=ink, font_size="11", font_weight="bold", text_anchor="middle", font_family="DejaVu Serif, Georgia, serif", fill_opacity="0.8")
    doc.text(cx - radius * 1.18, cy + 4, "W", fill=ink, font_size="11", font_weight="bold", text_anchor="middle", font_family="DejaVu Serif, Georgia, serif", fill_opacity="0.8")


def render_map_vector_overlay_svg(map_data, theme, hulls):
    render_size = map_data.get("render_size", [1200, 820])
    width = int(render_size[0])
    height = int(render_size[1])
    palette = theme["palette"]
    font_family = theme["typography"]["font_family"]

    doc = SvgDocument(width, height)
    doc.add_drop_shadow("plaque_shadow", dx=0, dy=2, std_dev=2.5, opacity=0.55)

    map_id = map_data.get("id", "map")
    compass_x = round(width * (0.145 if map_id == "united_states" else 0.085), 1)
    compass_y = round(height * 0.905, 1)
    _draw_compass_rose(doc, compass_x, compass_y, 44.0, palette)

    for region_id in sorted(hulls.keys()):
        info = hulls[region_id]
        pts = info["cities"]
        label_pos = info["label_pos"]
        if len(label_pos) == 2:
            lx = round(float(label_pos[0]) * width, 1)
            ly = round(float(label_pos[1]) * height, 1)
        elif pts:
            cx = sum(pt[0] for pt in pts) / len(pts)
            cy = sum(pt[1] for pt in pts) / len(pts)
            dx = cx - (width * 0.5)
            dy = cy - (height * 0.5)
            dist = max(1.0, math.hypot(dx, dy))
            lx = round(max(80.0, min(width - 80.0, cx + (dx / dist) * 140.0)), 1)
            ly = round(max(40.0, min(height - 40.0, cy + (dy / dist) * 140.0)), 1)
        else:
            continue

        region_color = info["color"]
        label_text = info["name"].upper()
        doc.add_raw('<g filter="url(#plaque_shadow)">')
        doc.rect(lx - 66, ly - 17, 132, 34, rx=5, ry=5, fill=palette["bg_panel"], fill_opacity="0.94", stroke=palette["border_brass"], stroke_width=2.0)
        doc.rect(lx - 62, ly - 13, 124, 26, rx=3, ry=3, fill="none", stroke=region_color, stroke_width=1.8, stroke_opacity="0.95")
        doc.circle(lx - 53, ly, 5.0, fill=region_color, stroke=palette["border_brass_bright"], stroke_width=1.0)
        doc.text(
            lx + 4,
            ly + 5,
            label_text,
            fill=palette["text_primary"],
            font_family=font_family,
            font_size="14",
            font_weight="bold",
            letter_spacing="1.2",
            text_anchor="middle",
        )
        doc.add_raw("</g>")

    doc.rect(10, 10, width - 20, height - 20, rx=4, ry=4, fill="none", stroke=palette["border_brass"], stroke_width=3.0, stroke_opacity="0.82")
    doc.rect(18, 18, width - 36, height - 36, rx=2, ry=2, fill="none", stroke=palette["border_brass_dark"], stroke_width=1.4, stroke_opacity="0.85")
    for cx, cy in [(18, 18), (width - 18, 18), (18, height - 18), (width - 18, height - 18)]:
        doc.circle(cx, cy, 7.5, fill=palette["bg_panel"], stroke=palette["border_brass_bright"], stroke_width=1.8)
        doc.circle(cx, cy, 2.8, fill=palette["border_brass_bright"])

    title_text = map_data.get("display_name", map_data.get("id", "Map")).upper()
    banner_w = max(210, len(title_text) * 18 + 64)
    bx = round(width * 0.5 - banner_w * 0.5, 1)
    by = 6.0
    doc.add_raw('<g filter="url(#plaque_shadow)">')
    doc.rect(bx, by, banner_w, 34, rx=5, ry=5, fill=palette["bg_panel"], stroke=palette["border_brass"], stroke_width=2.2)
    doc.rect(bx + 4, by + 4, banner_w - 8, 26, rx=3, ry=3, fill="none", stroke=palette["border_brass_dark"], stroke_width=1.0)
    doc.text(
        width * 0.5,
        by + 23,
        title_text,
        fill=palette["border_brass_bright"],
        font_family=font_family,
        font_size="17",
        font_weight="bold",
        letter_spacing="2.5",
        text_anchor="middle",
    )
    doc.add_raw("</g>")
    return doc


def render_map_overlay_svg(map_data, theme):
    render_size = map_data.get("render_size", [1200, 820])
    width = int(render_size[0])
    height = int(render_size[1])
    palette = theme["palette"]
    font_family = theme["typography"]["font_family"]

    doc = SvgDocument(width, height)
    city_lookup = {}
    for city in map_data.get("cities", []):
        norm_pos = city.get("position", [0.0, 0.0])
        city_lookup[city["id"]] = {
            "x": float(norm_pos[0]) * width,
            "y": float(norm_pos[1]) * height,
            "name": city.get("name", city["id"]),
            "region_id": city.get("region_id", ""),
        }

    for edge in map_data.get("connections", []):
        src = city_lookup.get(edge.get("from", ""))
        dst = city_lookup.get(edge.get("to", ""))
        if src is None or dst is None:
            continue
        doc.line(round(src["x"], 1), round(src["y"], 1), round(dst["x"], 1), round(dst["y"], 1), stroke=palette["map_edge_casing"], stroke_width=6.0, stroke_linecap="round")
        doc.line(round(src["x"], 1), round(src["y"], 1), round(dst["x"], 1), round(dst["y"], 1), stroke=palette["map_edge_line"], stroke_width=2.4, stroke_linecap="round")
        mid_x = round((src["x"] + dst["x"]) * 0.5, 1)
        mid_y = round((src["y"] + dst["y"]) * 0.5, 1)
        doc.circle(mid_x, mid_y, 13, fill=palette["bg_panel"], stroke=palette["border_brass"], stroke_width=1.8)
        doc.text(mid_x, mid_y + 4, str(edge.get("cost", 0)), fill=palette["text_accent"], font_family=font_family, font_size="12", font_weight="bold", text_anchor="middle")

    regions = map_data.get("regions", {})
    for city_id, city_info in city_lookup.items():
        region_color = DISTINCT_REGION_COLORS.get(city_info["region_id"], regions.get(city_info["region_id"], {}).get("color", palette["border_steel"]))
        cx = round(city_info["x"], 1)
        cy = round(city_info["y"], 1)
        doc.rect(cx - 50, cy - 16, 100, 32, rx=6, ry=6, fill=palette["bg_panel"], stroke=region_color, stroke_width=2.2)
        doc.text(cx, cy + 4, city_info["name"], fill=palette["text_primary"], font_family=font_family, font_size="11", font_weight="bold", text_anchor="middle")
    return doc


def render_maps(root_dir, map_ids, theme, svg_dir, png_dirs):
    scales = {"1x": theme["scales"]["1x"]}
    results = {}
    valid_maps = []
    for map_id in map_ids:
        map_path = os.path.join(root_dir, "tools", "game_data", "maps", map_id + ".json")
        if not os.path.isfile(map_path):
            print(f"Skipping missing map: {map_id}")
            continue
        valid_maps.append((map_id, map_path))

    def _render_single_map(item_idx, map_id, map_path):
        map_data = load_json(map_path)
        render_size = map_data.get("render_size", [1200, 820])
        width = int(render_size[0])
        height = int(render_size[1])

        base_name = f"map/map_{map_id}_base"
        print(f"Rendering textured map {item_idx}/{len(valid_maps)}: {base_name}")
        hulls = build_organic_region_hulls(map_data, width, height)
        terrain_img, region_mask_full = render_cartographic_terrain(map_data, theme, width, height, hulls)
        overlay_svg = render_map_vector_overlay_svg(map_data, theme, hulls)

        svg_string = overlay_svg.to_svg()
        svg_path = os.path.join(svg_dir, base_name + ".svg")
        os.makedirs(os.path.dirname(svg_path), exist_ok=True)
        with open(svg_path, "w", encoding="utf-8") as handle:
            handle.write(svg_string)

        vector_png_bytes = resvg_py.svg_to_bytes(svg_string=svg_string, zoom=1.0)
        vector_img = Image.open(BytesIO(vector_png_bytes)).convert("RGBA")
        composited = Image.alpha_composite(terrain_img, vector_img)

        png_path = os.path.join(png_dirs["1x"], base_name + ".png")
        os.makedirs(os.path.dirname(png_path), exist_ok=True)
        composited.save(png_path)

        mask_name = f"map/map_{map_id}_region_mask"
        mask_path = os.path.join(png_dirs["1x"], mask_name + ".png")
        os.makedirs(os.path.dirname(mask_path), exist_ok=True)
        mask_encoded = np.clip(region_mask_full * 20, 0, 255).astype(np.uint8)
        Image.fromarray(mask_encoded, mode="L").save(mask_path)

        overlay_name = f"map/map_{map_id}_overlay"
        overlay_doc = render_map_overlay_svg(map_data, theme)
        overlay_meta = save_and_rasterize(overlay_doc, svg_dir, png_dirs, overlay_name, scales)
        overlay_meta["category"] = "map"

        return {
            base_name: {
                "svg": svg_path,
                "pngs": {"1x": png_path},
                "width": width,
                "height": height,
                "category": "map",
            },
            mask_name: {
                "svg": "",
                "pngs": {"1x": mask_path},
                "width": width,
                "height": height,
                "category": "map",
            },
            overlay_name: overlay_meta,
        }

    worker_count = min(12, max(1, len(valid_maps)))
    with ThreadPoolExecutor(max_workers=worker_count) as executor:
        futures = [
            executor.submit(_render_single_map, idx, map_id, map_path)
            for idx, (map_id, map_path) in enumerate(valid_maps, start=1)
        ]
        for future in futures:
            results.update(future.result())

    return results


def main():
    parser = argparse.ArgumentParser(description="Render base and overlay map graphics.")
    parser.add_argument("--maps", nargs="+", default=["united_states", "germany"])
    args = parser.parse_args()

    root_dir = os.path.abspath(os.path.join(TOOLS_DIR, ".."))
    theme = load_json(os.path.join(TOOLS_DIR, "graphics", "theme.json"))
    svg_dir = os.path.join(TOOLS_DIR, "dist", "svg")
    png_dirs = {"1x": os.path.join(TOOLS_DIR, "dist", "png", "1x")}
    render_maps(root_dir, args.maps, theme, svg_dir, png_dirs)
    return 0


if __name__ == "__main__":
    sys.exit(main())
