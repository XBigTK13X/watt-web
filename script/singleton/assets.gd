extends Node

const GameConstants = preload("res://script/generated/game_constants.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")

const PLAYER_COLORS = GameConstants.PLAYER_COLORS
const RESOURCE_COLORS = GameConstants.RESOURCE_COLORS

const GAMEPAD_STYLE_FOLDERS = {
	"steam": "Steam Controller",
	"xbox": "Xbox Series",
	"playstation": "PlayStation Series",
	"switch": "Nintendo Switch"
}

const GAMEPAD_BUTTON_GLYPHS = {
	"steam": {
		JOY_BUTTON_A: "steam_button_color_a.png",
		JOY_BUTTON_B: "steam_button_color_b.png",
		JOY_BUTTON_X: "steam_button_color_x.png",
		JOY_BUTTON_Y: "steam_button_color_y.png",
		JOY_BUTTON_BACK: "steam_button_back_icon.png",
		JOY_BUTTON_START: "steam_button_start_icon.png",
		JOY_BUTTON_GUIDE: "controller_button_quickaccess.png",
		JOY_BUTTON_LEFT_SHOULDER: "steam_lb.png",
		JOY_BUTTON_RIGHT_SHOULDER: "steam_rb.png",
		JOY_BUTTON_LEFT_STICK: "steam_stick_l_press.png",
		JOY_BUTTON_RIGHT_STICK: "steam_pad_center.png",
		JOY_BUTTON_DPAD_UP: "steam_dpad_up.png",
		JOY_BUTTON_DPAD_DOWN: "steam_dpad_down.png",
		JOY_BUTTON_DPAD_LEFT: "steam_dpad_left.png",
		JOY_BUTTON_DPAD_RIGHT: "steam_dpad_right.png"
	},
	"xbox": {
		JOY_BUTTON_A: "xbox_button_color_a.png",
		JOY_BUTTON_B: "xbox_button_color_b.png",
		JOY_BUTTON_X: "xbox_button_color_x.png",
		JOY_BUTTON_Y: "xbox_button_color_y.png",
		JOY_BUTTON_BACK: "xbox_button_view.png",
		JOY_BUTTON_START: "xbox_button_menu.png",
		JOY_BUTTON_GUIDE: "xbox_guide.png",
		JOY_BUTTON_LEFT_SHOULDER: "xbox_lb.png",
		JOY_BUTTON_RIGHT_SHOULDER: "xbox_rb.png",
		JOY_BUTTON_LEFT_STICK: "xbox_stick_l_press.png",
		JOY_BUTTON_RIGHT_STICK: "xbox_stick_r_press.png",
		JOY_BUTTON_DPAD_UP: "xbox_dpad_up.png",
		JOY_BUTTON_DPAD_DOWN: "xbox_dpad_down.png",
		JOY_BUTTON_DPAD_LEFT: "xbox_dpad_left.png",
		JOY_BUTTON_DPAD_RIGHT: "xbox_dpad_right.png"
	},
	"playstation": {
		JOY_BUTTON_A: "playstation_button_color_cross.png",
		JOY_BUTTON_B: "playstation_button_color_circle.png",
		JOY_BUTTON_X: "playstation_button_color_square.png",
		JOY_BUTTON_Y: "playstation_button_color_triangle.png",
		JOY_BUTTON_BACK: "playstation5_button_create.png",
		JOY_BUTTON_START: "playstation5_button_options.png",
		JOY_BUTTON_GUIDE: "playstation_button_analog.png",
		JOY_BUTTON_LEFT_SHOULDER: "playstation_trigger_l1.png",
		JOY_BUTTON_RIGHT_SHOULDER: "playstation_trigger_r1.png",
		JOY_BUTTON_LEFT_STICK: "playstation_button_l3.png",
		JOY_BUTTON_RIGHT_STICK: "playstation_button_r3.png",
		JOY_BUTTON_DPAD_UP: "playstation_dpad_up.png",
		JOY_BUTTON_DPAD_DOWN: "playstation_dpad_down.png",
		JOY_BUTTON_DPAD_LEFT: "playstation_dpad_left.png",
		JOY_BUTTON_DPAD_RIGHT: "playstation_dpad_right.png"
	},
	"switch": {
		JOY_BUTTON_A: "switch_button_b.png",
		JOY_BUTTON_B: "switch_button_a.png",
		JOY_BUTTON_X: "switch_button_y.png",
		JOY_BUTTON_Y: "switch_button_x.png",
		JOY_BUTTON_BACK: "switch_button_minus.png",
		JOY_BUTTON_START: "switch_button_plus.png",
		JOY_BUTTON_GUIDE: "switch_button_home.png",
		JOY_BUTTON_LEFT_SHOULDER: "switch_button_l.png",
		JOY_BUTTON_RIGHT_SHOULDER: "switch_button_r.png",
		JOY_BUTTON_LEFT_STICK: "switch_stick_l_press.png",
		JOY_BUTTON_RIGHT_STICK: "switch_stick_r_press.png",
		JOY_BUTTON_DPAD_UP: "switch_dpad_up.png",
		JOY_BUTTON_DPAD_DOWN: "switch_dpad_down.png",
		JOY_BUTTON_DPAD_LEFT: "switch_dpad_left.png",
		JOY_BUTTON_DPAD_RIGHT: "switch_dpad_right.png"
	}
}

