import argparse
from concurrent.futures import ThreadPoolExecutor
import html
import json
import os
import shutil
import subprocess
import sys

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

from PIL import Image

from graphics.automa import generate_all_automa
from graphics.cards import generate_all_cards
from graphics.steam import generate_steam_assets
from graphics.svg_builder import load_json
from graphics.tokens import generate_all_tokens
from pack_atlas import pack_atlas
from render_map import render_maps
from sound import generate_all_sounds
from sync_godot_data import sync_all


def _is_opaque_jpeg_asset(rel_name):
    if rel_name == "ui/menu_backdrop":
        return True
    if rel_name.startswith("map/") and rel_name.endswith("_base"):
        return True
    return False


def _remove_if_exists(file_path):
    if os.path.isfile(file_path):
        os.remove(file_path)


def sync_godot_assets(root_dir, png_dirs, entries):
    asset_root = os.path.join(root_dir, "asset", "generated", "graphics")
    automa_dir = os.path.join(asset_root, "automa")
    if os.path.isdir(automa_dir):
        for fname in os.listdir(automa_dir):
            if fname.startswith("frida_") and not fname.endswith(("_left.png", "_right.png", "_left.png.import", "_right.png.import")):
                _remove_if_exists(os.path.join(automa_dir, fname))

    sorted_entries = sorted(entries.items())
    total = len(sorted_entries)

    def _sync_one(item):
        idx, (rel_name, meta) = item
        use_2x = rel_name.startswith(("card/", "automa/", "token/", "icon/"))
        src_base_dir = png_dirs["2x"] if (use_2x and "2x" in png_dirs) else png_dirs["1x"]
        src_path = meta.get("godot_png", os.path.join(src_base_dir, rel_name + ".png"))
        if not os.path.isfile(src_path):
            src_path = os.path.join(png_dirs["1x"], rel_name + ".png")
        if not os.path.isfile(src_path):
            return idx, rel_name, None

        dst_base = os.path.join(asset_root, rel_name)
        os.makedirs(os.path.dirname(dst_base), exist_ok=True)
        if _is_opaque_jpeg_asset(rel_name):
            dst_path = dst_base + ".jpg"
            _remove_if_exists(dst_base + ".png")
            _remove_if_exists(dst_base + ".png.import")
            with Image.open(src_path) as img:
                rgb_image = img.convert("RGB")
                rgb_image.save(dst_path, format="JPEG", quality=95, optimize=True)
                if rel_name.startswith("map/") and rel_name.endswith("_base"):
                    preview_base = dst_base[:-5] + "_preview"
                    preview_image = rgb_image.copy()
                    preview_image.thumbnail((420, 420), Image.Resampling.LANCZOS)
                    preview_image.save(preview_base + ".jpg", format="JPEG", quality=88, optimize=True)
            ext = "jpg"
        else:
            dst_path = dst_base + ".png"
            _remove_if_exists(dst_base + ".jpg")
            _remove_if_exists(dst_base + ".jpg.import")
            shutil.copy2(src_path, dst_path)
            ext = "png"
        return idx, rel_name, ext

    worker_count = min(12, max(1, total))
    with ThreadPoolExecutor(max_workers=worker_count) as executor:
        for idx, rel_name, ext in executor.map(_sync_one, enumerate(sorted_entries, start=1)):
            if ext is not None and (idx % 25 == 0 or idx == total):
                print(f"Synced Godot asset {idx}/{total}: asset/generated/graphics/{rel_name}.{ext}")


def build_preview_html(dist_dir, manifest):
    sections = {}
    for asset_key, asset_info in sorted(manifest["assets"].items()):
        category = asset_info.get("category", "other")
        sections.setdefault(category, []).append((asset_key, asset_info))

    section_order = ["ui", "token", "icon", "card", "map", "other"]
    html_sections = []
    for category in section_order:
        items = sections.get(category, [])
        if not items:
            continue
        cards_html = []
        for asset_key, asset_info in items:
            rel_png = f"png/1x/{asset_key}.png"
            dims = f"{asset_info['width']}x{asset_info['height']}"
            escaped_key = html.escape(asset_key)
            cards_html.append(
                f'<div class="item">'
                f'<div class="thumb"><img src="{html.escape(rel_png)}" alt="{escaped_key}" loading="lazy" /></div>'
                f'<div class="label">{escaped_key}</div>'
                f'<div class="meta">{dims}</div>'
                f'</div>'
            )
        html_sections.append(
            f'<section><h2>{html.escape(category.upper())} ({len(items)})</h2>'
            f'<div class="grid">{"".join(cards_html)}</div></section>'
        )

    atlas_block = ""
    if manifest.get("atlas"):
        atlas_size = manifest["atlas"]["size"]
        atlas_block = (
            f'<section><h2>SPRITE ATLAS ({atlas_size["w"]}x{atlas_size["h"]})</h2>'
            f'<div class="atlas-wrap"><img src="atlas.png" alt="Sprite Atlas" /></div></section>'
        )

    page = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>Watt Web Asset Preview</title>
