extends Control

static func init_container():
	return Control.new()

var _keybind_buttons = {}
var _gamepad_buttons = {}
var _keybinds = {}
var _gamepad_binds = {}
var _listening_action = null
var _listening_mode = ""
var _panel = null
var _tab_container = null
var _tab_bar = null
var _volume_labels = []
var _bindings_grid = null
var _now_playing_label = null
var _cycle_music_button = null
var _fullscreen_toggle = null
var _reset_button = null
var _back_button = null
var _gamepad_icon_style_label = null
var _gamepad_icon_style_selector = null

func _add_volume_slider(layout, label_prefix, setting_key, initial_percent):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	layout.add_child(row)

	var volume_label = Label.new()
	volume_label.text = label_prefix
	volume_label.custom_minimum_size = Vector2(200, 0)
	row.add_child(volume_label)
	_volume_labels.append(volume_label)

	var volume_slider = HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 100
	volume_slider.step = 5
	volume_slider.value = initial_percent
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	VW.Chrome.attach_focus_ring(volume_slider)
	row.add_child(volume_slider)

	var value_label = Label.new()
	value_label.text = str(initial_percent) + "%"
	value_label.custom_minimum_size = Vector2(56, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)

	volume_slider.value_changed.connect(func(value):
		var rounded = int(value)
		VW.Settings.change("game", setting_key, rounded)
		VW.Audio.apply_volume_settings()
		value_label.text = str(rounded) + "%"
	)

func _keyboard_label(action_name):
	var key_code = _keybinds.get(action_name, -1)
	if action_name == "map_pan":
		return VW.Settings.MOUSE_BUTTON_NAMES.get(key_code, "Unbound")
	if int(key_code) < 0:
		return "Unbound"
	return OS.get_keycode_string(int(key_code))

func _apply_gamepad_binding_button(action_name):
	if not _gamepad_buttons.has(action_name):
		return
	var button = _gamepad_buttons[action_name]
	if button == null or not is_instance_valid(button):
		return
	var button_index = int(_gamepad_binds.get(action_name, -1))
	var button_name = VW.Settings.gamepad_button_name(button_index)
	var glyph_texture = VW.Assets.get_gamepad_button_texture(button_index) if (VW.Assets != null and button_index >= 0) else null
	if glyph_texture != null:
		button.icon = glyph_texture
		button.text = ""
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 26)
		button.tooltip_text = button_name
	else:
		button.icon = null
		button.text = button_name
		button.tooltip_text = ""

func _refresh_binding_buttons():
	for action_name in _keybind_buttons.keys():
		_keybind_buttons[action_name].text = _keyboard_label(action_name)
	for action_name in _gamepad_buttons.keys():
		_apply_gamepad_binding_button(action_name)

func _restore_listening_button_text():
	if _listening_action == null:
		return
	if _listening_mode == "gamepad" and _gamepad_buttons.has(_listening_action):
		_apply_gamepad_binding_button(_listening_action)
	elif _keybind_buttons.has(_listening_action):
		_keybind_buttons[_listening_action].text = _keyboard_label(_listening_action)

func _on_bind_button_pressed(action_name, mode):
	_restore_listening_button_text()
	_listening_action = action_name
	_listening_mode = mode
	if mode == "gamepad":
		_gamepad_buttons[action_name].icon = null
		_gamepad_buttons[action_name].text = _gamepad_prompt(action_name)
		_gamepad_buttons[action_name].tooltip_text = ""
	else:
		_keybind_buttons[action_name].text = "Click a mouse button..." if action_name == "map_pan" else "Press a key..."

func _gamepad_prompt(action_name):
	if action_name == "map_pan":
		return "Move a stick..."
	if action_name in ["zoom_in", "zoom_out"]:
		return "Stick up/down or button..."
	return "Press a button..."

