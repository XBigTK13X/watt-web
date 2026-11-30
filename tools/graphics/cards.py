import os
from graphics.svg_builder import SvgDocument, run_rasterize_tasks
from graphics.tokens import make_ornate_panel_svg


FUEL_BANNER_COLORS = {
    "coal": ("#5c3a24", "#f5ead6"),
    "oil": ("#27303d", "#f5ead6"),
    "garbage": ("#8a761c", "#fdf7e3"),
    "uranium": ("#8f242b", "#fdf4f0"),
    "ecological": ("#276e45", "#f2faf4"),
    "hybrid": ("#6b4b2a", "#f7efe0"),
}


def make_card_frame_svg(width, height, bg_color, border_color, inner_border):
    return make_ornate_panel_svg(width, height, bg_color, "#14110e", border_color, inner_border, radius=10, corner_rivets=False)


def draw_fuel_glyph(doc, fuel_type, center_x, center_y, tokens_data, scale=1.0):
    res_info = tokens_data["resource_types"].get(fuel_type, {"fill": "#6e6558", "outline": "#231c14"})
    fill = res_info["fill"]
    ink = "#231c14"
    doc.add_raw(f'<g transform="translate({center_x},{center_y}) scale({scale})">')
    if fuel_type == "coal":
        doc.polygon(
            [(-10, -5), (0, -11), (10, -5), (11, 5), (3, 11), (-8, 10)],
            fill=fill,
            stroke=ink,
            stroke_width=1.6,
            stroke_linejoin="round",
        )
        doc.polygon([(-7, -4), (0, -9), (5, -4), (-1, 1)], fill="#a86f49", fill_opacity="0.55")
    elif fuel_type == "oil":
        doc.rect(-8, -11, 16, 22, rx=2.5, ry=2.5, fill=fill, stroke=ink, stroke_width=1.6)
        doc.rect(-7, -3, 14, 6, fill="#d4a74a", fill_opacity="0.92")
        doc.line(-8, -5, 8, -5, stroke=ink, stroke_width=1.2)
        doc.line(-8, 5, 8, 5, stroke=ink, stroke_width=1.2)
    elif fuel_type == "garbage":
        doc.polygon(
            [(-8, -7), (8, -7), (6, 11), (-6, 11)],
            fill=fill,
            stroke=ink,
            stroke_width=1.6,
            stroke_linejoin="round",
        )
        doc.rect(-10, -11, 20, 4, rx=1.5, ry=1.5, fill="#e3cf5b", stroke=ink, stroke_width=1.4)
    elif fuel_type == "uranium":
        doc.circle(0, 0, 11, fill=fill, stroke=ink, stroke_width=1.6)
        doc.circle(0, 0, 4.2, fill="#ffeb78", stroke="#7a161d", stroke_width=1.0)
    elif fuel_type == "ecological":
        doc.circle(0, 0, 11, fill=fill, stroke=ink, stroke_width=1.6)
        doc.line(0, -6, 0, 7, stroke="#f7f4eb", stroke_width=2.0, stroke_linecap="round")
        doc.polygon([(0, -7), (7, -1), (0, 2)], fill="#f7f4eb")
    elif fuel_type == "hybrid":
        coal_fill = tokens_data["resource_types"]["coal"]["fill"]
        oil_fill = tokens_data["resource_types"]["oil"]["fill"]
        doc.add_def('<clipPath id="card_hyb_tl"><polygon points="-14,-14 14,-14 -14,14" /></clipPath>')
        doc.add_def('<clipPath id="card_hyb_br"><polygon points="14,-14 14,14 -14,14" /></clipPath>')
        doc.add_raw('<g clip-path="url(#card_hyb_tl)">')
        doc.polygon(
            [(-10, -5), (0, -11), (10, -5), (11, 5), (3, 11), (-8, 10)],
            fill=coal_fill,
            stroke=ink,
            stroke_width=1.6,
            stroke_linejoin="round",
        )
        doc.polygon([(-7, -4), (0, -9), (5, -4), (-1, 1)], fill="#a86f49", fill_opacity="0.55")
        doc.add_raw("</g>")
        doc.add_raw('<g clip-path="url(#card_hyb_br)">')
        doc.rect(-8, -11, 16, 22, rx=2.5, ry=2.5, fill=oil_fill, stroke=ink, stroke_width=1.6)
        doc.rect(-7, -3, 14, 6, fill="#d4a74a", fill_opacity="0.92")
        doc.line(-8, -5, 8, -5, stroke=ink, stroke_width=1.2)
        doc.line(-8, 5, 8, 5, stroke=ink, stroke_width=1.2)
        doc.add_raw("</g>")
        doc.line(-11.5, 11.5, 11.5, -11.5, stroke="#f7f0df", stroke_width=1.8, stroke_dasharray="2.4,2.0", stroke_linecap="butt")
    doc.add_raw("</g>")


