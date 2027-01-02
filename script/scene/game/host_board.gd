extends Control

const HiddenInfoConfirmDialog = preload("res://script/instance/ui/hidden_info_confirm_dialog.gd")
const HostHudHelpers = preload("res://script/instance/ui/host_hud_helpers.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
const PlayerSummaryStrip = preload("res://script/instance/ui/player_summary_strip.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")
const ActionLogModal = preload("res://script/instance/ui/action_log_modal.gd")
const ActionArrowOverlay = preload("res://script/instance/ui/action_arrow_overlay.gd")

static func init_container():
	return Control.new()

var _game_state = null
var _map_definition = null
var _tab_container = null
var _switching_tab_via_shoulder = false
var _map_view = null
var _plant_market_panel = null
var _resource_market_panel = null
var _bureaucracy_panel = null
var _player_strip = null
var _rules_log_tab = null
var _status_bar = null
var _action_log_button = null
var _undo_button = null
var _standings_toggle_button = null
var _end_game_modal = null
var _end_game_modal_hidden = false
var _action_log_modal = null
var _hidden_info_confirm_dialog = null
var _pending_confirm_action = {}
var _pre_confirm_focus_control = null
var _l2_pressed = false
var _stage_label = null
var _turn_label = null
var _turn_order_houses_row = null
var _turn_order_house_nodes = {}
var _turn_order_house_icons = {}
var _status_row = null
var _outage_banner_label = null
var _action_arrow_overlay = null
var _last_action_seq = 0
var _automa_pending = false
var _automa_generation = 0
var _last_phase = -1
var _last_step = -1
var _last_turn_seat = -1
var _last_turn_order_snapshot = []

func _ready():
	VW.Database.ensure_loaded()
	_game_state = VW.GameLibrary.active_game
	if _game_state == null:
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
		return
	VW.Audio.set_client_mode(false)
	VW.Audio.play_map_music(_game_state.get("map_id", ""))
	_map_definition = VW.Database.get_map(_game_state.map_id)
	_last_phase = int(_game_state.get("phase", 1))
	_last_step = int(_game_state.get("step", 1))
	_last_turn_seat = _active_seat()
	_build_gui()
	VW.Network.seat_registry.configure_seats(_game_state.get("players", []))
	if VW.Network.mode != VW.Network.Mode.HOST:
		VW.Network.start_host(VW.Network.DEFAULT_PORT, str(_game_state.get("title", "Watt Web Match")))
	VW.Network.set_action_validator(_validate_and_apply_network_action)
	VW.Network.set_state_provider(_provide_network_state)
	VW.Network.peer_connected_to_host.connect(_on_peer_connected)
	VW.Network.peer_disconnected_from_host.connect(_on_peer_disconnected)
	VW.Network.seat_roster_changed.connect(_on_seat_roster_changed)
	_refresh_all()
	VW.Network.broadcast_state()

func _exit_tree():
	if VW.Network.peer_connected_to_host.is_connected(_on_peer_connected):
		VW.Network.peer_connected_to_host.disconnect(_on_peer_connected)
	if VW.Network.peer_disconnected_from_host.is_connected(_on_peer_disconnected):
		VW.Network.peer_disconnected_from_host.disconnect(_on_peer_disconnected)
	if VW.Network.seat_roster_changed.is_connected(_on_seat_roster_changed):
		VW.Network.seat_roster_changed.disconnect(_on_seat_roster_changed)
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	_clear_end_game_standings_ui()

func _build_gui():
	VW.Chrome.add_backdrop(self)
	var root_margin = MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 12)
	root_margin.add_theme_constant_override("margin_right", 12)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(root_margin)

	var root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 8)
	root_margin.add_child(root_box)

	_status_bar = VW.Chrome.panel_container(Vector2(0, 48), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.9))
	root_box.add_child(_status_bar)

	_status_row = BoxContainer.new()
	_status_row.add_theme_constant_override("separation", 10)
	_status_bar.add_child(_status_row)

	_action_log_button = VW.Chrome.styled_button("Action Log", 13)
	_action_log_button.custom_minimum_size = Vector2(132, 34)
	VW.Chrome.bind_trigger_hotkey_label(_action_log_button, "Action Log", "left")
	_action_log_button.pressed.connect(_toggle_action_log_modal)
	_status_row.add_child(_action_log_button)

	_undo_button = VW.Chrome.styled_button("Undo", 13)
	_undo_button.custom_minimum_size = Vector2(118, 34)
	VW.Chrome.bind_action_hotkey_label(_undo_button, "Undo", "undo_action")
	_undo_button.pressed.connect(_request_local_undo)
	_status_row.add_child(_undo_button)

	_standings_toggle_button = VW.Chrome.styled_button("Show Standings", 13)
	_standings_toggle_button.name = "StandingsToggleButton"
	_standings_toggle_button.custom_minimum_size = Vector2(148, 34)
	_standings_toggle_button.visible = false
	_standings_toggle_button.pressed.connect(_toggle_end_game_standings)
	_status_row.add_child(_standings_toggle_button)

	_turn_label = Label.new()
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_turn_label.clip_text = true
	_turn_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_turn_label.add_theme_font_size_override("font_size", 16)
	_status_row.add_child(_turn_label)

	_turn_order_houses_row = HBoxContainer.new()
	_turn_order_houses_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_order_houses_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_turn_order_houses_row.add_theme_constant_override("separation", 6)
	_status_row.add_child(_turn_order_houses_row)

	_stage_label = Label.new()
	_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stage_label.clip_text = true
	_stage_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stage_label.add_theme_font_size_override("font_size", 16)
	_stage_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	_status_row.add_child(_stage_label)

	_outage_banner_label = Label.new()
	_outage_banner_label.name = "outage_banner_label"
	_outage_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outage_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outage_banner_label.add_theme_font_size_override("font_size", 15)
	_outage_banner_label.visible = false
	root_box.add_child(_outage_banner_label)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.add_theme_font_size_override("font_size", 16)
	var tab_bar = _tab_container.get_tab_bar()
	tab_bar.add_theme_stylebox_override("tab_focus", StyleBoxEmpty.new())
	root_box.add_child(_tab_container)

	_map_view = MapBoardView.new()
	_map_view.name = "Map"
	_map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_view.purchase_cities_requested.connect(_on_cities_purchase_requested)
	_map_view.pass_phase_requested.connect(_on_phase_action_pressed)
	_tab_container.add_child(_map_view)

	_plant_market_panel = PlantMarketPanel.new()
	_plant_market_panel.name = "Plant Market"
	_plant_market_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plant_market_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_plant_market_panel.plant_nominated.connect(_on_plant_nominated)
	_plant_market_panel.bid_placed.connect(_on_bid_placed)
	_plant_market_panel.auction_passed.connect(_on_auction_passed)
	_plant_market_panel.plant_replacement_selected.connect(_on_plant_replacement_selected)
	_plant_market_panel.pass_phase_requested.connect(_on_phase_action_pressed)
	_tab_container.add_child(_plant_market_panel)

	_resource_market_panel = ResourceMarketPanel.new()
	_resource_market_panel.name = "Resource Market"
	_resource_market_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resource_market_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_resource_market_panel.purchase_requested.connect(_on_resource_purchase_requested)
	_resource_market_panel.pass_requested.connect(_on_resource_pass_requested)
	_tab_container.add_child(_resource_market_panel)

	_bureaucracy_panel = BureaucracyPanel.new()
	_bureaucracy_panel.name = "Bureaucracy"
	_bureaucracy_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bureaucracy_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bureaucracy_panel.power_plants_requested.connect(_on_power_plants_requested)
	_bureaucracy_panel.move_resource_requested.connect(_on_move_resource_requested)
	_bureaucracy_panel.sell_uranium_requested.connect(_on_sell_uranium_requested)
	_bureaucracy_panel.pass_requested.connect(_on_bureaucracy_pass_requested)
	_tab_container.add_child(_bureaucracy_panel)

	_player_strip = PlayerSummaryStrip.new()
	_player_strip.name = "Players"
	_player_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.add_child(_player_strip)

	_rules_log_tab = RulesReferenceModal.create_embedded_panel(_game_state, _active_seat(), _on_return_to_menu, false)
	_tab_container.add_child(_rules_log_tab)
	_tab_container.tab_changed.connect(_on_tab_changed)

	_action_log_modal = ActionLogModal.new()
	_action_log_modal.visible = false
	_action_log_modal.closed.connect(_on_action_log_modal_closed)
	add_child(_action_log_modal)

	_action_arrow_overlay = ActionArrowOverlay.new()
	add_child(_action_arrow_overlay)

	_select_tab_for_phase(int(_game_state.get("phase", 2)))
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_tab_container.get_tab_bar().call_deferred("grab_focus")

