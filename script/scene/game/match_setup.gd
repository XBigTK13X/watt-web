extends Control

const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const RegionPickerMapView = preload("res://script/instance/ui/region_picker_map_view.gd")

static func init_container():
	return Control.new()

const MAX_SEATS = 6
const FRIDA_NAMES = ["Frida Left", "Frida Right"]
const ROBOT_NAME = "Robot %d"
const RADIO_OPTIONS = [
	{ label = "Human", mode = SeatRegistry.CONTROL_HUMAN },
	{ label = "Frida", mode = SeatRegistry.CONTROL_AUTOMA_FRIDA },
	{ label = "Robot", mode = SeatRegistry.CONTROL_AUTOMA_ROBOTS }
]

var _map_option = null
var _deck_option = null
var _seats_option = null
var _regions_mode_option = null
var _seats_container = null
var _feedback_label = null
var _panel = null
var _setup_box = null
var _region_picker_box = null
var _region_picker_title = null
var _region_picker_status = null
var _region_picker_warning = null
var _region_buttons_list = null
var _region_picker_map = null
var _launch_match_button = null
var _start_button = null
var _options_grid = null
var _seat_rows = []
var _row_modes = []
var _human_names = {}
var _chosen_regions = []
var _region_buttons = {}
var _region_warning_seq = 0
var _pending_match_config = {}
var _required_region_count = 3
var _updating_radios = false
var _selected_style = null
var _unselected_style = null
var _hover_style = null

func _ready():
	VW.Database.ensure_loaded()
	_init_segment_styles()
	_build_gui()

func _init_segment_styles():
	_selected_style = StyleBoxFlat.new()
	_selected_style.bg_color = Color(0.86, 0.66, 0.18, 1.0)
	_selected_style.border_color = Color(1.0, 0.90, 0.48, 1.0)
	_selected_style.set_border_width_all(2)
	_selected_style.set_corner_radius_all(4)
	_selected_style.set_content_margin_all(6)

	_unselected_style = StyleBoxFlat.new()
	_unselected_style.bg_color = Color(0.13, 0.16, 0.22, 0.92)
	_unselected_style.border_color = Color(0.32, 0.38, 0.48, 0.85)
	_unselected_style.set_border_width_all(1)
	_unselected_style.set_corner_radius_all(4)
	_unselected_style.set_content_margin_all(6)

	_hover_style = StyleBoxFlat.new()
	_hover_style.bg_color = Color(0.20, 0.25, 0.34, 0.96)
	_hover_style.border_color = Color(0.55, 0.62, 0.74, 0.95)
	_hover_style.set_border_width_all(1)
	_hover_style.set_corner_radius_all(4)
	_hover_style.set_content_margin_all(6)

