extends Control

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")
const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")
const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
const PlayerSummaryStrip = preload("res://script/instance/ui/player_summary_strip.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

static func init_container():
	return Control.new()

var _root_margin = null
var _feedback_label = null
var _views_root = null
var _dashboard_view = null
var _map_view = null
var _plant_market_panel = null
var _resource_market_panel = null
var _player_strip = null
var _log_view = null
var _dashboard_tab_button = null
var _map_tab_button = null
var _plants_tab_button = null
var _resources_tab_button = null
var _players_tab_button = null
var _log_tab_button = null
var _spectate_button = null
var _rules_button = null
var _exit_button = null
var _action_ribbon_panel = null
var _action_ribbon_label = null
var _last_public_state = {}
var _last_action_seq = -1
var _was_my_turn = false
var _was_backgrounded = false
var _active_view_index = 0

func _ready():
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)
	VW.Database.ensure_loaded()
	VW.Audio.set_client_mode(true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(true)
	_build_gui()
	VW.Network.client_disconnected.connect(_on_disconnected)
	VW.Network.state_received.connect(_on_state_received)
	VW.Network.action_result_received.connect(_on_action_result)
	_update_spectate_button()
	if not VW.Network.last_public_state.is_empty():
		call_deferred("apply_state", VW.Network.last_public_state, VW.Network.last_private_state)

func _exit_tree():
	if VW.Network.client_disconnected.is_connected(_on_disconnected):
		VW.Network.client_disconnected.disconnect(_on_disconnected)
	if VW.Network.state_received.is_connected(_on_state_received):
		VW.Network.state_received.disconnect(_on_state_received)
	if VW.Network.action_result_received.is_connected(_on_action_result):
		VW.Network.action_result_received.disconnect(_on_action_result)
	VW.Audio.set_client_mode(false)
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(false)

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_was_backgrounded = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _was_backgrounded or VW.Network.has_reconnect_target():
			_was_backgrounded = false
			if VW.Network.attempt_auto_reconnect():
				if _feedback_label != null and is_instance_valid(_feedback_label):
					_feedback_label.text = "Reconnecting to host..."

func _build_gui():
	VW.Chrome.add_backdrop(self)
	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_margin.add_theme_constant_override("margin_left", 12)
	_root_margin.add_theme_constant_override("margin_right", 12)
	_root_margin.add_theme_constant_override("margin_top", 10)
	_root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(_root_margin)

	var root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 8)
	_root_margin.add_child(root_box)

	var top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_box.add_child(top_bar)

	_feedback_label = Label.new()
	_feedback_label.text = "Not connected to a host."
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_bar.add_child(_feedback_label)

	_spectate_button = VW.Chrome.styled_button("Spectate", 14)
	_spectate_button.custom_minimum_size = Vector2(96, 48)
	_spectate_button.visible = false
	_spectate_button.pressed.connect(func():
		VW.Network.join_as_spectator()
		_feedback_label.text = "Joining as spectator..."
	)
	top_bar.add_child(_spectate_button)

	_rules_button = VW.Chrome.styled_button("Rules", 14)
	_rules_button.custom_minimum_size = Vector2(86, 48)
	_rules_button.pressed.connect(func():
		var rules_state = _last_public_state if not _last_public_state.is_empty() else VW.Network.last_public_state
		var viewer_seat = int(VW.Network.last_private_state.get("seat_index", VW.Network.assigned_seat))
		RulesReferenceModal.open_modal(self, rules_state, viewer_seat)
	)
	top_bar.add_child(_rules_button)

	_exit_button = VW.Chrome.styled_button("Menu", 14)
	_exit_button.custom_minimum_size = Vector2(90, 48)
	_exit_button.pressed.connect(func():
		VW.Network.stop_network()
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
	)
	top_bar.add_child(_exit_button)

	var nav_bar = HBoxContainer.new()
	nav_bar.add_theme_constant_override("separation", 6)
	root_box.add_child(nav_bar)

	_dashboard_tab_button = VW.Chrome.styled_button("Dashboard", 14)
	_dashboard_tab_button.custom_minimum_size = Vector2(0, 48)
	_dashboard_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dashboard_tab_button.pressed.connect(func(): _switch_view(0))
	nav_bar.add_child(_dashboard_tab_button)

	_map_tab_button = VW.Chrome.styled_button("Map", 14)
	_map_tab_button.custom_minimum_size = Vector2(0, 48)
	_map_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_tab_button.pressed.connect(func(): _switch_view(1))
	nav_bar.add_child(_map_tab_button)

	_plants_tab_button = VW.Chrome.styled_button("Plant Market", 14)
	_plants_tab_button.custom_minimum_size = Vector2(0, 48)
	_plants_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plants_tab_button.pressed.connect(func(): _switch_view(2))
	nav_bar.add_child(_plants_tab_button)

	_resources_tab_button = VW.Chrome.styled_button("Resource Market", 14)
	_resources_tab_button.custom_minimum_size = Vector2(0, 48)
	_resources_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_tab_button.pressed.connect(func(): _switch_view(3))
	nav_bar.add_child(_resources_tab_button)

	_players_tab_button = VW.Chrome.styled_button("Players", 14)
	_players_tab_button.custom_minimum_size = Vector2(0, 48)
	_players_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_tab_button.pressed.connect(func(): _switch_view(4))
	nav_bar.add_child(_players_tab_button)

	_log_tab_button = VW.Chrome.styled_button("Action Log", 14)
	_log_tab_button.custom_minimum_size = Vector2(0, 48)
	_log_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_tab_button.pressed.connect(func(): _switch_view(5))
	nav_bar.add_child(_log_tab_button)

	_action_ribbon_panel = VW.Chrome.panel_container(Vector2(0, 36), Color(0.10, 0.13, 0.19, 0.94), Color(0.38, 0.48, 0.62, 0.85))
	_action_ribbon_panel.visible = false
	root_box.add_child(_action_ribbon_panel)

	_action_ribbon_label = Label.new()
	_action_ribbon_label.text = ""
	_action_ribbon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action_ribbon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_action_ribbon_label.clip_text = true
	_action_ribbon_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_action_ribbon_label.add_theme_font_size_override("font_size", 14)
	_action_ribbon_panel.add_child(_action_ribbon_label)

	_views_root = Control.new()
	_views_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(_views_root)

	_dashboard_view = ClientDashboardView.new()
	_dashboard_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dashboard_view.action_requested.connect(_on_action_requested)
	_dashboard_view.view_requested.connect(_switch_view)
	_views_root.add_child(_dashboard_view)

	_map_view = ClientMapView.new()
	_map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_view.visible = false
	_map_view.city_build_requested.connect(func(city_id): _on_action_requested("build_city", { city_id = city_id }))
	_map_view.cities_purchase_requested.connect(_on_cities_purchase_requested)
	_map_view.pass_phase_requested.connect(func(): _on_action_requested("pass_phase", {}))
	_views_root.add_child(_map_view)

	_plant_market_panel = PlantMarketPanel.new()
	_plant_market_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plant_market_panel.visible = false
	_plant_market_panel.plant_nominated.connect(func(plant_number): _on_action_requested("select_plant_for_auction", { plant_number = plant_number }))
	_plant_market_panel.bid_placed.connect(func(amount): _on_action_requested("place_bid", { increment = amount }))
	_plant_market_panel.auction_passed.connect(func(): _on_action_requested("pass_auction", {}))
	_plant_market_panel.plant_replacement_selected.connect(func(discard_plant_number): _on_action_requested("replace_plant", { discard_plant_number = discard_plant_number }))
	_plant_market_panel.pass_phase_requested.connect(func(): _on_action_requested("pass_phase", {}))
	_views_root.add_child(_plant_market_panel)

	_resource_market_panel = ResourceMarketPanel.new()
	_resource_market_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_resource_market_panel.visible = false
	_resource_market_panel.purchase_requested.connect(_on_resource_purchase_requested)
	_resource_market_panel.pass_requested.connect(func(): _on_action_requested("pass_phase", {}))
	_views_root.add_child(_resource_market_panel)

	_player_strip = PlayerSummaryStrip.new()
	_player_strip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player_strip.visible = false
	_views_root.add_child(_player_strip)

	_log_view = RulesReferenceModal.create_embedded_panel({}, -1)
	_log_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_log_view.visible = false
	_views_root.add_child(_log_view)

	_switch_view(0)
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_dashboard_tab_button.call_deferred("grab_focus")