func _update_responsive_layout():
	if _status_row == null or not is_instance_valid(_status_row):
		return
	var is_portrait = VW.is_portrait()
	_status_row.vertical = is_portrait
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_portrait else HORIZONTAL_ALIGNMENT_LEFT
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_portrait else HORIZONTAL_ALIGNMENT_RIGHT
	_update_action_log_modal_bounds()
	if _action_arrow_overlay != null and is_instance_valid(_action_arrow_overlay):
		_action_arrow_overlay.queue_redraw()

func _update_action_log_modal_bounds():
	if _action_log_modal == null or not is_instance_valid(_action_log_modal):
		return
	if _status_bar == null or not is_instance_valid(_status_bar):
		return
	var header_bottom = _status_bar.get_global_rect().end.y - get_global_rect().position.y
	if header_bottom <= 0.0:
		header_bottom = _status_bar.position.y + _status_bar.size.y
	var board_size = get_rect().size
	_action_log_modal.position = Vector2(0.0, header_bottom)
	_action_log_modal.size = Vector2(board_size.x, max(0.0, board_size.y - header_bottom))

func _toggle_action_log_modal():
	if _action_log_modal == null or not is_instance_valid(_action_log_modal):
		return
	if _action_log_modal.visible:
		_action_log_modal.close_modal()
		return
	_update_action_log_modal_bounds()
	_action_log_modal.open_modal(_game_state, _active_seat())
	call_deferred("_update_action_log_modal_bounds")

func _on_action_log_modal_closed():
	pass

func _unhandled_input(event):
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_LEFT:
		if event.axis_value >= 0.5:
			if not _l2_pressed:
				_l2_pressed = true
				var action_log_visible = _action_log_modal != null and is_instance_valid(_action_log_modal) and _action_log_modal.visible
				if action_log_visible or VW.Chrome.is_control_in_active_scope(self):
					_toggle_action_log_modal()
					get_viewport().set_input_as_handled()
		elif event.axis_value < 0.35:
			_l2_pressed = false
		return
	if not VW.Chrome.is_control_in_active_scope(self):
		return
	if _tab_container == null:
		return
	var tab_count = _tab_container.get_tab_count()
	if tab_count <= 0:
		return
	if event.is_action_pressed("next_panel"):
		_switching_tab_via_shoulder = true
		_tab_container.current_tab = (_tab_container.current_tab + 1) % tab_count
		_switching_tab_via_shoulder = false
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("previous_panel"):
		_switching_tab_via_shoulder = true
		_tab_container.current_tab = (_tab_container.current_tab - 1 + tab_count) % tab_count
		_switching_tab_via_shoulder = false
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode == KEY_ESCAPE and event.is_action_pressed("ui_cancel") and not event.is_echo():
		var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		var tab_bar = _tab_container.get_tab_bar()
		if focus_owner != null and is_instance_valid(focus_owner) and focus_owner != tab_bar and _tab_container.is_ancestor_of(focus_owner):
			tab_bar.grab_focus()
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("undo_action") and not event.is_echo():
		if VW.Chrome.is_text_input_focused():
			return
		if _action_log_modal != null and is_instance_valid(_action_log_modal) and _action_log_modal.visible:
			return
		if _is_hidden_info_dialog_open():
			return
		_request_local_undo()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pass_action") and not event.is_echo():
		if VW.Chrome.is_text_input_focused():
			return
		var phase = int(_game_state.get("phase", 1))
		if phase == 2:
			if bool(_game_state.get("auction", {}).get("active", false)):
				_on_auction_passed()
			elif int(_game_state.get("round_number", 1)) > 1:
				_on_phase_action_pressed()
			get_viewport().set_input_as_handled()
		elif phase == 3:
			_on_resource_pass_requested()
			get_viewport().set_input_as_handled()
		elif phase == 4:
			_on_phase_action_pressed()
			get_viewport().set_input_as_handled()
		elif phase == 5:
			_on_bureaucracy_pass_requested()
			get_viewport().set_input_as_handled()