def _draw_plant_illustration(doc, card_data, x0, y0, box_w, box_h):
    fuel_type = card_data.get("fuel_type", "coal")
    number = int(card_data.get("number", 3))
    cities = int(card_data.get("cities_powered", 1))
    is_eco = bool(card_data.get("is_ecological", False))
    is_hybrid = bool(card_data.get("is_hybrid", False))

    sky_top = "#d6e2e6" if not is_eco else "#cde0d5"
    sky_bot = "#efe6d1" if not is_eco else "#e9ead6"
    doc.add_linear_gradient("sky_grad", [("0%", sky_top, 1.0), ("100%", sky_bot, 1.0)])
    doc.rect(x0, y0, box_w, box_h, rx=5, ry=5, fill="url(#sky_grad)", stroke="#a6926c", stroke_width=1.1)

    ground_y = y0 + box_h - 8
    ground_col = "#8e9972" if is_eco else "#a89878"
    doc.rect(x0 + 1, ground_y, box_w - 2, 7, rx=2, ry=2, fill=ground_col, fill_opacity="0.65")
    doc.line(x0 + 2, ground_y, x0 + box_w - 2, ground_y, stroke="#5e513d", stroke_width=0.9, stroke_opacity="0.6")

    cx = x0 + box_w * 0.5
    ink = "#2d241b"
    if is_eco:
        if number >= 50:
            doc.circle(cx, ground_y - 14, 11, fill="#4e7994", stroke=ink, stroke_width=1.3)
            doc.ellipse(cx, ground_y - 14, 18, 4.5, fill="none", stroke="#c28e2c", stroke_width=1.5)
            doc.rect(cx - 16, ground_y - 4, 32, 4, rx=1.5, ry=1.5, fill="#6e7982", stroke=ink, stroke_width=1.0)
        elif number >= 44:
            for offset_x in [-24, 0, 24]:
                tx = cx + offset_x
                doc.line(tx, ground_y, tx, ground_y - 21, stroke=ink, stroke_width=1.6)
                for ang in [0, 120, 240]:
                    doc.add_raw(f'<polygon points="{tx},{ground_y - 21} {tx - 2},{ground_y - 31} {tx + 1.5},{ground_y - 29}" fill="#f7f2e6" stroke="{ink}" stroke-width="0.8" transform="rotate({ang} {tx} {ground_y - 21})" />')
            doc.polygon([(cx - 26, ground_y + 1), (cx - 8, ground_y - 7), (cx + 10, ground_y - 7), (cx - 4, ground_y + 1)], fill="#39668f", stroke=ink, stroke_width=1.0)
        else:
            turbine_count = 1 if cities <= 1 else (2 if cities <= 3 else 3)
            offsets = [0] if turbine_count == 1 else ([-18, 18] if turbine_count == 2 else [-24, 0, 24])
            for offset_x in offsets:
                tx = cx + offset_x
                doc.line(tx, ground_y, tx, ground_y - 22, stroke=ink, stroke_width=1.8)
                for ang in [15, 135, 255]:
                    doc.add_raw(f'<polygon points="{tx},{ground_y - 22} {tx - 2},{ground_y - 33} {tx + 1.5},{ground_y - 31}" fill="#f7f2e6" stroke="{ink}" stroke-width="0.8" transform="rotate({ang} {tx} {ground_y - 22})" />')
                doc.circle(tx, ground_y - 22, 1.8, fill="#c28e2c", stroke=ink, stroke_width=0.8)
    elif fuel_type == "uranium":
        towers = 1 if cities <= 2 else 2
        t_offsets = [14] if towers == 1 else [-16, 18]
        for off in t_offsets:
            tx = cx + off
            doc.path(f"M{tx - 10},{ground_y} Q{tx - 6},{ground_y - 14} {tx - 7},{ground_y - 27} L{tx + 7},{ground_y - 27} Q{tx + 6},{ground_y - 14} {tx + 10},{ground_y} Z", fill="#9ea3a8", stroke=ink, stroke_width=1.2)
            doc.ellipse(tx, ground_y - 31, 7, 3.5, fill="#ffffff", fill_opacity="0.72")
        doc.path(f"M{cx - 28},{ground_y} A12,12 0 0,1 {cx - 4},{ground_y} Z", fill="#7d8791", stroke=ink, stroke_width=1.2)
    elif fuel_type == "oil":
        doc.rect(cx - 34, ground_y - 16, 18, 16, rx=7, ry=3, fill="#8b949e", stroke=ink, stroke_width=1.2)
        doc.line(cx - 34, ground_y - 9, cx - 16, ground_y - 9, stroke="#c28e2c", stroke_width=1.6)
        doc.rect(cx - 12, ground_y - 14, 16, 14, rx=6, ry=3, fill="#737b84", stroke=ink, stroke_width=1.2)
        doc.line(cx - 12, ground_y - 8, cx + 4, ground_y - 8, stroke="#c28e2c", stroke_width=1.5)
        doc.line(cx + 4, ground_y - 6, cx + 18, ground_y - 6, stroke=ink, stroke_width=1.6)
        doc.polygon([(cx + 18, ground_y), (cx + 21, ground_y - 31), (cx + 24, ground_y - 31), (cx + 27, ground_y)], fill="#58616b", stroke=ink, stroke_width=1.1)
        doc.polygon([(cx + 22.5, ground_y - 38), (cx + 19, ground_y - 32), (cx + 26, ground_y - 32)], fill="#e07b28")
    elif fuel_type == "garbage":
        doc.polygon([(cx - 28, ground_y), (cx - 28, ground_y - 16), (cx - 8, ground_y - 24), (cx + 14, ground_y - 16), (cx + 14, ground_y)], fill="#8c7a5b", stroke=ink, stroke_width=1.2)
        doc.rect(cx - 18, ground_y - 11, 18, 11, rx=2, ry=2, fill="#453b2c", stroke=ink, stroke_width=1.0)
        doc.polyline([(cx + 14, ground_y - 16), (cx + 28, ground_y - 26), (cx + 28, ground_y - 15)], fill="none", stroke=ink, stroke_width=1.6)
        doc.rect(cx + 23, ground_y - 15, 10, 6, fill="#b89f48", stroke=ink, stroke_width=1.0)
    elif is_hybrid:
        doc.polygon([(cx - 34, ground_y), (cx - 22, ground_y - 14), (cx - 12, ground_y - 14), (cx - 12, ground_y)], fill="#5c4230", stroke=ink, stroke_width=1.1)
        doc.rect(cx - 12, ground_y - 18, 22, 18, rx=1.5, ry=1.5, fill="#70665a", stroke=ink, stroke_width=1.2)
        doc.polygon([(cx - 8, ground_y - 18), (cx - 6, ground_y - 30), (cx - 2, ground_y - 30), (cx, ground_y - 18)], fill="#595148", stroke=ink, stroke_width=1.1)
        doc.rect(cx + 14, ground_y - 15, 18, 15, rx=5, ry=3, fill="#4d5866", stroke=ink, stroke_width=1.2)
        doc.line(cx + 14, ground_y - 8, cx + 32, ground_y - 8, stroke="#c28e2c", stroke_width=1.6)
    else:
        doc.polygon([(cx - 34, ground_y), (cx - 20, ground_y - 13), (cx - 14, ground_y - 13), (cx - 14, ground_y)], fill="#3d3128", stroke=ink, stroke_width=1.1)
        doc.polygon([(cx - 14, ground_y), (cx - 14, ground_y - 16), (cx - 2, ground_y - 21), (cx - 2, ground_y - 16), (cx + 10, ground_y - 21), (cx + 10, ground_y - 16), (cx + 24, ground_y - 16), (cx + 24, ground_y)], fill="#7d5842", stroke=ink, stroke_width=1.2)
        stacks = 1 if cities <= 2 else 2
        for idx in range(stacks):
            sx = cx + 12 + idx * 11
            doc.polygon([(sx, ground_y - 16), (sx + 1, ground_y - 31), (sx + 6, ground_y - 31), (sx + 7, ground_y - 16)], fill="#6b4b38", stroke=ink, stroke_width=1.1)
            doc.ellipse(sx + 6, ground_y - 34, 6, 2.5, fill="#4a443f", fill_opacity="0.45")