func _on_gamepad_icon_style_selected(selected_index):
	if _gamepad_icon_style_selector == null or not is_instance_valid(_gamepad_icon_style_selector):
		return
	var style_id = str(_gamepad_icon_style_selector.get_item_metadata(selected_index))
	VW.Settings.set_gamepad_icon_style(style_id)
	_refresh_binding_buttons()
	if _listening_action != null and _listening_mode == "gamepad" and _gamepad_buttons.has(_listening_action):
		_gamepad_buttons[_listening_action].icon = null
		_gamepad_buttons[_listening_action].text = _gamepad_prompt(_listening_action)
		_gamepad_buttons[_listening_action].tooltip_text = ""

func _on_reset_bindings_pressed():
	_restore_listening_button_text()
	_listening_action = null
	_listening_mode = ""
	VW.Settings.reset_bindings_to_default()
	_keybinds = VW.Settings.get_keybinds()
	_gamepad_binds = VW.Settings.get_gamepad_binds()
	_refresh_binding_buttons()

func _cancel_listening():
	_restore_listening_button_text()
	_listening_action = null
	_listening_mode = ""

func _input(event):
	if _listening_action == null:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_cancel_listening()
		get_viewport().set_input_as_handled()
		return
	if _listening_mode == "gamepad":
		var binding = null
		if event is InputEventJoypadButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index == JOY_BUTTON_START or event.button_index == JOY_BUTTON_BACK:
				_cancel_listening()
				return
			if _listening_action != "map_pan":
				binding = event.button_index
		elif event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
			if abs(event.axis_value) < 0.5:
				return
			if _listening_action == "map_pan":
				for stick in VW.Settings.GAMEPAD_STICKS:
					if event.axis in VW.Settings.GAMEPAD_STICKS[stick]:
						binding = stick
			elif _listening_action in ["zoom_in", "zoom_out"] and event.axis in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y]:
				binding = VW.Settings.GAMEPAD_ZOOM_AXES.find_key([event.axis, sign(event.axis_value)])
			elif event.axis_value > 0.0:
				binding = VW.Settings.GAMEPAD_TRIGGER_AXES.find_key(event.axis)
		if binding != null:
			_gamepad_binds[_listening_action] = binding
			VW.Settings.change("gamepad_controls", _listening_action, binding)
			VW.Settings.apply_keybinds()
			_cancel_listening()
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.is_action_pressed("ui_cancel") or event.button_index == JOY_BUTTON_START or event.button_index == JOY_BUTTON_BACK:
			_cancel_listening()
			get_viewport().set_input_as_handled()
			return
	var code
	if _listening_action == "map_pan":
		if not (event is InputEventMouseButton and event.pressed and VW.Settings.MOUSE_BUTTON_NAMES.has(event.button_index)):
			return
		code = event.button_index
	elif event is InputEventKey and event.pressed and not event.echo:
		code = event.keycode
	else:
		return
	_keybinds[_listening_action] = code
	VW.Settings.change("controls", _listening_action, int(code))
	VW.Settings.apply_keybinds()
	_cancel_listening()
	get_viewport().set_input_as_handled()

func _unhandled_input(event):
	if _listening_action != null:
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)

func _create_tab_scroll(tab_title):
	var scroll = ScrollContainer.new()
	scroll.name = tab_title
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll, false, true)
	_tab_container.add_child(scroll)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	scroll.add_child(layout)
	return layout