func _refresh_all():
	var current_step = int(_game_state.get("step", 1))
	var current_phase = int(_game_state.get("phase", 1))
	var current_seat = _active_seat()
	var transition_played = false
	var step_just_changed = _last_step >= 0 and current_step != _last_step
	var phase_just_changed = _last_phase >= 0 and current_phase != _last_phase
	var turn_just_changed = _last_turn_seat >= 0 and current_seat != _last_turn_seat
	var viewport = get_viewport()
	var pre_refresh_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var active_tab_before = _tab_container.get_current_tab_control() if _tab_container != null and is_instance_valid(_tab_container) else null
	var had_focus_in_active_tab = pre_refresh_focus != null and is_instance_valid(pre_refresh_focus) and active_tab_before != null and (active_tab_before == pre_refresh_focus or active_tab_before.is_ancestor_of(pre_refresh_focus))
	if current_step != _last_step:
		_last_step = current_step
		VW.Audio.play_sound_effect("step_transition")
		transition_played = true
	if current_phase != _last_phase:
		_last_phase = current_phase
		if not transition_played:
			VW.Audio.play_sound_effect("phase_change")
			transition_played = true
		var transition_delay = VW.Settings.action_transition_delay_seconds() if VW.Settings != null else 1.2
		if phase_just_changed and transition_delay > 0.0 and is_inside_tree():
			var target_phase = current_phase
			var tab_timer = get_tree().create_timer(transition_delay)
			tab_timer.timeout.connect(func():
				if is_inside_tree() and int(_game_state.get("phase", 1)) == target_phase:
					_select_tab_for_phase(target_phase)
			)
		else:
			_select_tab_for_phase(current_phase)
	if step_just_changed:
		VisualFeedbackHelpers.pulse_control(_stage_label, Vector2(1.06, 1.06), Color(1.0, 0.85, 0.45, 1.0), 0.55)
	elif phase_just_changed:
		VisualFeedbackHelpers.pulse_control(_stage_label, Vector2(1.05, 1.05), Color(0.75, 0.95, 1.0, 1.0), 0.5)
	if current_seat != _last_turn_seat:
		_last_turn_seat = current_seat
		if not transition_played and current_seat >= 0:
			var players = _game_state.get("players", [])
			if current_seat < players.size() and _is_human_player(players[current_seat]):
				VW.Audio.play_sound_effect("turn_alert")
	_map_view.set_state(_map_definition, _game_state)
	_plant_market_panel.set_state(_game_state)
	_resource_market_panel.set_state(_map_definition,_game_state)
	_bureaucracy_panel.set_state(_game_state)
	_player_strip.set_state(_game_state)
	if _rules_log_tab != null and is_instance_valid(_rules_log_tab):
		_rules_log_tab.set_state(_game_state, current_seat)
	if _action_log_modal != null and is_instance_valid(_action_log_modal):
		_action_log_modal.set_state(_game_state, current_seat)
	_update_turn_banner_and_controls()
	_update_outage_banner()
	_update_action_feed_and_toast()
	if bool(_game_state.get("finished", false)):
		_sync_end_game_standings_ui()
		return
	_clear_end_game_standings_ui()
	_restore_focus_after_refresh(turn_just_changed or phase_just_changed, had_focus_in_active_tab)
	_schedule_next_automa_step_if_needed()

func _sync_end_game_standings_ui():
	if _standings_toggle_button != null and is_instance_valid(_standings_toggle_button):
		_standings_toggle_button.visible = true
	if _end_game_modal == null or not is_instance_valid(_end_game_modal):
		_end_game_modal = PlayerSummaryStrip.show_end_game_modal(self, _game_state, _toggle_end_game_standings)
		_end_game_modal_hidden = false
	_update_standings_toggle_button()

func _clear_end_game_standings_ui():
	if _standings_toggle_button != null and is_instance_valid(_standings_toggle_button):
		_standings_toggle_button.visible = false
	if _end_game_modal != null and is_instance_valid(_end_game_modal):
		if _end_game_modal.visible:
			VW.Chrome.pop_focus_scope(_end_game_modal)
		_end_game_modal.queue_free()
	_end_game_modal = null
	_end_game_modal_hidden = false

func _update_standings_toggle_button():
	if _standings_toggle_button == null or not is_instance_valid(_standings_toggle_button):
		return
	var is_modal_visible = _end_game_modal != null and is_instance_valid(_end_game_modal) and _end_game_modal.visible
	_standings_toggle_button.text = "Hide Standings" if is_modal_visible else "Show Standings"

func _toggle_end_game_standings():
	if _game_state == null or not bool(_game_state.get("finished", false)):
		return
	if _end_game_modal == null or not is_instance_valid(_end_game_modal):
		_end_game_modal = PlayerSummaryStrip.show_end_game_modal(self, _game_state, _toggle_end_game_standings)
		_end_game_modal_hidden = false
		_update_standings_toggle_button()
		return
	if _end_game_modal.visible:
		_end_game_modal.visible = false
		_end_game_modal_hidden = true
		VW.Chrome.pop_focus_scope(_end_game_modal)
		_update_standings_toggle_button()
		if _standings_toggle_button != null and is_instance_valid(_standings_toggle_button):
			_standings_toggle_button.call_deferred("grab_focus")
	else:
		var viewport = get_viewport()
		var previous_focus = viewport.gui_get_focus_owner() if viewport != null else null
		_end_game_modal.visible = true
		_end_game_modal_hidden = false
		VW.Chrome.push_focus_scope(_end_game_modal, previous_focus)
		_update_standings_toggle_button()
		var hide_button = _end_game_modal.get_meta("hide_button", null)
		if hide_button != null and is_instance_valid(hide_button):
			hide_button.call_deferred("grab_focus")

func _can_restore_host_focus():
	if not is_inside_tree() or _game_state == null or bool(_game_state.get("finished", false)):
		return false
	if _tab_container == null or not is_instance_valid(_tab_container):
		return false
	if _action_log_modal != null and is_instance_valid(_action_log_modal) and _action_log_modal.visible:
		return false
	if _is_hidden_info_dialog_open():
		return false
	var focus_manager = VW.Chrome.get_focus_manager() if VW.Chrome != null else null
	if focus_manager != null:
		var active_scope = focus_manager.get_active_scope()
		if active_scope != get_viewport() and active_scope != self:
			return false
	return true

func _restore_focus_after_refresh(progression_changed, had_focus_in_active_tab):
	if not _can_restore_host_focus():
		return
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var current_focus_valid = VW.Chrome.is_control_focusable(current_focus)
	if not current_focus_valid or (progression_changed and (had_focus_in_active_tab or current_focus == null)):
		var active_tab = _tab_container.get_current_tab_control()
		var tab_bar = _tab_container.get_tab_bar()
		var focus_manager = VW.Chrome.get_focus_manager() if VW.Chrome != null else null
		if focus_manager != null:
			focus_manager.restore_focus_in_container(active_tab, tab_bar)
		else:
			VW.Chrome.ensure_valid_focus(active_tab, tab_bar)
		call_deferred("_ensure_post_refresh_focus")

func _ensure_post_refresh_focus():
	if not _can_restore_host_focus():
		return
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	if VW.Chrome.is_control_focusable(current_focus):
		return
	var active_tab = _tab_container.get_current_tab_control()
	var tab_bar = _tab_container.get_tab_bar()
	var focus_manager = VW.Chrome.get_focus_manager() if VW.Chrome != null else null
	if focus_manager != null:
		focus_manager.restore_focus_in_container(active_tab, tab_bar)
	else:
		VW.Chrome.ensure_valid_focus(active_tab, tab_bar)

