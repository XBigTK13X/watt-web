extends Control

const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")
const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")

static func init_container():
	return Control.new()

var _connection_panel = null
var _seat_selection_panel = null
var _seat_buttons_row = null
var _host_ip_input = null
var _discovered_list = null
var _feedback_label = null
var _views_root = null
var _dashboard_view = null
var _map_view = null
var _dashboard_tab_button = null
var _map_tab_button = null
var _connect_row = null
var _connect_buttons_row = null

func _ready():
	VW.Database.ensure_loaded()
	VW.Audio.set_client_mode(true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(true)
	_build_gui()
	VW.Network.client_connected.connect(_on_connected)
	VW.Network.client_disconnected.connect(_on_disconnected)
	VW.Network.state_received.connect(_on_state_received)
	VW.Network.action_result_received.connect(_on_action_result)
	VW.Network.lan_host_discovered.connect(_on_host_discovered)
	VW.Network.seat_roster_received.connect(_on_seat_roster_received)
	VW.Network.seat_assigned_received.connect(_on_seat_assigned_received)

func _exit_tree():
	if VW.Network.client_connected.is_connected(_on_connected):
		VW.Network.client_connected.disconnect(_on_connected)
	if VW.Network.client_disconnected.is_connected(_on_disconnected):
		VW.Network.client_disconnected.disconnect(_on_disconnected)
	if VW.Network.state_received.is_connected(_on_state_received):
		VW.Network.state_received.disconnect(_on_state_received)
	if VW.Network.action_result_received.is_connected(_on_action_result):
		VW.Network.action_result_received.disconnect(_on_action_result)
	if VW.Network.lan_host_discovered.is_connected(_on_host_discovered):
		VW.Network.lan_host_discovered.disconnect(_on_host_discovered)
	if VW.Network.seat_roster_received.is_connected(_on_seat_roster_received):
		VW.Network.seat_roster_received.disconnect(_on_seat_roster_received)
	if VW.Network.seat_assigned_received.is_connected(_on_seat_assigned_received):
		VW.Network.seat_assigned_received.disconnect(_on_seat_assigned_received)
	VW.Audio.set_client_mode(false)
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(false)

func _build_gui():
	VW.Chrome.add_backdrop(self)
	var root_box = VBoxContainer.new()
	root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_box.add_theme_constant_override("separation", 8)
	add_child(root_box)

	var top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_box.add_child(top_bar)

	_dashboard_tab_button = VW.Chrome.styled_button("Dashboard & Actions", 15)
	_dashboard_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dashboard_tab_button.pressed.connect(func(): _switch_view(0))
	top_bar.add_child(_dashboard_tab_button)

	_map_tab_button = VW.Chrome.styled_button("Map Inspection", 15)
	_map_tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_tab_button.pressed.connect(func(): _switch_view(1))
	top_bar.add_child(_map_tab_button)

	var rules_button = VW.Chrome.styled_button("Rules", 14)
	rules_button.custom_minimum_size = Vector2(86, 42)
	rules_button.pressed.connect(func(): RulesReferenceModal.open_modal(self, VW.Network.last_public_state))
	top_bar.add_child(rules_button)

	var exit_button = VW.Chrome.styled_button("Menu", 14)
	exit_button.custom_minimum_size = Vector2(90, 42)
	exit_button.pressed.connect(func():
		VW.Network.stop_network()
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
	)
	top_bar.add_child(exit_button)

	_feedback_label = Label.new()
	_feedback_label.text = "Not connected to a host."
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(_feedback_label)

	_connection_panel = VW.Chrome.panel_container(Vector2(0, 180))
	root_box.add_child(_connection_panel)

	var connect_box = VBoxContainer.new()
	connect_box.add_theme_constant_override("separation", 10)
	_connection_panel.add_child(connect_box)

	_connect_row = BoxContainer.new()
	_connect_row.add_theme_constant_override("separation", 8)
	connect_box.add_child(_connect_row)

	_host_ip_input = LineEdit.new()
	_host_ip_input.placeholder_text = "Host IP (e.g. 192.168.1.10 or 127.0.0.1)"
	_host_ip_input.text = "127.0.0.1"
	_host_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VW.Chrome.attach_focus_ring(_host_ip_input)
	_connect_row.add_child(_host_ip_input)

	_connect_buttons_row = HBoxContainer.new()
	_connect_buttons_row.add_theme_constant_override("separation", 8)
	_connect_row.add_child(_connect_buttons_row)

	var connect_button = VW.Chrome.styled_button("Connect", 15)
	connect_button.custom_minimum_size = Vector2(110, 40)
	connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect_button.pressed.connect(func():
		VW.Network.start_client(_host_ip_input.text, VW.Network.DEFAULT_PORT, "", "Android Client")
		_feedback_label.text = "Connecting to " + _host_ip_input.text + "..."
	)
	_connect_buttons_row.add_child(connect_button)

	var scan_button = VW.Chrome.styled_button("Scan LAN", 15)
	scan_button.custom_minimum_size = Vector2(110, 40)
	scan_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scan_button.pressed.connect(func():
		VW.Network.begin_lan_discovery()
		_feedback_label.text = "Scanning LAN for hosts..."
	)
	_connect_buttons_row.add_child(scan_button)

	_discovered_list = HFlowContainer.new()
	_discovered_list.add_theme_constant_override("h_separation", 8)
	connect_box.add_child(_discovered_list)

	_seat_selection_panel = VW.Chrome.panel_container(Vector2(0, 140), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.9))
	_seat_selection_panel.visible = false
	root_box.add_child(_seat_selection_panel)

	var seat_box = VBoxContainer.new()
	seat_box.add_theme_constant_override("separation", 10)
	_seat_selection_panel.add_child(seat_box)

	var seat_title = Label.new()
	seat_title.text = "Select Your Seat (Locked Once Claimed)"
	seat_title.add_theme_font_size_override("font_size", 16)
	seat_title.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	seat_box.add_child(seat_title)

	_seat_buttons_row = HFlowContainer.new()
	_seat_buttons_row.add_theme_constant_override("h_separation", 10)
	_seat_buttons_row.add_theme_constant_override("v_separation", 8)
	seat_box.add_child(_seat_buttons_row)

	_views_root = Control.new()
	_views_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(_views_root)

	_dashboard_view = ClientDashboardView.new()
	_dashboard_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dashboard_view.action_requested.connect(_on_action_requested)
	_views_root.add_child(_dashboard_view)

	_map_view = ClientMapView.new()
	_map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_view.visible = false
	_map_view.city_build_requested.connect(func(city_id): _on_action_requested("build_city", { city_id = city_id }))
	_views_root.add_child(_map_view)

	_switch_view(0)
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_dashboard_tab_button.call_deferred("grab_focus")