func _build_gui():
	VW.Chrome.add_backdrop(self)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = VW.Chrome.panel_container(Vector2(1020, 700))
	center.add_child(_panel)

	_setup_box = VBoxContainer.new()
	_setup_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_setup_box)

	var layout = _setup_box

	var title_label = Label.new()
	title_label.text = "New Match Configuration"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 26)
	layout.add_child(title_label)

	_options_grid = GridContainer.new()
	_options_grid.columns = 4
	_options_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_grid.add_theme_constant_override("h_separation", 16)
	_options_grid.add_theme_constant_override("v_separation", 10)
	layout.add_child(_options_grid)

	var map_group = VBoxContainer.new()
	map_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_group.add_theme_constant_override("separation", 4)
	_options_grid.add_child(map_group)
	map_group.add_child(_make_label("Map:"))

	_map_option = OptionButton.new()
	_map_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var usa_index = -1
	for map_id in VW.Database.list_maps():
		var map_def = VW.Database.get_map(map_id)
		var map_label = str(map_def.display_name) if map_def != null and str(map_def.display_name) != "" else str(map_id).replace("_", " ").capitalize()
		var item_idx = _map_option.item_count
		_map_option.add_item(map_label)
		_map_option.set_item_metadata(item_idx, map_id)
		if map_id == "united_states":
			usa_index = item_idx
	if usa_index >= 0:
		_map_option.select(usa_index)
	VW.Chrome.attach_focus_ring(_map_option)
	map_group.add_child(_map_option)

	var deck_group = VBoxContainer.new()
	deck_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_group.add_theme_constant_override("separation", 4)
	_options_grid.add_child(deck_group)
	deck_group.add_child(_make_label("Plant Deck:"))

	_deck_option = OptionButton.new()
	_deck_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for deck_id in VW.Database.list_decks():
		var deck_data = VW.Database.get_deck(deck_id)
		var deck_label = str(deck_data.get("display_name", "")) if deck_data != null else ""
		if deck_label == "":
			deck_label = str(deck_id).replace("_", " ").capitalize()
		var item_idx = _deck_option.item_count
		_deck_option.add_item(deck_label)
		_deck_option.set_item_metadata(item_idx, deck_id)
	VW.Chrome.attach_focus_ring(_deck_option)
	deck_group.add_child(_deck_option)

	var seats_group = VBoxContainer.new()
	seats_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_group.add_theme_constant_override("separation", 4)
	_options_grid.add_child(seats_group)
	seats_group.add_child(_make_label("Total Table Seats (2-%d):" % MAX_SEATS))

	var last_seat_count = clamp(int(VW.Settings.get_value("match_setup", "seat_count", 4)), 2, MAX_SEATS)
	_seats_option = OptionButton.new()
	_seats_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var selected_seat_idx = 0
	for idx in range(MAX_SEATS - 1):
		var seat_count = idx + 2
		_seats_option.add_item(str(seat_count) + " Seats", seat_count)
		if seat_count == last_seat_count:
			selected_seat_idx = idx
	_seats_option.select(selected_seat_idx)
	_seats_option.item_selected.connect(func(_idx): _rebuild_seat_rows())
	VW.Chrome.attach_focus_ring(_seats_option)
	seats_group.add_child(_seats_option)

	var regions_group = VBoxContainer.new()
	regions_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regions_group.add_theme_constant_override("separation", 4)
	_options_grid.add_child(regions_group)
	regions_group.add_child(_make_label("Regions:"))

	_regions_mode_option = OptionButton.new()
	_regions_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regions_mode_option.add_item("Random", 0)
	_regions_mode_option.add_item("Choose", 1)
	_regions_mode_option.select(0)
	_regions_mode_option.item_selected.connect(func(_idx):
		if _start_button != null and is_instance_valid(_start_button):
			_start_button.text = "Next: Choose Regions" if _regions_mode_option.get_selected_id() == 1 else "Start Match"
	)
	VW.Chrome.attach_focus_ring(_regions_mode_option)
	regions_group.add_child(_regions_mode_option)

	var seats_scroll = ScrollContainer.new()
	seats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(seats_scroll, false, true)
	layout.add_child(seats_scroll)

	_seats_container = VBoxContainer.new()
	_seats_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seats_container.add_theme_constant_override("separation", 10)
	seats_scroll.add_child(_seats_container)

	_feedback_label = Label.new()
	_feedback_label.text = ""
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_color_override("font_color", Color(0.98, 0.45, 0.35))
	layout.add_child(_feedback_label)

	var buttons_row = HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", 18)
	layout.add_child(buttons_row)

	var back_button = VW.Chrome.styled_button("Cancel")
	back_button.pressed.connect(func(): VW.Scenes.goto(VW.Scenes.MAIN_MENU))
	buttons_row.add_child(back_button)

	_start_button = VW.Chrome.styled_button("Start Match")
	_start_button.pressed.connect(_on_start_match)
	buttons_row.add_child(_start_button)

	_build_region_picker_ui()

	_rebuild_seat_rows()
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_map_option.call_deferred("grab_focus")

func _update_responsive_layout():
	if _panel == null or not is_instance_valid(_panel):
		return
	_panel.custom_minimum_size = VW.Chrome.clamped_panel_size(Vector2(1020, 700))
	var is_portrait = VW.is_portrait()
	_options_grid.columns = 1 if is_portrait else 4
	for row_data in _seat_rows:
		if is_instance_valid(row_data.row_box):
			row_data.row_box.vertical = is_portrait
		for radio_button in row_data.radio_buttons:
			if is_instance_valid(radio_button):
				radio_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL

func _make_label(text_value):
	var label = Label.new()
	label.text = text_value
	return label

func _human_name(seat_index, input_text):
	var player_name = input_text.strip_edges()
	if player_name.is_empty() or player_name in FRIDA_NAMES:
		return "Player " + str(seat_index + 1)
	for robot_number in range(1, MAX_SEATS + 1):
		if player_name == ROBOT_NAME % robot_number:
			return "Player " + str(seat_index + 1)
	return player_name

func _remember_human_names():
	for seat_index in range(_seat_rows.size()):
		if _row_modes[seat_index] == SeatRegistry.CONTROL_HUMAN:
			_human_names[seat_index] = _human_name(seat_index, _seat_rows[seat_index].name_input.text)

