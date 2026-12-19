import math
import os
from graphics.svg_builder import SvgDocument, run_rasterize_tasks

DIRECTION_ANGLES = {
    "n": -90,
    "ne": -45,
    "e": 0,
    "se": 45,
    "s": 90,
    "sw": 135,
    "w": 180,
    "nw": -135,
}

ROBOT_PIECES = {
    "first_city": {
        "FIRST_CITY_LAST_CHOICE": ("LAST CHOICE", "Takes last open\nstarting city", "#3e6496"),
        "FIRST_CITY_RANDOM_CHOICE": ("RANDOM CITY", "Picks random\nstarting city", "#3e6496"),
        "FIRST_CITY_EARLY_CHOICE_ALL": ("EARLY PICK", "Chooses early\nover all players", "#3e6496"),
        "FIRST_CITY_PLAYERS_CHOICE": ("PLAYERS PICK", "Players choose\nRobot start city", "#3e6496"),
        "FIRST_CITY_BIDDING_CHOICE": ("BID ORDER", "Follows auction\nbidding order", "#3e6496"),
        "FIRST_CITY_DECIDING_CHOICE": ("DECIDER PICK", "Active player\npicks start city", "#3e6496"),
    },
    "auction": {
        "AUCTION_CHEAPEST_RESOURCES": ("CHEAPEST FUEL", "Buys plant with\ncheapest fuel", "#b88424"),
        "AUCTION_FIRST_CHOICE_MIN_BID": ("MIN BID #1", "Bids min on\nfirst plant", "#b88424"),
        "AUCTION_MOST_CITIES": ("MOST CITIES", "Bids on highest\ncity capacity", "#b88424"),
        "AUCTION_HIGHEST_NUMBER": ("HIGHEST #", "Bids on highest\nplant number", "#b88424"),
        "AUCTION_SECOND_SMALLEST": ("2ND SMALLEST", "Bids on 2nd\nsmallest plant", "#b88424"),
        "AUCTION_ALL_PLANTS": ("ALL PLANTS", "Bids on every\neligible plant", "#b88424"),
    },
    "resource": {
        "RESOURCE_NORMAL_AND_UNDER_5": ("ALL <= 5E", "Buys normal +\nall under 5E", "#387a4e"),
        "RESOURCE_ALL": ("BUY ALL", "Fills all fuel\nstorage slots", "#387a4e"),
        "RESOURCE_LAST_ALL_ELSE_NORMAL": ("LAST ALL", "Last buys all,\nelse normal", "#387a4e"),
        "RESOURCE_NORMAL": ("NORMAL", "Buys exact fuel\nfor plants", "#387a4e"),
        "RESOURCE_NORMAL_AND_LEAST_AVAILABLE": ("SCARCEST", "Normal + least\navailable fuel", "#387a4e"),
        "RESOURCE_ODD_NORMAL_EVEN_ALL": ("ODD / EVEN", "Odd round norm,\neven buys all", "#387a4e"),
    },
    "build": {
        "BUILD_LAST_PLAYER_CHOOSES": ("NO PASS-THRU", "Builds without\npass-through", "#a64c32"),
        "BUILD_MAX_FIRST_PLAYER": ("MATCH LEADER", "Builds up to\nleader count", "#a64c32"),
        "BUILD_ONLY_SUPPLIED": ("SUPPLIED ONLY", "Builds only\npowered cities", "#a64c32"),
        "BUILD_STEP1_UNDER_7_NEVER_FIRST": ("UNDER 7", "Step 1 cap <7\nnot first", "#a64c32"),
        "BUILD_STEP_1_2_3": ("STEP 1 / 2 / 3", "Builds up to\ncurrent Step", "#a64c32"),
        "BUILD_ALL_CITIES": ("ALL CITIES", "Builds as many\nas affordable", "#a64c32"),
    },
    "ability": {
        "ABILITY_START_100_ELEKTRO": ("100 ELEKTRO", "Starts match\nwith 100E", "#754694"),
        "ABILITY_ALWAYS_LAST_ORDER": ("ALWAYS LAST", "Always acts\nlast in order", "#754694"),
        "ABILITY_HALF_BID": ("HALF BID", "Pays half on\nwinning bids", "#754694"),
        "ABILITY_CITIES_COST_10": ("10E CITIES", "All city slots\ncost 10E", "#754694"),
        "ABILITY_FIRST_CITY_FREE": ("1ST FREE", "First city\ncosts 0E", "#754694"),
        "ABILITY_INCOME_PLUS_1": ("INCOME +1", "Extra city\nincome step", "#754694"),
    },
}


