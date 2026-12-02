extends Control

const HostHudHelpers = preload("res://script/instance/ui/host_hud_helpers.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
const PlayerSummaryStrip = preload("res://script/instance/ui/player_summary_strip.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")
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
var _stage_label = null
var _turn_label = null
var _phase_action_button = null
var _turn_order_houses_row = null
var _turn_order_house_nodes = {}
var _banner_label = null
var _top_bar = null
var _status_row = null
var _action_arrow_overlay = null
var _last_action_seq = 0
var _automa_pending = false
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

	_top_bar = BoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 10)
	root_box.add_child(_top_bar)

	var match_label = Label.new()
	match_label.text = str(_game_state.get("title", "Watt Web Match"))
	match_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match_label.clip_text = true
	match_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	match_label.add_theme_font_size_override("font_size", 20)
	_top_bar.add_child(match_label)

	var top_buttons_row = HFlowContainer.new()
	top_buttons_row.add_theme_constant_override("h_separation", 8)
	top_buttons_row.add_theme_constant_override("v_separation", 8)
	_top_bar.add_child(top_buttons_row)

	_phase_action_button = VW.Chrome.styled_button("Done", 14)
	_phase_action_button.custom_minimum_size = Vector2(200, 36)
	_phase_action_button.pressed.connect(_on_phase_action_pressed)
	top_buttons_row.add_child(_phase_action_button)

	var menu_button = VW.Chrome.styled_button("Main Menu (Pause)", 14)
	menu_button.custom_minimum_size = Vector2(160, 36)
	menu_button.pressed.connect(_on_return_to_menu)
	top_buttons_row.add_child(menu_button)

	var status_bar = VW.Chrome.panel_container(Vector2(0, 48), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.9))
	root_box.add_child(status_bar)

	_status_row = BoxContainer.new()
	_status_row.add_theme_constant_override("separation", 10)
	status_bar.add_child(_status_row)

	_stage_label = Label.new()
	_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_label.clip_text = true
	_stage_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stage_label.add_theme_font_size_override("font_size", 16)
	_stage_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	_status_row.add_child(_stage_label)

	_turn_order_houses_row = HBoxContainer.new()
	_turn_order_houses_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_order_houses_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_turn_order_houses_row.add_theme_constant_override("separation", 6)
	_status_row.add_child(_turn_order_houses_row)

	_turn_label = Label.new()
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_turn_label.clip_text = true
	_turn_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_turn_label.add_theme_font_size_override("font_size", 16)
	_status_row.add_child(_turn_label)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.add_theme_font_size_override("font_size", 16)
	var tab_bar = _tab_container.get_tab_bar()
	tab_bar.add_theme_stylebox_override("tab_focus", StyleBoxEmpty.new())
	tab_bar.gui_input.connect(func(event):
		if event.is_action_pressed("ui_down") and not event.is_echo():
			var tab_control = _tab_container.get_current_tab_control()
			if tab_control != null and tab_control.has_method("focus_default_control"):
				if tab_control.focus_default_control():
					tab_bar.accept_event()
	)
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
	_bureaucracy_panel.pass_requested.connect(_on_bureaucracy_pass_requested)
	_tab_container.add_child(_bureaucracy_panel)

	_player_strip = PlayerSummaryStrip.new()
	_player_strip.name = "Players"
	_player_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.add_child(_player_strip)

	_rules_log_tab = RulesReferenceModal.create_embedded_panel(_game_state, _active_seat())
	_tab_container.add_child(_rules_log_tab)
	_tab_container.tab_changed.connect(_on_tab_changed)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.clip_text = true
	_banner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_banner_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	root_box.add_child(_banner_label)

	_action_arrow_overlay = ActionArrowOverlay.new()
	add_child(_action_arrow_overlay)

	_select_tab_for_phase(int(_game_state.get("phase", 2)))
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_tab_container.get_tab_bar().call_deferred("grab_focus")

func _update_responsive_layout():
	if _top_bar == null or not is_instance_valid(_top_bar):
		return
	var is_portrait = VW.is_portrait()
	_top_bar.vertical = is_portrait
	_status_row.vertical = is_portrait
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_portrait else HORIZONTAL_ALIGNMENT_LEFT
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_portrait else HORIZONTAL_ALIGNMENT_RIGHT