func _schedule_next_automa_step_if_needed():
	if _automa_pending or bool(_game_state.get("finished", false)):
		return
	var seat = _active_seat()
	var players = _game_state.get("players", [])
	if seat < 0 or seat >= players.size():
		return
	var mode = str(players[seat].get("control_mode", "local"))
	if mode != "automa_frida" and mode != "automa_robots":
		return
	_automa_pending = true
	var scheduled_generation = _automa_generation
	var base_delay = VW.Settings.action_transition_delay_seconds() if VW.Settings != null else 1.2
	var timer = get_tree().create_timer(max(0.55, base_delay * 0.75))
	timer.timeout.connect(_on_automa_step_timeout.bind(scheduled_generation))

func _cancel_pending_automa_timer():
	_automa_pending = false
	_automa_generation += 1

func _on_automa_step_timeout(scheduled_generation = -1):
	if scheduled_generation != -1 and scheduled_generation != _automa_generation:
		return
	_automa_pending = false
	if not is_inside_tree() or _game_state == null or bool(_game_state.get("finished", false)):
		return
	if AutomaController.take_turn_if_automa(_game_state):
		VW.GameLibrary.save_active_game(true)
		VW.Network.broadcast_state()
		_refresh_all()

func _update_action_feed_and_toast():
	HostHudHelpers.update_action_feed_and_toast(self)

func _get_turn_order_icon_local_rect(seat_index):
	if _action_arrow_overlay == null or not is_instance_valid(_action_arrow_overlay):
		return Rect2()
	var icon_node = _turn_order_house_icons.get(int(seat_index), null)
	if icon_node == null or not is_instance_valid(icon_node) or not icon_node.is_inside_tree():
		icon_node = _turn_order_house_nodes.get(int(seat_index), null)
	if icon_node == null or not is_instance_valid(icon_node) or not icon_node.is_inside_tree():
		return Rect2()
	var overlay_inverse = _action_arrow_overlay.get_global_transform().affine_inverse()
	return overlay_inverse * icon_node.get_global_rect()

func _get_action_source_local_rect(seat_index = -1):
	if _action_arrow_overlay == null or not is_instance_valid(_action_arrow_overlay):
		return Rect2()
	if _tab_container == null or not is_instance_valid(_tab_container):
		return Rect2()
	var tab_bar = _tab_container.get_tab_bar()
	if tab_bar == null:
		return Rect2()
	var overlay_inverse = _action_arrow_overlay.get_global_transform().affine_inverse()
	var tab_bar_local = overlay_inverse * tab_bar.get_global_rect()
	var header_height = max(36.0, tab_bar_local.size.y)
	var source_width = 68.0
	var target_rect = _get_turn_order_icon_local_rect(seat_index) if int(seat_index) >= 0 else Rect2()
	var source_center_x = target_rect.get_center().x
	if target_rect.size.x <= 0.0:
		var container_local = overlay_inverse * _tab_container.get_global_rect()
		source_center_x = container_local.position.x + container_local.size.x - 50.0
	var overlay_width = _action_arrow_overlay.size.x
	if overlay_width > source_width:
		source_center_x = clamp(source_center_x, source_width * 0.5, overlay_width - source_width * 0.5)
	return Rect2(Vector2(source_center_x - source_width * 0.5, tab_bar_local.position.y), Vector2(source_width, header_height))

func _update_active_turn_indicator(active_seat):
	if _action_arrow_overlay == null or not is_instance_valid(_action_arrow_overlay):
		return
	var players = _game_state.get("players", []) if _game_state != null else []
	if _game_state == null or bool(_game_state.get("finished", false)) or active_seat < 0 or active_seat >= players.size():
		_action_arrow_overlay.clear_active_turn_indicator()
		return
	var active_color = str(players[active_seat].get("color", ""))
	var target_provider = Callable(self, "_get_turn_order_icon_local_rect").bind(int(active_seat))
	_action_arrow_overlay.set_active_turn_indicator(int(active_seat), active_color, target_provider, _get_turn_order_icon_local_rect(int(active_seat)))

func _deferred_show_action_arrow(tab_index, seat_index, player_color, item_texture, item_size):
	if not is_inside_tree() or _action_arrow_overlay == null or not is_instance_valid(_action_arrow_overlay):
		return
	if _tab_container == null or not is_instance_valid(_tab_container):
		return
	var tab_bar = _tab_container.get_tab_bar()
	if tab_bar == null or tab_index < 0 or tab_index >= tab_bar.tab_count:
		return
	var target_provider = Callable(self, "_get_turn_order_icon_local_rect").bind(int(seat_index))
	var source_provider = Callable(self, "_get_action_source_local_rect").bind(int(seat_index))
	var source_rect = source_provider.call()
	var target_rect = target_provider.call()
	if target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
		return
	_action_arrow_overlay.show_action_arrow(source_rect, target_rect, player_color, item_texture, item_size, target_provider, source_provider)

func _select_tab_for_phase(phase):
	if _tab_container == null:
		return
	if phase == 2:
		_tab_container.current_tab = 1
	elif phase == 3:
		_tab_container.current_tab = 2
	elif phase == 4:
		_tab_container.current_tab = 0
	elif phase == 5:
		_tab_container.current_tab = 3

func _phase_title(phase):
	match phase:
		1:
			return "Determine Player Order"
		2:
			return "Auction Power Plants"
		3:
			return "Buy Resources"
		4:
			return "Build Cities"
		5:
			return "Bureaucracy"
		_:
			return "Game Over"

func _is_human_player(player):
	if player == null:
		return false
	var control_mode = str(player.get("control_mode", "local"))
	return control_mode != "automa_frida" and control_mode != "automa_robots"

func _seat_role_label(seat_index, active_player):
	var control_mode = str(active_player.get("control_mode", "local"))
	if control_mode == "automa_frida" or control_mode == "automa_robots":
		return "Automa"
	var seat_entry = VW.Network.seat_registry.get_seat(seat_index)
	if seat_entry != null:
		if int(seat_entry.get("peer_id", 0)) != 0 and bool(seat_entry.get("connected", false)):
			return "Guest Connected - Host Control Available"
		if str(seat_entry.get("control_mode", control_mode)) == "remote":
			return "Guest Offline - Host Control"
	if control_mode == "remote":
		return "Guest Offline - Host Control"
	return "Local"

