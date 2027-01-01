extends ColorRect

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ActionLogModal = preload("res://script/instance/ui/action_log_modal.gd")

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
var _menu_button = null
var _scroll_container = null
var _main_menu_callback = Callable()
var _include_action_log = true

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
	VW.Chrome.push_focus_scope(modal, modal._previous_focus)
	modal.focus_default_control()
	return modal

static func create_embedded_panel(game_state, viewer_seat = -1, main_menu_callback = Callable(), include_action_log = true):
	var view = new()
	view.name = "System"
	view.color = Color(0.0, 0.0, 0.0, 0.0)
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view._embedded = true
	view._viewer_seat = int(viewer_seat)
	view._main_menu_callback = main_menu_callback
	view._include_action_log = bool(include_action_log)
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

	var title_text = "Rules Reference & Turn Log" if _include_action_log else "Rules Reference"
	if _embedded and _main_menu_callback.is_valid():
		var system_top_row = HBoxContainer.new()
		system_top_row.add_theme_constant_override("separation", 8)
		layout.add_child(system_top_row)

		var title_label = Label.new()
		title_label.text = title_text
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.add_theme_font_size_override("font_size", 22)
		system_top_row.add_child(title_label)

		_menu_button = VW.Chrome.styled_button("Main Menu (Pause)", 14)
		_menu_button.custom_minimum_size = Vector2(160, 36)
		_menu_button.pressed.connect(_main_menu_callback)
		system_top_row.add_child(_menu_button)
	else:
		var title_label = Label.new()
		title_label.text = title_text
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_label.add_theme_font_size_override("font_size", 22)
		layout.add_child(title_label)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(_scroll_container, false, true)
	layout.add_child(_scroll_container)

	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	_scroll_container.add_child(content)

	_rules_label = Label.new()
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_rules_label)
	_refresh_rules_summary()

	if _include_action_log:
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

func focus_default_control():
	if not _embedded and _close_button != null and is_instance_valid(_close_button):
		_close_button.call_deferred("grab_focus")
		return true
	if _embedded and _menu_button != null and is_instance_valid(_menu_button):
		_menu_button.call_deferred("grab_focus")
		return true
	var active_btn = _filter_buttons.get(_active_filter, null)
	if active_btn != null and is_instance_valid(active_btn):
		active_btn.call_deferred("grab_focus")
		return true
	return false

func try_gamepad_scroll_before_nav(_focus_owner, direction):
	if direction.y >= 0.0:
		return false
	if _scroll_container == null or not is_instance_valid(_scroll_container) or _scroll_container.scroll_vertical <= 0:
		return false
	return VW.Chrome.scroll_container_by(_scroll_container, direction)

func try_gamepad_scroll_fallback(_focus_owner, direction):
	if direction.y == 0.0:
		return false
	return VW.Chrome.scroll_container_by(_scroll_container, direction)

func close_modal():
	VW.Chrome.pop_focus_scope(self)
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
		" | Active Regions: " + str(int(info.get("regions", 3))) +
		"\nStep 2 Threshold: " + str(int(info.get("step_two_cities", 7))) + " cities" +
		" | End-Game Threshold: " + str(int(info.get("end_game_cities", 17))) + " cities" +
		"\nCurrent Step " + str(step) + " Refill (Coal / Oil / Garbage / Uranium): " +
		str(int(step_rates[0])) + " / " + str(int(step_rates[1])) + " / " + str(int(step_rates[2])) + " / " + str(int(step_rates[3]))
	)

func _update_filter_styles():
	for filter_id in _filter_buttons.keys():
		var button = _filter_buttons[filter_id]
		if is_instance_valid(button):
			button.modulate = Color(1.0, 0.88, 0.45) if filter_id == _active_filter else Color(0.82, 0.86, 0.92)

func _render_log_entries():
	if not _include_action_log or _log_container == null:
		return
	ActionLogModal.render_log_entries(_log_container, _game_state, _viewer_seat, _active_filter)