func _default_slot_color_index(seat_index, colors):
	var saved_color = str(VW.Settings.get_value("match_setup", "slot_" + str(seat_index) + "_color", ""))
	var found = colors.find(saved_color)
	if found >= 0:
		return found
	return seat_index % colors.size()

func _apply_segment_visual(btn, is_selected):
	if is_selected:
		btn.add_theme_stylebox_override("normal", _selected_style)
		btn.add_theme_stylebox_override("hover", _selected_style)
		btn.add_theme_stylebox_override("pressed", _selected_style)
		btn.add_theme_stylebox_override("focus", _selected_style)
		btn.add_theme_color_override("font_color", Color(0.08, 0.09, 0.12, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.08, 0.09, 0.12, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.08, 0.09, 0.12, 1.0))
		btn.add_theme_color_override("font_focus_color", Color(0.08, 0.09, 0.12, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", _unselected_style)
		btn.add_theme_stylebox_override("hover", _hover_style)
		btn.add_theme_stylebox_override("pressed", _selected_style)
		btn.add_theme_stylebox_override("focus", _unselected_style)
		btn.add_theme_color_override("font_color", Color(0.70, 0.76, 0.85, 0.9))
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.97, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.08, 0.09, 0.12, 1.0))
		btn.add_theme_color_override("font_focus_color", Color(0.70, 0.76, 0.85, 0.9))

func _sync_seat_rows():
	_updating_radios = true
	var frida_full = _row_modes.count(SeatRegistry.CONTROL_AUTOMA_FRIDA) >= FRIDA_NAMES.size()
	var frida_index = 0
	var robot_number = 0
	for seat_index in range(_seat_rows.size()):
		var row_data = _seat_rows[seat_index]
		var mode = _row_modes[seat_index]
		if mode == SeatRegistry.CONTROL_AUTOMA_FRIDA and frida_index >= FRIDA_NAMES.size():
			mode = SeatRegistry.CONTROL_HUMAN
			_row_modes[seat_index] = mode
		var name_input = row_data.name_input
		name_input.editable = mode == SeatRegistry.CONTROL_HUMAN
		name_input.focus_mode = Control.FOCUS_ALL if name_input.editable else Control.FOCUS_NONE
		if mode == SeatRegistry.CONTROL_AUTOMA_FRIDA:
			name_input.text = FRIDA_NAMES[frida_index]
			frida_index += 1
		elif mode == SeatRegistry.CONTROL_AUTOMA_ROBOTS:
			robot_number += 1
			name_input.text = ROBOT_NAME % robot_number
		else:
			name_input.text = _human_names[seat_index]
		var buttons = row_data.radio_buttons
		for option_idx in range(RADIO_OPTIONS.size()):
			var option_mode = RADIO_OPTIONS[option_idx].mode
			var btn = buttons[option_idx]
			var is_selected = (mode == option_mode)
			btn.disabled = option_mode == SeatRegistry.CONTROL_AUTOMA_FRIDA and frida_full and not is_selected
			btn.button_pressed = is_selected
			_apply_segment_visual(btn, is_selected)
	_updating_radios = false

func _on_mode_radio_pressed(seat_index, chosen_mode):
	if _updating_radios:
		return
	if VW.Audio != null:
		VW.Audio.play_sound_effect("ui_click")
	_remember_human_names()
	if chosen_mode == SeatRegistry.CONTROL_AUTOMA_FRIDA and _row_modes[seat_index] != SeatRegistry.CONTROL_AUTOMA_FRIDA:
		if _row_modes.count(chosen_mode) >= FRIDA_NAMES.size():
			_feedback_label.text = "At most two Frida players are allowed."
			_sync_seat_rows()
			return
	_feedback_label.text = ""
	_row_modes[seat_index] = chosen_mode
	_sync_seat_rows()

func _on_color_selected(seat_index, selected_color_index, color_count):
	for other_index in range(_seat_rows.size()):
		if other_index == seat_index:
			continue
		var other_option = _seat_rows[other_index].color_option
		if other_option.selected == selected_color_index:
			var used_colors = {}
			for check_index in range(_seat_rows.size()):
				used_colors[_seat_rows[check_index].color_option.selected] = true
			for candidate_index in range(color_count):
				if not used_colors.has(candidate_index):
					other_option.select(candidate_index)
					break