def make_frida_side_card_svg(card_data, side_index, theme):
    width, height = 144, 210
    palette = theme["palette"]
    font_family = theme["typography"]["font_family"]
    sans_family = theme["typography"].get("sans_family", font_family)
    ink_dark = palette.get("ink_dark", "#231c14")

    side_suffix = "LEFT" if side_index == 0 else "RIGHT"
    market_slot = int(card_data.get("market1" if side_index == 0 else "market2", -1))
    ante_val = int(card_data.get("ante1" if side_index == 0 else "ante2", 0))
    res_mode = int(card_data.get("resource1" if side_index == 0 else "resource2", 0))
    compass_dir = str(card_data.get("compass_direction_1" if side_index == 0 else "compass_direction_2", "n"))
    build_cnt = int(card_data.get("build1" if side_index == 0 else "build2", 1))

    doc = SvgDocument(width, height)
    filters = theme.get("filters", {})
    doc.add_linear_gradient("frida_parchment", [("0%", "#f5ecd8", 1.0), ("100%", "#e3d3b1", 1.0)])
    doc.add_linen_filter(
        "frida_linen",
        base_frequency=filters.get("parchment_freq", 0.035),
        num_octaves=filters.get("parchment_octaves", 3),
        seed=23 + side_index,
        opacity=filters.get("parchment_opacity", 0.09),
    )

    doc.begin_layer("background-texture")
    doc.rect(0, 0, width, height, fill="url(#frida_parchment)", filter="url(#frida_linen)")
    doc.end_layer()

    doc.begin_layer("border-frame")
    doc.rect(1.5, 1.5, width - 3, height - 3, fill="none", stroke="#3b2e1e", stroke_width=2.4)
    doc.rect(5.5, 5.5, width - 11, height - 11, rx=5, ry=5, fill="none", stroke="#a6926c", stroke_width=1.0, stroke_opacity="0.75")
    doc.end_layer()

    card_id = str(card_data.get("id", "F01")).upper()
    header_fill = "#2d4c6e" if side_index == 0 else "#6e462d"
    auct_y = 44
    res_y = 98
    bld_y = 148
    comp_cx = 40
    comp_cy = bld_y + 25
    hx = width - 38
    hy = bld_y + 25

    doc.begin_layer("center-emblem")
    doc.rect(10, auct_y, width - 20, 46, rx=5, ry=5, fill="#f7f0df", stroke="#8a7452", stroke_width=1.3)
    if market_slot > 0:
        doc.rect(14, auct_y + 8, 34, 30, rx=4, ry=4, fill="#2b241c", stroke=ink_dark, stroke_width=1.3)
        icon_cx = width - 22
        icon_cy = auct_y + 23
        icon_scale = 0.50
        elektro_points = [
            (10.5, 24.4), (14.6, 21.0), (18.2, 25.5), (22.7, 20.6), (26.8, 25.3),
            (31.7, 20.8), (37.3, 23.4), (33.9, 17.4), (37.7, 12.9), (31.5, 11.1),
            (29.2, 6.4), (23.8, 10.1), (19.3, 5.8), (15.7, 10.7), (10.5, 8.6),
            (12.4, 14.8), (7.7, 18.6), (12.0, 23.8), (7.1, 28.9), (12.6, 32.6),
            (9.6, 38.6), (16.5, 36.8), (20.2, 41.6), (24.9, 36.9), (29.6, 41.8),
            (33.4, 36.4), (38.8, 38.6),
        ]
        scaled_points = [
            (round(icon_cx + (point_x - 24.0) * icon_scale, 1), round(icon_cy + (point_y - 24.0) * icon_scale, 1))
            for point_x, point_y in elektro_points
        ]
        path_data = "M " + " L ".join(f"{point_x:.1f},{point_y:.1f}" for point_x, point_y in scaled_points)
        doc.add_raw(f'<path d="{path_data}" fill="none" stroke="#18140e" stroke-width="3.3" stroke-linecap="round" stroke-linejoin="round"/>')
        doc.add_raw(f'<path d="{path_data}" fill="none" stroke="#facc24" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>')
    doc.rect(10, res_y, width - 20, 42, rx=5, ry=5, fill="#f7f0df", stroke="#8a7452", stroke_width=1.3)
    doc.polygon([(22, res_y + 21), (30, res_y + 10), (41, res_y + 15), (38, res_y + 32), (24, res_y + 30)], fill="#5c4230", stroke=ink_dark, stroke_width=1.3)
    doc.rect(10, bld_y, width - 20, 50, rx=5, ry=5, fill="#f7f0df", stroke="#8a7452", stroke_width=1.3)
    comp_radius = 19.0
    doc.circle(comp_cx, comp_cy, comp_radius, fill="#efe3c8", stroke="none")
    for start_deg, end_deg in [(-72.0, 72.0), (108.0, 252.0)]:
        start_rad = math.radians(start_deg)
        end_rad = math.radians(end_deg)
        arc_sx = round(comp_cx + math.cos(start_rad) * comp_radius, 1)
        arc_sy = round(comp_cy + math.sin(start_rad) * comp_radius, 1)
        arc_ex = round(comp_cx + math.cos(end_rad) * comp_radius, 1)
        arc_ey = round(comp_cy + math.sin(end_rad) * comp_radius, 1)
        doc.path(
            f"M{arc_sx},{arc_sy} A{comp_radius},{comp_radius} 0 0,1 {arc_ex},{arc_ey}",
            fill="none",
            stroke="#6e5320",
            stroke_width=1.6,
            stroke_linecap="round",
        )
        tan_x = -math.sin(end_rad)
        tan_y = math.cos(end_rad)
        rad_x = math.cos(end_rad)
        rad_y = math.sin(end_rad)
        cw_tip_x = round(arc_ex + tan_x * 5.2, 1)
        cw_tip_y = round(arc_ey + tan_y * 5.2, 1)
        cw_out_x = round(arc_ex - tan_x * 1.4 + rad_x * 3.0, 1)
        cw_out_y = round(arc_ey - tan_y * 1.4 + rad_y * 3.0, 1)
        cw_in_x = round(arc_ex - tan_x * 1.4 - rad_x * 3.0, 1)
        cw_in_y = round(arc_ey - tan_y * 1.4 - rad_y * 3.0, 1)
        doc.polygon([(cw_tip_x, cw_tip_y), (cw_out_x, cw_out_y), (cw_in_x, cw_in_y)], fill="#6e5320")
    ang_rad = math.radians(DIRECTION_ANGLES.get(compass_dir.lower(), -90))
    cos_dir = math.cos(ang_rad)
    sin_dir = math.sin(ang_rad)
    perp_x = -sin_dir
    perp_y = cos_dir
    tip_x = round(comp_cx + cos_dir * 14.5, 1)
    tip_y = round(comp_cy + sin_dir * 14.5, 1)
    base_x = round(comp_cx + cos_dir * 7.5, 1)
    base_y = round(comp_cy + sin_dir * 7.5, 1)
    shaft_end_x = round(comp_cx + cos_dir * 9.0, 1)
    shaft_end_y = round(comp_cy + sin_dir * 9.0, 1)
    tail_x = round(comp_cx - cos_dir * 10.5, 1)
    tail_y = round(comp_cy - sin_dir * 10.5, 1)
    wing_left_x = round(base_x + perp_x * 4.6, 1)
    wing_left_y = round(base_y + perp_y * 4.6, 1)
    wing_right_x = round(base_x - perp_x * 4.6, 1)
    wing_right_y = round(base_y - perp_y * 4.6, 1)
    doc.line(tail_x, tail_y, shaft_end_x, shaft_end_y, stroke="#8f242b", stroke_width=2.6, stroke_linecap="round")
    doc.polygon([(tip_x, tip_y), (wing_left_x, wing_left_y), (wing_right_x, wing_right_y)], fill="#8f242b")
    doc.polygon([(hx, hy - 14), (hx - 15, hy - 1), (hx - 11, hy - 1), (hx - 11, hy + 13), (hx + 11, hy + 13), (hx + 11, hy - 1), (hx + 15, hy - 1)], fill="#d69c3a", stroke=ink_dark, stroke_width=1.5, stroke_linejoin="round")
    doc.end_layer()

    doc.begin_layer("typography")
    doc.rect(10, 10, width - 20, 26, rx=4, ry=4, fill=header_fill, stroke=ink_dark, stroke_width=1.4)
    doc.text(width * 0.5, 28, f"{card_id} - {side_suffix}", fill="#faf4e6", font_family=font_family, font_size="13", font_weight="bold", text_anchor="middle")
    if market_slot <= 0:
        doc.text(width * 0.5, auct_y + 29, "PASS", fill="#962b2b", font_family=font_family, font_size="18", font_weight="bold", text_anchor="middle")
    else:
        doc.text(31, auct_y + 29, f"#{market_slot}", fill="#f5ead6", font_family=font_family, font_size="17", font_weight="bold", text_anchor="middle")
        doc.text(width - 36, auct_y + 33, f"+{ante_val}", fill=ink_dark, font_family=sans_family, font_size="30", font_weight="bold", text_anchor="end")
    res_txt = "0x" if res_mode == 0 else ("1x ALL" if res_mode == 1 else "2x / 1x")
    res_col = "#6e6558" if res_mode == 0 else ("#246b3d" if res_mode == 1 else "#8f5c18")
    doc.text(width * 0.5 + 18, res_y + 27, res_txt, fill=res_col, font_family=sans_family, font_size="14", font_weight="bold", text_anchor="middle")
    doc.text(hx, hy + 9, str(build_cnt), fill=ink_dark, font_family=font_family, font_size="15", font_weight="bold", text_anchor="middle")
    doc.end_layer()
    return doc


