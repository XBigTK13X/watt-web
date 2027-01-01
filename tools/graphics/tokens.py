import os
from graphics.svg_builder import SvgDocument, run_rasterize_tasks

RESOURCE_PATHS = {
    "coal_body": "M12,15 L25,8 L38,14 L40,28 L32,39 L15,40 L8,29 Z",
    "coal_facet": "M12,15 L25,8 L29,21 L18,26 Z",
    "garbage_body": "M13,15 L35,15 L32,40 L16,40 Z",
    "bolt": "M28,6 L14,26 L23,26 L19,42 L34,21 L25,21 Z",
}


def make_ornate_panel_svg(width, height, top_color, bottom_color, border_outer, border_inner, radius=6, corner_rivets=False):
    doc = SvgDocument(width, height)
    doc.add_linear_gradient("panel_grad", [("0%", top_color, 1.0), ("55%", bottom_color, 1.0), ("100%", "#0a0c11", 1.0)])
    doc.add_stone_filter("panel_stone", base_frequency=0.055, num_octaves=3, seed=19, opacity=0.08)
    doc.begin_layer("background-texture")
    doc.rect(1.5, 1.5, width - 3, height - 3, rx=radius, ry=radius, fill="url(#panel_grad)")
    doc.rect(1.5, 1.5, width - 3, height - 3, rx=radius, ry=radius, fill="url(#panel_grad)", filter="url(#panel_stone)", opacity="0.65")
    doc.end_layer()
    doc.begin_layer("border-frame")
    doc.rect(0.5, 0.5, width - 1, height - 1, rx=radius + 1, ry=radius + 1, fill="none", stroke="#080706", stroke_width=1.2, stroke_opacity="0.75")
    doc.rect(1.5, 1.5, width - 3, height - 3, rx=radius, ry=radius, fill="none", stroke=border_outer, stroke_width=1.6)
    doc.rect(4.5, 4.5, width - 9, height - 9, rx=max(2, radius - 2), ry=max(2, radius - 2), fill="none", stroke=border_inner, stroke_width=0.9, stroke_opacity="0.55")
    doc.line(8, 3.2, width - 8, 3.2, stroke="#fff6e0", stroke_width=0.9, stroke_opacity="0.18")
    doc.line(8, height - 3.2, width - 8, height - 3.2, stroke="#000000", stroke_width=1.0, stroke_opacity="0.38")
    if corner_rivets:
        for rx, ry in [(10, 10), (width - 10, 10), (10, height - 10), (width - 10, height - 10)]:
            doc.circle(rx, ry, 2.0, fill=border_outer, fill_opacity="0.65")
    doc.end_layer()
    return doc


def make_bevel_button_svg(width, height, top_color, bottom_color, border_color, inner_border, top_highlight_opacity="0.18", recessed=False):
    doc = SvgDocument(width, height)
    doc.add_linear_gradient("btn_grad", [("0%", top_color, 1.0), ("100%", bottom_color, 1.0)])
    doc.begin_layer("background-texture")
    doc.rect(1.5, 1.5, width - 3, height - 3, rx=5, ry=5, fill="url(#btn_grad)")
    doc.end_layer()
    doc.begin_layer("border-frame")
    doc.rect(0.5, 0.5, width - 1, height - 1, rx=6, ry=6, fill="none", stroke="#090807", stroke_width=1.1, stroke_opacity="0.65")
    doc.rect(1.5, 1.5, width - 3, height - 3, rx=5, ry=5, fill="none", stroke=border_color, stroke_width=1.6)
    doc.rect(4.0, 4.0, width - 8, height - 8, rx=3, ry=3, fill="none", stroke=inner_border, stroke_width=0.8, stroke_opacity="0.45")
    if recessed:
        doc.line(6, 4.0, width - 6, 4.0, stroke="#000000", stroke_width=2.0, stroke_opacity="0.48")
        doc.line(6, height - 3.6, width - 6, height - 3.6, stroke="#fff5dc", stroke_width=0.8, stroke_opacity="0.08")
    else:
        doc.line(6, 3.3, width - 6, 3.3, stroke="#fff6e0", stroke_width=1.2, stroke_opacity=top_highlight_opacity)
        doc.line(6, height - 3.3, width - 6, height - 3.3, stroke="#000000", stroke_width=1.5, stroke_opacity="0.38")
    doc.end_layer()
    return doc