func _rebuild_seat_rows():
	_remember_human_names()
	var total_seats = _seats_option.get_selected_id()
	var previous_modes = _row_modes.duplicate()
	_row_modes.clear()
	for seat_index in range(total_seats):
		if not _human_names.has(seat_index):
			var saved_name = str(VW.Settings.get_value("match_setup", "slot_" + str(seat_index) + "_name", ""))
			_human_names[seat_index] = _human_name(seat_index, saved_name)
		if seat_index < previous_modes.size():
			_row_modes.append(previous_modes[seat_index])
		else:
			var saved_mode = str(VW.Settings.get_value("match_setup", "slot_" + str(seat_index) + "_mode", SeatRegistry.CONTROL_HUMAN))
			if saved_mode == SeatRegistry.CONTROL_LOCAL or saved_mode == SeatRegistry.CONTROL_REMOTE:
				saved_mode = SeatRegistry.CONTROL_HUMAN
			if saved_mode in [SeatRegistry.CONTROL_HUMAN, SeatRegistry.CONTROL_AUTOMA_FRIDA, SeatRegistry.CONTROL_AUTOMA_ROBOTS]:
				_row_modes.append(saved_mode)
			else:
				_row_modes.append(SeatRegistry.CONTROL_HUMAN)

	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var had_focus_in_seats = current_focus != null and is_instance_valid(current_focus) and (_seats_container == current_focus or _seats_container.is_ancestor_of(current_focus))

	for child in _seats_container.get_children():
		_seats_container.remove_child(child)
		child.queue_free()
	_seat_rows.clear()
	if _feedback_label != null:
		_feedback_label.text = ""

	var is_portrait = VW.is_portrait()
	var colors = VW.Assets.PLAYER_COLORS.keys()
	var used_color_indices = {}
	for seat_index in range(total_seats):
		var row = BoxContainer.new()
		row.vertical = is_portrait
		row.add_theme_constant_override("separation", 8)
		_seats_container.add_child(row)

		var identity_row = HBoxContainer.new()
		identity_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		identity_row.add_theme_constant_override("separation", 10)
		row.add_child(identity_row)

		var name_input = LineEdit.new()
		name_input.custom_minimum_size = Vector2(140, 0)
		name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		VW.Chrome.enable_immediate_line_edit(name_input)
		name_input.editing_toggled.connect(func(editing):
			if not editing and name_input.editable:
				name_input.text = _human_name(seat_index, name_input.text)
		)
		identity_row.add_child(name_input)

		var color_option = OptionButton.new()
		color_option.custom_minimum_size = Vector2(115, 0)
		for color_key in colors:
			color_option.add_item(color_key.capitalize())
		var chosen_color_index = _default_slot_color_index(seat_index, colors)
		if used_color_indices.has(chosen_color_index):
			for candidate_index in range(colors.size()):
				if not used_color_indices.has(candidate_index):
					chosen_color_index = candidate_index
					break
		used_color_indices[chosen_color_index] = true
		color_option.select(chosen_color_index)
		color_option.item_selected.connect(func(selected_index): _on_color_selected(seat_index, selected_index, colors.size()))
		VW.Chrome.attach_focus_ring(color_option)
		identity_row.add_child(color_option)

		var radio_group = ButtonGroup.new()
		var radio_buttons = []
		var radio_row = HBoxContainer.new()
		radio_row.add_theme_constant_override("separation", 4)
		row.add_child(radio_row)

		for option_info in RADIO_OPTIONS:
			var radio = Button.new()
			radio.toggle_mode = true
			radio.text = option_info.label
			radio.custom_minimum_size = Vector2(78, 36)
			radio.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
			radio.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			radio.button_group = radio_group
			VW.Chrome.pass_drag_to_scroll(radio)
			radio.pressed.connect(_on_mode_radio_pressed.bind(seat_index, option_info.mode))
			VW.Chrome.attach_focus_ring(radio)
			radio_row.add_child(radio)
			radio_buttons.append(radio)

		_seat_rows.append({
			row_box = row,
			name_input = name_input,
			color_option = color_option,
			radio_buttons = radio_buttons
		})

	_sync_seat_rows()
	if had_focus_in_seats:
		VW.Chrome.ensure_valid_focus(_seats_container, _seats_option)

