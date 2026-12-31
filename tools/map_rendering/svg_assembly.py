import math
from graphics.svg_builder import SvgDocument
from map_rendering.geometry import render_region_color
from map_rendering.labels import (
    LABEL_HEIGHT, LABEL_WIDTH, SHOW_REGION_LABELS, compass_position, place_region_labels, title_width,
)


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

    compass_x, compass_y = compass_position(map_data, width, height)
    _draw_compass_rose(doc, compass_x, compass_y, 44.0, palette)

    labels = place_region_labels(map_data, hulls, width, height) if SHOW_REGION_LABELS else {}
    for region_id, (label_x, label_y) in labels.items():
        info = hulls[region_id]
        lx = round(label_x * width, 1)
        ly = round(label_y * height, 1)
        region_color = info["color"]
        label_text = info["name"].upper()
        doc.add_raw('<g filter="url(#plaque_shadow)">')
        doc.rect(lx - LABEL_WIDTH / 2, ly - LABEL_HEIGHT / 2, LABEL_WIDTH, LABEL_HEIGHT, rx=5, ry=5, fill=palette["bg_panel"], fill_opacity="0.94", stroke=palette["border_brass"], stroke_width=2.0)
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
    banner_w = title_width(map_data)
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
        region_id = city_info["region_id"]
        region_color = render_region_color(region_id, regions.get(region_id, {}).get("color", palette["border_steel"]))
        cx = round(city_info["x"], 1)
        cy = round(city_info["y"], 1)
        plaque_width = max(100, len(city_info["name"]) * 7 + 8)
        doc.rect(cx - plaque_width / 2, cy - 16, plaque_width, 32, rx=6, ry=6, fill=palette["bg_panel"], stroke=region_color, stroke_width=2.2)
        doc.text(cx, cy + 4, city_info["name"], fill=palette["text_primary"], font_family=font_family, font_size="11", font_weight="bold", text_anchor="middle")
    return doc