def _robot_chassis_path(slot_name):
    if slot_name == "first_city":
        return (
            "M120,2 L128,2 L128,9 L174,9 Q194,9 198,24 L198,74 Q198,79 192,79 "
            "L144,79 L140,83 L108,83 L104,79 L56,79 Q50,79 50,74 L50,24 Q54,9 74,9 L120,9 Z"
        )
    if slot_name == "auction":
        return (
            "M18,5 L104,5 L108,10 L140,10 L144,5 L230,5 Q240,5 240,15 L234,72 Q232,78 224,78 "
            "L144,78 L140,83 L108,83 L104,78 L24,78 Q16,78 14,72 L8,15 Q8,5 18,5 Z"
        )
    if slot_name == "resource":
        return (
            "M20,6 L104,6 L108,11 L140,11 L144,6 L228,6 L243,22 L243,62 L232,76 "
            "L144,76 L140,82 L108,82 L104,76 L16,76 L5,62 L5,22 Z"
        )
    if slot_name == "build":
        return (
            "M28,6 L104,6 L108,11 L140,11 L144,6 L220,6 L226,20 L226,76 "
            "L144,76 L140,82 L108,82 L104,76 L22,76 L22,20 Z"
        )
    return (
        "M24,6 L104,6 L108,11 L140,11 L144,6 L224,6 L238,26 L242,72 Q242,80 232,80 "
        "L16,80 Q6,80 6,72 L10,26 Z"
    )