const GAMEPAD_TRIGGER_GLYPHS = {
	"steam": {
		"left": "steam_lt.png",
		"right": "steam_rt.png"
	},
	"xbox": {
		"left": "xbox_lt.png",
		"right": "xbox_rt.png"
	},
	"playstation": {
		"left": "playstation_trigger_l2.png",
		"right": "playstation_trigger_r2.png"
	},
	"switch": {
		"left": "switch_button_zl.png",
		"right": "switch_button_zr.png"
	}
}

var _house_textures = {}
var _resource_textures = {}
var _named_textures = {}
var _theme = null

func get_player_color(color_key):
	return PLAYER_COLORS.get(str(color_key), Color.WHITE)

func get_resource_color(resource_type):
	return RESOURCE_COLORS.get(str(resource_type), Color(0.5, 0.5, 0.5, 1.0))

func _load_cached_texture(asset_path):
	if _named_textures.has(asset_path):
		return _named_textures[asset_path]
	if ResourceLoader.exists(asset_path):
		var loaded = load(asset_path)
		if loaded != null:
			_named_textures[asset_path] = loaded
			return loaded
	var global_path = ProjectSettings.globalize_path(asset_path)
	if FileAccess.file_exists(global_path):
		var image = Image.load_from_file(global_path)
		if image != null and not image.is_empty():
			var texture = ImageTexture.create_from_image(image)
			_named_textures[asset_path] = texture
			return texture
	return null

func get_ui_texture(asset_name):
	var clean_name = str(asset_name)
	if clean_name == "menu_backdrop":
		return _load_cached_texture("res://asset/generated/graphics/ui/" + clean_name + ".jpg")
	return _load_cached_texture("res://asset/generated/graphics/ui/" + clean_name + ".png")

func get_icon_texture(asset_name):
	return _load_cached_texture("res://asset/generated/graphics/icon/" + str(asset_name) + ".png")

func get_token_texture(asset_name):
	return _load_cached_texture("res://asset/generated/graphics/token/" + str(asset_name) + ".png")

func _resolve_gamepad_style_id(style_id = ""):
	var cleaned = str(style_id).strip_edges().to_lower()
	if cleaned == "" and VW != null and VW.Settings != null and VW.Settings.has_method("gamepad_icon_style"):
		cleaned = VW.Settings.gamepad_icon_style()
	if GAMEPAD_STYLE_FOLDERS.has(cleaned):
		return cleaned
	return "steam"

