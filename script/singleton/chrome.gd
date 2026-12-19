extends Node

signal input_mode_changed(gamepad_active)

const FocusManagerScript = preload("res://script/instance/ui/focus_manager.gd")
const PLANT_CARD_CORNER_RADIUS = 10

var hidden_button_style = null
var _focus_manager = null
var _hotkey_buttons = []

func _ready():
	get_focus_manager()

func get_focus_manager():
	if _focus_manager == null or not is_instance_valid(_focus_manager):
		_focus_manager = FocusManagerScript.new()
		_focus_manager.name = "FocusManager"
		_focus_manager.input_mode_changed.connect(func(gamepad_active):
			input_mode_changed.emit(gamepad_active)
			refresh_hotkey_labels()
		)
		add_child(_focus_manager)
	return _focus_manager

func is_gamepad_active():
	return get_focus_manager().is_gamepad_active()

func set_gamepad_active(active):
	get_focus_manager().set_gamepad_active(active)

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
	return get_focus_manager().is_control_focusable(control)

func find_first_focusable(root_control):
	return get_focus_manager().find_first_focusable(root_control)

func focus_first_valid(candidates):
	return get_focus_manager().focus_first_valid(candidates)

func ensure_valid_focus(root_control, fallback_control = null):
	return get_focus_manager().ensure_valid_focus(root_control, fallback_control)

func push_focus_scope(scope_control, restore_focus_control = null):
	get_focus_manager().push_focus_scope(scope_control, restore_focus_control)

func pop_focus_scope(scope_control):
	get_focus_manager().pop_focus_scope(scope_control)

func is_text_input_focused():
	var viewport = get_viewport()
	if viewport == null:
		return false
	var focus_owner = viewport.gui_get_focus_owner()
	return focus_owner != null and is_instance_valid(focus_owner) and (focus_owner is LineEdit or focus_owner is TextEdit) and focus_owner.is_editing()

func format_action_hotkey_label(base_label, action_name):
	if VW.Settings == null or action_name == "":
		return base_label
	if is_gamepad_active():
		var gamepad_binds = VW.Settings.get_gamepad_binds()
		var button_index = int(gamepad_binds.get(action_name, -1))
		if button_index >= 0:
			return base_label + " [" + VW.Settings.gamepad_button_name(button_index) + "]"
	else:
		var keybinds = VW.Settings.get_keybinds()
		var key_code = int(keybinds.get(action_name, -1))
		if key_code >= 0:
			var key_text = OS.get_keycode_string(key_code)
			if key_text != "":
				return base_label + " [" + key_text + "]"
	return base_label

func _apply_button_glyph(button, glyph_texture):
	button.icon = glyph_texture
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 22)
	button.add_theme_constant_override("h_separation", 8)

func _apply_button_hotkey_display(button):
	if button == null or not is_instance_valid(button):
		return
	var base_label = str(button.get_meta("_hotkey_base_label", ""))
	var trigger_side = str(button.get_meta("_hotkey_trigger_side", ""))
	var action_name = str(button.get_meta("_hotkey_action_name", ""))
	if trigger_side != "":
		if is_gamepad_active() and VW.Assets != null:
			var trigger_texture = VW.Assets.get_gamepad_trigger_texture(trigger_side)
			if trigger_texture != null:
				button.text = base_label
				_apply_button_glyph(button, trigger_texture)
				return
		button.icon = null
		button.text = base_label
		return
	if is_gamepad_active() and VW.Settings != null and action_name != "":
		var gamepad_binds = VW.Settings.get_gamepad_binds()
		var button_index = int(gamepad_binds.get(action_name, -1))
		if button_index >= 0:
			var glyph_texture = VW.Assets.get_gamepad_button_texture(button_index) if VW.Assets != null else null
			if glyph_texture != null:
				button.text = base_label
				_apply_button_glyph(button, glyph_texture)
				return
			button.icon = null
			button.text = base_label + " [" + VW.Settings.gamepad_button_name(button_index) + "]"
			return
		button.icon = null
		button.text = base_label
		return
	button.icon = null
	button.text = format_action_hotkey_label(base_label, action_name)