func _update_responsive_layout():
	if _root_margin == null or not is_instance_valid(_root_margin):
		return
	var is_portrait = VW.is_portrait()
	_root_margin.add_theme_constant_override("margin_left", 10 if is_portrait else 24)
	_root_margin.add_theme_constant_override("margin_right", 10 if is_portrait else 24)
	_root_margin.add_theme_constant_override("margin_top", 8 if is_portrait else 14)
	_root_margin.add_theme_constant_override("margin_bottom", 8 if is_portrait else 14)
	_dashboard_tab_button.text = "Home" if is_portrait else "Dashboard"
	_map_tab_button.text = "Map"
	_plants_tab_button.text = "Plants" if is_portrait else "Plant Market"
	_resources_tab_button.text = "Fuel" if is_portrait else "Resource Market"
	_players_tab_button.text = "Players"
	_log_tab_button.text = "Log" if is_portrait else "Action Log"
	if _spectate_button != null and is_instance_valid(_spectate_button):
		_spectate_button.custom_minimum_size = Vector2(88 if is_portrait else 120, 48)
	if _rules_button != null and is_instance_valid(_rules_button):
		_rules_button.custom_minimum_size = Vector2(86 if is_portrait else 120, 48)
	if _exit_button != null and is_instance_valid(_exit_button):
		_exit_button.custom_minimum_size = Vector2(90 if is_portrait else 120, 48)