func _build_game_tab(layout):
	_fullscreen_toggle = CheckButton.new()
	_fullscreen_toggle.text = "Fullscreen"
	_fullscreen_toggle.button_pressed = VW.Settings.fullscreen()
	_fullscreen_toggle.toggled.connect(func(enabled):
		VW.Settings.change("display", "fullscreen", enabled)
		VW.Settings.apply_display_settings()
	)
	VW.Chrome.attach_focus_ring(_fullscreen_toggle)
	layout.add_child(_fullscreen_toggle)

	var inactive_regions_toggle = CheckButton.new()
	inactive_regions_toggle.text = "Show Inactive Regions & Connections"
	inactive_regions_toggle.button_pressed = VW.Settings.show_inactive_regions()
	inactive_regions_toggle.toggled.connect(func(enabled):
		VW.Settings.change("game", "show_inactive_regions", enabled)
	)
	VW.Chrome.attach_focus_ring(inactive_regions_toggle)
	layout.add_child(inactive_regions_toggle)

	_add_volume_slider(layout, "Master Volume", "audio_volume_master_percent", VW.Settings.master_volume_percent())
	_add_volume_slider(layout, "Music Volume", "audio_volume_music_percent", VW.Settings.music_volume_percent())
	_add_volume_slider(layout, "Sound Effects Volume", "audio_volume_sound_effects_percent", VW.Settings.sound_effects_volume_percent())

	var ui_scale_row = HBoxContainer.new()
	ui_scale_row.add_theme_constant_override("separation", 12)
	layout.add_child(ui_scale_row)

	var ui_scale_label = Label.new()
	ui_scale_label.text = "UI Scale"
	ui_scale_label.custom_minimum_size = Vector2(200, 0)
	ui_scale_row.add_child(ui_scale_label)
	_volume_labels.append(ui_scale_label)

	var ui_scale_slider = HSlider.new()
	ui_scale_slider.min_value = 80
	ui_scale_slider.max_value = 160
	ui_scale_slider.step = 10
	ui_scale_slider.value = VW.Settings.ui_scale_percent()
	ui_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_scale_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	VW.Chrome.attach_focus_ring(ui_scale_slider)
	ui_scale_row.add_child(ui_scale_slider)

	var ui_scale_value = Label.new()
	ui_scale_value.text = str(VW.Settings.ui_scale_percent()) + "%"
	ui_scale_value.custom_minimum_size = Vector2(56, 0)
	ui_scale_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_scale_row.add_child(ui_scale_value)

	ui_scale_slider.value_changed.connect(func(value):
		var rounded = int(value)
		VW.Settings.change("display", "ui_scale_percent", rounded)
		VW.Settings.apply_display_settings()
		ui_scale_value.text = str(rounded) + "%"
	)

	var delay_row = HBoxContainer.new()
	delay_row.add_theme_constant_override("separation", 12)
	layout.add_child(delay_row)

	var delay_label = Label.new()
	delay_label.text = "Transition Delay"
	delay_label.custom_minimum_size = Vector2(200, 0)
	delay_row.add_child(delay_label)
	_volume_labels.append(delay_label)

	var delay_slider = HSlider.new()
	delay_slider.min_value = 0.0
	delay_slider.max_value = 3.0
	delay_slider.step = 0.2
	delay_slider.value = VW.Settings.action_transition_delay_seconds()
	delay_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	delay_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	VW.Chrome.attach_focus_ring(delay_slider)
	delay_row.add_child(delay_slider)

	var delay_value = Label.new()
	delay_value.text = "%.1fs" % VW.Settings.action_transition_delay_seconds()
	delay_value.custom_minimum_size = Vector2(56, 0)
	delay_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	delay_row.add_child(delay_value)

	delay_slider.value_changed.connect(func(value):
		VW.Settings.change("game", "action_transition_delay_seconds", float(value))
		delay_value.text = "%.1fs" % float(value)
	)

	var music_row = HBoxContainer.new()
	music_row.add_theme_constant_override("separation", 12)
	layout.add_child(music_row)

	_now_playing_label = Label.new()
	_now_playing_label.text = "Now Playing: " + VW.Audio.get_current_music_filename()
	_now_playing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_now_playing_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_now_playing_label.clip_text = true
	_now_playing_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	music_row.add_child(_now_playing_label)

	_cycle_music_button = VW.Chrome.styled_button("Cycle Music", 15)
	_cycle_music_button.custom_minimum_size = Vector2(150, 38)
	_cycle_music_button.pressed.connect(func():
		VW.Audio.cycle_music_track()
		_on_music_track_changed(VW.Audio.get_current_music_filename())
	)
	music_row.add_child(_cycle_music_button)

