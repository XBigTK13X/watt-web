extends Node

signal input_mode_changed(gamepad_active)

const JOY_MOTION_THRESHOLD = 0.35

const FOCUS_SWIRL_SHADER_CODE = """
shader_type canvas_item;

uniform float speed = 2.4;
uniform vec2 rect_size = vec2(160.0, 44.0);
uniform float padding = 6.0;
uniform float corner_radius = 8.0;

void fragment() {
	vec2 pixel_pos = UV * rect_size;
	vec2 half_size = rect_size * 0.5;
	vec2 box_half = max(half_size - vec2(padding), vec2(2.0));
	float radius = min(corner_radius, min(box_half.x, box_half.y));
	vec2 local = abs(pixel_pos - half_size);
	vec2 q = local - (box_half - vec2(radius));
	float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;

	float core = 1.0 - smoothstep(1.2, 3.6, abs(dist));
	float inner_rim = 1.0 - smoothstep(0.0, 2.0, abs(dist));
	float glow = exp(-abs(dist) * 0.34) * 0.72;

	vec2 dir = pixel_pos - half_size;
	float angle = atan(dir.y, dir.x);
	float wave_primary = 0.5 + 0.5 * sin(angle * 2.0 - TIME * speed);
	float wave_secondary = 0.5 + 0.5 * cos(angle * 3.0 + TIME * (speed * 0.65));

	vec3 gold_color = vec3(1.0, 0.88, 0.28);
	vec3 amber_color = vec3(1.0, 0.58, 0.14);
	vec3 cyan_color = vec3(0.32, 0.94, 1.0);
	vec3 hot_core = vec3(1.0, 0.98, 0.84);

	vec3 swirl_rgb = mix(amber_color, gold_color, wave_primary);
	swirl_rgb = mix(swirl_rgb, cyan_color, pow(wave_secondary, 2.4) * 0.55);
	vec3 final_rgb = mix(swirl_rgb, hot_core, inner_rim * 0.65);

	float alpha = clamp(core * (0.90 + 0.10 * wave_primary) + glow * (0.45 + 0.40 * wave_secondary), 0.0, 1.0);
	COLOR = vec4(final_rgb, alpha);
}
"""

var hidden_button_style = null
var _gamepad_active = false
var _focus_swirl_material = null
var _focus_layer = null
var _focus_overlay = null

func _ready():
	if Input.get_connected_joypads().size() > 0:
		_gamepad_active = true
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_ensure_focus_overlay()

func _on_joy_connection_changed(_device, connected):
	if connected:
		set_gamepad_active(true)

func _ensure_focus_overlay():
	if _focus_layer != null and is_instance_valid(_focus_layer):
		return
	_focus_layer = CanvasLayer.new()
	_focus_layer.name = "_FocusOverlayLayer"
	_focus_layer.layer = 100
	add_child(_focus_layer)

	_focus_overlay = ColorRect.new()
	_focus_overlay.name = "_FocusOverlay"
	_focus_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_overlay.color = Color(1, 1, 1, 1)
	_focus_overlay.visible = false
	if _focus_swirl_material == null:
		var swirl_shader = Shader.new()
		swirl_shader.code = FOCUS_SWIRL_SHADER_CODE
		_focus_swirl_material = ShaderMaterial.new()
		_focus_swirl_material.shader = swirl_shader
	_focus_overlay.material = _focus_swirl_material
	_focus_layer.add_child(_focus_overlay)

func _process(_delta):
	_update_focus_overlay()

func _update_focus_overlay():
	if _focus_overlay == null or not is_instance_valid(_focus_overlay):
		return
	if not _gamepad_active:
		_focus_overlay.visible = false
		return
	var viewport = get_viewport()
	if viewport == null:
		_focus_overlay.visible = false
		return
	var focus_owner = viewport.gui_get_focus_owner()
	if focus_owner == null or not is_instance_valid(focus_owner) or not focus_owner.is_visible_in_tree():
		_focus_overlay.visible = false
		return
	var target_rect = focus_owner.get_global_rect()
	if focus_owner is TabBar:
		var tab_bar = focus_owner as TabBar
		if tab_bar.tab_count > 0 and tab_bar.current_tab >= 0 and tab_bar.current_tab < tab_bar.tab_count:
			var tab_rect = tab_bar.get_tab_rect(tab_bar.current_tab)
			var canvas_xform = tab_bar.get_global_transform_with_canvas()
			target_rect = Rect2(canvas_xform * tab_rect.position, tab_rect.size * canvas_xform.get_scale())
	if target_rect.size.x <= 1.0 or target_rect.size.y <= 1.0:
		_focus_overlay.visible = false
		return
	var pad = 6.0
	var padded_rect = target_rect.grow(pad)
	_focus_overlay.position = padded_rect.position
	_focus_overlay.size = padded_rect.size
	if _focus_swirl_material != null:
		_focus_swirl_material.set_shader_parameter("rect_size", padded_rect.size)
		_focus_swirl_material.set_shader_parameter("padding", pad)
	_focus_overlay.visible = true