func _update_responsive_layout():
	if _connect_row == null or not is_instance_valid(_connect_row):
		return
	var is_portrait = VW.is_portrait()
	_connect_row.vertical = is_portrait
	_connect_buttons_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
	_dashboard_tab_button.text = "Dashboard" if is_portrait else "Dashboard & Actions"
	_map_tab_button.text = "Map" if is_portrait else "Map Inspection"

func _switch_view(view_index):
	_dashboard_view.visible = (view_index == 0)
	_map_view.visible = (view_index == 1)
	_dashboard_tab_button.modulate = Color(1.0, 1.0, 1.0) if view_index == 0 else Color(0.7, 0.7, 0.7)
	_map_tab_button.modulate = Color(1.0, 1.0, 1.0) if view_index == 1 else Color(0.7, 0.7, 0.7)

func apply_state(public_state, private_state):
	_dashboard_view.update_state(public_state, private_state)
	_map_view.update_state(public_state, private_state)

func _on_connected():
	_connection_panel.visible = false
	_feedback_label.text = "Connected to host. Waiting for seat roster..."

func _on_disconnected():
	_connection_panel.visible = true
	_seat_selection_panel.visible = false
	_views_root.visible = true
	_feedback_label.text = "Disconnected from host."

func _on_seat_roster_received(seats, assigned_seat, host_title):
	if assigned_seat >= 0:
		_seat_selection_panel.visible = false
		_views_root.visible = true
		_feedback_label.text = "Assigned to Seat " + str(assigned_seat + 1) + (" (" + host_title + ")" if host_title != "" else "")
		return
	_seat_selection_panel.visible = true
	_views_root.visible = false
	for child in _seat_buttons_row.get_children():
		child.queue_free()
	for seat in seats:
		var seat_index = int(seat.get("seat_index", -1))
		var player_name = str(seat.get("player_name", "Player " + str(seat_index + 1)))
		var control_mode = str(seat.get("control_mode", "local"))
		var is_automa = control_mode == "automa_frida" or control_mode == "automa_robots"
		var is_occupied = bool(seat.get("occupied", false))
		var available = not is_automa and not is_occupied
		var label_suffix = " (Claim)" if available else (" (Automa)" if is_automa else " (In Use)")
		var seat_button = VW.Chrome.styled_button(player_name + label_suffix, 15)
		seat_button.custom_minimum_size = Vector2(180, 44)
		seat_button.disabled = not available
		if available:
			seat_button.pressed.connect(func():
				VW.Network.claim_seat(seat_index)
				_feedback_label.text = "Claiming " + player_name + "..."
			)
		_seat_buttons_row.add_child(seat_button)

func _on_seat_assigned_received(seat_index, accepted, message):
	if accepted:
		_seat_selection_panel.visible = false
		_views_root.visible = true
		_feedback_label.text = "Locked to Seat " + str(seat_index + 1) + "."
	else:
		_feedback_label.text = "Seat claim rejected: " + str(message)

func _on_state_received(public_state, private_state):
	_connection_panel.visible = false
	if VW.Network.local_seat_index >= 0:
		_seat_selection_panel.visible = false
		_views_root.visible = true
	apply_state(public_state, private_state)

func _on_action_result(result):
	if bool(result.get("accepted", false)):
		_feedback_label.text = "Action accepted."
	else:
		_feedback_label.text = "Rejected (" + str(result.get("error_code", "")) + "): " + str(result.get("message", ""))

func _on_host_discovered(host_info):
	var address = str(host_info.get("address", ""))
	var title = str(host_info.get("host_title", "Watt Web Host"))
	var join_button = VW.Chrome.styled_button("Join " + title + " (" + address + ")", 14)
	join_button.pressed.connect(func():
		_host_ip_input.text = address
		VW.Network.start_client(address, int(host_info.get("port", VW.Network.DEFAULT_PORT)), "", "Android Client")
	)
	_discovered_list.add_child(join_button)

func _on_action_requested(action_name, parameters):
	if VW.Network.local_seat_index < 0:
		_feedback_label.text = "Select a seat before submitting actions."
		return
	if int(VW.Network.last_public_state.get("active_seat", -1)) != VW.Network.local_seat_index:
		_feedback_label.text = "Not your turn."
		return
	VW.Network.send_action_request(action_name, parameters, VW.Network.local_seat_index)
	_feedback_label.text = "Sent action: " + str(action_name)
