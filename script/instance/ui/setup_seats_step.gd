extends VBoxContainer

const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")

const MAX_SEATS = 6
const FRIDA_NAMES = ["Frida Left", "Frida Right"]
const ROBOT_NAME = "Robot %d"
const RADIO_OPTIONS = [
	{ label = "Human", mode = SeatRegistry.CONTROL_HUMAN },
	{ label = "Frida", mode = SeatRegistry.CONTROL_AUTOMA_FRIDA },
	{ label = "Robot", mode = SeatRegistry.CONTROL_AUTOMA_ROBOTS }
]

var seats_option = null
var seats_container = null
var feedback_label = null
var seat_rows = []
var row_modes = []
var human_names = {}

var _updating_radios = false
var _selected_style = null
var _unselected_style = null
var _hover_style = null

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_init_segment_styles()
	_build_ui()
	rebuild_seat_rows()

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

func _build_ui():
	var seats_header = HBoxContainer.new()
	seats_header.add_theme_constant_override("separation", 12)
	seats_header.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(seats_header)

	var header_label = Label.new()
	header_label.text = "Total Table Seats (2-%d):" % MAX_SEATS
	header_label.add_theme_font_size_override("font_size", 17)
	seats_header.add_child(header_label)

	var last_seat_count = clamp(int(VW.Settings.get_value("match_setup", "seat_count", 4)), 2, MAX_SEATS)
	seats_option = OptionButton.new()
	seats_option.custom_minimum_size = Vector2(180, 38)
	var selected_seat_index = 0
	for count_offset in range(MAX_SEATS - 1):
		var seat_count = count_offset + 2
		seats_option.add_item(str(seat_count) + " Seats", seat_count)
		if seat_count == last_seat_count:
			selected_seat_index = count_offset
	seats_option.select(selected_seat_index)
	seats_option.item_selected.connect(func(_selected_index): rebuild_seat_rows())
	VW.Chrome.attach_focus_ring(seats_option)
	seats_header.add_child(seats_option)

	var seats_scroll = ScrollContainer.new()
	seats_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(seats_scroll, false, true)
	add_child(seats_scroll)

	seats_container = VBoxContainer.new()
	seats_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_container.add_theme_constant_override("separation", 10)
	seats_scroll.add_child(seats_container)

	feedback_label = Label.new()
	feedback_label.text = ""
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.add_theme_color_override("font_color", Color(0.98, 0.45, 0.35))
	add_child(feedback_label)

func update_responsive_layout():
	var is_portrait = VW.is_portrait()
	for row_data in seat_rows:
		if is_instance_valid(row_data.row_box):
			row_data.row_box.vertical = is_portrait
		for radio_button in row_data.radio_buttons:
			if is_instance_valid(radio_button):
				radio_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL

func focus_default_control():
	if seats_option != null and is_instance_valid(seats_option):
		seats_option.call_deferred("grab_focus")

func get_seat_count():
	if seats_option == null:
		return 4
	return seats_option.get_selected_id()

func _human_name(seat_index, input_text):
	var player_name = input_text.strip_edges()
	if player_name.is_empty() or player_name in FRIDA_NAMES:
		return "Player " + str(seat_index + 1)
	for robot_number in range(1, MAX_SEATS + 1):
		if player_name == ROBOT_NAME % robot_number:
			return "Player " + str(seat_index + 1)
	return player_name

func remember_human_names():
	for seat_index in range(seat_rows.size()):
		if row_modes[seat_index] == SeatRegistry.CONTROL_HUMAN:
			human_names[seat_index] = _human_name(seat_index, seat_rows[seat_index].name_input.text)

func _default_slot_color_index(seat_index, colors):
	var saved_color = str(VW.Settings.get_value("match_setup", "slot_" + str(seat_index) + "_color", ""))
	var found_index = colors.find(saved_color)
	if found_index >= 0:
		return found_index
	return seat_index % colors.size()

