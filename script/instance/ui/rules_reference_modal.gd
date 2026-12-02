extends ColorRect

const GameEngine = preload("res://script/instance/rules/game_engine.gd")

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
var _rules_label = null
var _filter_buttons = {}
var _embedded = false
var _previous_focus = null
var _close_button = null

static func open_modal(parent_node, game_state, viewer_seat = -1):
	var modal = new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.color = Color(0.02, 0.03, 0.05, 0.80)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var viewport = parent_node.get_viewport()
	modal._previous_focus = viewport.gui_get_focus_owner() if viewport != null else null
	parent_node.add_child(modal)
	modal._viewer_seat = int(viewer_seat)
	modal._build(game_state)
	modal.focus_default_control()
	return modal

static func create_embedded_panel(game_state, viewer_seat = -1):
	var view = new()
	view.name = "Rules & Log"
	view.color = Color(0.0, 0.0, 0.0, 0.0)
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view._embedded = true
	view._viewer_seat = int(viewer_seat)
	view._build(game_state)
	return view

func set_state(game_state, viewer_seat = -1):
	_game_state = game_state if game_state is Dictionary else {}
	_viewer_seat = int(viewer_seat)
	_refresh_rules_summary()
	_render_log_entries()

func _build(game_state):
	_game_state = game_state if game_state is Dictionary else {}
	var panel = null
	if _embedded:
		panel = VW.Chrome.panel_container(Vector2(0, 0))
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(panel)
	else:
		var center = CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		panel = VW.Chrome.panel_container(VW.Chrome.clamped_panel_size(Vector2(820, 580)))
		center.add_child(panel)
		VW.Chrome.connect_layout_listener(panel, func():
			if is_instance_valid(panel):
				panel.custom_minimum_size = VW.Chrome.clamped_panel_size(Vector2(820, 580))
		)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)

	var title_label = Label.new()
	title_label.text = "Rules Reference & Turn Log"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	layout.add_child(title_label)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll, false, true)
	layout.add_child(scroll)

	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	_rules_label = Label.new()
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_rules_label)
	_refresh_rules_summary()

	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	content.add_child(header_row)

	var log_header = Label.new()
	log_header.text = "Turn & Action Log"
	log_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_header.add_theme_font_size_override("font_size", 17)
	header_row.add_child(log_header)

	var filter_defs = [
		{ id = "all", label = "All" },
		{ id = "automa", label = "Automa" },
		{ id = "mine", label = "My Actions" }
	]
	for filter_def in filter_defs:
		var filter_id = str(filter_def.id)
		var button = VW.Chrome.styled_button(str(filter_def.label), 13)
		button.custom_minimum_size = Vector2(92, 34)
		button.pressed.connect(func():
			_active_filter = filter_id
			_update_filter_styles()
			_render_log_entries()
		)
		header_row.add_child(button)
		_filter_buttons[filter_id] = button

	_log_container = VBoxContainer.new()
	_log_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_container.add_theme_constant_override("separation", 6)
	content.add_child(_log_container)

	_update_filter_styles()
	_render_log_entries()

	if not _embedded:
		_close_button = VW.Chrome.styled_button("Close", 15)
		_close_button.pressed.connect(close_modal)
		layout.add_child(_close_button)
		var viewport = get_viewport()
		if viewport != null:
			var focus_trap = func(focused_node):
				if is_instance_valid(self) and is_visible_in_tree() and focused_node != null and not is_ancestor_of(focused_node) and focused_node != self:
					focus_default_control()
			viewport.gui_focus_changed.connect(focus_trap)
			tree_exited.connect(func():
				if is_instance_valid(viewport) and viewport.gui_focus_changed.is_connected(focus_trap):
					viewport.gui_focus_changed.disconnect(focus_trap)
			)

func focus_default_control():
	if not _embedded and _close_button != null and is_instance_valid(_close_button):
		_close_button.call_deferred("grab_focus")
		return true
	var active_btn = _filter_buttons.get(_active_filter, null)
	if active_btn != null and is_instance_valid(active_btn):
		active_btn.call_deferred("grab_focus")
		return true
	return false

func close_modal():
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus is Control and _previous_focus.is_visible_in_tree():
		_previous_focus.call_deferred("grab_focus")
	queue_free()

func _input(event):
	if _embedded or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_modal()