def make_tab_svg(width, height, top_color, bottom_color, border_color, crown_color=None):
    doc = SvgDocument(width, height)
    doc.add_linear_gradient("tab_grad", [("0%", top_color, 1.0), ("100%", bottom_color, 1.0)])
    doc.path(
        f"M2,{height} L2,8 Q2,2 8,2 L{width - 8},2 Q{width - 2},2 {width - 2},8 L{width - 2},{height} Z",
        fill="url(#tab_grad)",
        stroke=border_color,
        stroke_width=2.0,
    )
    if crown_color:
        doc.line(6, 3.5, width - 6, 3.5, stroke=crown_color, stroke_width=2.6, stroke_linecap="round")
    return doc


def make_input_svg(width, height, border_color, inner_glow=False):
    doc = SvgDocument(width, height)
    doc.add_linear_gradient("inp_grad", [("0%", "#0c0f15", 1.0), ("100%", "#141923", 1.0)])
    doc.rect(1.5, 1.5, width - 3, height - 3, rx=4, ry=4, fill="url(#inp_grad)", stroke=border_color, stroke_width=2.0)
    doc.line(5, 4.0, width - 5, 4.0, stroke="#000000", stroke_width=1.8, stroke_opacity="0.55")
    if inner_glow:
        doc.rect(4, 4, width - 8, height - 8, rx=2.5, ry=2.5, fill="none", stroke=border_color, stroke_width=1.0, stroke_opacity="0.45")
    return doc


def make_focus_ring_svg(width, height, color):
    doc = SvgDocument(width, height)
    doc.rect(2.5, 2.5, width - 5, height - 5, rx=8, ry=8, fill="none", stroke=color, stroke_width=4.0, stroke_opacity="0.45")
    doc.rect(4.0, 4.0, width - 8, height - 8, rx=7, ry=7, fill="none", stroke=color, stroke_width=2.8)
    doc.rect(7.5, 7.5, width - 15, height - 15, rx=4, ry=4, fill="none", stroke="#fff8dc", stroke_width=1.3, stroke_opacity="0.88")
    return doc


def make_menu_backdrop_svg(theme):
    width, height = 1920, 1080
    palette = theme["palette"]
    doc = SvgDocument(width, height)
    doc.add_radial_gradient("bg_rad", [("0%", "#28221a", 1.0), ("52%", "#191715", 1.0), ("100%", "#0c0b0a", 1.0)], cx="50%", cy="42%", radius="76%")
    doc.add_stone_filter("bg_stone", base_frequency=0.035, num_octaves=4, seed=42, opacity=0.09)
    doc.begin_layer("background-texture")
    doc.rect(0, 0, width, height, fill="url(#bg_rad)")
    doc.rect(0, 0, width, height, fill="url(#bg_rad)", filter="url(#bg_stone)", opacity="0.6")
    for grid_x in range(0, width + 1, 120):
        doc.line(grid_x, 0, grid_x, height, stroke=palette["border_brass"], stroke_width=0.8, stroke_opacity="0.045")
    for grid_y in range(0, height + 1, 120):
        doc.line(0, grid_y, width, grid_y, stroke=palette["border_brass"], stroke_width=0.8, stroke_opacity="0.045")
    doc.end_layer()
    doc.begin_layer("border-frame")
    doc.rect(24, 24, width - 48, height - 48, fill="none", stroke=palette["border_brass"], stroke_width=2.0, stroke_opacity="0.26")
    doc.rect(36, 36, width - 72, height - 72, fill="none", stroke=palette["border_brass_dark"], stroke_width=1.2, stroke_opacity="0.30")
    doc.end_layer()
    return doc