func _update_turn_banner_and_controls():
	var round_num = int(_game_state.get("round_number", 1))
	var step_num = int(_game_state.get("step", 1))
	var phase = int(_game_state.get("phase", 1))
	var auction_active = bool(_game_state.get("auction", {}).get("active", false))
	var seat = _active_seat()
	var players = _game_state.get("players", [])
	var active_player = players[seat] if seat >= 0 and seat < players.size() else null
	var is_human = _is_human_player(active_player)

	var count_info = GameEngine._player_count_info(_map_definition, players.size(), str(_game_state.get("ruleset", "original")))
	var step_two_cities = int(count_info.get("step_two_cities", 7))
	var end_game_cities = GameEngine.end_game_city_threshold(_game_state, _map_definition)
	var recharged_status = RechargedRules.status_summary(_game_state)
	var swapped_phase_note = " | Swapped Phase 1/2" if _map_definition != null and bool(_map_definition.rule_overrides.get("swap_turn_order_and_auction_phases", false)) else ""
	var step_two_note = " | Step 2: " + str(step_two_cities)
	if _map_definition != null and typeof(_map_definition.rule_overrides) == TYPE_DICTIONARY and bool(_map_definition.rule_overrides.get("step_two_on_first_step_three_draw", false)):
		step_two_note = " | Step 2: 1st Step 3 card draw"
	_stage_label.text = (
		"Round " + str(round_num) +
		" | Step " + str(step_num) +
		" | Phase " + str(phase) + ": " + _phase_title(phase) +
		swapped_phase_note +
		step_two_note +
		" | End: " + str(end_game_cities) +
		(" | " + recharged_status if recharged_status != "" else "")
	)
	_refresh_undo_button()

	if active_player == null:
		_turn_label.text = "Match Complete"
		_update_active_turn_indicator(-1)
		return

	var money_tag = (" [" + str(int(active_player.get("elektro", 0))) + " elektro]") if str(active_player.get("control_mode", "")) != "automa_frida" else ""
	var player_label = str(active_player.player_name) + money_tag + " (" + _seat_role_label(seat, active_player) + ")"
	var instruction = ""
	if not is_human:
		instruction = "Automa taking turn..."
	elif phase == 2:
		if auction_active:
			instruction = "Bid or Pass on Plant #" + str(_game_state.auction.plant_number)
		elif round_num == 1:
			instruction = "Select a plant in Actual Market (Round 1 mandatory buy)"
		else:
			instruction = "Select a plant in Actual Market or Pass Phase 2"
	elif phase == 3:
		instruction = "Buy resources or pass Phase 3"
	elif phase == 4:
		instruction = "Click a green city on map or finish Phase 4"
	elif phase == 5:
		if bool(_game_state.get("uranium_sales_active", false)):
			instruction = "Sell or hold Uranium (Phase 5 Uranium Sales sub-phase)"
		else:
			instruction = "Select plants to power or pass Phase 5"

	_turn_label.text = "Turn: " + player_label + " - " + instruction
	_refresh_turn_order_houses(phase, seat)

func _update_outage_banner():
	if _outage_banner_label == null or not is_instance_valid(_outage_banner_label):
		return
	if _game_state == null or _map_definition == null or not IndiaRules.grid_outage_enabled_for_overrides(_map_definition.rule_overrides):
		_outage_banner_label.visible = false
		return
	var phase = int(_game_state.get("phase", 1))
	var players = _game_state.get("players", [])
	var outage_threshold = IndiaRules.outage_threshold(players.size())
	var new_cities_built = int(_game_state.get("round_new_cities_built", 0))
	var outage_active = bool(_game_state.get("grid_outage_active", false))
	if phase == 4:
		if new_cities_built > outage_threshold:
			_outage_banner_label.text = "GRID OVERLOAD WARNING: " + str(new_cities_built) + " new cities built > " + str(outage_threshold) + " (2 x " + str(players.size()) + " players); Grid Power Outage will trigger in Phase 5 (all lose 3E per connected city)"
			_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
		else:
			_outage_banner_label.text = "India Grid Monitor: " + str(new_cities_built) + " / " + str(outage_threshold) + " new cities built this Phase 4 (outage triggers above " + str(outage_threshold) + ")"
			_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
		_outage_banner_label.visible = true
	elif phase == 5 and outage_active:
		_outage_banner_label.text = "GRID POWER OUTAGE: all players lose 3E per connected city from their Phase 5 payout"
		_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
		_outage_banner_label.visible = true
	else:
		_outage_banner_label.visible = false

func _refresh_turn_order_houses(phase, active_seat):
	if _turn_order_houses_row == null:
		return
	_turn_order_house_nodes.clear()
	_turn_order_house_icons.clear()
	for child in _turn_order_houses_row.get_children():
		_turn_order_houses_row.remove_child(child)
		child.queue_free()
	var turn_order = _game_state.get("turn_order", []).duplicate()
	if phase == 3 or phase == 4:
		turn_order.reverse()
	var order_changed = not _last_turn_order_snapshot.is_empty() and _last_turn_order_snapshot != turn_order
	_last_turn_order_snapshot = turn_order.duplicate()
	var players = _game_state.get("players", [])
	for seat_index in turn_order:
		var seat_int = int(seat_index)
		if seat_int < 0 or seat_int >= players.size():
			continue
		var player = players[seat_int]
		var badge_box = HBoxContainer.new()
		badge_box.add_theme_constant_override("separation", 3)
		badge_box.modulate = Color(1, 1, 1, 1.0) if seat_int == active_seat else Color(0.85, 0.85, 0.85, 0.72)

		var house_rect = TextureRect.new()
		house_rect.texture = VW.Assets.get_house_texture(player.color)
		house_rect.custom_minimum_size = Vector2(28, 28) if seat_int == active_seat else Vector2(22, 22)
		house_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		house_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		house_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge_box.add_child(house_rect)
		VisualFeedbackHelpers.add_auto_pass_badge(house_rect, player, _game_state)

		var count_label = Label.new()
		count_label.text = str(GameEngine.player_city_count(player))
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 14 if seat_int == active_seat else 12)
		count_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.78) if seat_int == active_seat else Color(0.84, 0.88, 0.94))
		badge_box.add_child(count_label)

		_turn_order_houses_row.add_child(badge_box)
		_turn_order_house_nodes[seat_int] = badge_box
		_turn_order_house_icons[seat_int] = house_rect
	if order_changed:
		VisualFeedbackHelpers.pulse_control(_turn_order_houses_row, Vector2(1.08, 1.08), Color(1.0, 0.94, 0.65, 1.0), 0.5)
	_update_active_turn_indicator(active_seat)

func _active_seat():
	return GameEngine.active_seat(_game_state)

func _refresh_undo_button():
	if _undo_button == null or not is_instance_valid(_undo_button):
		return
	var undo_info = UndoManager.top_undo_info(_game_state)
	var can_undo = bool(undo_info.get("available", false))
	_undo_button.disabled = not can_undo
	_undo_button.focus_mode = Control.FOCUS_NONE if _undo_button.disabled else Control.FOCUS_ALL
	if can_undo:
		var summary_text = str(undo_info.get("summary", ""))
		_undo_button.tooltip_text = ("Undo: " + summary_text) if summary_text != "" else "Undo last action"
	else:
		_undo_button.tooltip_text = "Undo locked (hidden info revealed)"