func _on_start_match():
	_remember_human_names()
	_sync_seat_rows()
	var map_id = str(_map_option.get_item_metadata(_map_option.selected))
	var deck_id = str(_deck_option.get_item_metadata(_deck_option.selected))
	var total_seats = _seats_option.get_selected_id()
	var colors = VW.Assets.PLAYER_COLORS.keys()
	var seat_configs = []

	VW.Settings.change("match_setup", "seat_count", total_seats)

	for seat_index in range(_seat_rows.size()):
		var row_data = _seat_rows[seat_index]
		var player_name = row_data.name_input.text
		var color_key = colors[row_data.color_option.selected]
		var control_mode = _row_modes[seat_index]

		VW.Settings.change("match_setup", "slot_" + str(seat_index) + "_name", _human_names[seat_index])
		VW.Settings.change("match_setup", "slot_" + str(seat_index) + "_color", color_key)
		VW.Settings.change("match_setup", "slot_" + str(seat_index) + "_mode", control_mode)

		seat_configs.append({
			player_name = player_name,
			color = color_key,
			control_mode = control_mode
		})

	_pending_match_config = {
		map_id = map_id,
		deck_id = deck_id,
		seats = seat_configs
	}
	if _regions_mode_option != null and _regions_mode_option.get_selected_id() == 1:
		_open_region_picker(map_id, total_seats)
		return
	_launch_match_with_config(_pending_match_config)

func _launch_match_with_config(config):
	VW.Network.seat_registry.configure_seats(config.seats)
	VW.GameLibrary.create_new_game(config)
	VW.Scenes.goto(VW.Scenes.HOST_BOARD)

func _build_region_picker_ui():
	_region_picker_box = VBoxContainer.new()
	_region_picker_box.visible = false
	_region_picker_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_region_picker_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_region_picker_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_region_picker_box)

	_region_picker_title = Label.new()
	_region_picker_title.text = "Choose Active Regions"
	_region_picker_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region_picker_title.add_theme_font_size_override("font_size", 24)
	_region_picker_box.add_child(_region_picker_title)

	var split_row = HBoxContainer.new()
	split_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_row.add_theme_constant_override("separation", 18)
	_region_picker_box.add_child(split_row)

	var left_column = VBoxContainer.new()
	left_column.custom_minimum_size = Vector2(260, 0)
	left_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_column.add_theme_constant_override("separation", 10)
	split_row.add_child(left_column)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll, false, true)
	left_column.add_child(scroll)

	_region_buttons_list = VBoxContainer.new()
	_region_buttons_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_region_buttons_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_region_buttons_list)

	_region_picker_warning = Label.new()
	_region_picker_warning.text = ""
	_region_picker_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_region_picker_warning.custom_minimum_size = Vector2(0, 42)
	_region_picker_warning.add_theme_font_size_override("font_size", 14)
	_region_picker_warning.add_theme_color_override("font_color", Color(0.98, 0.55, 0.35))
	left_column.add_child(_region_picker_warning)

	var right_column = VBoxContainer.new()
	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.add_theme_constant_override("separation", 8)
	split_row.add_child(right_column)

	_region_picker_status = Label.new()
	_region_picker_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region_picker_status.add_theme_font_size_override("font_size", 18)
	right_column.add_child(_region_picker_status)

	var map_frame = VW.Chrome.panel_container(Vector2(320, 320), Color(0.06, 0.08, 0.11, 0.96), Color(0.32, 0.38, 0.48, 0.85))
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.add_child(map_frame)

	_region_picker_map = RegionPickerMapView.new()
	_region_picker_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_region_picker_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_child(_region_picker_map)

	var picker_buttons = HBoxContainer.new()
	picker_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	picker_buttons.add_theme_constant_override("separation", 18)
	_region_picker_box.add_child(picker_buttons)

	var back_button = VW.Chrome.styled_button("Back")
	back_button.pressed.connect(_close_region_picker)
	picker_buttons.add_child(back_button)

	_launch_match_button = VW.Chrome.styled_button("Launch Match")
	_launch_match_button.pressed.connect(func():
		var config = _pending_match_config.duplicate(true)
		config["active_regions"] = _chosen_regions.duplicate()
		_launch_match_with_config(config)
	)
	picker_buttons.add_child(_launch_match_button)

func _region_display_name(map_definition, region_id):
	if map_definition != null and map_definition.regions.has(region_id):
		var region_info = map_definition.regions[region_id]
		return str(region_info.get("name", str(region_id).capitalize()))
	return str(region_id).capitalize()

func _show_region_warning(message):
	_region_warning_seq += 1
	var warning_token = _region_warning_seq
	_region_picker_warning.text = message
	if message != "" and is_inside_tree():
		get_tree().create_timer(3.5).timeout.connect(func():
			if _region_warning_seq == warning_token and is_instance_valid(_region_picker_warning):
				_region_picker_warning.text = ""
		)