func _unhandled_input(event):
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
	elif event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _map_view != null and _map_view.visible and _map_view.has_method("is_city_list_open") and _map_view.is_city_list_open():
			_map_view.close_city_list()
			get_viewport().set_input_as_handled()
			return
		var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		var tab_bar = _tab_container.get_tab_bar()
		if focus_owner != null and is_instance_valid(focus_owner) and focus_owner != tab_bar and _tab_container.is_ancestor_of(focus_owner):
			tab_bar.grab_focus()
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("pass_action") and not event.is_action_pressed("ui_cancel"):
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
	elif event.is_action_pressed("confirm_action"):
		if int(_game_state.get("phase", 1)) == 5 and _phase_action_button != null and _phase_action_button.visible:
			_on_phase_action_pressed()
			get_viewport().set_input_as_handled()

func _refresh_all():
	var current_step = int(_game_state.get("step", 1))
	var current_phase = int(_game_state.get("phase", 1))
	var current_seat = _active_seat()
	var transition_played = false
	var step_just_changed = _last_step >= 0 and current_step != _last_step
	var phase_just_changed = _last_phase >= 0 and current_phase != _last_phase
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
	_resource_market_panel.set_state(_game_state)
	_bureaucracy_panel.set_state(_game_state)
	_player_strip.set_state(_game_state)
	if _rules_log_tab != null and is_instance_valid(_rules_log_tab):
		_rules_log_tab.set_state(_game_state, current_seat)
	_update_turn_banner_and_controls()
	_update_action_feed_and_toast()
	if bool(_game_state.get("finished", false)):
		PlayerSummaryStrip.show_end_game_modal(self, _game_state)
		return
	_schedule_next_automa_step_if_needed()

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
	var base_delay = VW.Settings.action_transition_delay_seconds() if VW.Settings != null else 1.2
	var timer = get_tree().create_timer(max(0.55, base_delay * 0.75))
	timer.timeout.connect(_on_automa_step_timeout)

func _on_automa_step_timeout():
	_automa_pending = false
	if not is_inside_tree() or _game_state == null or bool(_game_state.get("finished", false)):
		return
	if AutomaController.take_turn_if_automa(_game_state):
		VW.GameLibrary.save_active_game()
		VW.Network.broadcast_state()
		_refresh_all()

func _update_action_feed_and_toast():
	HostHudHelpers.update_action_feed_and_toast(self)

func _deferred_show_action_arrow(tab_index, seat_index, player_color, item_texture, item_size):
	if not is_inside_tree() or _action_arrow_overlay == null or not is_instance_valid(_action_arrow_overlay):
		return
	if _tab_container == null or not is_instance_valid(_tab_container):
		return
	var tab_bar = _tab_container.get_tab_bar()
	if tab_bar == null or tab_index < 0 or tab_index >= tab_bar.tab_count:
		return
	var house_node = _turn_order_house_nodes.get(int(seat_index), null)
	if house_node == null or not is_instance_valid(house_node) or not house_node.is_inside_tree():
		return
	var inv = get_global_transform().affine_inverse()
	var tab_bar_global = tab_bar.get_global_rect()
	var container_global = _tab_container.get_global_rect()
	var right_edge_x = container_global.position.x + container_global.size.x
	var header_height = max(36.0, tab_bar_global.size.y)
	var source_global = Rect2(Vector2(right_edge_x - 84.0, tab_bar_global.position.y), Vector2(68.0, header_height))
	var source_rect = inv * source_global
	var target_rect = inv * house_node.get_global_rect()
	_action_arrow_overlay.show_action_arrow(source_rect, target_rect, player_color, item_texture, item_size)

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

	var count_info = GameEngine._player_count_info(_map_definition, players.size())
	_stage_label.text = (
		"Round " + str(round_num) +
		" | Step " + str(step_num) +
		" | Phase " + str(phase) + ": " + _phase_title(phase) +
		" | Step 2: " + str(count_info.get("step_two_cities", 7)) +
		" | End: " + str(count_info.get("end_game_cities", 17))
	)

	if active_player == null:
		_turn_label.text = "Match Complete"
		_phase_action_button.visible = false
		return

	var money_tag = (" [" + str(int(active_player.get("elektro", 0))) + " elektro]") if str(active_player.get("control_mode", "")) != "automa_frida" else ""
	var player_label = str(active_player.player_name) + money_tag + " (" + _seat_role_label(seat, active_player) + ")"
	var instruction = ""
	if not is_human:
		instruction = "Automa taking turn..."
		_phase_action_button.visible = false
	elif phase == 2:
		if auction_active:
			instruction = "Bid or Pass on Plant #" + str(_game_state.auction.plant_number)
			_phase_action_button.visible = false
		elif round_num == 1:
			instruction = "Select a plant in Actual Market (Round 1 mandatory buy)"
			_phase_action_button.visible = false
		else:
			instruction = "Select a plant in Actual Market or Pass Phase 2"
			_phase_action_button.text = "Pass Phase 2"
			_phase_action_button.visible = true
	elif phase == 3:
		instruction = "Buy resources or pass Phase 3"
		_phase_action_button.visible = false
	elif phase == 4:
		instruction = "Click a green city on map or finish Phase 4"
		_phase_action_button.text = "Done Building Cities"
		_phase_action_button.visible = true
	elif phase == 5:
		instruction = "Select plants to power or pass Phase 5"
		_phase_action_button.visible = false
	else:
		_phase_action_button.visible = false

	_turn_label.text = "Turn: " + player_label + " - " + instruction
	_refresh_turn_order_houses(phase, seat)