def make_house_svg(fill, highlight, outline):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("house_shadow", dx=0, dy=2.2, std_dev=1.8, opacity=0.58)
    doc.add_linear_gradient("house_grad", [("0%", highlight, 1.0), ("100%", fill, 1.0)], x1="15%", y1="0%", x2="85%", y2="100%")
    doc.add_raw('<g filter="url(#house_shadow)">')
    doc.polygon(
        [(24, 6), (6, 22), (11, 22), (11, 41), (37, 41), (37, 22), (42, 22)],
        fill="url(#house_grad)",
        stroke=outline,
        stroke_width=2.2,
        stroke_linejoin="round",
    )
    doc.polygon([(24, 8), (9, 21), (24, 21)], fill="#ffffff", fill_opacity="0.22")
    doc.polygon([(24, 21), (36, 21), (36, 40), (24, 40)], fill="#000000", fill_opacity="0.12")
    doc.line(12, 22, 36, 22, stroke=outline, stroke_width=1.2, stroke_opacity="0.35")
    doc.rect(19, 29, 10, 11, rx=1.5, ry=1.5, fill=outline, fill_opacity="0.42")
    doc.add_raw("</g>")
    return doc


def make_coal_svg(res_info):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("res_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_linear_gradient("coal_grad", [("0%", res_info["highlight"], 1.0), ("100%", res_info["fill"], 1.0)])
    doc.add_raw('<g filter="url(#res_shadow)">')
    doc.path(
        RESOURCE_PATHS["coal_body"],
        fill="url(#coal_grad)",
        stroke=res_info["outline"],
        stroke_width=2.2,
        stroke_linejoin="round",
    )
    doc.path(RESOURCE_PATHS["coal_facet"], fill="#ffffff", fill_opacity="0.18")
    doc.line(25, 8, 29, 21, stroke=res_info["outline"], stroke_width=1.4, stroke_opacity="0.7")
    doc.line(29, 21, 32, 39, stroke=res_info["outline"], stroke_width=1.4, stroke_opacity="0.5")
    doc.add_raw("</g>")
    return doc


def make_oil_svg(res_info):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("res_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_linear_gradient("oil_grad", [("0%", res_info["highlight"], 1.0), ("55%", res_info["fill"], 1.0), ("100%", "#12151c", 1.0)], x1="0%", y1="0%", x2="100%", y2="0%")
    doc.add_raw('<g filter="url(#res_shadow)">')
    doc.rect(12, 8, 24, 32, rx=4, ry=4, fill="url(#oil_grad)", stroke=res_info["outline"], stroke_width=2.2)
    doc.rect(13, 19, 22, 10, fill="#cfa446", fill_opacity="0.88")
    doc.line(11, 16, 37, 16, stroke=res_info["outline"], stroke_width=2.2, stroke_linecap="round")
    doc.line(11, 32, 37, 32, stroke=res_info["outline"], stroke_width=2.2, stroke_linecap="round")
    doc.rect(15, 10, 4, 28, rx=2, ry=2, fill="#ffffff", fill_opacity="0.14")
    doc.add_raw("</g>")
    return doc


def make_garbage_svg(res_info):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("res_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_linear_gradient("garb_grad", [("0%", res_info["highlight"], 1.0), ("100%", res_info["fill"], 1.0)])
    doc.add_raw('<g filter="url(#res_shadow)">')
    doc.path(
        RESOURCE_PATHS["garbage_body"],
        fill="url(#garb_grad)",
        stroke=res_info["outline"],
        stroke_width=2.2,
        stroke_linejoin="round",
    )
    doc.rect(10, 10, 28, 5, rx=2, ry=2, fill=res_info["highlight"], stroke=res_info["outline"], stroke_width=1.8)
    doc.rect(19, 6, 10, 4, rx=1.5, ry=1.5, fill="none", stroke=res_info["outline"], stroke_width=2.0)
    doc.line(19, 19, 20, 36, stroke=res_info["outline"], stroke_width=1.6, stroke_linecap="round", stroke_opacity="0.75")
    doc.line(24, 19, 24, 36, stroke=res_info["outline"], stroke_width=1.6, stroke_linecap="round", stroke_opacity="0.75")
    doc.line(29, 19, 28, 36, stroke=res_info["outline"], stroke_width=1.6, stroke_linecap="round", stroke_opacity="0.75")
    doc.add_raw("</g>")
    return doc


def make_uranium_svg(res_info):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("res_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_radial_gradient("ura_grad", [("0%", res_info["highlight"], 1.0), ("70%", res_info["fill"], 1.0), ("100%", "#7a161d", 1.0)])
    doc.add_raw('<g filter="url(#res_shadow)">')
    doc.circle(24, 24, 17, fill="url(#ura_grad)", stroke=res_info["outline"], stroke_width=2.2)
    doc.circle(24, 24, 5, fill="#ffeb78", stroke="#7a161d", stroke_width=1.2)
    for angle_deg in [0, 120, 240]:
        doc.add_raw(
            f'<path d="M24,24 L18,12 A13,13 0 0,1 30,12 Z" fill="#ffeb78" fill-opacity="0.88" '
            f'transform="rotate({angle_deg} 24 24)" />'
        )
    doc.circle(24, 24, 4.5, fill="#ffeb78", stroke="#9e2028", stroke_width=1.5)
    doc.add_raw("</g>")
    return doc


def make_ecological_svg(res_info):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("res_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_radial_gradient("eco_grad", [("0%", res_info["highlight"], 1.0), ("100%", res_info["fill"], 1.0)])
    doc.add_raw('<g filter="url(#res_shadow)">')
    doc.circle(24, 24, 17, fill="url(#eco_grad)", stroke=res_info["outline"], stroke_width=2.2)
    doc.line(24, 20, 24, 37, stroke="#ffffff", stroke_width=2.6, stroke_linecap="round")
    for angle_deg in [0, 120, 240]:
        doc.add_raw(
            f'<path d="M24,20 C22,13 24,9 26,10 C28,12 26,17 24,20 Z" fill="#ffffff" '
            f'transform="rotate({angle_deg} 24 20)" />'
        )
    doc.circle(24, 20, 2.5, fill="#ffffff")
    doc.add_raw("</g>")
    return doc


def make_hybrid_badge_svg(tokens_data):
    doc = SvgDocument(48, 48)
    coal_info = tokens_data["resource_types"]["coal"]
    oil_info = tokens_data["resource_types"]["oil"]
    doc.add_drop_shadow("hyb_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_linear_gradient("hyb_coal_grad", [("0%", coal_info["highlight"], 1.0), ("100%", coal_info["fill"], 1.0)])
    doc.add_linear_gradient("hyb_oil_grad", [("0%", oil_info["highlight"], 1.0), ("55%", oil_info["fill"], 1.0), ("100%", "#12151c", 1.0)], x1="0%", y1="0%", x2="100%", y2="0%")
    doc.add_def('<clipPath id="hyb_tl"><polygon points="0,0 48,0 0,48" /></clipPath>')
    doc.add_def('<clipPath id="hyb_br"><polygon points="48,0 48,48 0,48" /></clipPath>')
    doc.add_raw('<g filter="url(#hyb_shadow)">')
    doc.add_raw('<g clip-path="url(#hyb_tl)">')
    doc.path(
        RESOURCE_PATHS["coal_body"],
        fill="url(#hyb_coal_grad)",
        stroke=coal_info["outline"],
        stroke_width=2.2,
        stroke_linejoin="round",
    )
    doc.path(RESOURCE_PATHS["coal_facet"], fill="#ffffff", fill_opacity="0.18")
    doc.line(25, 8, 29, 21, stroke=coal_info["outline"], stroke_width=1.4, stroke_opacity="0.7")
    doc.line(29, 21, 32, 39, stroke=coal_info["outline"], stroke_width=1.4, stroke_opacity="0.5")
    doc.add_raw("</g>")
    doc.add_raw('<g clip-path="url(#hyb_br)">')
    doc.rect(12, 8, 24, 32, rx=4, ry=4, fill="url(#hyb_oil_grad)", stroke=oil_info["outline"], stroke_width=2.2)
    doc.rect(13, 19, 22, 10, fill="#cfa446", fill_opacity="0.88")
    doc.line(11, 16, 37, 16, stroke=oil_info["outline"], stroke_width=2.2, stroke_linecap="round")
    doc.line(11, 32, 37, 32, stroke=oil_info["outline"], stroke_width=2.2, stroke_linecap="round")
    doc.rect(15, 10, 4, 28, rx=2, ry=2, fill="#ffffff", fill_opacity="0.14")
    doc.add_raw("</g>")
    doc.line(6, 42, 42, 6, stroke="#f5ecd8", stroke_width=2.4, stroke_dasharray="3.2,2.6", stroke_linecap="butt")
    doc.add_raw("</g>")
    return doc


def make_hybrid_garbage_oil_badge_svg(tokens_data):
    doc = SvgDocument(48, 48)
    garbage_info = tokens_data["resource_types"]["garbage"]
    oil_info = tokens_data["resource_types"]["oil"]
    doc.add_drop_shadow("hyb_go_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_linear_gradient("hyb_garb_grad", [("0%", garbage_info["highlight"], 1.0), ("100%", garbage_info["fill"], 1.0)])
    doc.add_linear_gradient("hyb_go_oil_grad", [("0%", oil_info["highlight"], 1.0), ("55%", oil_info["fill"], 1.0), ("100%", "#12151c", 1.0)], x1="0%", y1="0%", x2="100%", y2="0%")
    doc.add_def('<clipPath id="hyb_go_tl"><polygon points="0,0 48,0 0,48" /></clipPath>')
    doc.add_def('<clipPath id="hyb_go_br"><polygon points="48,0 48,48 0,48" /></clipPath>')
    doc.add_raw('<g filter="url(#hyb_go_shadow)">')
    doc.add_raw('<g clip-path="url(#hyb_go_tl)">')
    doc.path(
        RESOURCE_PATHS["garbage_body"],
        fill="url(#hyb_garb_grad)",
        stroke=garbage_info["outline"],
        stroke_width=2.2,
        stroke_linejoin="round",
    )
    doc.rect(10, 10, 28, 5, rx=2, ry=2, fill=garbage_info["highlight"], stroke=garbage_info["outline"], stroke_width=1.8)
    doc.rect(19, 6, 10, 4, rx=1.5, ry=1.5, fill="none", stroke=garbage_info["outline"], stroke_width=2.0)
    doc.line(19, 19, 20, 36, stroke=garbage_info["outline"], stroke_width=1.6, stroke_linecap="round", stroke_opacity="0.75")
    doc.line(24, 19, 24, 36, stroke=garbage_info["outline"], stroke_width=1.6, stroke_linecap="round", stroke_opacity="0.75")
    doc.line(29, 19, 28, 36, stroke=garbage_info["outline"], stroke_width=1.6, stroke_linecap="round", stroke_opacity="0.75")
    doc.add_raw("</g>")
    doc.add_raw('<g clip-path="url(#hyb_go_br)">')
    doc.rect(12, 8, 24, 32, rx=4, ry=4, fill="url(#hyb_go_oil_grad)", stroke=oil_info["outline"], stroke_width=2.2)
    doc.rect(13, 19, 22, 10, fill="#cfa446", fill_opacity="0.88")
    doc.line(11, 16, 37, 16, stroke=oil_info["outline"], stroke_width=2.2, stroke_linecap="round")
    doc.line(11, 32, 37, 32, stroke=oil_info["outline"], stroke_width=2.2, stroke_linecap="round")
    doc.rect(15, 10, 4, 28, rx=2, ry=2, fill="#ffffff", fill_opacity="0.14")
    doc.add_raw("</g>")
    doc.line(6, 42, 42, 6, stroke="#f5ecd8", stroke_width=2.4, stroke_dasharray="3.2,2.6", stroke_linecap="butt")
    doc.add_raw("</g>")
    return doc


def make_power_bolt_svg(theme):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("bolt_shadow", dx=0, dy=2, std_dev=1.5, opacity=0.5)
    doc.add_linear_gradient("bolt_grad", [("0%", "#ffe896", 1.0), ("100%", theme["palette"]["text_accent"], 1.0)])
    doc.add_raw('<g filter="url(#bolt_shadow)">')
    doc.path(
        RESOURCE_PATHS["bolt"],
        fill="url(#bolt_grad)",
        stroke=theme["palette"]["border_brass_dark"],
        stroke_width=2.2,
        stroke_linejoin="round",
    )
    doc.add_raw("</g>")
    return doc


def make_elektro_badge_svg(theme):
    doc = SvgDocument(48, 48)
    doc.add_drop_shadow("coin_shadow", dx=0, dy=1.5, std_dev=1.2, opacity=0.5)
    doc.add_raw('<g filter="url(#coin_shadow)">')
    points = [
        (10.5, 24.4), (14.6, 21.0), (18.2, 25.5), (22.7, 20.6), (26.8, 25.3),
        (31.7, 20.8), (37.3, 23.4), (33.9, 17.4), (37.7, 12.9), (31.5, 11.1),
        (29.2, 6.4), (23.8, 10.1), (19.3, 5.8), (15.7, 10.7), (10.5, 8.6),
        (12.4, 14.8), (7.7, 18.6), (12.0, 23.8), (7.1, 28.9), (12.6, 32.6),
        (9.6, 38.6), (16.5, 36.8), (20.2, 41.6), (24.9, 36.9), (29.6, 41.8),
        (33.4, 36.4), (38.8, 38.6),
    ]
    path_data = "M " + " L ".join(f"{px:.1f},{py:.1f}" for px, py in points)
    doc.add_raw(f'<path d="{path_data}" fill="none" stroke="#18140e" stroke-width="6.4" stroke-linecap="round" stroke-linejoin="round"/>')
    doc.add_raw(f'<path d="{path_data}" fill="none" stroke="#facc24" stroke-width="4.1" stroke-linecap="round" stroke-linejoin="round"/>')
    doc.add_raw("</g>")
    return doc


def make_city_node_svg(theme):
    doc = SvgDocument(112, 64)
    palette = theme["palette"]
    doc.add_drop_shadow("city_shadow", dx=0, dy=2, std_dev=2.0, opacity=0.55)
    doc.add_linear_gradient("city_grad", [("0%", "#232934", 1.0), ("100%", "#12161d", 1.0)])
    doc.add_raw('<g filter="url(#city_shadow)">')
    doc.rect(3, 3, 106, 58, rx=7, ry=7, fill="url(#city_grad)", stroke=palette["border_brass"], stroke_width=2.2)
    doc.rect(6.5, 6.5, 99, 51, rx=4.5, ry=4.5, fill="none", stroke=palette["border_brass_dark"], stroke_width=1.0)
    for center_x in [24, 56, 88]:
        doc.circle(center_x, 38, 10, fill="#0c0f15", stroke=palette["border_brass"], stroke_width=1.6)
    doc.add_raw("</g>")
    return doc


def make_connection_badge_svg(theme):
    doc = SvgDocument(40, 40)
    palette = theme["palette"]
    doc.add_radial_gradient("conn_grad", [("0%", "#232a36", 1.0), ("100%", "#11151d", 1.0)])
    doc.circle(20, 20, 16, fill="url(#conn_grad)", stroke=palette["border_brass"], stroke_width=2.2)
    doc.circle(20, 20, 12.5, fill="none", stroke=palette["border_brass_dark"], stroke_width=0.9)
    return doc


def make_turn_order_marker_svg(theme):
    doc = SvgDocument(48, 48)
    palette = theme["palette"]
    doc.add_linear_gradient("turn_grad", [("0%", "#f6e5aa", 1.0), ("100%", "#cfa446", 1.0)])
    doc.polygon([(24, 4), (43, 16), (38, 40), (24, 45), (10, 40), (5, 16)], fill="url(#turn_grad)", stroke=palette["border_brass_dark"], stroke_width=2.4)
    doc.polygon([(24, 9), (38, 18), (34, 37), (24, 41), (14, 37), (10, 18)], fill="none", stroke="#fff6d0", stroke_width=1.0, stroke_opacity="0.7")
    return doc


def make_dpad_svg(direction, theme):
    doc = SvgDocument(48, 48)
    palette = theme["palette"]
    doc.add_linear_gradient("dpad_grad", [("0%", palette["bg_button_hover"], 1.0), ("100%", palette["bg_button_pressed"], 1.0)])
    doc.rect(2, 2, 44, 44, rx=6, ry=6, fill="url(#dpad_grad)", stroke=palette["border_brass"], stroke_width=2.0)
    points_map = {
        "up": [(24, 11), (11, 33), (37, 33)],
        "down": [(24, 37), (11, 15), (37, 15)],
        "left": [(11, 24), (33, 11), (33, 37)],
        "right": [(37, 24), (15, 11), (15, 37)],
    }
    doc.polygon(points_map[direction], fill=palette["text_primary"])
    return doc


def make_action_badge_svg(fill_top, fill_bot, symbol, theme):
    doc = SvgDocument(64, 48)
    palette = theme["palette"]
    doc.add_linear_gradient("act_grad", [("0%", fill_top, 1.0), ("100%", fill_bot, 1.0)])
    doc.rect(2, 2, 60, 44, rx=6, ry=6, fill="url(#act_grad)", stroke=palette["border_brass"], stroke_width=2.0)
    doc.rect(5, 5, 54, 38, rx=4, ry=4, fill="none", stroke="#ffffff", stroke_width=0.9, stroke_opacity="0.22")
    if symbol == "check":
        doc.polyline([(18, 24), (27, 34), (46, 15)], fill="none", stroke="#f7f2e6", stroke_width=4.0, stroke_linecap="round", stroke_linejoin="round")
    elif symbol == "cross":
        doc.line(20, 14, 44, 34, stroke="#f7f2e6", stroke_width=4.0, stroke_linecap="round")
        doc.line(44, 14, 20, 34, stroke="#f7f2e6", stroke_width=4.0, stroke_linecap="round")
    elif symbol == "plus1":
        doc.text(32, 31, "+1", fill="#f7f2e6", font_family=theme["typography"]["font_family"], font_size="22", font_weight="bold", text_anchor="middle")
    elif symbol == "plus5":
        doc.text(32, 31, "+5", fill="#f7f2e6", font_family=theme["typography"]["font_family"], font_size="22", font_weight="bold", text_anchor="middle")
    return doc


def generate_all_tokens(theme, tokens_data, svg_dir, png_dirs):
    scales = {
        "1x": theme["scales"]["1x"],
        "2x": theme["scales"]["2x"],
    }
    palette = theme["palette"]
    radii = theme["radii"]
    tasks = [
        ("ui/panel_frame", "ui", lambda: make_ornate_panel_svg(96, 96, palette["bg_panel_alt"], "#10141b", palette["border_brass"], palette["border_brass_dark"], radii["medium"], True)),
        ("ui/panel_frame_alt", "ui", lambda: make_ornate_panel_svg(96, 96, "#161a22", "#0d1016", palette["border_steel"], palette["border_brass_dark"], radii["medium"], False)),
        ("ui/payment_cell_bg", "ui", lambda: make_ornate_panel_svg(64, 44, "#151921", "#0c0f14", palette["border_brass_dark"], "#2b3342", radii["small"], False)),
        ("ui/button_normal", "ui", lambda: make_bevel_button_svg(80, 48, palette["bg_button_normal"], "#171c25", palette["border_brass"], palette["border_brass_dark"], "0.18", False)),
        ("ui/button_hover", "ui", lambda: make_bevel_button_svg(80, 48, palette["bg_button_hover"], "#212836", palette["border_brass_bright"], palette["border_brass"], "0.32", False)),
        ("ui/button_pressed", "ui", lambda: make_bevel_button_svg(80, 48, "#131720", palette["bg_button_pressed"], palette["border_brass_dark"], "#3d3116", "0.0", True)),
        ("ui/button_disabled", "ui", lambda: make_bevel_button_svg(80, 48, palette["bg_button_disabled"], "#14171c", palette["border_muted"], "#2d313a", "0.06", False)),
        ("ui/tab_active", "ui", lambda: make_tab_svg(80, 44, "#272f3d", palette["bg_panel"], palette["border_brass"], palette["border_brass_bright"])),
        ("ui/tab_inactive", "ui", lambda: make_tab_svg(80, 44, "#161a22", "#10131a", palette["border_muted"], None)),
        ("ui/tab_hover", "ui", lambda: make_tab_svg(80, 44, "#242b38", "#181d26", palette["border_brass"], palette["border_brass"])),
        ("ui/input_normal", "ui", lambda: make_input_svg(64, 44, palette["border_brass_dark"], False)),
        ("ui/input_focus", "ui", lambda: make_input_svg(64, 44, palette["border_brass_bright"], True)),
        ("ui/focus_ring", "ui", lambda: make_focus_ring_svg(64, 64, palette["border_brass_bright"])),
        ("ui/elektro_badge", "ui", lambda: make_elektro_badge_svg(theme)),
        ("ui/menu_backdrop", "ui", lambda: make_menu_backdrop_svg(theme)),
        ("token/house_token", "token", lambda: make_house_svg("#f2ead8", "#ffffff", "#3c3528")),
        ("token/city_node", "token", lambda: make_city_node_svg(theme)),
        ("token/connection_badge", "token", lambda: make_connection_badge_svg(theme)),
        ("token/turn_order_marker", "token", lambda: make_turn_order_marker_svg(theme)),
        ("icon/resource_coal", "icon", lambda: make_coal_svg(tokens_data["resource_types"]["coal"])),
        ("icon/resource_oil", "icon", lambda: make_oil_svg(tokens_data["resource_types"]["oil"])),
        ("icon/resource_garbage", "icon", lambda: make_garbage_svg(tokens_data["resource_types"]["garbage"])),
        ("icon/resource_uranium", "icon", lambda: make_uranium_svg(tokens_data["resource_types"]["uranium"])),
        ("icon/plant_ecological", "icon", lambda: make_ecological_svg(tokens_data["resource_types"]["ecological"])),
        ("icon/plant_hybrid_badge", "icon", lambda: make_hybrid_badge_svg(tokens_data)),
        ("icon/plant_hybrid_garbage_oil_badge", "icon", lambda: make_hybrid_garbage_oil_badge_svg(tokens_data)),
        ("icon/power_bolt", "icon", lambda: make_power_bolt_svg(theme)),
        ("icon/action_confirm", "icon", lambda: make_action_badge_svg("#2c7a47", "#1b4d2c", "check", theme)),
        ("icon/action_pass", "icon", lambda: make_action_badge_svg("#8e3232", "#591d1d", "cross", theme)),
        ("icon/action_bid_plus1", "icon", lambda: make_action_badge_svg("#2e5a8c", "#1b3759", "plus1", theme)),
        ("icon/action_bid_plus5", "icon", lambda: make_action_badge_svg("#6d468c", "#422859", "plus5", theme)),
    ]

    for color_key, color_info in tokens_data["player_colors"].items():
        tasks.append((
            os.path.join("token", f"house_{color_key}"),
            "token",
            lambda ci=color_info: make_house_svg(ci["fill"], ci["highlight"], ci["outline"]),
        ))

    for direction in ["up", "down", "left", "right"]:
        tasks.append((
            os.path.join("icon", f"dpad_{direction}"),
            "icon",
            lambda dr=direction: make_dpad_svg(dr, theme),
        ))

    normalized_tasks = [
        (rel_name.replace("\\", "/"), category, builder_fn)
        for rel_name, category, builder_fn in tasks
    ]
    return run_rasterize_tasks(normalized_tasks, svg_dir, png_dirs, scales, "token")