func _unhandled_input(event):
	if event.is_action_pressed("next_panel"):
		_switch_view((_active_view_index + 1) % 6)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("previous_panel"):
		_switch_view((_active_view_index - 1 + 6) % 6)
		get_viewport().set_input_as_handled()

func _switch_view(view_index):
	_active_view_index = clampi(int(view_index), 0, 5)
	var views = [_dashboard_view, _map_view, _plant_market_panel, _resource_market_panel, _player_strip, _log_view]
	var tab_buttons = [_dashboard_tab_button, _map_tab_button, _plants_tab_button, _resources_tab_button, _players_tab_button, _log_tab_button]
	for idx in range(views.size()):
		if views[idx] != null and is_instance_valid(views[idx]):
			views[idx].visible = (idx == _active_view_index)
		if tab_buttons[idx] != null and is_instance_valid(tab_buttons[idx]):
			tab_buttons[idx].modulate = Color(1.0, 1.0, 1.0) if idx == _active_view_index else Color(0.68, 0.72, 0.78)
	var active_view = views[_active_view_index]
	var focused = false
	if active_view != null and is_instance_valid(active_view) and active_view.has_method("focus_default_control"):
		var focus_result = active_view.focus_default_control()
		focused = focus_result if typeof(focus_result) == TYPE_BOOL else (focus_result != null)
	if not focused:
		var fallback_tab = tab_buttons[_active_view_index]
		VW.Chrome.ensure_valid_focus(active_view, fallback_tab)

func _build_merged_client_state(public_state, private_state):
	var merged = public_state.duplicate(true)
	var client_seat = int(private_state.get("seat_index", -1))
	var players = merged.get("players", [])
	for idx in range(players.size()):
		var player = players[idx]
		var seat_idx = int(player.get("seat_index", idx))
		if client_seat >= 0 and seat_idx == client_seat:
			player["elektro"] = int(private_state.get("elektro", 0))
			if private_state.has("plants"):
				player["plants"] = private_state.get("plants", []).duplicate()
			if private_state.has("plant_resources"):
				player["plant_resources"] = private_state.get("plant_resources", {}).duplicate(true)
			if private_state.has("stored_resources"):
				player["stored_resources"] = private_state.get("stored_resources", {}).duplicate(true)
			if private_state.has("built_cities"):
				player["built_cities"] = private_state.get("built_cities", []).duplicate()
	return merged

func _on_resource_purchase_requested(cart):
	var placements = cart.get("placements", [])
	if typeof(placements) == TYPE_ARRAY and not placements.is_empty():
		_on_action_requested("buy_resource", { placements = placements, end_phase = true })
	else:
		var combined_placements = []
		for resource_type in ResourceMarketPanel.RESOURCE_TYPES:
			var amount = int(cart.get(resource_type, 0))
			for _unit in range(amount):
				combined_placements.append({ resource = resource_type, plant_number = 0 })
		if not combined_placements.is_empty():
			_on_action_requested("buy_resource", { placements = combined_placements, end_phase = true })
		else:
			_on_action_requested("pass_phase", {})

func _on_cities_purchase_requested(city_ids):
	if typeof(city_ids) != TYPE_ARRAY or city_ids.is_empty():
		return
	_on_action_requested("build_city", { city_ids = city_ids })

func apply_state(public_state, private_state):
	_last_public_state = public_state.duplicate(true)
	var client_seat = int(private_state.get("seat_index", -1))
	var is_spectator = (VW.Network != null and VW.Network.local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX) or bool(private_state.get("spectator", false))
	var merged_state = _build_merged_client_state(public_state, private_state)
	_dashboard_view.update_state(public_state, private_state)
	_map_view.update_state(public_state, private_state)
	_plant_market_panel.set_read_only(is_spectator)
	_plant_market_panel.set_restricted_seat_index(client_seat)
	_plant_market_panel.set_state(merged_state)
	var map_definition = VW.Database.get_map(str(public_state.get("map_id", "germany")))
	_resource_market_panel.set_read_only(is_spectator)
	_resource_market_panel.set_restricted_seat_index(client_seat)
	_resource_market_panel.set_state(map_definition, merged_state)
	_player_strip.set_state(merged_state)
	if _log_view != null and is_instance_valid(_log_view):
		_log_view.set_state(merged_state, client_seat)
	var count_info = GameEngine._player_count_info(map_definition, public_state.get("players", []).size())
	var role_prefix = "Spectating" if is_spectator else ("Seat " + str(client_seat + 1) if client_seat >= 0 else "Connected")
	_feedback_label.text = role_prefix + " | Step 2: " + str(count_info.get("step_two_cities", 7)) + " | End: " + str(count_info.get("end_game_cities", 17))
	_update_client_visual_feedback(public_state, client_seat, is_spectator)