func _refresh_turn_order_houses(phase, active_seat):
	if _turn_order_houses_row == null:
		return
	_turn_order_house_nodes.clear()
	for child in _turn_order_houses_row.get_children():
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

		var count_label = Label.new()
		count_label.text = str(GameEngine.player_city_count(player))
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 14 if seat_int == active_seat else 12)
		count_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.78) if seat_int == active_seat else Color(0.84, 0.88, 0.94))
		badge_box.add_child(count_label)

		_turn_order_houses_row.add_child(badge_box)
		_turn_order_house_nodes[seat_int] = badge_box
	if order_changed:
		VisualFeedbackHelpers.pulse_control(_turn_order_houses_row, Vector2(1.08, 1.08), Color(1.0, 0.94, 0.65, 1.0), 0.5)

func _active_seat():
	return GameEngine.active_seat(_game_state)

func _commit_local_action(action_name, parameters = {}):
	var seat = _active_seat()
	var players = _game_state.get("players", [])
	if seat < 0 or seat >= players.size() or not _is_human_player(players[seat]):
		VW.Audio.play_sound_effect("action_invalid")
		return { accepted = false, message = "Waiting for automa turn" }
	var result = GameEngine.apply_action(_game_state, seat, action_name, parameters)
	if result.accepted:
		VW.GameLibrary.save_active_game()
		VW.Network.broadcast_state()
		_refresh_all()
	else:
		VW.Audio.play_sound_effect("action_invalid")
		if _banner_label != null:
			_banner_label.text = str(result.get("message", "Invalid action"))
	return result

func _validate_and_apply_network_action(seat_index, action_name, parameters = {}):
	if _game_state == null:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No active match" }
	var result = GameEngine.apply_action(_game_state, int(seat_index), str(action_name), parameters)
	if bool(result.get("accepted", false)):
		VW.GameLibrary.save_active_game()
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
			built_cities = player.get("built_cities", []).duplicate(),
			city_score = int(player.get("city_score", 0)),
			plant_count = player.get("plants", []).size(),
			plants = player.get("plants", []).duplicate(),
			plant_resources = player.get("plant_resources", {}).duplicate(true),
			stored_resources = player.get("stored_resources", {}).duplicate(true),
			frida_plants = player.get("frida_plants", []).duplicate(true),
			robot_abilities = player.get("robot_abilities", []).duplicate(true)
		})
	var history = _game_state.get("history", [])
	var recent_history = history.slice(max(0, history.size() - 25), history.size())
	var structured_history = _game_state.get("structured_history", [])
	var recent_structured = structured_history.slice(max(0, structured_history.size() - 60), structured_history.size())
	var public_state = {
		host_title = str(_game_state.get("title", "Watt Web Match")),
		game_id = str(_game_state.get("game_id", "")),
		map_id = str(_game_state.get("map_id", "germany")),
		deck_id = str(_game_state.get("deck_id", "base_game")),
		round_number = int(_game_state.get("round_number", 1)),
		step = int(_game_state.get("step", 1)),
		phase = int(_game_state.get("phase", 1)),
		active_seat = _active_seat(),
		turn_order = _game_state.get("turn_order", []).duplicate(),
		active_regions = _game_state.get("active_regions", []).duplicate(),
		actual_market = _game_state.get("actual_market", []).duplicate(),
		futures_market = _game_state.get("futures_market", []).duplicate(),
		resource_market = _game_state.get("resource_market", {}).duplicate(true),
		city_occupancy = _game_state.get("city_occupancy", {}).duplicate(true),
		auction = _game_state.get("auction", {}).duplicate(true),
		pending_plant_replacement = _game_state.get("pending_plant_replacement", { active = false }).duplicate(true),
		frida_surcharge = GameEngine._frida_surcharge_for_human(_game_state),
		finished = bool(_game_state.get("finished", false)),
		standings = _game_state.get("standings", []).duplicate(true),
		history = recent_history,
		structured_history = recent_structured,
		action_seq = int(_game_state.get("action_seq", 0)),
		last_action_event = _game_state.get("last_action_event", {}).duplicate(true),
		recent_action_events = _game_state.get("recent_action_events", []).duplicate(true),
		seats = seats_roster,
		players = public_players
	}
	if int(seat_index) < 0 or int(seat_index) >= players.size():
		return { public_state = public_state }
	var target_player = players[int(seat_index)]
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
		legal_actions = _legal_actions_for_seat(int(seat_index))
	}
	return {
		public_state = public_state,
		private_state = private_state
	}

