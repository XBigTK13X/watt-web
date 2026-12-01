import os
from graphics.svg_builder import SvgDocument, save_and_rasterize


def _add_grid_emblem(doc, cx, cy, radius, brass_color, glow_color):
    doc.circle(cx, cy, radius, fill="#11161f", stroke=brass_color, stroke_width=max(3.0, radius * 0.08))
    doc.circle(cx, cy, radius * 0.84, fill="none", stroke=glow_color, stroke_width=max(1.5, radius * 0.03), stroke_opacity="0.65")
    s = radius * 0.56
    bolt_points = [
        (cx + s * 0.18, cy - s * 0.92),
        (cx - s * 0.52, cy + s * 0.06),
        (cx - s * 0.04, cy + s * 0.06),
        (cx - s * 0.22, cy + s * 0.92),
        (cx + s * 0.54, cy - s * 0.10),
        (cx + s * 0.06, cy - s * 0.10),
    ]
    doc.polygon(bolt_points, fill=glow_color, stroke="#fff7d6", stroke_width=max(1.2, radius * 0.025), stroke_linejoin="round")


def make_app_icon_svg(theme):
    size = 512
    palette = theme["palette"]
    doc = SvgDocument(size, size)
    doc.add_radial_gradient("icon_bg", [("0%", "#28221a", 1.0), ("70%", "#161922", 1.0), ("100%", "#0d1016", 1.0)], cx="50%", cy="42%", radius="70%")
    doc.rect(0, 0, size, size, rx=84, ry=84, fill="url(#icon_bg)")
    doc.rect(18, 18, size - 36, size - 36, rx=70, ry=70, fill="none", stroke=palette["border_brass"], stroke_width=8.0)
    doc.rect(34, 34, size - 68, size - 68, rx=56, ry=56, fill="none", stroke=palette["border_brass_dark"], stroke_width=3.0, stroke_opacity="0.7")
    _add_grid_emblem(doc, 256, 256, 152, palette["border_brass"], "#f5c542")
    return doc


def make_library_capsule_svg(theme):
    width, height = 600, 900
    palette = theme["palette"]
    doc = SvgDocument(width, height)
    doc.add_radial_gradient("cap_bg", [("0%", "#2a2319", 1.0), ("58%", "#171a23", 1.0), ("100%", "#0c0e14", 1.0)], cx="50%", cy="38%", radius="72%")
    doc.rect(0, 0, width, height, fill="url(#cap_bg)")
    doc.rect(20, 20, width - 40, height - 40, rx=16, ry=16, fill="none", stroke=palette["border_brass"], stroke_width=4.0, stroke_opacity="0.85")
    doc.rect(34, 34, width - 68, height - 68, rx=10, ry=10, fill="none", stroke=palette["border_brass_dark"], stroke_width=1.8, stroke_opacity="0.55")
    _add_grid_emblem(doc, 300, 340, 148, palette["border_brass"], "#f5c542")
    doc.text(300, 610, "WATT WEB", font_size=74, font_weight="bold", fill="#f6c844", text_anchor="middle", letter_spacing="4")
    doc.text(300, 672, "POWER GRID TABLETOP", font_size=24, font_weight="bold", fill="#cbd6e6", text_anchor="middle", letter_spacing="3")
    return doc


def make_library_hero_svg(theme):
    width, height = 3840, 1240
    palette = theme["palette"]
    doc = SvgDocument(width, height)
    doc.add_radial_gradient("hero_bg", [("0%", "#2b2419", 1.0), ("55%", "#161a24", 1.0), ("100%", "#0a0d12", 1.0)], cx="50%", cy="48%", radius="74%")
    doc.rect(0, 0, width, height, fill="url(#hero_bg)")
    for step_x in range(0, width + 1, 160):
        doc.line(step_x, 0, step_x, height, stroke="#d9aa3c", stroke_width=2.0, stroke_opacity="0.06")
    for step_y in range(0, height + 1, 160):
        doc.line(0, step_y, width, step_y, stroke="#d9aa3c", stroke_width=2.0, stroke_opacity="0.06")
    doc.rect(48, 48, width - 96, height - 96, rx=24, ry=24, fill="none", stroke=palette["border_brass"], stroke_width=6.0, stroke_opacity="0.55")
    _add_grid_emblem(doc, 920, 620, 260, palette["border_brass"], "#f5c542")
    _add_grid_emblem(doc, 2920, 620, 260, palette["border_brass"], "#f5c542")
    return doc


def make_library_logo_svg(theme):
    width, height = 1280, 720
    palette = theme["palette"]
    doc = SvgDocument(width, height)
    _add_grid_emblem(doc, 640, 230, 130, palette["border_brass"], "#f5c542")
    doc.text(640, 480, "WATT WEB", font_size=138, font_weight="bold", fill="#f6c844", text_anchor="middle", letter_spacing="8", stroke="#0b0d12", stroke_width="6")
    doc.text(640, 565, "ELECTRICITY & NETWORK STRATEGY", font_size=34, font_weight="bold", fill="#e6edf7", text_anchor="middle", letter_spacing="5")
    return doc


def make_header_capsule_svg(theme):
    width, height = 920, 430
    palette = theme["palette"]
    doc = SvgDocument(width, height)
    doc.add_radial_gradient("hdr_bg", [("0%", "#2a2319", 1.0), ("60%", "#171a23", 1.0), ("100%", "#0c0e14", 1.0)], cx="42%", cy="48%", radius="72%")
    doc.rect(0, 0, width, height, fill="url(#hdr_bg)")
    doc.rect(14, 14, width - 28, height - 28, rx=12, ry=12, fill="none", stroke=palette["border_brass"], stroke_width=3.5, stroke_opacity="0.8")
    _add_grid_emblem(doc, 200, 215, 118, palette["border_brass"], "#f5c542")
    doc.text(595, 205, "WATT WEB", font_size=76, font_weight="bold", fill="#f6c844", text_anchor="middle", letter_spacing="4")
    doc.text(595, 265, "BOARD GAME EDITION", font_size=24, font_weight="bold", fill="#cbd6e6", text_anchor="middle", letter_spacing="3")
    return doc


def generate_steam_assets(theme, svg_dir, dist_dir):
    specs = [
        ("app_icon", make_app_icon_svg(theme)),
        ("library_capsule", make_library_capsule_svg(theme)),
        ("library_hero", make_library_hero_svg(theme)),
        ("library_logo", make_library_logo_svg(theme)),
        ("header_capsule", make_header_capsule_svg(theme)),
    ]

    outputs = {}
    total = len(specs)
    for idx, (asset_name, doc) in enumerate(specs, start=1):
        rel_name = f"steam/{asset_name}"
        result = save_and_rasterize(doc, svg_dir, {"1x": dist_dir}, rel_name, {"1x": 1.0})
        outputs[asset_name] = result["pngs"]["1x"]
        print(f"Building Steam asset {idx}/{total}: {rel_name}")
    return outputs