func _build_input_tab(layout):
	var icon_style_row = HBoxContainer.new()
	icon_style_row.add_theme_constant_override("separation", 12)
	layout.add_child(icon_style_row)

	_gamepad_icon_style_label = Label.new()
	_gamepad_icon_style_label.text = "Controller Icons"
	_gamepad_icon_style_label.custom_minimum_size = Vector2(200, 0)
	icon_style_row.add_child(_gamepad_icon_style_label)

	_gamepad_icon_style_selector = OptionButton.new()
	_gamepad_icon_style_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gamepad_icon_style_selector.custom_minimum_size = Vector2(220, 38)
	_gamepad_icon_style_selector.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var styles = VW.Settings.get_gamepad_icon_styles()
	var current_style = VW.Settings.gamepad_icon_style()
	var selected_style_index = 0
	for style_index in range(styles.size()):
		var style_entry = styles[style_index]
		_gamepad_icon_style_selector.add_item(style_entry["label"])
		_gamepad_icon_style_selector.set_item_metadata(style_index, style_entry["id"])
		if style_entry["id"] == current_style:
			selected_style_index = style_index
	_gamepad_icon_style_selector.select(selected_style_index)
	_gamepad_icon_style_selector.item_selected.connect(_on_gamepad_icon_style_selected)
	VW.Chrome.attach_focus_ring(_gamepad_icon_style_selector)
	VW.Chrome.pass_drag_to_scroll(_gamepad_icon_style_selector)
	icon_style_row.add_child(_gamepad_icon_style_selector)
	_gamepad_icon_style_selector.focus_neighbor_top = _gamepad_icon_style_selector.get_path_to(_tab_bar)

	var bindings_header = Label.new()
	bindings_header.text = "Bindings (click to rebind, Esc to cancel)"
	bindings_header.add_theme_font_size_override("font_size", 20)
	bindings_header.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	layout.add_child(bindings_header)

	_keybinds = VW.Settings.get_keybinds()
	_gamepad_binds = VW.Settings.get_gamepad_binds()

	_bindings_grid = GridContainer.new()
	_bindings_grid.columns = 3
	_bindings_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bindings_grid.add_theme_constant_override("h_separation", 12)
	_bindings_grid.add_theme_constant_override("v_separation", 8)
	layout.add_child(_bindings_grid)

	for column_title in ["Command", "Keyboard / Mouse", "Gamepad"]:
		var column_label = Label.new()
		column_label.text = column_title
		column_label.add_theme_font_size_override("font_size", 16)
		column_label.add_theme_color_override("font_color", Color(0.85, 0.68, 0.25))
		_bindings_grid.add_child(column_label)

	var previous_key_button = _gamepad_icon_style_selector
	var previous_gamepad_button = _gamepad_icon_style_selector
	for action_name in VW.Settings.get_all_bindable_actions():
		var action_label = Label.new()
		action_label.text = VW.Settings.action_display_name(action_name)
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bindings_grid.add_child(action_label)

		var key_button = VW.Chrome.styled_button(_keyboard_label(action_name), 15)
		key_button.custom_minimum_size = Vector2(180, 34)
		VW.Chrome.pass_drag_to_scroll(key_button)
		key_button.pressed.connect(_on_bind_button_pressed.bind(action_name, "keyboard"))
		_bindings_grid.add_child(key_button)
		key_button.focus_neighbor_top = key_button.get_path_to(previous_key_button)
		previous_key_button = key_button
		_keybind_buttons[action_name] = key_button

		var gamepad_button = VW.Chrome.styled_button("", 15)
		gamepad_button.custom_minimum_size = Vector2(180, 34)
		VW.Chrome.pass_drag_to_scroll(gamepad_button)
		gamepad_button.pressed.connect(_on_bind_button_pressed.bind(action_name, "gamepad"))
		_bindings_grid.add_child(gamepad_button)
		gamepad_button.focus_neighbor_top = gamepad_button.get_path_to(previous_gamepad_button)
		previous_gamepad_button = gamepad_button
		_gamepad_buttons[action_name] = gamepad_button
		_apply_gamepad_binding_button(action_name)

func _focus_initial_control():
	if _fullscreen_toggle != null and is_instance_valid(_fullscreen_toggle) and _fullscreen_toggle.is_visible_in_tree():
		_fullscreen_toggle.grab_focus()

