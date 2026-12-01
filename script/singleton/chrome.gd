extends Node

signal input_mode_changed(gamepad_active)

const JOY_MOTION_THRESHOLD = 0.35

const FOCUS_SWIRL_SHADER_CODE = """
shader_type canvas_item;

uniform float speed = 2.6;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 centered = UV - vec2(0.5);
	float angle = atan(centered.y, centered.x);
	float swirl = 0.5 + 0.5 * sin(angle * 2.0 - TIME * speed);
	float highlight = pow(swirl, 2.2);
	vec3 warm_gold = vec3(1.0, 0.94, 0.65);
	COLOR = vec4(mix(base.rgb, warm_gold, highlight * 0.45), base.a * (0.78 + 0.22 * swirl));
}
"""

var hidden_button_style = null
var _gamepad_active = false
var _focus_swirl_material = null

func is_gamepad_active():
	return _gamepad_active

func set_gamepad_active(active):
	var next_state = bool(active)
	if _gamepad_active == next_state:
		return
	_gamepad_active = next_state
	input_mode_changed.emit(_gamepad_active)

func _input(event):
	if event is InputEventJoypadButton and event.pressed:
		set_gamepad_active(true)
	elif event is InputEventJoypadMotion and abs(event.axis_value) >= JOY_MOTION_THRESHOLD:
		set_gamepad_active(true)
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		set_gamepad_active(false)

func attach_focus_ring(control):
	if control == null or not is_instance_valid(control):
		return control
	if control.focus_mode == Control.FOCUS_NONE:
		control.focus_mode = Control.FOCUS_ALL
	if control.has_node("_FocusRing"):
		return control
	if control is OptionButton or control is CheckButton or control is CheckBox:
		control.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ring_texture = VW.Assets.get_ui_texture("focus_ring") if VW.Assets != null else null
	var ring = null
	if ring_texture != null:
		var nine_patch = NinePatchRect.new()
		nine_patch.texture = ring_texture
		nine_patch.patch_margin_left = 12
		nine_patch.patch_margin_right = 12
		nine_patch.patch_margin_top = 12
		nine_patch.patch_margin_bottom = 12
		ring = nine_patch
	else:
		var reference_rect = ReferenceRect.new()
		reference_rect.border_color = Color(1.0, 0.85, 0.30, 0.95)
		reference_rect.border_width = 3.0
		reference_rect.editor_only = false
		ring = reference_rect
	ring.name = "_FocusRing"
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _focus_swirl_material == null:
		var swirl_shader = Shader.new()
		swirl_shader.code = FOCUS_SWIRL_SHADER_CODE
		_focus_swirl_material = ShaderMaterial.new()
		_focus_swirl_material.shader = swirl_shader
	ring.material = _focus_swirl_material
	ring.visible = control.has_focus() and _gamepad_active
	control.add_child(ring)
	var update_ring = func():
		if is_instance_valid(ring) and is_instance_valid(control):
			ring.visible = _gamepad_active and control.has_focus()
	control.focus_entered.connect(update_ring)
	control.focus_exited.connect(update_ring)
	var mode_handler = func(_active): update_ring.call()
	input_mode_changed.connect(mode_handler)
	control.tree_exited.connect(func():
		if input_mode_changed.is_connected(mode_handler):
			input_mode_changed.disconnect(mode_handler)
	)
	return control

func _make_nine_patch_style(texture, margin, padding_horizontal, padding_vertical):
	var style_box = StyleBoxTexture.new()
	style_box.texture = texture
	style_box.texture_margin_left = margin
	style_box.texture_margin_right = margin
	style_box.texture_margin_top = margin
	style_box.texture_margin_bottom = margin
	style_box.content_margin_left = padding_horizontal
	style_box.content_margin_right = padding_horizontal
	style_box.content_margin_top = padding_vertical
	style_box.content_margin_bottom = padding_vertical
	return style_box

func add_backdrop(parent_control):
	if parent_control == null or not is_instance_valid(parent_control):
		return null
	var backdrop_texture = VW.Assets.get_ui_texture("menu_backdrop") if VW.Assets != null else null
	if backdrop_texture != null:
		var rect = TextureRect.new()
		rect.name = "_MenuBackdrop"
		rect.texture = backdrop_texture
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent_control.add_child(rect)
		parent_control.move_child(rect, 0)
		return rect
	var fallback = ColorRect.new()
	fallback.name = "_MenuBackdrop"
	fallback.color = Color(0.06, 0.08, 0.11, 1.0)
	fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_control.add_child(fallback)
	parent_control.move_child(fallback, 0)
	return fallback