func _is_hidden_info_dialog_open():
	return _hidden_info_confirm_dialog != null and is_instance_valid(_hidden_info_confirm_dialog) and _hidden_info_confirm_dialog.visible

func _clear_pending_hidden_info_confirm():
	_pending_confirm_action = {}
	_pre_confirm_focus_control = null
	if _hidden_info_confirm_dialog != null and is_instance_valid(_hidden_info_confirm_dialog):
		_hidden_info_confirm_dialog.hide()

func _ensure_hidden_info_confirm_dialog():
	if _hidden_info_confirm_dialog != null and is_instance_valid(_hidden_info_confirm_dialog):
		return _hidden_info_confirm_dialog
	var dialog = HiddenInfoConfirmDialog.new()
	dialog.title = "Confirm Hidden Information Reveal"
	dialog.confirmed.connect(_on_hidden_info_confirmed)
	dialog.canceled.connect(_on_hidden_info_canceled)
	add_child(dialog)
	_hidden_info_confirm_dialog = dialog
	return dialog

func _open_hidden_info_confirmation_dialog(seat_index, action_name, parameters, result):
	if _is_hidden_info_dialog_open():
		return
	_cancel_pending_automa_timer()
	_pre_confirm_focus_control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	_pending_confirm_action = {
		seat_index = int(seat_index),
		action_name = str(action_name),
		parameters = parameters.duplicate(true),
		action_seq = int(_game_state.get("action_seq", 0))
	}
	var dialog = _ensure_hidden_info_confirm_dialog()
	dialog.show_confirmation(result, result.get("message", ""), "This action will reveal new hidden information and lock undo for previous actions. Apply this action?")

func _restore_focus_after_confirm_dialog():
	var focus_target = _pre_confirm_focus_control
	_pre_confirm_focus_control = null
	if focus_target != null and is_instance_valid(focus_target) and focus_target.is_inside_tree() and focus_target.is_visible_in_tree():
		focus_target.call_deferred("grab_focus")
	elif _tab_container != null and is_instance_valid(_tab_container):
		VW.Chrome.ensure_valid_focus(self, _tab_container.get_tab_bar())

func _on_hidden_info_confirmed():
	var pending = _pending_confirm_action.duplicate(true)
	_pending_confirm_action = {}
	var focus_target = _pre_confirm_focus_control
	_pre_confirm_focus_control = null
	if _game_state == null or pending.is_empty():
		return
	if int(_game_state.get("action_seq", 0)) != int(pending.get("action_seq", -1)):
		return
	var confirmed_action = str(pending.get("action_name", ""))
	if confirmed_action == "":
		return
	var confirmed_parameters = pending.get("parameters", {})
	if typeof(confirmed_parameters) != TYPE_DICTIONARY:
		confirmed_parameters = {}
	confirmed_parameters["confirm_hidden_info"] = true
	_commit_local_action(confirmed_action, confirmed_parameters)
	if focus_target != null and is_instance_valid(focus_target) and focus_target.is_inside_tree() and focus_target.is_visible_in_tree():
		focus_target.call_deferred("grab_focus")

func _on_hidden_info_canceled():
	_pending_confirm_action = {}
	_restore_focus_after_confirm_dialog()

func _request_local_undo():
	if _game_state == null or _is_hidden_info_dialog_open():
		return
	var undo_result = UndoManager.undo_last_action(_game_state, -1)
	if not bool(undo_result.get("accepted", false)):
		VW.Audio.play_sound_effect("action_invalid")
		return
	_cancel_pending_automa_timer()
	VW.GameLibrary.save_active_game(true)
	VW.Network.broadcast_state()
	_apply_undo_ui_sync()

func _apply_undo_ui_sync():
	_clear_pending_hidden_info_confirm()
	VW.Audio.play_sound_effect("ui_click")
	_last_action_seq = int(_game_state.get("action_seq", 0))
	_last_phase = int(_game_state.get("phase", 1))
	_last_step = int(_game_state.get("step", 1))
	_last_turn_seat = _active_seat()
	_select_tab_for_phase(_last_phase)
	if _map_view != null and _map_view.has_method("clear_staged_selection"):
		_map_view.clear_staged_selection()
	if _resource_market_panel != null and _resource_market_panel.has_method("clear_staged_selection"):
		_resource_market_panel.clear_staged_selection()
	if _bureaucracy_panel != null and _bureaucracy_panel.has_method("clear_staged_selection"):
		_bureaucracy_panel.clear_staged_selection()
	_refresh_all()

func _commit_local_action(action_name, parameters = {}):
	var seat = _active_seat()
	var players = _game_state.get("players", [])
	if seat < 0 or seat >= players.size() or not _is_human_player(players[seat]):
		VW.Audio.play_sound_effect("action_invalid")
		return { accepted = false, message = "Waiting for automa turn" }
	var result = GameEngine.submit_player_action(_game_state, seat, action_name, parameters, true)
	if str(result.get("error_code", "")) == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED:
		_open_hidden_info_confirmation_dialog(seat, action_name, parameters, result)
		return result
	if bool(result.get("accepted", false)):
		_cancel_pending_automa_timer()
		VW.GameLibrary.save_active_game(true)
		VW.Network.broadcast_state()
		_refresh_all()
	else:
		VW.Audio.play_sound_effect("action_invalid")
	return result

func _validate_and_apply_network_action(seat_index, action_name, parameters = {}):
	if _game_state == null:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No active match" }
	var normalized_action = str(action_name)
	if normalized_action == NetworkProtocol.ACTION_UNDO:
		var undo_result = UndoManager.undo_last_action(_game_state, int(seat_index))
		if bool(undo_result.get("accepted", false)):
			_cancel_pending_automa_timer()
			VW.GameLibrary.save_active_game(true)
			call_deferred("_apply_undo_ui_sync")
			return { accepted = true, message = str(undo_result.get("message", "Action undone")) }
		return {
			accepted = false,
			error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION,
			message = str(undo_result.get("message", "Nothing to undo"))
		}
	var result = GameEngine.submit_player_action(_game_state, int(seat_index), normalized_action, parameters, true)
	if str(result.get("error_code", "")) == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED:
		return {
			accepted = false,
			error_code = NetworkProtocol.ERROR_CONFIRMATION_REQUIRED,
			message = str(result.get("message", "")),
			details = {
				confirmation_reasons = result.get("confirmation_reasons", []).duplicate(),
				action_name = normalized_action,
				parameters = parameters.duplicate(true)
			}
		}
	if bool(result.get("accepted", false)):
		_cancel_pending_automa_timer()
		call_deferred("_clear_pending_hidden_info_confirm")
		VW.GameLibrary.save_active_game(true)
		call_deferred("_refresh_all")
	return result

