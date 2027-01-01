import argparse
import json
import os
from urllib.parse import quote

from PIL import Image


TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
PREVIEW_DIR = os.path.join(ROOT, "work", "mapcompare")


def read_json(*parts):
    with open(os.path.join(TOOLS, *parts), encoding="utf-8") as handle:
        return json.load(handle)


def build_preview(map_id, output=None):
    if output is None:
        output = os.path.join(PREVIEW_DIR, f"{map_id}-comparison.html")
    board = read_json("game_data", "maps", map_id + ".json")
    recipe = read_json("map_extraction", map_id + ".json")
    destination = os.path.dirname(os.path.abspath(output))

    def resource(*parts):
        path = os.path.join(ROOT, *parts)
        if not os.path.isfile(path):
            raise FileNotFoundError(path)
        return quote(os.path.relpath(path, destination))

    folder = recipe.get("scan_folder", "stitch")
    photo = os.path.join("airef", "physical", "map", folder, recipe.get("scan_filename", map_id + ".jpg"))
    scale = recipe.get("scan_scale", 1)
    with Image.open(os.path.join(ROOT, photo)) as scan:
        width, height = scan.width * scale, scan.height * scale
    padding = recipe.get("top_padding", 0)
    left, top, span, depth = recipe.get("view_box", [0, -padding, width, height + padding])
    payload = {
        "title": board["display_name"],
        "size": board["render_size"],
        "cities": board["cities"],
        "connections": board["connections"],
        "regions": len(board["regions"]),
        "photo": resource(photo),
        "scan_bounds": [-left / span, -top / depth, width / span, height / depth],
        "base": resource("tools", "dist", "png", "1x", "map", f"map_{map_id}_base.png"),
        "overlay": resource("tools", "dist", "svg", "map", f"map_{map_id}_overlay.svg"),
    }

    def outline(points):
        return [[column / width, row / height] for column, row in points]

    def aligned_inset(inset, points):
        horizontal, vertical = inset["transform"]
        scale_x = board["render_size"][0] / span
        scale_y = board["render_size"][1] / depth
        return {
            "outline": outline(points),
            "matrix": [
                horizontal[0], vertical[0] * scale_y / scale_x,
                horizontal[1] * scale_x / scale_y, vertical[1],
                horizontal[2] * scale_x, vertical[2] * scale_y,
            ],
        }

    if "inset" in recipe:
        inset = recipe["inset"]
        payload["inset"] = aligned_inset(inset, inset["outline"])
        payload["inset"]["main"] = outline(inset["main_outline"])
    if "city_insets" in recipe:
        payload["city_insets"] = []
        for inset in recipe["city_insets"]:
            column, row, inset_width, inset_height = inset["bounds"]
            right, bottom = column + inset_width, row + inset_height
            points = [(column, row), (right, row), (right, bottom), (column, bottom)]
            payload["city_insets"].append(aligned_inset(inset, points))
    if "supplement" in recipe:
        supplement = recipe["supplement"]
        left, top, span, depth = supplement["bounds"]
        payload["supplement"] = {
            "photo": resource(supplement["photo"]),
            "bounds": [left / width, (top + padding) / (height + padding), span / width, depth / (height + padding)],
            "rotation": supplement["rotation"],
            "note": supplement["note"],
        }

    with open(os.path.join(TOOLS, "map_extraction", "comparison.html"), encoding="utf-8") as handle:
        template = handle.read()
    os.makedirs(destination, exist_ok=True)
    with open(output, "w", encoding="utf-8") as handle:
        handle.write(template.replace("__MAP_DATA__", json.dumps(payload).replace("<", "\\u003c")))
    return output


def main():
    parser = argparse.ArgumentParser(description="Compare stitched scans with rendered map assets.")
    parser.add_argument("maps", nargs="+", help="Map IDs with extraction recipes and rendered layers")
    args = parser.parse_args()
    for index, map_id in enumerate(args.maps, 1):
        output = build_preview(map_id)
        print(f"Wrote comparison {index}/{len(args.maps)}: {output}")


if __name__ == "__main__":
    main()
