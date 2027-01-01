import os
from graphics.svg_builder import SvgDocument, run_rasterize_tasks


FUEL_BANNER_COLORS = {
    "coal": ("#5c3a24", "#f5ead6"),
    "oil": ("#27303d", "#f5ead6"),
    "garbage": ("#8a761c", "#fdf7e3"),
    "uranium": ("#8f242b", "#fdf4f0"),
    "ecological": ("#276e45", "#f2faf4"),
    "hybrid": ("#6b4b2a", "#f7efe0"),
    "hybrid_oil_coal": ("#6b4b2a", "#f7efe0"),
    "hybrid_oil_garbage": ("#6e682a", "#fdf7e3"),
}


def make_card_frame_svg(width, height, theme, seed=17, top="#f5ecd8", bottom="#e3d3b1", edge="#3b2e1e"):
    doc = SvgDocument(width, height)
    radius = theme["radii"]["card"]
    border = theme["layout"]["card_border_width"]
    filters = theme["filters"]
    doc.add_linear_gradient("card_stock", [("0%", top, 1.0), ("100%", bottom, 1.0)])
    doc.add_linen_filter(
        "card_linen",
        base_frequency=filters["parchment_freq"],
        num_octaves=filters["parchment_octaves"],
        seed=seed,
        opacity=filters["parchment_opacity"],
    )
    doc.begin_layer("background-texture")
    doc.rect(0, 0, width, height, rx=radius, ry=radius, fill=edge)
    doc.rect(
        border, border, width - 2 * border, height - 2 * border,
        rx=radius - border, ry=radius - border, fill="url(#card_stock)", filter="url(#card_linen)",
    )
    doc.end_layer()
    return doc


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
    elif fuel_type in ("hybrid", "hybrid_oil_coal"):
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
    elif fuel_type == "hybrid_oil_garbage":
        garbage_fill = tokens_data["resource_types"]["garbage"]["fill"]
        oil_fill = tokens_data["resource_types"]["oil"]["fill"]
        doc.add_def('<clipPath id="card_hyb_go_tl"><polygon points="-14,-14 14,-14 -14,14" /></clipPath>')
        doc.add_def('<clipPath id="card_hyb_go_br"><polygon points="14,-14 14,14 -14,14" /></clipPath>')
        doc.add_raw('<g clip-path="url(#card_hyb_go_tl)">')
        doc.polygon(
            [(-8, -7), (8, -7), (6, 11), (-6, 11)],
            fill=garbage_fill,
            stroke=ink,
            stroke_width=1.6,
            stroke_linejoin="round",
        )
        doc.rect(-10, -11, 20, 4, rx=1.5, ry=1.5, fill="#e3cf5b", stroke=ink, stroke_width=1.4)
        doc.add_raw("</g>")
        doc.add_raw('<g clip-path="url(#card_hyb_go_br)">')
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
    doc.rect(x0, y0, box_w, box_h, rx=5, ry=5, fill="url(#sky_grad)", fill_opacity="0.85")

    ground_y = y0 + box_h - 8
    ground_col = "#8e9972" if is_eco else "#a89878"
    doc.rect(x0 + 1, ground_y, box_w - 2, 7, rx=2, ry=2, fill=ground_col, fill_opacity="0.65")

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
    elif fuel_type == "hybrid_oil_garbage":
        doc.polygon([(cx - 34, ground_y), (cx - 34, ground_y - 14), (cx - 20, ground_y - 21), (cx - 10, ground_y - 14), (cx - 10, ground_y)], fill="#8c7a5b", stroke=ink, stroke_width=1.1)
        doc.rect(cx - 28, ground_y - 9, 12, 9, rx=1.5, ry=1.5, fill="#453b2c", stroke=ink, stroke_width=1.0)
        doc.rect(cx - 10, ground_y - 18, 20, 18, rx=1.5, ry=1.5, fill="#9a8844", stroke=ink, stroke_width=1.2)
        doc.polygon([(cx - 6, ground_y - 18), (cx - 4, ground_y - 30), (cx, ground_y - 30), (cx + 2, ground_y - 18)], fill="#69603f", stroke=ink, stroke_width=1.1)
        doc.rect(cx + 14, ground_y - 15, 18, 15, rx=5, ry=3, fill="#4d5866", stroke=ink, stroke_width=1.2)
        doc.line(cx + 14, ground_y - 8, cx + 32, ground_y - 8, stroke="#c28e2c", stroke_width=1.6)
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
    banner_key = fuel_type if fuel_type in FUEL_BANNER_COLORS else ("hybrid" if is_hybrid else fuel_type)
    banner_bg, banner_fg = FUEL_BANNER_COLORS.get(banner_key, ("#3b3226", "#f5ead6"))
    ink_dark = palette.get("ink_dark", "#231c14")

    doc = make_card_frame_svg(width, height, theme, seed=int(card_data.get("number", 7)) + 17)
    layout = theme.get("layout", {})
    margin = int(layout.get("safe_margin", 12))
    gutter = int(layout.get("inner_gutter", 6))

    if is_step3:
        doc.begin_layer("center-emblem")
        doc.rect(14, 16, width - 28, 38, rx=5, ry=5, fill="#2e2316")
        doc.circle(width / 2, 116, 32, fill="#dfd0ae", fill_opacity="0.45", stroke="#6e5320", stroke_width=2)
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
    if fuel_type == "hybrid_oil_coal":
        fuel_label = "HYBRID C/O"
    elif fuel_type == "hybrid_oil_garbage":
        fuel_label = "HYBRID G/O"
    elif is_hybrid:
        fuel_label = "HYBRID"
    elif is_eco:
        fuel_label = "ECO"
    else:
        fuel_label = fuel_type.upper()
    header_h = int(layout.get("card_header_height", 30))
    illus_y = 44
    illus_h = 66
    illus_w = 78
    cities_x = margin + illus_w + gutter
    cities_w = width - cities_x - margin
    cities_cx = cities_x + cities_w * 0.5
    cities_cy = illus_y + illus_h * 0.5
    bar_y = illus_y + illus_h + gutter
    bar_h = height - bar_y - margin
    bar_cy = bar_y + bar_h * 0.5

    doc.begin_layer("center-emblem")
    _draw_plant_illustration(doc, card_data, margin, illus_y, illus_w, illus_h)
    doc.polygon(
        [(cities_cx, cities_cy - 27), (cities_cx - 22, cities_cy - 8), (cities_cx - 18, cities_cy - 8), (cities_cx - 18, cities_cy + 27), (cities_cx + 18, cities_cy + 27), (cities_cx + 18, cities_cy - 8), (cities_cx + 22, cities_cy - 8)],
        fill="#e5ac3c",
        stroke=ink_dark,
        stroke_width=1.8,
        stroke_linejoin="round",
    )
    doc.rect(margin, bar_y, width - margin * 2, bar_h, rx=7, ry=7, fill="#fff9e9", fill_opacity="0.45")
    if is_eco:
        draw_fuel_glyph(doc, "ecological", width * 0.5, bar_cy, tokens_data, scale=1.9)
    elif is_hybrid:
        hybrid_glyph_key = fuel_type if fuel_type in ("hybrid_oil_coal", "hybrid_oil_garbage") else "hybrid"
        draw_fuel_glyph(doc, hybrid_glyph_key, 98, bar_cy, tokens_data, scale=1.85)
    else:
        glyph_fuel = accepted_fuels[0] if accepted_fuels else fuel_type
        draw_fuel_glyph(doc, glyph_fuel, 98, bar_cy, tokens_data, scale=1.85)
    doc.end_layer()

    doc.begin_layer("typography")
    doc.rect(margin, 10, 52, header_h, rx=5, ry=5, fill=banner_bg)
    doc.text(margin + 26, 33, f"{number:02d}", fill=banner_fg, font_family=font_family, font_size="22", font_weight="bold", text_anchor="middle")
    doc.text((width + 52) * 0.5, 29, fuel_label, fill=ink_dark, font_family=sans_family, font_size="11", font_weight="bold", text_anchor="middle")
    doc.text(cities_cx, cities_cy + 21, str(cities_powered), fill="#140e08", font_family=font_family, font_size="38", font_weight="bold", text_anchor="middle")
    if not is_eco:
        doc.text(42, bar_cy + 15, str(fuel_cost), fill=ink_dark, font_family=font_family, font_size="41", font_weight="bold", text_anchor="middle")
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

    frames = {
        "standard": (palette["bg_panel_alt"], palette["border_brass"]),
        "step3": (palette["card_step3_bg"], palette["border_brass_bright"]),
        "ecological": ("#19261d", tokens_data["resource_types"]["ecological"]["outline"]),
        "hybrid": ("#24201b", "#d8cba8"),
    }
    tasks = [
        (f"ui/card_frame_{name}", "ui", lambda bg=background, edge=outline: make_card_frame_svg(
            width, height, theme, top=bg, bottom="#14110e", edge=edge,
        ))
        for name, (background, outline) in frames.items()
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