func get_gamepad_button_texture(button_index, style_id = ""):
	var normalized_index = int(button_index)
	if normalized_index < 0:
		return null
	if normalized_index == VW.Settings.GAMEPAD_LEFT_TRIGGER:
		return get_gamepad_trigger_texture("left", style_id)
	if normalized_index == VW.Settings.GAMEPAD_RIGHT_TRIGGER:
		return get_gamepad_trigger_texture("right", style_id)
	var resolved_style = _resolve_gamepad_style_id(style_id)
	if VW.Settings.GAMEPAD_STICKS.has(normalized_index) or VW.Settings.GAMEPAD_ZOOM_AXES.has(normalized_index):
		return _get_stick_texture(normalized_index, resolved_style)
	var style_glyphs = GAMEPAD_BUTTON_GLYPHS.get(resolved_style, {})
	if not style_glyphs.has(normalized_index):
		return null
	var folder_name = GAMEPAD_STYLE_FOLDERS[resolved_style]
	var filename = style_glyphs[normalized_index]
	return _load_cached_texture("res://asset/pad/" + folder_name + "/" + filename)

func _get_stick_texture(binding, style_id):
	var suffix = ""
	var is_left = binding == VW.Settings.GAMEPAD_LEFT_STICK
	if VW.Settings.GAMEPAD_ZOOM_AXES.has(binding):
		var axis = VW.Settings.GAMEPAD_ZOOM_AXES[binding]
		is_left = axis[0] == JOY_AXIS_LEFT_Y
		suffix = "_up" if axis[1] < 0.0 else "_down"
	var filename = style_id + ("_stick_l" if is_left else "_stick_r")
	if style_id == "steam":
		filename = "steam_stick" if is_left else "steam_pad"
	return _load_cached_texture("res://asset/pad/" + GAMEPAD_STYLE_FOLDERS[style_id] + "/" + filename + suffix + ".png")

func get_gamepad_trigger_texture(trigger_side, style_id = ""):
	var normalized_side = str(trigger_side).strip_edges().to_lower()
	var resolved_style = _resolve_gamepad_style_id(style_id)
	var trigger_glyphs = GAMEPAD_TRIGGER_GLYPHS.get(resolved_style, {})
	if not trigger_glyphs.has(normalized_side):
		return null
	var folder_name = GAMEPAD_STYLE_FOLDERS[resolved_style]
	var filename = trigger_glyphs[normalized_side]
	return _load_cached_texture("res://asset/pad/" + folder_name + "/" + filename)

func get_map_base_texture(map_id):
	return _load_cached_texture("res://asset/generated/graphics/map/map_" + str(map_id) + "_base.jpg")

func get_map_preview_texture(map_id):
	var preview_texture = _load_cached_texture("res://asset/generated/graphics/map/map_" + str(map_id) + "_preview.jpg")
	if preview_texture != null:
		return preview_texture
	return get_map_base_texture(map_id)

func get_map_overlay_texture(map_id):
	return _load_cached_texture("res://asset/generated/graphics/map/map_" + str(map_id) + "_overlay.png")

func get_map_region_mask_texture(map_id):
	return _load_cached_texture("res://asset/generated/graphics/map/map_" + str(map_id) + "_region_mask.png")

func create_map_base_rect():
	var rect = TextureRect.new()
	rect.show_behind_parent = true
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	var shader = Shader.new()
	shader.code = """shader_type canvas_item;
uniform sampler2D region_mask : filter_nearest;
uniform int active_bitmask = -1;
uniform bool dim_inactive = false;

void fragment() {
	vec4 base_color = texture(TEXTURE, UV);
	if (dim_inactive) {
		int region_index = int(round(texture(region_mask, UV).r * 255.0 / 20.0));
		if (region_index > 0 && ((active_bitmask >> region_index) & 1) == 0) {
			float luma = dot(base_color.rgb, vec3(0.299, 0.587, 0.114));
			vec3 fog_color = vec3(0.10, 0.12, 0.15) + vec3(0.18, 0.20, 0.24) * luma;
			base_color.rgb = mix(base_color.rgb, fog_color, 0.84);
		}
	}
	COLOR = base_color;
}
"""
	var material = ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	return rect