<style>
  body {{ background: #0f141c; color: #f0f4fa; font-family: system-ui, sans-serif; margin: 0; padding: 24px; }}
  h1 {{ color: #f5c542; margin: 0 0 8px 0; }}
  .summary {{ color: #b8c4d8; margin-bottom: 24px; }}
  h2 {{ color: #d8ad40; border-bottom: 1px solid #2e384c; padding-bottom: 6px; margin-top: 32px; }}
  .grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 14px; }}
  .item {{ background: #1a202c; border: 1px solid #2e384c; border-radius: 8px; padding: 10px; text-align: center; }}
  .thumb {{ height: 120px; display: flex; align-items: center; justify-content: center; background: #121722; border-radius: 6px; overflow: hidden; }}
  .thumb img {{ max-width: 100%; max-height: 100%; object-fit: contain; }}
  .label {{ margin-top: 8px; font-size: 12px; font-weight: 600; word-break: break-word; }}
  .meta {{ font-size: 11px; color: #8ca0be; margin-top: 2px; }}
  .atlas-wrap {{ background: #121722; border: 1px solid #2e384c; border-radius: 8px; padding: 12px; overflow: auto; }}
  .atlas-wrap img {{ max-width: 100%; height: auto; }}
</style>
</head>
<body>
  <h1>Watt Web Generated Assets</h1>
  <div class="summary">Total assets: {len(manifest["assets"])}</div>
  {"".join(html_sections)}
  {atlas_block}
</body>
</html>
"""
    preview_path = os.path.join(dist_dir, "preview.html")
    with open(preview_path, "w", encoding="utf-8") as handle:
        handle.write(page)
    print(f"Wrote visual preview: {preview_path}")


def build_graphics(root_dir, skip_cards=False, skip_sync=False, maps=None):
    theme = load_json(os.path.join(TOOLS_DIR, "graphics", "theme.json"))
    tokens_data = load_json(os.path.join(TOOLS_DIR, "game_data", "tokens.json"))
    plants_data = load_json(os.path.join(TOOLS_DIR, "game_data", "plants.json"))
    frida_data = load_json(os.path.join(root_dir, "data", "automa", "frida_cards.json"))

    dist_dir = os.path.join(TOOLS_DIR, "dist")
    svg_dir = os.path.join(dist_dir, "svg")
    png_dirs = {
        scale_key: os.path.join(dist_dir, "png", scale_key)
        for scale_key in theme["scales"].keys()
    }

    if not skip_sync:
        sync_all(root_dir)

    all_assets = {}
    all_assets.update(generate_all_tokens(theme, tokens_data, svg_dir, png_dirs))
    all_assets.update(generate_all_cards(theme, tokens_data, plants_data, svg_dir, png_dirs, include_decks=not skip_cards))
    all_assets.update(generate_all_automa(theme, frida_data, svg_dir, png_dirs))
    godot_dir = None if skip_sync else os.path.join(dist_dir, "godot")
    all_assets.update(render_maps(root_dir, maps, theme, svg_dir, png_dirs, godot_dir))
    generate_steam_assets(theme, svg_dir, dist_dir)

    atlas_meta = pack_atlas(
        png_dirs["1x"],
        os.path.join(dist_dir, "atlas.png"),
        os.path.join(dist_dir, "atlas.json"),
    )

    if not skip_sync:
        sync_godot_assets(root_dir, png_dirs, all_assets)

    manifest_assets = {}
    for asset_key, asset_info in sorted(all_assets.items()):
        manifest_assets[asset_key] = {
            "category": asset_info["category"],
            "width": asset_info["width"],
            "height": asset_info["height"],
            "svg": os.path.relpath(asset_info["svg"], dist_dir).replace("\\", "/") if asset_info.get("svg") else "",
            "pngs": {
                scale_key: os.path.relpath(path_val, dist_dir).replace("\\", "/")
                for scale_key, path_val in asset_info["pngs"].items()
            },
        }

    manifest = {
        "assets": manifest_assets,
        "atlas": atlas_meta,
    }
    manifest_path = os.path.join(dist_dir, "manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, indent=2)
    print(f"Wrote manifest: {manifest_path}")

    build_preview_html(dist_dir, manifest)


def build_music(root_dir):
    music_src_dir = os.path.join(TOOLS_DIR, "music")
    music_out_dir = os.path.join(root_dir, "asset", "generated", "audio", "music")
    music_maker_path = os.path.join(TOOLS_DIR, "music-maker.py")
    subprocess.run(
        [sys.executable, music_maker_path, music_src_dir, music_out_dir],
        check=True,
    )


def main():
    parser = argparse.ArgumentParser(description="Build SVG/PNG, sound, and music assets and sync Godot game data.")
    parser.add_argument("--graphics", action="store_true", help="Build graphical assets (default when no target flags are given)")
    parser.add_argument("--sound", action="store_true", help="Build sound effect assets")
    parser.add_argument("--music", action="store_true", help="Build music assets")
    parser.add_argument("--all", action="store_true", help="Build graphics, sound, and music assets")
    parser.add_argument("--skip-cards", action="store_true", help="Skip generating individual plant cards")
    parser.add_argument("--skip-sync", action="store_true", help="Skip syncing Godot data and asset/ PNGs")
    parser.add_argument("--maps", nargs="+", help="Override the default set of enabled game maps")
    args = parser.parse_args()

    run_graphics = args.all or args.graphics or (not args.sound and not args.music)
    run_sound = args.all or args.sound
    run_music = args.all or args.music

    root_dir = os.path.abspath(os.path.join(TOOLS_DIR, ".."))

    if run_graphics:
        build_graphics(root_dir, skip_cards=args.skip_cards, skip_sync=args.skip_sync, maps=args.maps)
    if run_sound:
        generate_all_sounds(root_dir)
    if run_music:
        build_music(root_dir)

    return 0


if __name__ == "__main__":
    sys.exit(main())