def make_plant_card_svg(card_data, theme, tokens_data):
    dims = tokens_data["card_dimensions"]
    width = int(dims["width"])
    height = int(dims["height"])
    palette = theme["palette"]
    font_family = theme["typography"]["font_family"]
    sans_family = theme["typography"].get("sans_family", font_family)

    is_step3 = bool(card_data.get("is_step_three", False))
    fuel_type = card_data.get("fuel_type", "coal")
    is_hybrid = bool(card_data.get("is_hybrid", False))
    is_eco = bool(card_data.get("is_ecological", False))
    banner_key = "hybrid" if is_hybrid else fuel_type
    banner_bg, banner_fg = FUEL_BANNER_COLORS.get(banner_key, ("#3b3226", "#f5ead6"))
    ink_dark = palette.get("ink_dark", "#231c14")

    doc = SvgDocument(width, height)
    filters = theme.get("filters", {})
    layout = theme.get("layout", {})
    margin = int(layout.get("safe_margin", 12))
    gutter = int(layout.get("inner_gutter", 6))
    border_w = float(layout.get("card_border_width", 2.4))
    inner_stroke = float(layout.get("card_inner_stroke", 1.0))

    doc.add_linear_gradient("card_parchment", [("0%", "#f5ecd8", 1.0), ("100%", "#e3d3b1", 1.0)])
    doc.add_linen_pattern("card_linen")
    doc.add_parchment_filter(
        "card_paper",
        base_frequency=filters.get("parchment_freq", 0.045),
        num_octaves=filters.get("parchment_octaves", 3),
        seed=int(card_data.get("number", 7)) + 17,
        opacity=filters.get("parchment_opacity", 0.11),
    )

    doc.begin_layer("background-texture")
    doc.rect(0, 0, width, height, fill="url(#card_parchment)", filter="url(#card_paper)")
    doc.rect(0, 0, width, height, fill="url(#card_linen)")
    doc.end_layer()

    doc.begin_layer("border-frame")
    doc.rect(1.5, 1.5, width - 3, height - 3, fill="none", stroke="#3b2e1e", stroke_width=border_w)
    doc.rect(5.5, 5.5, width - 11, height - 11, rx=5, ry=5, fill="none", stroke="#a6926c", stroke_width=inner_stroke, stroke_opacity="0.75")
    doc.end_layer()

    if is_step3:
        doc.begin_layer("center-emblem")
        doc.rect(14, 16, width - 28, 38, rx=5, ry=5, fill="#2e2316", stroke="#9e7a34", stroke_width=1.6)
        doc.circle(width / 2, 116, 32, fill="#dfd0ae", stroke="#6e5320", stroke_width=2.4)
        doc.circle(width / 2, 116, 26, fill="none", stroke="#9e7a34", stroke_width=1.1)
        doc.end_layer()
        doc.begin_layer("typography")
        doc.text(width / 2, 42, "STEP 3", fill="#f3d47c", font_family=font_family, font_size="20", font_weight="bold", text_anchor="middle")
        doc.text(width / 2, 126, "III", fill=ink_dark, font_family=font_family, font_size="28", font_weight="bold", text_anchor="middle")
        doc.text(width / 2, 180, "MARKET RESET", fill="#4a3c2a", font_family=sans_family, font_size="11", font_weight="bold", text_anchor="middle")
        doc.end_layer()
        return doc

    number = int(card_data.get("number", 0))
    fuel_cost = int(card_data.get("fuel_cost", 0))
    cities_powered = int(card_data.get("cities_powered", 0))
    accepted_fuels = card_data.get("accepted_fuels", [])
    pill_label = "HYBRID" if is_hybrid else ("ECO" if is_eco else fuel_type.upper())
    pill_w = 72
    pill_x = width - margin - pill_w
    header_h = int(layout.get("card_header_height", 30))
    illus_y = 44
    illus_h = int(layout.get("card_illustration_height", 62))
    cities_x = 105
    cities_w = width - cities_x - margin
    cities_cx = cities_x + cities_w * 0.5
    cities_cy = illus_y + illus_h * 0.5
    bar_y = illus_y + illus_h + gutter + 2
    bar_h = height - bar_y - margin
    bar_cy = bar_y + bar_h * 0.5

    doc.begin_layer("center-emblem")
    _draw_plant_illustration(doc, card_data, margin, illus_y, 88, illus_h)
    doc.rect(cities_x, illus_y, cities_w, illus_h, rx=5, ry=5, fill="#efe3c8", stroke="#8a7452", stroke_width=1.3)
    doc.polygon(
        [(cities_cx, cities_cy - 18), (cities_cx - 16, cities_cy - 2), (cities_cx - 12, cities_cy - 2), (cities_cx - 12, cities_cy + 16), (cities_cx + 12, cities_cy + 16), (cities_cx + 12, cities_cy - 2), (cities_cx + 16, cities_cy - 2)],
        fill="#d69c3a",
        stroke=ink_dark,
        stroke_width=1.6,
        stroke_linejoin="round",
    )
    doc.rect(margin, bar_y, width - margin * 2, bar_h, rx=6, ry=6, fill="#f7f0df", stroke="#6e5a3e", stroke_width=1.6)
    doc.line(margin + 3, bar_y + 2, width - margin - 3, bar_y + 2, stroke="#ffffff", stroke_width=1.0, stroke_opacity="0.7")
    if is_eco:
        draw_fuel_glyph(doc, "ecological", width * 0.5, bar_cy, tokens_data, scale=1.9)
    elif is_hybrid:
        draw_fuel_glyph(doc, "hybrid", 98, bar_cy, tokens_data, scale=1.85)
    else:
        glyph_fuel = accepted_fuels[0] if accepted_fuels else fuel_type
        draw_fuel_glyph(doc, glyph_fuel, 98, bar_cy, tokens_data, scale=1.85)
    doc.end_layer()

    doc.begin_layer("typography")
    doc.rect(margin, 10, 52, header_h, rx=5, ry=5, fill=banner_bg, stroke=ink_dark, stroke_width=1.6)
    doc.text(margin + 26, 33, f"{number:02d}", fill=banner_fg, font_family=font_family, font_size="22", font_weight="bold", text_anchor="middle")
    doc.rect(pill_x, 14, pill_w, 22, rx=11, ry=11, fill="#efe3c8", stroke=banner_bg, stroke_width=1.4)
    doc.text(pill_x + pill_w * 0.5, 29, pill_label, fill=ink_dark, font_family=sans_family, font_size="10", font_weight="bold", text_anchor="middle")
    doc.text(cities_cx, cities_cy + 12, str(cities_powered), fill="#1b140d", font_family=font_family, font_size="20", font_weight="bold", text_anchor="middle")
    if not is_eco:
        doc.text(42, bar_cy + 12, str(fuel_cost), fill=ink_dark, font_family=font_family, font_size="34", font_weight="bold", text_anchor="middle")
    doc.end_layer()
    return doc