def _draw_robot_slot_icon(doc, slot_name, cx, cy, accent_hex):
    ink = "#231c14"
    doc.circle(cx, cy, 15, fill="#efe3c8", stroke=accent_hex, stroke_width=1.8)
    if slot_name == "first_city":
        doc.polygon([(cx, cy - 9), (cx - 10, cy - 1), (cx - 7, cy - 1), (cx - 7, cy + 8), (cx + 7, cy + 8), (cx + 7, cy - 1), (cx + 10, cy - 1)], fill=accent_hex, stroke=ink, stroke_width=1.2)
    elif slot_name == "auction":
        doc.polygon([(cx + 2, cy - 9), (cx - 6, cy + 1), (cx, cy + 1), (cx - 3, cy + 10), (cx + 7, cy - 1), (cx + 1, cy - 1)], fill="#d4a238", stroke=ink, stroke_width=1.1)
    elif slot_name == "resource":
        doc.polygon([(cx, cy - 8), (cx - 8, cy - 1), (cx - 5, cy + 8), (cx + 6, cy + 8), (cx + 8, cy - 1)], fill="#5c4230", stroke=ink, stroke_width=1.2)
    elif slot_name == "build":
        doc.circle(cx - 6, cy + 2, 4.5, fill=accent_hex, stroke=ink, stroke_width=1.1)
        doc.circle(cx + 6, cy - 3, 4.5, fill=accent_hex, stroke=ink, stroke_width=1.1)
        doc.line(cx - 2, cy, cx + 2, cy - 1, stroke=ink, stroke_width=2.0)
    else:
        doc.polygon([(cx, cy - 9), (cx + 3, cy - 3), (cx + 9, cy - 2), (cx + 4, cy + 2), (cx + 6, cy + 9), (cx, cy + 5), (cx - 6, cy + 9), (cx - 4, cy + 2), (cx - 9, cy - 2), (cx - 3, cy - 3)], fill="#d4a238", stroke=ink, stroke_width=1.1)