func _on_region_button_toggled(pressed, region_id, region_button, map_definition):
	var region_name = _region_display_name(map_definition, region_id)
	if pressed:
		if _chosen_regions.is_empty():
			_chosen_regions.append(region_id)
			_show_region_warning("")
		elif _chosen_regions.size() >= _required_region_count:
			region_button.set_pressed_no_signal(false)
			_apply_segment_visual(region_button, false)
			_show_region_warning("Already selected " + str(_chosen_regions.size()) + " / " + str(_required_region_count) + " regions.")
			return
		elif MatchSetupRules.is_region_adjacent_to_any(map_definition, region_id, _chosen_regions):
			if not _chosen_regions.has(region_id):
				_chosen_regions.append(region_id)
			_show_region_warning("")
		else:
			region_button.set_pressed_no_signal(false)
			_apply_segment_visual(region_button, false)
			_show_region_warning(region_name + " is not adjacent to an active region.")
			return
	else:
		var remaining = []
		for active_id in _chosen_regions:
			if str(active_id) != str(region_id):
				remaining.append(active_id)
		if remaining.size() <= 1 or MatchSetupRules.are_regions_connected(map_definition, remaining):
			_chosen_regions.erase(region_id)
			_show_region_warning("")
		else:
			region_button.set_pressed_no_signal(true)
			_apply_segment_visual(region_button, true)
			_show_region_warning("Cannot disable " + region_name + ": remaining regions must stay connected.")
			return
	_apply_segment_visual(region_button, pressed)
	_refresh_region_picker_status(map_definition)
	if _region_picker_map != null:
		_region_picker_map.set_map_and_regions(map_definition, _chosen_regions)

func _open_region_picker(map_id, seat_count):
	var map_definition = VW.Database.get_map(map_id)
	var count_info = MatchSetupRules._player_count_info(map_definition, seat_count)
	_required_region_count = min(int(count_info.get("regions", 3)), map_definition.regions.size() if map_definition != null else 3)
	_chosen_regions.clear()
	_region_buttons.clear()
	_show_region_warning("")
	_region_picker_title.text = "Select " + str(_required_region_count) + " Contiguous Regions (" + (map_definition.display_name if map_definition != null else map_id) + ")"
	for child in _region_buttons_list.get_children():
		_region_buttons_list.remove_child(child)
		child.queue_free()
	var first_region_button = null
	if map_definition != null:
		var region_keys = map_definition.regions.keys()
		region_keys.sort()
		for region_id in region_keys:
			var region_name = _region_display_name(map_definition, region_id)
			var region_button = Button.new()
			region_button.toggle_mode = true
			region_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			region_button.custom_minimum_size = Vector2(220, 48)
			region_button.text = region_name
			VW.Chrome.attach_focus_ring(region_button)
			region_button.toggled.connect(_on_region_button_toggled.bind(region_id, region_button, map_definition))
			_apply_segment_visual(region_button, false)
			_region_buttons_list.add_child(region_button)
			_region_buttons[region_id] = region_button
			if first_region_button == null:
				first_region_button = region_button
	_refresh_region_picker_status(map_definition)
	if _region_picker_map != null:
		_region_picker_map.set_map_and_regions(map_definition, _chosen_regions)
	_setup_box.visible = false
	_region_picker_box.visible = true
	if first_region_button != null:
		first_region_button.call_deferred("grab_focus")
	else:
		VW.Chrome.ensure_valid_focus(_region_picker_box, _launch_match_button)

func _close_region_picker():
	_region_picker_box.visible = false
	_setup_box.visible = true
	if _start_button != null and is_instance_valid(_start_button):
		_start_button.call_deferred("grab_focus")

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _region_picker_box != null and _region_picker_box.visible:
			_close_region_picker()
		else:
			VW.Scenes.goto(VW.Scenes.MAIN_MENU)

func _refresh_region_picker_status(map_definition):
	var count_ok = _chosen_regions.size() == _required_region_count
	var connected_ok = not _chosen_regions.is_empty() and MatchSetupRules.are_regions_connected(map_definition, _chosen_regions)
	_region_picker_status.text = str(_chosen_regions.size()) + " / " + str(_required_region_count) + " Regions Enabled"
	if count_ok and connected_ok:
		_region_picker_status.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
	else:
		_region_picker_status.add_theme_color_override("font_color", Color(0.88, 0.90, 0.96))
	_launch_match_button.disabled = not (count_ok and connected_ok)