func _provide_network_state(seat_index):
	if _game_state == null:
		return {}
	var players = _game_state.get("players", [])
	var seats_roster = VW.Network.seat_registry.to_public_list()
	var public_players = []
	for index in range(players.size()):
		var player = players[index]
		var seat_connected = seats_roster[index].connected if index < seats_roster.size() else true
		public_players.append({
			seat_index = int(player.get("seat_index", index)),
			player_name = str(player.get("player_name", "")),
			color = str(player.get("color", "red")),
			control_mode = str(player.get("control_mode", "local")),
			connected = seat_connected,
			elektro = int(player.get("elektro", 0)),
			auto_pass_round = int(player.get("auto_pass_round", -1)),
			built_cities = player.get("built_cities", []).duplicate(),
			city_score = int(player.get("city_score", 0)),
			plant_count = player.get("plants", []).size(),
			plants = player.get("plants", []).duplicate(),
			plant_resources = player.get("plant_resources", {}).duplicate(true),
			stored_resources = player.get("stored_resources", {}).duplicate(true),
			uranium_mines = player.get("uranium_mines", []).duplicate(),
			round_resource_market = str(player.get("round_resource_market", "")),
			frida_plants = player.get("frida_plants", []).duplicate(true),
			robot_abilities = player.get("robot_abilities", []).duplicate(true)
		})
	var history = _game_state.get("history", [])
	var recent_history = history.slice(max(0, history.size() - 25), history.size())
	var structured_history = _game_state.get("structured_history", [])
	var recent_structured = structured_history.slice(max(0, structured_history.size() - 60), structured_history.size())
	var undo_info = UndoManager.top_undo_info(_game_state)
	var public_state = {
		host_title = str(_game_state.get("title", "Watt Web Match")),
		game_id = str(_game_state.get("game_id", "")),
		map_id = str(_game_state.get("map_id", "germany")),
		ruleset = str(_game_state.get("ruleset", "original")),
		deck_id = str(_game_state.get("deck_id", "base_game")),
		plant_overrides = _game_state.get("plant_overrides", {}).duplicate(true),
		discount_token = _game_state.get("discount_token", { active = false, plant_number = 0 }).duplicate(true),
		usa_coal_storage = int(_game_state.get("usa_coal_storage", 0)),
		uranium_restock_disabled = bool(_game_state.get("uranium_restock_disabled", false)),
		step_two_reserve_plants = _game_state.get("step_two_reserve_plants", []).duplicate(),
		step_three_card_draws = int(_game_state.get("step_three_card_draws", 0)),
		step_two_pending = bool(_game_state.get("step_two_pending", false)),
		step_three_pending = bool(_game_state.get("step_three_pending", false)),
		trust = _game_state.get("trust", {}).duplicate(true),
		round_number = int(_game_state.get("round_number", 1)),
		step = int(_game_state.get("step", 1)),
		phase = int(_game_state.get("phase", 1)),
		phase_three_passed_seats = _game_state.get("phase_three_passed_seats", []).duplicate(),
		round_new_cities_built = int(_game_state.get("round_new_cities_built", 0)),
		grid_outage_active = bool(_game_state.get("grid_outage_active", false)),
		final_round_cash_bureaucracy = bool(_game_state.get("final_round_cash_bureaucracy", false)),
		end_game_triggered = bool(_game_state.get("end_game_triggered", false)),
		uranium_export_market = _game_state.get("uranium_export_market", []).duplicate(),
		uranium_export_price = AustraliaRules.highest_available_export_space(_game_state),
		uranium_sales_active = bool(_game_state.get("uranium_sales_active", false)),
		uranium_sales_pending_seats = _game_state.get("uranium_sales_pending_seats", []).duplicate(),
		co2_tax_activated = bool(_game_state.get("co2_tax_activated", false)),
		active_seat = _active_seat(),
		turn_order = _game_state.get("turn_order", []).duplicate(),
		active_regions = _game_state.get("active_regions", []).duplicate(),
		actual_market = _game_state.get("actual_market", []).duplicate(),
		futures_market = _game_state.get("futures_market", []).duplicate(),
		resource_market = _game_state.get("resource_market", {}).duplicate(true),
		resource_markets = _game_state.get("resource_markets", {}).duplicate(true),
		city_occupancy = _game_state.get("city_occupancy", {}).duplicate(true),
		blocked_cities = _game_state.get("blocked_cities", {}).duplicate(true),
		plant_discard_pile = _game_state.get("plant_discard_pile", []).duplicate(),
		deck_depletion_count = int(_game_state.get("deck_depletion_count", 0)),
		all_market_buyable_next_round = bool(_game_state.get("all_market_buyable_next_round", false)),
		all_market_buyable = bool(_game_state.get("all_market_buyable", false)),
		auction = _game_state.get("auction", {}).duplicate(true),
		pending_plant_replacement = _game_state.get("pending_plant_replacement", { active = false }).duplicate(true),
		frida_surcharge = GameEngine._frida_surcharge_for_human(_game_state),
		market_min_costs = GameEngine.market_minimum_costs(_game_state),
		finished = bool(_game_state.get("finished", false)),
		standings = _game_state.get("standings", []).duplicate(true),
		history = recent_history,
		structured_history = recent_structured,
		action_seq = int(_game_state.get("action_seq", 0)),
		last_action_event = _game_state.get("last_action_event", {}).duplicate(true),
		recent_action_events = _game_state.get("recent_action_events", []).duplicate(true),
		undo_info = undo_info,
		seats = seats_roster,
		players = public_players
	}
	if int(seat_index) < 0 or int(seat_index) >= players.size():
		return { public_state = public_state }
	var target_player = players[int(seat_index)]
	var seat_can_undo = UndoManager.can_undo(_game_state, int(seat_index))
	var private_state = {
		seat_index = int(seat_index),
		player_name = str(target_player.get("player_name", "")),
		color = str(target_player.get("color", "red")),
		control_mode = str(target_player.get("control_mode", "local")),
		elektro = int(target_player.get("elektro", 0)),
		plants = target_player.get("plants", []).duplicate(),
		plant_resources = target_player.get("plant_resources", {}).duplicate(true),
		stored_resources = target_player.get("stored_resources", {}).duplicate(true),
		built_cities = target_player.get("built_cities", []).duplicate(),
		uranium_mines = target_player.get("uranium_mines", []).duplicate(),
		round_resource_market = str(target_player.get("round_resource_market", "")),
		can_undo = seat_can_undo,
		undo_summary = str(undo_info.get("summary", "")) if seat_can_undo else "",
		legal_actions = _legal_actions_for_seat(int(seat_index))
	}
	return {
		public_state = public_state,
		private_state = private_state
	}