func _refresh_rules_summary():
	if _rules_label == null or not is_instance_valid(_rules_label):
		return
	var map_id = str(_game_state.get("map_id", "germany"))
	var map_def = VW.Database.get_map(map_id)
	var seat_count = _game_state.get("players", []).size()
	var step = int(_game_state.get("step", 1))
	var info = GameEngine._player_count_info(map_def, seat_count)
	var refill = info.get("refill", [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]])
	var step_rates = refill[clamp(step - 1, 0, refill.size() - 1)]
	_rules_label.text = (
		"Map: " + (map_def.display_name if map_def != null else map_id) +
		" | Seats: " + str(seat_count) +
		" | Active Regions: " + str(info.get("regions", 3)) +
		"\nStep 2 Threshold: " + str(info.get("step_two_cities", 7)) + " cities" +
		" | End-Game Threshold: " + str(info.get("end_game_cities", 17)) + " cities" +
		"\nCurrent Step " + str(step) + " Refill (Coal / Oil / Garbage / Uranium): " +
		str(step_rates[0]) + " / " + str(step_rates[1]) + " / " + str(step_rates[2]) + " / " + str(step_rates[3]) +
		"\nBureaucracy Payouts (0..20 cities): 10, 22, 33, 44, 54, 64, 73, 82, 90, 98, 105, 112, 118, 124, 129, 134, 138, 142, 145, 148, 150"
	)

func _update_filter_styles():
	for filter_id in _filter_buttons.keys():
		var button = _filter_buttons[filter_id]
		if is_instance_valid(button):
			button.modulate = Color(1.0, 0.88, 0.45) if filter_id == _active_filter else Color(0.82, 0.86, 0.92)

func _structured_entries_for_render():
	var entries = _game_state.get("structured_history", [])
	if entries is Array and not entries.is_empty():
		return entries
	var event_entries = VW.EventLog.get_structured_history()
	if not event_entries.is_empty():
		return event_entries
	var plain_lines = _game_state.get("history", [])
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

func _matches_filter(entry):
	if _active_filter == "all":
		return true
	var mode = str(entry.get("control_mode", ""))
	if _active_filter == "automa":
		return mode == "automa_frida" or mode == "automa_robots"
	if _active_filter == "mine":
		if _viewer_seat >= 0:
			return int(entry.get("seat_index", -1)) == _viewer_seat
		return mode == "local" or mode == "remote"
	return true

func _mode_badge_text(control_mode):
	if control_mode == "automa_frida":
		return " [Frida]"
	if control_mode == "automa_robots":
		return " [Robot]"
	if control_mode == "system":
		return " [System]"
	return ""

func _render_log_entries():
	if _log_container == null:
		return
	for child in _log_container.get_children():
		child.queue_free()

	var all_entries = _structured_entries_for_render()
	var filtered = []
	for idx in range(all_entries.size()):
		var entry = all_entries[idx]
		if entry is Dictionary and _matches_filter(entry):
			filtered.append({ entry = entry, seq = int(entry.get("action_seq", idx + 1)) })

	if filtered.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No matching actions recorded yet."
		empty_label.add_theme_color_override("font_color", Color(0.68, 0.73, 0.80))
		_log_container.add_child(empty_label)
		return

	var visible_entries = filtered.slice(max(0, filtered.size() - 40), filtered.size())
	var last_group_key = ""
	for rev_idx in range(visible_entries.size() - 1, -1, -1):
		var item = visible_entries[rev_idx]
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
			_log_container.add_child(group_label)

		var row_box = VBoxContainer.new()
		row_box.add_theme_constant_override("separation", 2)
		_log_container.add_child(row_box)

		var headline = HBoxContainer.new()
		headline.add_theme_constant_override("separation", 8)
		row_box.add_child(headline)

		var badge_holder = CenterContainer.new()
		badge_holder.custom_minimum_size = Vector2(14, 18)
		headline.add_child(badge_holder)

		var badge = ColorRect.new()
		badge.custom_minimum_size = Vector2(12, 12)
		var actor_color = str(entry.get("actor_color", ""))
		badge.color = VW.Assets.PLAYER_COLORS.get(actor_color, Color(0.55, 0.60, 0.68))
		badge_holder.add_child(badge)

		var mode_tag = _mode_badge_text(str(entry.get("control_mode", "")))
		var summary_label = Label.new()
		summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary_label.text = "#" + str(seq_num) + " - " + str(entry.get("actor_name", "System")) + mode_tag + ": " + str(entry.get("summary", entry.get("entry", "")))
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