func is_gamepad_active():
	return _gamepad_active

func set_gamepad_active(active):
	var next_state = bool(active)
	if _gamepad_active == next_state:
		return
	_gamepad_active = next_state
	input_mode_changed.emit(_gamepad_active)
	_update_focus_overlay()

func _is_navigation_or_virtual_key(keycode):
	return keycode in [
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE,
		KEY_ESCAPE, KEY_BACKSPACE
	]

func _input(event):
	if event is InputEventJoypadButton and event.pressed:
		set_gamepad_active(true)
	elif event is InputEventJoypadMotion and abs(event.axis_value) >= JOY_MOTION_THRESHOLD:
		set_gamepad_active(true)
	elif event is InputEventMouseButton and event.pressed:
		set_gamepad_active(false)
	elif event is InputEventKey and event.pressed:
		var viewport = get_viewport()
		var focus_owner = viewport.gui_get_focus_owner() if viewport != null else null
		if focus_owner is LineEdit and focus_owner.is_editing():
			return
		if not _is_navigation_or_virtual_key(event.keycode):
			set_gamepad_active(false)

func attach_focus_ring(control):
	if control == null or not is_instance_valid(control):
		return control
	if control.focus_mode == Control.FOCUS_NONE:
		var is_disabled = ("disabled" in control and bool(control.disabled))
		if not is_disabled:
			control.focus_mode = Control.FOCUS_ALL
	if control is OptionButton or control is CheckButton or control is CheckBox or control is Button or control is HSlider:
		control.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return control

func is_control_focusable(control):
	if control == null or not is_instance_valid(control):
		return false
	if not (control is Control):
		return false
	if not control.is_visible_in_tree():
		return false
	if control.focus_mode == Control.FOCUS_NONE:
		return false
	if "disabled" in control and bool(control.disabled):
		return false
	return true

func find_first_focusable(root_control):
	if root_control == null or not is_instance_valid(root_control):
		return null
	var queue = [root_control]
	while not queue.is_empty():
		var current = queue.pop_front()
		if not is_instance_valid(current):
			continue
		if current is Control and not current.visible:
			continue
		if is_control_focusable(current):
			return current
		for child in current.get_children():
			queue.append(child)
	return null

func focus_first_valid(candidates):
	for candidate in candidates:
		if is_control_focusable(candidate):
			candidate.call_deferred("grab_focus")
			return candidate
	return null

func ensure_valid_focus(root_control, fallback_control = null):
	var viewport = get_viewport()
	if viewport != null:
		var current = viewport.gui_get_focus_owner()
		if is_control_focusable(current):
			if root_control == null or not is_instance_valid(root_control) or root_control == current or root_control.is_ancestor_of(current):
				return current
	if is_control_focusable(fallback_control):
		fallback_control.call_deferred("grab_focus")
		return fallback_control
	var found = find_first_focusable(root_control)
	if found != null:
		found.call_deferred("grab_focus")
	return found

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
		if not is_instance_valid(line_edit):
			return
		if _gamepad_active:
			if line_edit.is_editing():
				line_edit.unedit()
			line_edit.call_deferred("unedit")
		elif not line_edit.is_editing():
			line_edit.call_deferred("edit")
	)
	line_edit.text_submitted.connect(func(_new_text):
		if is_instance_valid(line_edit) and line_edit.is_editing():
			line_edit.unedit()
	)
	line_edit.gui_input.connect(func(event):
		if not is_instance_valid(line_edit):
			return
		if line_edit.is_editing():
			if event.is_action_pressed("ui_cancel"):
				line_edit.unedit()
				line_edit.accept_event()
		elif _gamepad_active:
			if event.is_action_pressed("ui_accept") and not event.is_echo():
				line_edit.edit()
				line_edit.accept_event()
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
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if allow_horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if allow_vertical else ScrollContainer.SCROLL_MODE_DISABLED
	return scroll

func pass_drag_to_scroll(control):
	if control != null and is_instance_valid(control):
		control.mouse_filter = Control.MOUSE_FILTER_PASS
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
