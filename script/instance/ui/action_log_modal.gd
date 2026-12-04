extends ColorRect

signal closed

const PHASE_TITLES = {
	1: "Phase 1: Turn Order",
	2: "Phase 2: Auction",
	3: "Phase 3: Resource Market",
	4: "Phase 4: Building",
	5: "Phase 5: Bureaucracy"
}

var _game_state = {}
var _viewer_seat = -1
var _active_filter = "all"
var _log_container = null
var _scroll_container = null
var _filter_buttons = {}
var _close_button = null
var _previous_focus = null
var _built = false

func _init():
	color = Color(0.02, 0.03, 0.05, 0.84)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _build_if_needed():
	if _built:
		return
	_built = true

	var outer_margin = MarginContainer.new()
	outer_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 12)
	outer_margin.add_theme_constant_override("margin_right", 12)
	outer_margin.add_theme_constant_override("margin_top", 8)
	outer_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(outer_margin)

	var panel = VW.Chrome.panel_container(Vector2(0, 0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_margin.add_child(panel)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)

	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	layout.add_child(header_row)

	var title_label = Label.new()
	title_label.text = "Action Log"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 20)
	header_row.add_child(title_label)

	var filter_definitions = [
		{ id = "all", label = "All" },
		{ id = "automa", label = "Automa" },
		{ id = "mine", label = "My Actions" }
	]
	for filter_definition in filter_definitions:
		var filter_id = str(filter_definition.id)
		var filter_button = VW.Chrome.styled_button(str(filter_definition.label), 13)
		filter_button.custom_minimum_size = Vector2(96, 34)
		filter_button.pressed.connect(func():
			_active_filter = filter_id
			_update_filter_styles()
			_render()
			reset_scroll_to_top()
		)
		header_row.add_child(filter_button)
		_filter_buttons[filter_id] = filter_button

	_close_button = VW.Chrome.styled_button("Close", 13)
	_close_button.custom_minimum_size = Vector2(88, 34)
	_close_button.pressed.connect(close_modal)
	header_row.add_child(_close_button)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(_scroll_container, false, true)
	layout.add_child(_scroll_container)

	_log_container = VBoxContainer.new()
	_log_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_container.add_theme_constant_override("separation", 6)
	_scroll_container.add_child(_log_container)

	_update_filter_styles()

func open_modal(game_state, viewer_seat = -1):
	_build_if_needed()
	_game_state = game_state if game_state is Dictionary else {}
	_viewer_seat = int(viewer_seat)
	var viewport = get_viewport()
	_previous_focus = viewport.gui_get_focus_owner() if viewport != null else null
	visible = true
	_render()
	reset_scroll_to_top()
	VW.Chrome.push_focus_scope(self, _previous_focus)
	focus_default_control()

func close_modal():
	if not visible:
		return
	visible = false
	VW.Chrome.pop_focus_scope(self)
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus is Control and _previous_focus.is_visible_in_tree():
		_previous_focus.call_deferred("grab_focus")
	_previous_focus = null
	closed.emit()

func set_state(game_state, viewer_seat = -1):
	_game_state = game_state if game_state is Dictionary else {}
	_viewer_seat = int(viewer_seat)
	if _built and visible:
		_render()

func reset_scroll_to_top():
	if _scroll_container == null or not is_instance_valid(_scroll_container):
		return
	_scroll_container.scroll_vertical = 0
	_scroll_container.set_deferred("scroll_vertical", 0)

func focus_default_control():
	var active_button = _filter_buttons.get(_active_filter, null)
	if active_button != null and is_instance_valid(active_button):
		active_button.call_deferred("grab_focus")
		return true
	if _close_button != null and is_instance_valid(_close_button):
		_close_button.call_deferred("grab_focus")
		return true
	return false

func _scroll_by(delta_pixels):
	if _scroll_container == null or not is_instance_valid(_scroll_container):
		return
	_scroll_container.scroll_vertical = max(0, _scroll_container.scroll_vertical + int(delta_pixels))

func _process(delta):
	if not visible or not is_visible_in_tree():
		return
	if Input.is_action_pressed("ui_down") or Input.is_action_pressed("pan_down"):
		_scroll_by(int(ceil(420.0 * delta)))
	elif Input.is_action_pressed("ui_up") or Input.is_action_pressed("pan_up"):
		_scroll_by(-int(ceil(420.0 * delta)))

func _input(event):
	if not visible or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_modal()
		return
	if (event.is_action_pressed("ui_down", true) or event.is_action_pressed("pan_down", true)) and not event.is_echo():
		_scroll_by(64)
		get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("ui_up", true) or event.is_action_pressed("pan_up", true)) and not event.is_echo():
		_scroll_by(-64)
		get_viewport().set_input_as_handled()