func update_map_base_rect(rect, map_definition, active_regions, show_inactive, camera_offset, camera_zoom):
	if rect == null:
		return
	if map_definition == null:
		rect.visible = false
		return
	var base_texture = get_map_base_texture(map_definition.id)
	if base_texture == null:
		rect.visible = false
		return
	rect.visible = true
	if rect.texture != base_texture:
		rect.texture = base_texture
	var target_size = base_texture.get_size() * camera_zoom
	if rect.position != camera_offset:
		rect.position = camera_offset
	if rect.size != target_size:
		rect.size = target_size
	var material = rect.material as ShaderMaterial
	if material == null:
		return
	var mask_texture = get_map_region_mask_texture(map_definition.id)
	var should_dim = (not show_inactive) and (not active_regions.is_empty()) and mask_texture != null
	material.set_shader_parameter("dim_inactive", should_dim)
	if should_dim:
		material.set_shader_parameter("region_mask", mask_texture)
		var region_ids = map_definition.regions.keys()
		region_ids.sort()
		var bitmask = 0
		for idx in range(region_ids.size()):
			if active_regions.has(region_ids[idx]):
				bitmask = bitmask | (1 << (idx + 1))
		material.set_shader_parameter("active_bitmask", bitmask)

func get_plant_card_texture(deck_id, plant_definition):
	if plant_definition == null or bool(plant_definition.is_override):
		return null
	var card_name = "step3" if plant_definition.is_step_three else ("plant_" + str(plant_definition.number).pad_zeros(2))
	return _load_cached_texture("res://asset/generated/graphics/card/" + str(deck_id) + "/" + card_name + ".png")

func get_frida_card_texture(card_id, side_index = 0):
	var cleaned = str(card_id).strip_edges().to_lower()
	if cleaned == "":
		return null
	var side_suffix = "left" if int(side_index) == 0 else "right"
	return _load_cached_texture("res://asset/generated/graphics/automa/frida_" + cleaned + "_" + side_suffix + ".png")

func get_robot_piece_texture(slot_name, piece_key):
	var slot_clean = str(slot_name).strip_edges().to_lower()
	var key_clean = str(piece_key).strip_edges().to_lower()
	if slot_clean == "" or key_clean == "":
		return null
	return _load_cached_texture("res://asset/generated/graphics/automa/robot_" + slot_clean + "_" + key_clean + ".png")

func get_house_texture(color_key):
	var key = str(color_key)
	if _house_textures.has(key):
		return _house_textures[key]
	var loaded = get_token_texture("house_" + key)
	if loaded != null:
		_house_textures[key] = loaded
		return loaded
	var fill_color = get_player_color(key)
	if key == "neutral_1":
		fill_color = Color(0.62, 0.64, 0.68, 1.0)
	elif key == "neutral_2":
		fill_color = Color(0.38, 0.40, 0.45, 1.0)
	elif key == "neutral":
		fill_color = Color(0.50, 0.52, 0.56, 1.0)
	elif key == "trust":
		fill_color = Color(0.46, 0.42, 0.72, 1.0)
	var border_color = fill_color.darkened(0.45)
	var image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for row in range(4, 28):
		for column in range(4, 28):
			var inside_roof = row < 14 and abs(column - 15.5) <= (row - 3) * 1.15
			var inside_body = row >= 14 and column >= 7 and column <= 24
			if inside_roof or inside_body:
				var is_edge = (row == 27 or column == 7 or column == 24 or (row < 14 and abs(column - 15.5) >= (row - 3) * 1.15 - 1.6))
				image.set_pixel(column, row, border_color if is_edge else fill_color)
	var texture = ImageTexture.create_from_image(image)
	_house_textures[key] = texture
	return texture