func _on_tab_changed(_tab_index):
	_cancel_listening()
	if _tab_bar != null and _tab_bar.has_focus():
		return
	var current_page = _tab_container.get_current_tab_control() if _tab_container != null else null
	VW.Chrome.ensure_valid_focus(current_page, _tab_bar)

func _ready():
	VW.Chrome.add_backdrop(self)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = VW.Chrome.panel_container(Vector2(760, 680))
	center.add_child(_panel)

	var outer_layout = VBoxContainer.new()
	outer_layout.add_theme_constant_override("separation", 14)
	_panel.add_child(outer_layout)

	var title_label = Label.new()
	title_label.text = "Settings"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 26)
	outer_layout.add_child(title_label)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.add_theme_font_size_override("font_size", 16)
	_tab_bar = _tab_container.get_tab_bar()
	_tab_bar.focus_mode = Control.FOCUS_ALL
	_tab_bar.add_theme_stylebox_override("tab_focus", StyleBoxEmpty.new())
	_tab_container.tab_changed.connect(_on_tab_changed)
	outer_layout.add_child(_tab_container)

	var game_layout = _create_tab_scroll("Game Settings")
	var input_layout = _create_tab_scroll("Input Settings")
	_build_game_tab(game_layout)
	_build_input_tab(input_layout)
	_tab_container.current_tab = 0

	var footer_row = HFlowContainer.new()
	footer_row.alignment = FlowContainer.ALIGNMENT_CENTER
	footer_row.add_theme_constant_override("h_separation", 16)
	footer_row.add_theme_constant_override("v_separation", 10)
	outer_layout.add_child(footer_row)

	_reset_button = VW.Chrome.styled_button("Reset Bindings", 16)
	_reset_button.pressed.connect(_on_reset_bindings_pressed)
	footer_row.add_child(_reset_button)

	_back_button = VW.Chrome.styled_button("Back to Main Menu", 16)
	_back_button.pressed.connect(func(): VW.Scenes.goto(VW.Scenes.MAIN_MENU))
	footer_row.add_child(_back_button)

	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	if not VW.Audio.music_track_changed.is_connected(_on_music_track_changed):
		VW.Audio.music_track_changed.connect(_on_music_track_changed)
	get_tree().process_frame.connect(_focus_initial_control, CONNECT_ONE_SHOT)

func _exit_tree():
	if VW.Audio != null and VW.Audio.music_track_changed.is_connected(_on_music_track_changed):
		VW.Audio.music_track_changed.disconnect(_on_music_track_changed)

func _on_music_track_changed(track_filename):
	if _now_playing_label != null and is_instance_valid(_now_playing_label):
		_now_playing_label.text = "Now Playing: " + str(track_filename)

func _update_responsive_layout():
	if _panel == null or not is_instance_valid(_panel):
		return
	_panel.custom_minimum_size = VW.Chrome.clamped_panel_size(Vector2(760, 680))
	var is_portrait = VW.is_portrait()
	for volume_label in _volume_labels:
		if is_instance_valid(volume_label):
			volume_label.custom_minimum_size = Vector2(140 if is_portrait else 200, 0)
	if _gamepad_icon_style_label != null and is_instance_valid(_gamepad_icon_style_label):
		_gamepad_icon_style_label.custom_minimum_size = Vector2(140 if is_portrait else 200, 0)
	if _gamepad_icon_style_selector != null and is_instance_valid(_gamepad_icon_style_selector):
		_gamepad_icon_style_selector.custom_minimum_size = Vector2(160 if is_portrait else 220, 38)
	var bind_width = 128 if is_portrait else 180
	for key_button in _keybind_buttons.values():
		if is_instance_valid(key_button):
			key_button.custom_minimum_size = Vector2(bind_width, 36)
	for gamepad_button in _gamepad_buttons.values():
		if is_instance_valid(gamepad_button):
			gamepad_button.custom_minimum_size = Vector2(bind_width, 36)