def generate_all_cards(theme, tokens_data, plants_data, svg_dir, png_dirs, include_decks=True):
    scales = {
        "1x": theme["scales"]["1x"],
        "2x": theme["scales"]["2x"],
    }
    palette = theme["palette"]
    dims = tokens_data["card_dimensions"]
    width = int(dims["width"])
    height = int(dims["height"])

    tasks = [
        ("ui/card_frame_standard", "ui", lambda: make_card_frame_svg(width, height, palette["bg_panel_alt"], palette["border_brass"], palette["border_brass_dark"])),
        ("ui/card_frame_step3", "ui", lambda: make_card_frame_svg(width, height, palette["card_step3_bg"], palette["border_brass_bright"], palette["border_brass"])),
        ("ui/card_frame_ecological", "ui", lambda: make_card_frame_svg(width, height, "#19261d", tokens_data["resource_types"]["ecological"]["outline"], palette["border_brass_dark"])),
        ("ui/card_frame_hybrid", "ui", lambda: make_card_frame_svg(width, height, "#24201b", "#d8cba8", palette["border_brass_dark"])),
    ]

    if include_decks:
        for deck_id, cards in plants_data.get("decks", {}).items():
            for card in cards:
                is_step3 = bool(card.get("is_step_three", False))
                card_name = "step3" if is_step3 else f"plant_{int(card['number']):02d}"
                rel_name = os.path.join("card", deck_id, card_name)
                tasks.append((
                    rel_name,
                    "card",
                    lambda cd=card: make_plant_card_svg(cd, theme, tokens_data),
                ))

    normalized_tasks = [
        (rel_name.replace("\\", "/"), category, builder_fn)
        for rel_name, category, builder_fn in tasks
    ]
    return run_rasterize_tasks(normalized_tasks, svg_dir, png_dirs, scales, "card")