func get_resource_texture(resource_type):
	var key = str(resource_type)
	if _resource_textures.has(key):
		return _resource_textures[key]
	var loaded = null
	if key == "ecological":
		loaded = get_icon_texture("plant_ecological")
	elif key == "hybrid_oil_garbage":
		loaded = get_icon_texture("plant_hybrid_garbage_oil_badge")
	elif key.begins_with("hybrid"):
		loaded = get_icon_texture("plant_hybrid_badge")
	else:
		loaded = get_icon_texture("resource_" + key)
	if loaded != null:
		_resource_textures[key] = loaded
		return loaded
	var fill_color = get_resource_color(key)
	var accent_color = fill_color.lightened(0.35)
	var image = Image.create(28, 28, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for row in range(2, 26):
		for column in range(2, 26):
			var distance_sq = (column - 13.5) * (column - 13.5) + (row - 13.5) * (row - 13.5)
			if distance_sq <= 110.0:
				var is_ring = distance_sq >= 78.0
				image.set_pixel(column, row, accent_color if is_ring else fill_color)
	var texture = ImageTexture.create_from_image(image)
	_resource_textures[key] = texture
	return texture

func _make_nine_patch(texture, margin, content_h = 12, content_v = 8):
	var style_box = StyleBoxTexture.new()
	style_box.texture = texture
	style_box.texture_margin_left = margin
	style_box.texture_margin_right = margin
	style_box.texture_margin_top = margin
	style_box.texture_margin_bottom = margin
	style_box.content_margin_left = content_h
	style_box.content_margin_right = content_h
	style_box.content_margin_top = content_v
	style_box.content_margin_bottom = content_v
	return style_box

func _make_flat_style(bg_color, border_color, border_width = 2, corner_radius = 4, margin_h = 10, margin_v = 6):
	var style_box = StyleBoxFlat.new()
	style_box.bg_color = bg_color
	style_box.border_color = border_color
	style_box.set_border_width_all(border_width)
	style_box.set_corner_radius_all(corner_radius)
	style_box.content_margin_left = margin_h
	style_box.content_margin_right = margin_h
	style_box.content_margin_top = margin_v
	style_box.content_margin_bottom = margin_v
	return style_box

func get_theme():
	if _theme != null:
		return _theme
	var theme = Theme.new()
	theme.default_font_size = 16

	var text_ivory = Color(0.95, 0.92, 0.85, 1.0)
	var text_muted = Color(0.75, 0.71, 0.62, 1.0)
	var text_gold = Color(0.94, 0.80, 0.43, 1.0)
	var text_disabled = Color(0.50, 0.48, 0.44, 1.0)
	var brass_main = Color(0.81, 0.64, 0.27, 0.95)
	var brass_dark = Color(0.47, 0.35, 0.11, 0.90)

	theme.set_color("font_color", "Label", text_ivory)
	theme.set_color("font_shadow_color", "Label", Color(0.04, 0.05, 0.07, 0.75))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)

	var panel_tex = get_ui_texture("panel_frame")
	if panel_tex != null:
		theme.set_stylebox("panel", "PanelContainer", _make_nine_patch(panel_tex, 18, 18, 18))

	var btn_normal = get_ui_texture("button_normal")
	var btn_hover = get_ui_texture("button_hover")
	var btn_pressed = get_ui_texture("button_pressed")
	var btn_disabled = get_ui_texture("button_disabled")
	if btn_normal != null:
		var normal_sb = _make_nine_patch(btn_normal, 12, 16, 8)
		var hover_sb = _make_nine_patch(btn_hover, 12, 16, 8) if btn_hover != null else normal_sb
		var pressed_sb = _make_nine_patch(btn_pressed, 12, 16, 8) if btn_pressed != null else normal_sb
		var disabled_sb = _make_nine_patch(btn_disabled, 12, 16, 8) if btn_disabled != null else normal_sb
		for control_type in ["Button", "OptionButton"]:
			theme.set_stylebox("normal", control_type, normal_sb)
			theme.set_stylebox("hover", control_type, hover_sb)
			theme.set_stylebox("pressed", control_type, pressed_sb)
			theme.set_stylebox("disabled", control_type, disabled_sb)
			theme.set_stylebox("focus", control_type, StyleBoxEmpty.new())
			theme.set_color("font_color", control_type, text_ivory)
			theme.set_color("font_hover_color", control_type, text_gold)
			theme.set_color("font_pressed_color", control_type, text_gold)
			theme.set_color("font_focus_color", control_type, text_gold)
			theme.set_color("font_disabled_color", control_type, text_disabled)

	var tab_active = get_ui_texture("tab_active")
	var tab_inactive = get_ui_texture("tab_inactive")
	var tab_hover = get_ui_texture("tab_hover")
	var panel_alt = get_ui_texture("panel_frame_alt")
	if tab_active != null:
		theme.set_stylebox("tab_selected", "TabContainer", _make_nine_patch(tab_active, 10, 20, 10))
		theme.set_stylebox("tab_unselected", "TabContainer", _make_nine_patch(tab_inactive, 10, 18, 9) if tab_inactive != null else _make_nine_patch(tab_active, 10, 18, 9))
		theme.set_stylebox("tab_hovered", "TabContainer", _make_nine_patch(tab_hover, 10, 18, 9) if tab_hover != null else _make_nine_patch(tab_active, 10, 18, 9))
		theme.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
		if panel_alt != null:
			theme.set_stylebox("panel", "TabContainer", _make_nine_patch(panel_alt, 16, 10, 10))
		theme.set_color("font_selected_color", "TabContainer", text_gold)
		theme.set_color("font_unselected_color", "TabContainer", text_muted)
		theme.set_color("font_hovered_color", "TabContainer", text_ivory)
		theme.set_constant("side_margin", "TabContainer", 8)

	var input_normal = get_ui_texture("input_normal")
	var input_focus = get_ui_texture("input_focus")
	if input_normal != null:
		theme.set_stylebox("normal", "LineEdit", _make_nine_patch(input_normal, 10, 12, 8))
		theme.set_stylebox("focus", "LineEdit", _make_nine_patch(input_focus, 10, 12, 8) if input_focus != null else _make_nine_patch(input_normal, 10, 12, 8))
		theme.set_color("font_color", "LineEdit", text_ivory)
		theme.set_color("font_placeholder_color", "LineEdit", Color(0.55, 0.52, 0.45, 0.85))
		theme.set_color("caret_color", "LineEdit", text_gold)

	theme.set_stylebox("panel", "PopupMenu", _make_flat_style(Color(0.09, 0.11, 0.15, 0.98), brass_main, 2, 4, 8, 8))
	theme.set_stylebox("hover", "PopupMenu", _make_flat_style(Color(0.24, 0.21, 0.14, 0.95), brass_main, 1, 3, 8, 4))
	theme.set_color("font_color", "PopupMenu", text_ivory)
	theme.set_color("font_hover_color", "PopupMenu", text_gold)

	theme.set_stylebox("slider", "HSlider", _make_flat_style(Color(0.06, 0.08, 0.11, 1.0), brass_dark, 1, 4, 0, 5))
	theme.set_stylebox("grabber_area", "HSlider", _make_flat_style(Color(0.72, 0.55, 0.21, 0.95), brass_main, 1, 4, 0, 5))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _make_flat_style(Color(0.88, 0.70, 0.30, 1.0), text_gold, 1, 4, 0, 5))

	theme.set_color("font_color", "CheckButton", text_ivory)
	theme.set_color("font_hover_color", "CheckButton", text_gold)
	theme.set_color("font_pressed_color", "CheckButton", text_gold)
	theme.set_color("font_color", "CheckBox", text_ivory)
	theme.set_color("font_hover_color", "CheckBox", text_gold)

	var scroll_bg = _make_flat_style(Color(0.06, 0.08, 0.11, 0.85), Color(0.18, 0.20, 0.24, 0.8), 1, 4, 2, 2)
	var scroll_grab = _make_flat_style(Color(0.36, 0.31, 0.20, 0.95), brass_main, 1, 4, 2, 2)
	var scroll_grab_hover = _make_flat_style(Color(0.54, 0.44, 0.24, 1.0), text_gold, 1, 4, 2, 2)
	for bar_type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", bar_type, scroll_bg)
		theme.set_stylebox("grabber", bar_type, scroll_grab)
		theme.set_stylebox("grabber_highlight", bar_type, scroll_grab_hover)
		theme.set_stylebox("grabber_pressed", bar_type, scroll_grab_hover)

	var sep_style = StyleBoxLine.new()
	sep_style.color = brass_dark
	sep_style.thickness = 2
	theme.set_stylebox("separator", "HSeparator", sep_style)
	var vsep_style = StyleBoxLine.new()
	vsep_style.color = brass_dark
	vsep_style.thickness = 2
	vsep_style.vertical = true
	theme.set_stylebox("separator", "VSeparator", vsep_style)

	_theme = theme
	return _theme

