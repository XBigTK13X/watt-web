import argparse
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
import os
import sys

import numpy as np
from PIL import Image
import resvg_py

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

from graphics.svg_builder import load_json, save_and_rasterize
from map_rendering.geometry import build_organic_region_hulls
from map_rendering.orientation import needs_godot_rotation, rotate_half_turn
from map_rendering.shading import render_cartographic_terrain
from map_rendering.svg_assembly import render_map_overlay_svg, render_map_vector_overlay_svg


def load_maps(root_dir, map_ids):
    maps_dir = os.path.join(root_dir, "tools", "game_data", "maps")
    use_defaults = map_ids is None
    if use_defaults:
        map_ids = sorted(name[:-5] for name in os.listdir(maps_dir) if name.endswith(".json"))

    maps = []
    for map_id in map_ids:
        map_path = os.path.join(maps_dir, map_id + ".json")
        if not os.path.isfile(map_path):
            print(f"Skipping missing map: {map_id}")
            continue
        map_data = load_json(map_path)
        if use_defaults and (not map_data.get("enabled", True) or map_data.get("is_dev", False)):
            continue
        maps.append((map_id, map_data))
    return maps


def render_maps(root_dir, map_ids, theme, svg_dir, png_dirs, godot_dir=None):
    scales = {"1x": theme["scales"]["1x"]}
    results = {}
    valid_maps = load_maps(root_dir, map_ids)

    def save_layers(map_id, map_data, hulls, terrain_img, region_mask_full, svg_dir, png_dirs):
        width, height = terrain_img.size
        base_name = f"map/map_{map_id}_base"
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

    def _render_single_map(item_idx, map_id, map_data):
        render_size = map_data.get("render_size", [1200, 820])
        width = int(render_size[0])
        height = int(render_size[1])

        base_name = f"map/map_{map_id}_base"
        print(f"Rendering textured map {item_idx}/{len(valid_maps)}: {base_name}")
        hulls = build_organic_region_hulls(map_data, width, height)
        terrain_img, region_mask_full = render_cartographic_terrain(map_data, theme, width, height, hulls)
        layers = save_layers(map_id, map_data, hulls, terrain_img, region_mask_full, svg_dir, png_dirs)
        if godot_dir is not None and needs_godot_rotation(map_data):
            game_map = rotate_half_turn(map_data)
            game_layers = save_layers(
                map_id, game_map, build_organic_region_hulls(game_map, width, height),
                terrain_img.transpose(Image.Transpose.ROTATE_180), np.flip(region_mask_full),
                os.path.join(godot_dir, "svg"), {"1x": os.path.join(godot_dir, "png")},
            )
            for name, layer in game_layers.items():
                layers[name]["godot_png"] = layer["pngs"]["1x"]
        return layers

    worker_count = min(12, max(1, len(valid_maps)))
    with ThreadPoolExecutor(max_workers=worker_count) as executor:
        futures = [
            executor.submit(_render_single_map, idx, map_id, map_data)
            for idx, (map_id, map_data) in enumerate(valid_maps, start=1)
        ]
        for future in futures:
            results.update(future.result())

    return results


def main():
    parser = argparse.ArgumentParser(description="Render base and overlay map graphics.")
    parser.add_argument("--maps", nargs="+", help="Override the default set of enabled game maps")
    args = parser.parse_args()

    root_dir = os.path.abspath(os.path.join(TOOLS_DIR, ".."))
    theme = load_json(os.path.join(TOOLS_DIR, "graphics", "theme.json"))
    svg_dir = os.path.join(TOOLS_DIR, "dist", "svg")
    png_dirs = {"1x": os.path.join(TOOLS_DIR, "dist", "png", "1x")}
    render_maps(root_dir, args.maps, theme, svg_dir, png_dirs)
    return 0


if __name__ == "__main__":
    sys.exit(main())