func _update_filter_styles():
	for filter_id in _filter_buttons.keys():
		var button = _filter_buttons[filter_id]
		if is_instance_valid(button):
			button.modulate = Color(1.0, 0.88, 0.45) if filter_id == _active_filter else Color(0.82, 0.86, 0.92)

func _render():
	render_log_entries(_log_container, _game_state, _viewer_seat, _active_filter)

static func structured_entries_for_render(game_state):
	var entries = game_state.get("structured_history", [])
	if entries is Array and not entries.is_empty():
		return entries
	var event_entries = VW.EventLog.get_structured_history()
	if not event_entries.is_empty():
		return event_entries
	var plain_lines = game_state.get("history", [])
	if plain_lines.is_empty():
		plain_lines = VW.EventLog.get_history()
	var fallback = []
	for line in plain_lines:
		fallback.append({
			round = 0,
			step = 0,
			phase = 0,
			seat_index = -1,
			actor_name = "Log",
			actor_color = "",
			control_mode = "system",
			action_type = "system",
			summary = str(line),
			detail = "",
			entry = str(line)
		})
	return fallback

static func matches_filter(entry, active_filter, viewer_seat):
	if active_filter == "all":
		return true
	var mode = str(entry.get("control_mode", ""))
	if active_filter == "automa":
		return mode == "automa_frida" or mode == "automa_robots"
	if active_filter == "mine":
		if viewer_seat >= 0:
			return int(entry.get("seat_index", -1)) == viewer_seat
		return mode == "local" or mode == "remote"
	return true

static func mode_badge_text(control_mode):
	if control_mode == "automa_frida":
		return " [Frida]"
	if control_mode == "automa_robots":
		return " [Robot]"
	if control_mode == "system":
		return ""
	return ""

static func render_log_entries(log_container, game_state, viewer_seat, active_filter):
	if log_container == null:
		return
	for child in log_container.get_children():
		child.queue_free()

	var all_entries = structured_entries_for_render(game_state)
	var filtered = []
	for entry_index in range(all_entries.size()):
		var entry = all_entries[entry_index]
		if entry is Dictionary and matches_filter(entry, active_filter, viewer_seat):
			filtered.append({ entry = entry, seq = int(entry.get("action_seq", entry_index + 1)) })

	if filtered.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No matching actions recorded yet."
		empty_label.add_theme_color_override("font_color", Color(0.68, 0.73, 0.80))
		log_container.add_child(empty_label)
		return

	var visible_entries = filtered.slice(max(0, filtered.size() - 40), filtered.size())
	var last_group_key = ""
	for reverse_index in range(visible_entries.size() - 1, -1, -1):
		var item = visible_entries[reverse_index]
		var entry = item.entry
		var seq_num = int(item.seq)
		var round_num = int(entry.get("round", 0))
		var phase_num = int(entry.get("phase", 0))
		var group_key = str(round_num) + ":" + str(phase_num)
		if round_num > 0 and group_key != last_group_key:
			last_group_key = group_key
			var group_label = Label.new()
			var phase_name = str(PHASE_TITLES.get(phase_num, "Phase " + str(phase_num)))
			group_label.text = "Round " + str(round_num) + " - " + phase_name + " (Step " + str(int(entry.get("step", 1))) + ")"
			group_label.add_theme_font_size_override("font_size", 14)
			group_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.35))
			log_container.add_child(group_label)

		var row_box = VBoxContainer.new()
		row_box.add_theme_constant_override("separation", 2)
		log_container.add_child(row_box)

		var headline = HBoxContainer.new()
		headline.add_theme_constant_override("separation", 8)
		row_box.add_child(headline)

		var badge_holder = CenterContainer.new()
		badge_holder.custom_minimum_size = Vector2(14, 18)
		headline.add_child(badge_holder)

		var badge = ColorRect.new()
		badge.custom_minimum_size = Vector2(12, 12)
		var actor_color = str(entry.get("actor_color", ""))
		badge.color = VW.Assets.PLAYER_COLORS.get(actor_color, Color(0.55, 0.60, 0.68, 0.0))
		badge_holder.add_child(badge)

		var mode_tag = mode_badge_text(str(entry.get("control_mode", "")))
		var summary_label = Label.new()
		summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary_label.text = "#" + str(seq_num) + " - " + str(entry.get("actor_name", "Engine")) + mode_tag + ": " + str(entry.get("summary", entry.get("entry", "")))
		summary_label.add_theme_font_size_override("font_size", 14)
		headline.add_child(summary_label)

		var detail_text = str(entry.get("detail", ""))
		if detail_text != "":
			var detail_margin = MarginContainer.new()
			detail_margin.add_theme_constant_override("margin_left", 24)
			row_box.add_child(detail_margin)

			var detail_label = Label.new()
			detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail_label.text = detail_text
			detail_label.add_theme_font_size_override("font_size", 12)
			detail_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88))
			detail_margin.add_child(detail_label)