func build_plant_card(plant_definition, deck_id = "base_game", card_size = Vector2(160, 210), resource_labels = {}):
	var card_texture = get_plant_card_texture(deck_id, plant_definition)
	var fuel_type = str(plant_definition.fuel_type)
	var has_fuel_alias = ResourceLabels.fuel_has_alias(fuel_type, resource_labels)
	var displayed_fuel_type = ResourceLabels.fuel_display_name(fuel_type, resource_labels) if has_fuel_alias else fuel_type
	if card_texture != null:
		var card_rect = TextureRect.new()
		card_rect.texture = card_texture
		card_rect.custom_minimum_size = card_size
		card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if has_fuel_alias and not bool(plant_definition.is_step_three) and not bool(plant_definition.is_ecological):
			card_rect.tooltip_text = str(int(plant_definition.fuel_cost)) + "x " + displayed_fuel_type
		return card_rect

	var panel = PanelContainer.new()
	panel.custom_minimum_size = card_size
	if VW != null and VW.Chrome != null:
		panel.add_theme_stylebox_override("panel", VW.Chrome.make_plant_card_style(Color(0.13, 0.16, 0.22, 0.96), get_resource_color(plant_definition.fuel_type), 2, 8))
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)

	var header = Label.new()
	header.text = "STEP 3" if plant_definition.is_step_three else ("#" + str(plant_definition.number))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	layout.add_child(header)

	var fuel_row = HBoxContainer.new()
	fuel_row.name = "fuel_row"
	fuel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	fuel_row.add_theme_constant_override("separation", 6)
	layout.add_child(fuel_row)

	if bool(plant_definition.is_ecological) and not bool(plant_definition.is_step_three):
		var eco_icon = TextureRect.new()
		eco_icon.name = "fuel_icon"
		eco_icon.texture = get_resource_texture("ecological")
		eco_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		fuel_row.add_child(eco_icon)

	for fuel_name in plant_definition.accepted_fuels:
		var icon = TextureRect.new()
		icon.name = "fuel_icon"
		icon.texture = get_resource_texture(fuel_name)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		fuel_row.add_child(icon)

	var fuel_label = Label.new()
	fuel_label.name = "fuel_cost_label"
	if plant_definition.is_step_three:
		fuel_label.text = "Trigger Step 3"
	elif plant_definition.is_ecological:
		fuel_label.text = "Ecological (0 fuel)"
	else:
		fuel_label.text = str(plant_definition.fuel_cost) + "x " + displayed_fuel_type
	fuel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(fuel_label)

	var power_label = Label.new()
	power_label.name = "power_output_label"
	power_label.text = "Powers " + str(plant_definition.cities_powered) + " cities"
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_label.add_theme_font_size_override("font_size", 20)
	power_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	power_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	power_label.add_theme_constant_override("outline_size", 3)
	layout.add_child(power_label)

	return panel

func build_city_marker(city_name, slot_costs = [10, 15, 20]):
	var city_texture = get_token_texture("city_node")
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(130, 74)
	if city_texture != null:
		var style_box = StyleBoxTexture.new()
		style_box.texture = city_texture
		style_box.texture_margin_left = 12
		style_box.texture_margin_right = 12
		style_box.texture_margin_top = 12
		style_box.texture_margin_bottom = 12
		style_box.content_margin_left = 10
		style_box.content_margin_right = 10
		style_box.content_margin_top = 8
		style_box.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", style_box)
	else:
		panel = VW.Chrome.panel_container(Vector2(130, 74), Color(0.16, 0.19, 0.25, 0.96), Color(0.65, 0.72, 0.82, 0.95))

	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	panel.add_child(layout)

	var name_label = Label.new()
	name_label.text = city_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(name_label)

	var slots_label = Label.new()
	var slot_texts = []
	for slot_cost in slot_costs:
		slot_texts.append(str(slot_cost))
	slots_label.text = " | ".join(slot_texts)
	slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(slots_label)
	return panel