func panel_container(minimum_size = Vector2(420, 260), background_color = Color(0.11, 0.13, 0.18, 0.95), border_color = Color(0.85, 0.68, 0.25, 0.95)):
	var panel = PanelContainer.new()
	panel.custom_minimum_size = minimum_size
	var is_default_style = background_color.is_equal_approx(Color(0.11, 0.13, 0.18, 0.95)) and border_color.is_equal_approx(Color(0.85, 0.68, 0.25, 0.95))
	var is_gold_header = border_color.r > 0.78 and border_color.g > 0.60 and border_color.b < 0.35
	var panel_texture = null
	var margin = 18
	var padding = 18
	if VW.Assets != null:
		if is_default_style or is_gold_header:
			panel_texture = VW.Assets.get_ui_texture("panel_frame")
			margin = 18
			padding = 18
		elif background_color.r < 0.18 and background_color.g < 0.20 and background_color.b < 0.26 and border_color.b > 0.45:
			panel_texture = VW.Assets.get_ui_texture("panel_frame_alt")
			margin = 16
			padding = 16
	if panel_texture != null:
		panel.add_theme_stylebox_override("panel", _make_nine_patch_style(panel_texture, margin, padding, padding))
	else:
		var style_box = StyleBoxFlat.new()
		style_box.bg_color = background_color
		style_box.border_color = border_color
		style_box.set_border_width_all(2)
		style_box.set_corner_radius_all(6)
		style_box.set_content_margin_all(18)
		panel.add_theme_stylebox_override("panel", style_box)
	return panel

func invisible_button():
	var node = Button.new()
	if hidden_button_style == null:
		hidden_button_style = StyleBoxFlat.new()
		hidden_button_style.bg_color = Color(0, 0, 0, 0)
	node.add_theme_stylebox_override("normal", hidden_button_style)
	node.add_theme_stylebox_override("hover", hidden_button_style)
	node.add_theme_stylebox_override("focus", hidden_button_style)
	node.add_theme_stylebox_override("pressed", hidden_button_style)
	node.add_theme_stylebox_override("disabled", hidden_button_style)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	attach_focus_ring(node)
	return node

func enable_immediate_line_edit(line_edit):
	if line_edit == null:
		return
	line_edit.virtual_keyboard_enabled = true
	line_edit.select_all_on_focus = true
	attach_focus_ring(line_edit)
	line_edit.focus_entered.connect(func():
		if is_instance_valid(line_edit) and not line_edit.is_editing():
			line_edit.call_deferred("edit")
	)

func styled_button(text_value, font_size = 18):
	var button = Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(160, 42)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	var normal_texture = VW.Assets.get_ui_texture("button_normal") if VW.Assets != null else null
	if normal_texture != null:
		var hover_texture = VW.Assets.get_ui_texture("button_hover")
		var pressed_texture = VW.Assets.get_ui_texture("button_pressed")
		var disabled_texture = VW.Assets.get_ui_texture("button_disabled")
		var normal_style = _make_nine_patch_style(normal_texture, 10, 18, 8)
		button.add_theme_stylebox_override("normal", normal_style)
		button.add_theme_stylebox_override("hover", _make_nine_patch_style(hover_texture, 10, 18, 8) if hover_texture != null else normal_style)
		button.add_theme_stylebox_override("pressed", _make_nine_patch_style(pressed_texture, 10, 18, 8) if pressed_texture != null else normal_style)
		button.add_theme_stylebox_override("disabled", _make_nine_patch_style(disabled_texture, 10, 18, 8) if disabled_texture != null else normal_style)
		button.add_theme_stylebox_override("focus", normal_style)
	else:
		var normal_box = StyleBoxFlat.new()
		normal_box.bg_color = Color(0.18, 0.22, 0.30, 1.0)
		normal_box.border_color = Color(0.85, 0.68, 0.25, 0.9)
		normal_box.set_border_width_all(2)
		normal_box.set_corner_radius_all(4)
		normal_box.content_margin_left = 18
		normal_box.content_margin_right = 18
		normal_box.content_margin_top = 8
		normal_box.content_margin_bottom = 8
		var hover_box = normal_box.duplicate()
		hover_box.bg_color = Color(0.24, 0.29, 0.39, 1.0)
		var pressed_box = normal_box.duplicate()
		pressed_box.bg_color = Color(0.13, 0.16, 0.22, 1.0)
		button.add_theme_stylebox_override("normal", normal_box)
		button.add_theme_stylebox_override("hover", hover_box)
		button.add_theme_stylebox_override("pressed", pressed_box)
		button.add_theme_stylebox_override("focus", normal_box)
	attach_focus_ring(button)
	button.pressed.connect(func():
		if VW.Audio != null:
			VW.Audio.play_sound_effect("ui_click")
	)
	return button

func configure_scroll_container(scroll, allow_horizontal = false, allow_vertical = true):
	scroll.scroll_deadzone = 10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if allow_horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if allow_vertical else ScrollContainer.SCROLL_MODE_DISABLED
	return scroll

func pass_drag_to_scroll(control):
	if control != null and is_instance_valid(control):
		control.mouse_filter = Control.MOUSE_FILTER_PASS
		control.focus_mode = Control.FOCUS_NONE
	return control

func clamped_panel_size(preferred_size, margin = Vector2(32, 32)):
	var viewport_size = VW.get_viewport_size()
	return Vector2(
		min(float(preferred_size.x), max(240.0, viewport_size.x - float(margin.x))),
		min(float(preferred_size.y), max(200.0, viewport_size.y - float(margin.y)))
	)

func connect_layout_listener(owner_node, callback):
	if owner_node == null or not is_instance_valid(owner_node):
		return
	if VW != null and not VW.viewport_layout_changed.is_connected(callback):
		VW.viewport_layout_changed.connect(callback)
		owner_node.tree_exited.connect(func():
			if VW != null and VW.viewport_layout_changed.is_connected(callback):
				VW.viewport_layout_changed.disconnect(callback)
		)
	callback.call()