def make_robot_piece_svg(slot_name, piece_key, label_title, label_desc, accent_hex, theme):
    width, height = 248, 84
    palette = theme["palette"]
    font_family = theme["typography"]["font_family"]
    sans_family = theme["typography"].get("sans_family", font_family)
    ink_dark = palette.get("ink_dark", "#231c14")

    doc = SvgDocument(width, height)
    filters = theme.get("filters", {})
    doc.add_linear_gradient("chassis_grad", [("0%", "#3b352e", 1.0), ("100%", "#231f1a", 1.0)])
    doc.add_linear_gradient("placard_grad", [("0%", "#f5ecd8", 1.0), ("100%", "#e5d5b3", 1.0)])
    doc.add_parchment_filter(
        "robot_paper",
        base_frequency=filters.get("parchment_freq", 0.045),
        num_octaves=filters.get("parchment_octaves", 3),
        seed=41,
        opacity=filters.get("parchment_opacity", 0.11),
    )
    doc.add_stone_filter(
        "robot_chassis",
        base_frequency=filters.get("stone_freq", 0.06),
        num_octaves=filters.get("stone_octaves", 3),
        seed=59,
        opacity=filters.get("stone_opacity", 0.10),
    )

    doc.begin_layer("background-texture")
    doc.path(_robot_chassis_path(slot_name), fill="url(#chassis_grad)", filter="url(#robot_chassis)")
    doc.end_layer()

    doc.begin_layer("border-frame")
    doc.path(_robot_chassis_path(slot_name), fill="none", stroke="#14110e", stroke_width=2.0)
    doc.end_layer()

    card_x = 56 if slot_name == "first_city" else 22
    card_w = 136 if slot_name == "first_city" else 204
    card_y = 14
    card_h = 58
    slot_titles = {
        "first_city": "HEAD • 1ST CITY",
        "auction": "CHEST • AUCTION",
        "resource": "ARMS • FUEL",
        "build": "LEGS • BUILD",
        "ability": "FEET • ABILITY",
    }

    doc.begin_layer("center-emblem")
    doc.rect(card_x, card_y, card_w, card_h, rx=5, ry=5, fill="url(#placard_grad)", filter="url(#robot_paper)", stroke=accent_hex, stroke_width=1.6)
    doc.rect(card_x, card_y, card_w, 16, rx=4, ry=4, fill=accent_hex)
    if slot_name != "first_city":
        _draw_robot_slot_icon(doc, slot_name, card_x + 22, card_y + 37, accent_hex)
    doc.end_layer()

    doc.begin_layer("typography")
    doc.text(card_x + card_w * 0.5, card_y + 11.5, slot_titles.get(slot_name, slot_name.upper()), fill="#faf4e6", font_family=sans_family, font_size="8.5", font_weight="bold", text_anchor="middle")
    if slot_name == "first_city":
        text_cx = card_x + card_w * 0.5
        doc.text(text_cx, card_y + 30, label_title, fill=ink_dark, font_family=font_family, font_size="11", font_weight="bold", text_anchor="middle")
        lines = label_desc.split("\n")
        for idx, line_text in enumerate(lines[:2]):
            doc.text(text_cx, card_y + 42 + idx * 11, line_text, fill="#3f3326", font_family=sans_family, font_size="8.8", text_anchor="middle")
    else:
        text_x = card_x + 44
        doc.text(text_x, card_y + 30, label_title, fill=ink_dark, font_family=font_family, font_size="11.5", font_weight="bold", text_anchor="start")
        lines = label_desc.split("\n")
        for idx, line_text in enumerate(lines[:2]):
            doc.text(text_x, card_y + 42 + idx * 11, line_text, fill="#3f3326", font_family=sans_family, font_size="9.2", text_anchor="start")
    doc.end_layer()
    return doc


def generate_all_automa(theme, frida_data, svg_dir, png_dirs):
    scales = {
        "1x": theme["scales"]["1x"],
        "2x": theme["scales"]["2x"],
    }
    tasks = []
    for card in frida_data.get("cards", []):
        card_id = str(card.get("id", "F01")).lower()
        tasks.append((f"automa/frida_{card_id}_left", "automa", lambda cd=card: make_frida_side_card_svg(cd, 0, theme)))
        tasks.append((f"automa/frida_{card_id}_right", "automa", lambda cd=card: make_frida_side_card_svg(cd, 1, theme)))

    for slot_name, entries in ROBOT_PIECES.items():
        for piece_key, (label_title, label_desc, accent_hex) in entries.items():
            rel_name = f"automa/robot_{slot_name}_{piece_key.lower()}"
            tasks.append((
                rel_name,
                "automa",
                lambda sn=slot_name, pk=piece_key, lt=label_title, ld=label_desc, ac=accent_hex: make_robot_piece_svg(sn, pk, lt, ld, ac, theme),
            ))

    return run_rasterize_tasks(tasks, svg_dir, png_dirs, scales, "automa")