func _legal_actions_for_seat(seat_index):
	if _game_state == null or bool(_game_state.get("finished", false)):
		return []
	if seat_index != _active_seat():
		return []
	var phase = int(_game_state.get("phase", 1))
	if phase == 2:
		var pending_replacement = _game_state.get("pending_plant_replacement", {})
		if bool(pending_replacement.get("active", false)):
			if int(pending_replacement.get("seat_index", -1)) == seat_index:
				return [NetworkProtocol.ACTION_REPLACE_PLANT]
			return []
		var auction = _game_state.get("auction", {})
		if bool(auction.get("active", false)):
			var players = _game_state.get("players", [])
			var elektro = int(players[seat_index].get("elektro", 0)) if seat_index < players.size() else 0
			var current_bid = int(auction.get("current_bid", 0))
			var actions = [NetworkProtocol.ACTION_PASS_AUCTION]
			if elektro >= current_bid + 1:
				actions.append(NetworkProtocol.ACTION_PLACE_BID)
			return actions
		var phase_two_actions = [NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION]
		if int(_game_state.get("round_number", 1)) > 1:
			phase_two_actions.append(NetworkProtocol.ACTION_PASS_PHASE)
		return phase_two_actions
	if phase == 3:
		return [NetworkProtocol.ACTION_BUY_RESOURCE, NetworkProtocol.ACTION_PASS_PHASE]
	if phase == 4:
		return [NetworkProtocol.ACTION_BUILD_CITY, NetworkProtocol.ACTION_PASS_PHASE]
	if phase == 5:
		return [NetworkProtocol.ACTION_POWER_PLANTS, NetworkProtocol.ACTION_PASS_PHASE]
	return []

func _on_cities_purchase_requested(city_ids):
	if int(_game_state.phase) != 4:
		return
	for city_id in city_ids:
		var result = _commit_local_action(NetworkProtocol.ACTION_BUILD_CITY, { city_id = city_id })
		if not bool(result.get("accepted", false)):
			break

func _on_peer_connected(peer_id, device_info):
	var msg = "Client connected (peer " + str(peer_id) + ": " + str(device_info.get("device_name", "Client")) + ")"
	VW.EventLog.notify(msg)
	if _banner_label != null:
		_banner_label.text = msg
	_update_turn_banner_and_controls()

func _on_peer_disconnected(peer_id, seat_index):
	var msg = "Client disconnected (peer " + str(peer_id) + ", seat " + str(seat_index) + ") - awaiting reconnect"
	VW.EventLog.notify(msg)
	if _banner_label != null:
		_banner_label.text = msg
	_update_turn_banner_and_controls()
	VW.Network.broadcast_state()

func _on_seat_roster_changed(_seats):
	_update_turn_banner_and_controls()

func _on_tab_changed(tab_index):
	if _tab_container == null or tab_index < 0 or tab_index >= _tab_container.get_tab_count():
		return
	var tab_bar = _tab_container.get_tab_bar()
	var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	var should_focus_tab = _switching_tab_via_shoulder or focus_owner == null or not is_instance_valid(focus_owner) or not focus_owner.is_visible_in_tree() or focus_owner == tab_bar or _tab_container.is_ancestor_of(focus_owner)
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
	if typeof(placements) == TYPE_ARRAY and not placements.is_empty():
		_commit_local_action(NetworkProtocol.ACTION_BUY_RESOURCE, { placements = placements })
	else:
		for resource_type in ResourceMarketPanel.RESOURCE_TYPES:
			var amount = int(cart.get(resource_type, 0))
			if amount > 0:
				_commit_local_action(NetworkProtocol.ACTION_BUY_RESOURCE, { resource = resource_type, amount = amount })
	_commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})

func _on_resource_pass_requested():
	_commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})

func _on_power_plants_requested(payload):
	if typeof(payload) == TYPE_DICTIONARY:
		_commit_local_action(NetworkProtocol.ACTION_POWER_PLANTS, payload)
	else:
		_commit_local_action(NetworkProtocol.ACTION_POWER_PLANTS, { plants = payload })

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
	VW.Network.stop_network()
	VW.GameLibrary.suspend_active_game()
	VW.Scenes.goto(VW.Scenes.MAIN_MENU)