func _apply_segment_visual(button, is_selected):
	if is_selected:
		button.add_theme_stylebox_override("normal", _selected_style)
		button.add_theme_stylebox_override("hover", _selected_style)
		button.add_theme_stylebox_override("pressed", _selected_style)
		button.add_theme_stylebox_override("focus", _selected_style)
		button.add_theme_color_override("font_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_hover_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_focus_color", Color(0.08, 0.09, 0.12, 1.0))
	else:
		button.add_theme_stylebox_override("normal", _unselected_style)
		button.add_theme_stylebox_override("hover", _hover_style)
		button.add_theme_stylebox_override("pressed", _selected_style)
		button.add_theme_stylebox_override("focus", _unselected_style)
		button.add_theme_color_override("font_color", Color(0.70, 0.76, 0.85, 0.9))
		button.add_theme_color_override("font_hover_color", Color(0.95, 0.97, 1.0, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_focus_color", Color(0.70, 0.76, 0.85, 0.9))

func sync_seat_rows():
	_updating_radios = true
	var frida_full = row_modes.count(SeatRegistry.CONTROL_AUTOMA_FRIDA) >= FRIDA_NAMES.size()
	var frida_index = 0
	var robot_number = 0
	for seat_index in range(seat_rows.size()):
		var row_data = seat_rows[seat_index]
		var mode = row_modes[seat_index]
		if mode == SeatRegistry.CONTROL_AUTOMA_FRIDA and frida_index >= FRIDA_NAMES.size():
			mode = SeatRegistry.CONTROL_HUMAN
			row_modes[seat_index] = mode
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
			name_input.text = human_names[seat_index]
		var buttons = row_data.radio_buttons
		for option_index in range(RADIO_OPTIONS.size()):
			var option_mode = RADIO_OPTIONS[option_index].mode
			var option_button = buttons[option_index]
			var is_selected = (mode == option_mode)
			option_button.disabled = option_mode == SeatRegistry.CONTROL_AUTOMA_FRIDA and frida_full and not is_selected
			option_button.button_pressed = is_selected
			_apply_segment_visual(option_button, is_selected)
	_updating_radios = false

func _on_mode_radio_pressed(seat_index, chosen_mode):
	if _updating_radios:
		return
	if VW.Audio != null:
		VW.Audio.play_sound_effect("ui_click")
	remember_human_names()
	if chosen_mode == SeatRegistry.CONTROL_AUTOMA_FRIDA and row_modes[seat_index] != SeatRegistry.CONTROL_AUTOMA_FRIDA:
		if row_modes.count(chosen_mode) >= FRIDA_NAMES.size():
			feedback_label.text = "At most two Frida players are allowed."
			sync_seat_rows()
			return
	feedback_label.text = ""
	row_modes[seat_index] = chosen_mode
	sync_seat_rows()

func _on_color_selected(seat_index, selected_color_index, color_count):
	for other_index in range(seat_rows.size()):
		if other_index == seat_index:
			continue
		var other_option = seat_rows[other_index].color_option
		if other_option.selected == selected_color_index:
			var used_colors = {}
			for check_index in range(seat_rows.size()):
				used_colors[seat_rows[check_index].color_option.selected] = true
			for candidate_index in range(color_count):
				if not used_colors.has(candidate_index):
					other_option.select(candidate_index)
					break

func rebuild_seat_rows():
	remember_human_names()
	var total_seats = seats_option.get_selected_id()
	var previous_modes = row_modes.duplicate()
	row_modes.clear()
	for seat_index in range(total_seats):
		if not human_names.has(seat_index):
			var saved_name = str(VW.Settings.get_value("match_setup", "slot_" + str(seat_index) + "_name", ""))
			human_names[seat_index] = _human_name(seat_index, saved_name)
		if seat_index < previous_modes.size():
			row_modes.append(previous_modes[seat_index])
		else:
			var saved_mode = str(VW.Settings.get_value("match_setup", "slot_" + str(seat_index) + "_mode", SeatRegistry.CONTROL_HUMAN))
			if saved_mode == SeatRegistry.CONTROL_LOCAL or saved_mode == SeatRegistry.CONTROL_REMOTE:
				saved_mode = SeatRegistry.CONTROL_HUMAN
			if saved_mode in [SeatRegistry.CONTROL_HUMAN, SeatRegistry.CONTROL_AUTOMA_FRIDA, SeatRegistry.CONTROL_AUTOMA_ROBOTS]:
				row_modes.append(saved_mode)
			else:
				row_modes.append(SeatRegistry.CONTROL_HUMAN)

	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var had_focus_in_seats = current_focus != null and is_instance_valid(current_focus) and (seats_container == current_focus or seats_container.is_ancestor_of(current_focus))

	for child in seats_container.get_children():
		seats_container.remove_child(child)
		child.queue_free()
	seat_rows.clear()
	if feedback_label != null:
		feedback_label.text = ""

	var is_portrait = VW.is_portrait()
	var colors = VW.Assets.PLAYER_COLORS.keys()
	var used_color_indices = {}
	for seat_index in range(total_seats):
		var row = BoxContainer.new()
		row.vertical = is_portrait
		row.add_theme_constant_override("separation", 8)
		seats_container.add_child(row)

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

		seat_rows.append({
			row_box = row,
			name_input = name_input,
			color_option = color_option,
			radio_buttons = radio_buttons
		})

	sync_seat_rows()
	if had_focus_in_seats:
		VW.Chrome.ensure_valid_focus(seats_container, seats_option)

func build_seat_configs():
	remember_human_names()
	sync_seat_rows()
	var colors = VW.Assets.PLAYER_COLORS.keys()
	var seat_configs = []
	for seat_index in range(seat_rows.size()):
		var row_data = seat_rows[seat_index]
		seat_configs.append({
			player_name = row_data.name_input.text,
			color = colors[row_data.color_option.selected],
			control_mode = row_modes[seat_index]
		})
	return seat_configs

func save_settings():
	remember_human_names()
	sync_seat_rows()
	var colors = VW.Assets.PLAYER_COLORS.keys()
	VW.Settings.change("match_setup", "seat_count", get_seat_count())
	for seat_index in range(seat_rows.size()):
		var row_data = seat_rows[seat_index]
		var color_key = colors[row_data.color_option.selected]
		var control_mode = row_modes[seat_index]
		VW.Settings.change("match_setup", "slot_" + str(seat_index) + "_name", human_names[seat_index])
		VW.Settings.change("match_setup", "slot_" + str(seat_index) + "_color", color_key)
		VW.Settings.change("match_setup", "slot_" + str(seat_index) + "_mode", control_mode)
