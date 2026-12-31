import hashlib
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

from map_rendering.geometry import DISTINCT_REGION_COLORS, generate_fbm, hex_to_rgb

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
        for polygon in hulls[region_id]["polygons"]:
            if len(polygon) >= 3:
                region_draw.polygon(polygon, fill=idx)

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