func _legal_actions_for_seat(seat_index):
	if _game_state == null or bool(_game_state.get("finished", false)):
		return []
	var actions = []
	if UndoManager.can_undo(_game_state, seat_index):
		actions.append(NetworkProtocol.ACTION_UNDO)
	if seat_index != _active_seat():
		return actions
	var phase = int(_game_state.get("phase", 1))
	if phase == 2:
		var pending_replacement = _game_state.get("pending_plant_replacement", {})
		if bool(pending_replacement.get("active", false)):
			if int(pending_replacement.get("seat_index", -1)) == seat_index:
				actions.append(NetworkProtocol.ACTION_REPLACE_PLANT)
			return actions
		var auction = _game_state.get("auction", {})
		if bool(auction.get("active", false)):
			var players = _game_state.get("players", [])
			var elektro = int(players[seat_index].get("elektro", 0)) if seat_index < players.size() else 0
			var current_bid = int(auction.get("current_bid", 0))
			actions.append(NetworkProtocol.ACTION_PASS_AUCTION)
			if elektro >= current_bid + 1:
				actions.append(NetworkProtocol.ACTION_PLACE_BID)
			return actions
		actions.append(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION)
		if int(_game_state.get("round_number", 1)) > 1:
			actions.append(NetworkProtocol.ACTION_PASS_PHASE)
		return actions
	if phase == 3:
		actions.append(NetworkProtocol.ACTION_BUY_RESOURCE)
		actions.append(NetworkProtocol.ACTION_PASS_PHASE)
		return actions
	if phase == 4:
		actions.append(NetworkProtocol.ACTION_BUILD_CITY)
		actions.append(NetworkProtocol.ACTION_PASS_PHASE)
		return actions
	if phase == 5:
		if bool(_game_state.get("uranium_sales_active", false)):
			actions.append(NetworkProtocol.ACTION_SELL_URANIUM)
			return actions
		actions.append(NetworkProtocol.ACTION_POWER_PLANTS)
		actions.append(NetworkProtocol.ACTION_MOVE_RESOURCE)
		actions.append(NetworkProtocol.ACTION_PASS_PHASE)
		return actions
	return actions

func _on_cities_purchase_requested(city_ids):
	if int(_game_state.phase) != 4:
		return
	if typeof(city_ids) != TYPE_ARRAY or city_ids.is_empty():
		return
	_commit_local_action(NetworkProtocol.ACTION_BUILD_CITY, { city_ids = city_ids, end_phase = true })

func _on_peer_connected(peer_id, device_info):
	var msg = "Client connected (peer " + str(peer_id) + ": " + str(device_info.get("device_name", "Client")) + ")"
	VW.EventLog.notify(msg)
	_update_turn_banner_and_controls()

func _on_peer_disconnected(peer_id, seat_index):
	var msg = "Client disconnected (peer " + str(peer_id) + ", seat " + str(seat_index) + ") - awaiting reconnect"
	VW.EventLog.notify(msg)
	_update_turn_banner_and_controls()
	VW.Network.broadcast_state()

func _on_seat_roster_changed(_seats):
	_update_turn_banner_and_controls()

func _on_tab_changed(tab_index):
	if _tab_container == null or tab_index < 0 or tab_index >= _tab_container.get_tab_count():
		return
	var tab_bar = _tab_container.get_tab_bar()
	var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	var should_focus_tab = _switching_tab_via_shoulder or focus_owner == null or not is_instance_valid(focus_owner) or not focus_owner.is_visible_in_tree() or (focus_owner != tab_bar and _tab_container.is_ancestor_of(focus_owner))
	if should_focus_tab:
		var tab_control = _tab_container.get_tab_control(tab_index)
		var focused = false
		if tab_control != null and tab_control.has_method("focus_default_control"):
			var focus_result = tab_control.focus_default_control()
			focused = focus_result if typeof(focus_result) == TYPE_BOOL else (focus_result != null)
		if not focused and tab_bar != null and is_instance_valid(tab_bar):
			tab_bar.call_deferred("grab_focus")
	_update_turn_banner_and_controls()

func _on_plant_nominated(plant_number):
	_commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = plant_number })

func _on_bid_placed(increment):
	_commit_local_action(NetworkProtocol.ACTION_PLACE_BID, { increment = increment })

func _on_auction_passed():
	_commit_local_action(NetworkProtocol.ACTION_PASS_AUCTION, {})

func _on_plant_replacement_selected(discard_plant_number):
	_commit_local_action(NetworkProtocol.ACTION_REPLACE_PLANT, { discard_plant_number = discard_plant_number })

func _on_resource_purchase_requested(cart):
	var placements = cart.get("placements", [])
	var request_parameters = {}
	var requested_market = str(cart.get("market_id", "")).strip_edges().to_lower()
	if requested_market != "":
		request_parameters["market_id"] = requested_market
	if typeof(placements) == TYPE_ARRAY and not placements.is_empty():
		request_parameters["placements"] = placements
		request_parameters["end_phase"] = true
		_commit_local_action(NetworkProtocol.ACTION_BUY_RESOURCE, request_parameters)
	else:
		var combined_placements = []
		for resource_type in ResourceMarketPanel.RESOURCE_TYPES:
			var amount = int(cart.get(resource_type, 0))
			for _unit in range(amount):
				combined_placements.append({ resource = resource_type, plant_number = 0 })
		if not combined_placements.is_empty():
			request_parameters["placements"] = combined_placements
			request_parameters["end_phase"] = true
			_commit_local_action(NetworkProtocol.ACTION_BUY_RESOURCE, request_parameters)
		else:
			_commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})

func _on_resource_pass_requested():
	_commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})

func _on_power_plants_requested(payload):
	if typeof(payload) == TYPE_DICTIONARY:
		_commit_local_action(NetworkProtocol.ACTION_POWER_PLANTS, payload)
	else:
		_commit_local_action(NetworkProtocol.ACTION_POWER_PLANTS, { plants = payload })

func _on_move_resource_requested(payload):
	if typeof(payload) == TYPE_DICTIONARY:
		_commit_local_action(NetworkProtocol.ACTION_MOVE_RESOURCE, payload)

func _on_sell_uranium_requested(payload):
	if typeof(payload) == TYPE_DICTIONARY:
		_commit_local_action(NetworkProtocol.ACTION_SELL_URANIUM, payload)
	else:
		_commit_local_action(NetworkProtocol.ACTION_SELL_URANIUM, { sell = bool(payload) })

func _on_bureaucracy_pass_requested():
	_commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})

func _on_phase_action_pressed():
	if int(_game_state.get("phase", 1)) == 5:
		var seat = _active_seat()
		var players = _game_state.get("players", [])
		if seat >= 0 and seat < players.size():
			_commit_local_action(NetworkProtocol.ACTION_POWER_PLANTS, { plants = players[seat].plants })
			return
	_commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})

func _on_return_to_menu():
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	_clear_end_game_standings_ui()
	VW.Network.stop_network()
	VW.GameLibrary.suspend_active_game()
	VW.Scenes.goto(VW.Scenes.MAIN_MENU)