func bind_action_hotkey_label(button, base_label, action_name):
	if button == null or not is_instance_valid(button):
		return
	button.set_meta("_hotkey_base_label", str(base_label))
	button.set_meta("_hotkey_action_name", str(action_name))
	button.set_meta("_hotkey_trigger_side", "")
	if not _hotkey_buttons.has(button):
		_hotkey_buttons.append(button)
	_apply_button_hotkey_display(button)

func bind_trigger_hotkey_label(button, base_label, trigger_side):
	if button == null or not is_instance_valid(button):
		return
	button.set_meta("_hotkey_base_label", str(base_label))
	button.set_meta("_hotkey_action_name", "")
	button.set_meta("_hotkey_trigger_side", str(trigger_side))
	if not _hotkey_buttons.has(button):
		_hotkey_buttons.append(button)
	_apply_button_hotkey_display(button)

func refresh_hotkey_labels():
	var valid_buttons = []
	for button in _hotkey_buttons:
		if button != null and is_instance_valid(button):
			_apply_button_hotkey_display(button)
			valid_buttons.append(button)
	_hotkey_buttons = valid_buttons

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
		if is_gamepad_active():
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
		elif is_gamepad_active():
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

func make_plant_card_style(fill_color, border_color, border_width = 2, content_margin = 4, corner_radius = PLANT_CARD_CORNER_RADIUS):
	var style = StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	style.corner_radius_bottom_right = corner_radius
	style.set_content_margin_all(content_margin)
	return style

func attach_plant_power_badge(card_control, plant_definition, card_size = Vector2(142, 186)):
	if card_control == null or not is_instance_valid(card_control) or plant_definition == null or bool(plant_definition.is_step_three):
		return null
	var cities_powered = int(plant_definition.cities_powered)
	var badge_panel = PanelContainer.new()
	badge_panel.name = "power_output_badge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.anchor_left = 0.54
	badge_panel.anchor_top = 0.19
	badge_panel.anchor_right = 0.96
	badge_panel.anchor_bottom = 0.50
	badge_panel.offset_left = 0
	badge_panel.offset_top = 0
	badge_panel.offset_right = 0
	badge_panel.offset_bottom = 0
	badge_panel.set_meta("cities_powered", cities_powered)
	badge_panel.add_theme_stylebox_override("panel", make_plant_card_style(Color(0.05, 0.07, 0.11, 0.96), Color(0.98, 0.82, 0.28, 1.0), 2, 2, 7))

	var content_center = CenterContainer.new()
	content_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_child(content_center)

	var content_row = HBoxContainer.new()
	content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content_row.add_theme_constant_override("separation", 3)
	content_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_center.add_child(content_row)

	var icon_side = clampi(int(round(float(card_size.x) * 0.11)), 10, 18)
	var house_texture = VW.Assets.get_house_texture("yellow") if VW != null and VW.Assets != null else null
	if house_texture != null:
		var house_icon = TextureRect.new()
		house_icon.name = "power_output_icon"
		house_icon.texture = house_texture
		house_icon.custom_minimum_size = Vector2(icon_side, icon_side)
		house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		house_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_row.add_child(house_icon)

	var power_font_size = clampi(int(round(float(card_size.x) * 0.19)), 16, 28)
	var power_label = Label.new()
	power_label.name = "power_output_label"
	power_label.text = str(cities_powered)
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	power_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_label.add_theme_font_size_override("font_size", power_font_size)
	power_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	power_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	power_label.add_theme_constant_override("outline_size", 3)
	power_label.set_meta("cities_powered", cities_powered)
	content_row.add_child(power_label)

	card_control.add_child(badge_panel)
	return badge_panel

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