func _update_client_visual_feedback(public_state, client_seat, is_spectator):
	var active_seat = int(public_state.get("active_seat", -1))
	var is_my_turn = not is_spectator and client_seat >= 0 and client_seat == active_seat
	if is_my_turn and not _was_my_turn:
		VisualFeedbackHelpers.pulse_control(_dashboard_tab_button, Vector2(1.06, 1.06), Color(0.65, 1.0, 0.72, 1.0), 0.6)
		if _action_ribbon_panel != null and is_instance_valid(_action_ribbon_panel):
			_action_ribbon_panel.visible = true
			var turn_style = _action_ribbon_panel.get_theme_stylebox("panel")
			if turn_style is StyleBoxFlat:
				turn_style.border_color = Color(0.35, 0.96, 0.50, 1.0)
			_action_ribbon_label.text = "YOUR TURN! Phase " + str(int(public_state.get("phase", 1))) + " (Step " + str(int(public_state.get("step", 1))) + ")"
			VisualFeedbackHelpers.pulse_control(_action_ribbon_panel, Vector2(1.02, 1.02), Color(0.85, 1.0, 0.88, 1.0), 0.55)
	_was_my_turn = is_my_turn

	var current_seq = int(public_state.get("action_seq", 0))
	if _last_action_seq < 0:
		_last_action_seq = current_seq
		return
	var unseen = VisualFeedbackHelpers.collect_unseen_events(public_state, _last_action_seq)
	_last_action_seq = int(unseen.next_seq)
	if not unseen.events.is_empty() and _action_ribbon_panel != null and is_instance_valid(_action_ribbon_panel):
		var latest = unseen.events[unseen.events.size() - 1]
		var actor_name = str(latest.get("player_name", "System"))
		var summary = str(latest.get("summary", latest.get("message", "")))
		var accent = VisualFeedbackHelpers.player_color(str(latest.get("player_color", "")))
		if summary != "":
			_action_ribbon_panel.visible = true
			var ribbon_style = _action_ribbon_panel.get_theme_stylebox("panel")
			if ribbon_style is StyleBoxFlat:
				ribbon_style.border_color = accent
			_action_ribbon_label.text = actor_name + ": " + summary
			_action_ribbon_label.add_theme_color_override("font_color", accent.lightened(0.35))
			VisualFeedbackHelpers.pulse_control(_action_ribbon_panel, Vector2(1.02, 1.02), accent.lightened(0.25), 0.45)

func _on_disconnected():
	VW.Scenes.goto(VW.Scenes.CLIENT_CONNECT)

func _update_spectate_button():
	if _spectate_button == null or not is_instance_valid(_spectate_button):
		return
	var is_client_mode = VW.Network.mode == VW.Network.Mode.CLIENT
	_spectate_button.visible = is_client_mode
	if not is_client_mode:
		return
	var is_spectating = VW.Network.local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX
	_spectate_button.text = "Spectating" if is_spectating else "Spectate"
	_spectate_button.disabled = is_spectating

func _on_state_received(public_state, private_state):
	_update_spectate_button()
	apply_state(public_state, private_state)

func _on_action_result(result):
	if bool(result.get("accepted", false)):
		_feedback_label.text = "Action accepted."
	else:
		_feedback_label.text = "Rejected (" + str(result.get("error_code", "")) + "): " + str(result.get("message", ""))

func _on_action_requested(action_name, parameters):
	if VW.Network.local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX:
		_feedback_label.text = "Spectators cannot commit actions."
		return
	if VW.Network.local_seat_index < 0:
		_feedback_label.text = "Select a seat before submitting actions."
		return
	if int(VW.Network.last_public_state.get("active_seat", -1)) != VW.Network.local_seat_index:
		_feedback_label.text = "Not your turn."
		return
	VW.Network.send_action_request(action_name, parameters, VW.Network.local_seat_index)
	_feedback_label.text = "Sent action: " + str(action_name)
