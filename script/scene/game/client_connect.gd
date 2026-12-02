extends Control

const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

static func init_container():
	return Control.new()

var _root_margin = null
var _connection_panel = null
var _seat_selection_panel = null
var _seat_buttons_row = null
var _host_ip_input = null
var _discovered_list = null
var _feedback_label = null
var _exit_button = null
var _connect_row = null
var _connect_buttons_row = null
var _reconnect_button = null
var _discovered_addresses = {}
var _was_backgrounded = false
var _navigating_to_client = false

func _ready():
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)
	VW.Database.ensure_loaded()
	VW.Audio.set_client_mode(true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(true)
	_build_gui()
	VW.Network.client_connected.connect(_on_connected)
	VW.Network.client_disconnected.connect(_on_disconnected)
	VW.Network.lan_host_discovered.connect(_on_host_discovered)
	VW.Network.seat_roster_received.connect(_on_seat_roster_received)
	VW.Network.seat_assigned_received.connect(_on_seat_assigned_received)
	VW.Network.state_received.connect(_on_state_received)

	if VW.Network.local_seat_index >= 0 or VW.Network.local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX:
		_enter_client_screen()
		return
	if VW.Network.has_reconnect_target():
		_host_ip_input.text = VW.Network.get_last_client_host_address()
		_update_reconnect_button()
		if VW.Network.attempt_auto_reconnect():
			_feedback_label.text = "Reconnecting to " + VW.Network.get_last_client_host_address() + "..."
		else:
			_feedback_label.text = "Disconnected from " + VW.Network.get_last_client_host_address() + "."

func _exit_tree():
	if VW.Network.client_connected.is_connected(_on_connected):
		VW.Network.client_connected.disconnect(_on_connected)
	if VW.Network.client_disconnected.is_connected(_on_disconnected):
		VW.Network.client_disconnected.disconnect(_on_disconnected)
	if VW.Network.lan_host_discovered.is_connected(_on_host_discovered):
		VW.Network.lan_host_discovered.disconnect(_on_host_discovered)
	if VW.Network.seat_roster_received.is_connected(_on_seat_roster_received):
		VW.Network.seat_roster_received.disconnect(_on_seat_roster_received)
	if VW.Network.seat_assigned_received.is_connected(_on_seat_assigned_received):
		VW.Network.seat_assigned_received.disconnect(_on_seat_assigned_received)
	if VW.Network.state_received.is_connected(_on_state_received):
		VW.Network.state_received.disconnect(_on_state_received)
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

	var scroll_container = ScrollContainer.new()
	scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll_container, false, true)
	_root_margin.add_child(scroll_container)

	var root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 14)
	scroll_container.add_child(root_box)

	var top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_box.add_child(top_bar)

	var title_label = Label.new()
	title_label.text = "JOIN MATCH"
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.77, 0.26))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(title_label)

	_exit_button = VW.Chrome.styled_button("Menu", 14)
	_exit_button.custom_minimum_size = Vector2(96, 48)
	_exit_button.pressed.connect(func():
		VW.Network.stop_network()
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
	)
	top_bar.add_child(_exit_button)

	_feedback_label = Label.new()
	_feedback_label.text = "Enter a Host IP or scan LAN to connect."
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", 15)
	_feedback_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	root_box.add_child(_feedback_label)

	_connection_panel = VW.Chrome.panel_container(Vector2(0, 0))
	root_box.add_child(_connection_panel)

	var connect_box = VBoxContainer.new()
	connect_box.add_theme_constant_override("separation", 12)
	_connection_panel.add_child(connect_box)

	var connect_header = Label.new()
	connect_header.text = "Host Connection"
	connect_header.add_theme_font_size_override("font_size", 17)
	connect_header.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	connect_box.add_child(connect_header)

	_connect_row = BoxContainer.new()
	_connect_row.add_theme_constant_override("separation", 8)
	connect_box.add_child(_connect_row)

	_host_ip_input = LineEdit.new()
	_host_ip_input.placeholder_text = "Host IP (e.g. 192.168.1.10 or 127.0.0.1)"
	_host_ip_input.text = "127.0.0.1"
	_host_ip_input.custom_minimum_size = Vector2(0, 48)
	_host_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VW.Chrome.enable_immediate_line_edit(_host_ip_input)
	_connect_row.add_child(_host_ip_input)

	_connect_buttons_row = HBoxContainer.new()
	_connect_buttons_row.add_theme_constant_override("separation", 8)
	_connect_row.add_child(_connect_buttons_row)

	var connect_button = VW.Chrome.styled_button("Connect", 15)
	connect_button.custom_minimum_size = Vector2(120, 48)
	connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect_button.pressed.connect(func():
		VW.Network.start_client(_host_ip_input.text, VW.Network.DEFAULT_PORT, "", "Android Client")
		_feedback_label.text = "Connecting to " + _host_ip_input.text + "..."
		_update_reconnect_button()
	)
	_connect_buttons_row.add_child(connect_button)

	var scan_button = VW.Chrome.styled_button("Scan LAN", 15)
	scan_button.custom_minimum_size = Vector2(120, 48)
	scan_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scan_button.pressed.connect(func():
		_clear_discovered_hosts()
		VW.Network.begin_lan_discovery()
		_feedback_label.text = "Scanning LAN for hosts..."
	)
	_connect_buttons_row.add_child(scan_button)

	_reconnect_button = VW.Chrome.styled_button("Reconnect", 15)
	_reconnect_button.custom_minimum_size = Vector2(128, 48)
	_reconnect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reconnect_button.visible = false
	_reconnect_button.pressed.connect(func():
		if VW.Network.attempt_auto_reconnect():
			_feedback_label.text = "Reconnecting to " + VW.Network.get_last_client_host_address() + "..."
	)
	_connect_buttons_row.add_child(_reconnect_button)

	_discovered_list = HFlowContainer.new()
	_discovered_list.add_theme_constant_override("h_separation", 8)
	_discovered_list.add_theme_constant_override("v_separation", 8)
	connect_box.add_child(_discovered_list)

	_seat_selection_panel = VW.Chrome.panel_container(Vector2(0, 0), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.9))
	_seat_selection_panel.visible = false
	root_box.add_child(_seat_selection_panel)

	var seat_box = VBoxContainer.new()
	seat_box.add_theme_constant_override("separation", 10)
	_seat_selection_panel.add_child(seat_box)

	var seat_header_row = HBoxContainer.new()
	seat_header_row.add_theme_constant_override("separation", 8)
	seat_box.add_child(seat_header_row)

	var seat_title = Label.new()
	seat_title.text = "Select Your Seat (Locked Once Claimed)"
	seat_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seat_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seat_title.add_theme_font_size_override("font_size", 16)
	seat_title.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	seat_header_row.add_child(seat_title)

	var disconnect_button = VW.Chrome.styled_button("Disconnect", 14)
	disconnect_button.custom_minimum_size = Vector2(118, 42)
	disconnect_button.pressed.connect(_disconnect_to_connection_panel)
	seat_header_row.add_child(disconnect_button)

	_seat_buttons_row = HFlowContainer.new()
	_seat_buttons_row.add_theme_constant_override("h_separation", 10)
	_seat_buttons_row.add_theme_constant_override("v_separation", 8)
	seat_box.add_child(_seat_buttons_row)

	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_host_ip_input.call_deferred("grab_focus")

func _update_responsive_layout():
	if _connect_row == null or not is_instance_valid(_connect_row):
		return
	var is_portrait = VW.is_portrait()
	if _root_margin != null and is_instance_valid(_root_margin):
		_root_margin.add_theme_constant_override("margin_left", 10 if is_portrait else 32)
		_root_margin.add_theme_constant_override("margin_right", 10 if is_portrait else 32)
		_root_margin.add_theme_constant_override("margin_top", 10 if is_portrait else 24)
		_root_margin.add_theme_constant_override("margin_bottom", 10 if is_portrait else 24)
	_connect_row.vertical = is_portrait
	_connect_buttons_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
	if _exit_button != null and is_instance_valid(_exit_button):
		_exit_button.custom_minimum_size = Vector2(90 if is_portrait else 120, 48)
	if _seat_buttons_row != null and is_instance_valid(_seat_buttons_row):
		for child in _seat_buttons_row.get_children():
			if child is Button:
				child.custom_minimum_size = Vector2(220 if is_portrait else 260, 52)

func _update_reconnect_button():
	if _reconnect_button != null and is_instance_valid(_reconnect_button):
		_reconnect_button.visible = VW.Network.has_reconnect_target()

func _clear_discovered_hosts():
	_discovered_addresses.clear()
	if _discovered_list == null or not is_instance_valid(_discovered_list):
		return
	for child in _discovered_list.get_children():
		child.queue_free()

func _enter_client_screen():
	if _navigating_to_client:
		return
	_navigating_to_client = true
	VW.Scenes.goto(VW.Scenes.CLIENT_SCREEN)

func _disconnect_to_connection_panel():
	VW.Network.stop_network()
	_connection_panel.visible = true
	_seat_selection_panel.visible = false
	_update_reconnect_button()
	_feedback_label.text = "Disconnected. Enter a Host IP or scan LAN to connect."
	VW.Chrome.ensure_valid_focus(_connection_panel, _host_ip_input)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _seat_selection_panel != null and _seat_selection_panel.visible:
			_disconnect_to_connection_panel()
		else:
			if VW.Network != null:
				VW.Network.stop_lan_discovery()
				VW.Network.stop_network()
			VW.Scenes.goto(VW.Scenes.MAIN_MENU)

func _on_connected():
	_connection_panel.visible = false
	_seat_selection_panel.visible = true
	_rebuild_seat_buttons([])
	_feedback_label.text = "Connected to host. Waiting for seat roster..."
	VW.Chrome.ensure_valid_focus(_seat_buttons_row, _seat_selection_panel)

func _on_disconnected():
	_connection_panel.visible = true
	_seat_selection_panel.visible = false
	_update_reconnect_button()
	if VW.Network.has_reconnect_target():
		_feedback_label.text = "Disconnected from host. Tap Reconnect or choose another host."
	else:
		_feedback_label.text = "Disconnected from host."
	VW.Chrome.ensure_valid_focus(_connection_panel, _host_ip_input)

func _rebuild_seat_buttons(seats):
	for child in _seat_buttons_row.get_children():
		_seat_buttons_row.remove_child(child)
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
		seat_button.custom_minimum_size = Vector2(220 if VW.is_portrait() else 260, 52)
		seat_button.disabled = not available
		seat_button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
		if available:
			seat_button.pressed.connect(func():
				VW.Network.claim_seat(seat_index)
				_feedback_label.text = "Claiming " + player_name + "..."
			)
		_seat_buttons_row.add_child(seat_button)
	var spectator_button = VW.Chrome.styled_button("Join as Spectator (Read-Only)", 15)
	spectator_button.custom_minimum_size = Vector2(220 if VW.is_portrait() else 260, 52)
	spectator_button.pressed.connect(func():
		VW.Network.join_as_spectator()
		_feedback_label.text = "Joining as spectator..."
	)
	_seat_buttons_row.add_child(spectator_button)
	if _seat_selection_panel != null and _seat_selection_panel.visible:
		VW.Chrome.ensure_valid_focus(_seat_buttons_row, spectator_button)

func _on_seat_roster_received(seats, assigned_seat, host_title):
	if assigned_seat == NetworkProtocol.SPECTATOR_SEAT_INDEX or assigned_seat >= 0:
		_enter_client_screen()
		return
	_connection_panel.visible = false
	_seat_selection_panel.visible = true
	_rebuild_seat_buttons(seats)
	if host_title != "":
		_feedback_label.text = "Connected to " + host_title + ". Select a seat."

func _on_seat_assigned_received(seat_index, accepted, message):
	if accepted and (seat_index >= 0 or seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX):
		_enter_client_screen()
		return
	if not accepted:
		_feedback_label.text = "Seat claim rejected: " + str(message)

func _on_state_received(_public_state, _private_state):
	if VW.Network.local_seat_index >= 0 or VW.Network.local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX:
		_enter_client_screen()

func _on_host_discovered(host_info):
	var address = str(host_info.get("address", ""))
	if address == "" or _discovered_addresses.has(address):
		return
	_discovered_addresses[address] = true
	var title = str(host_info.get("host_title", "Watt Web Host"))
	var join_button = VW.Chrome.styled_button("Join " + title + " (" + address + ")", 14)
	join_button.pressed.connect(func():
		_host_ip_input.text = address
		VW.Network.start_client(address, int(host_info.get("port", VW.Network.DEFAULT_PORT)), "", "Android Client")
		_feedback_label.text = "Connecting to " + address + "..."
	)
	_discovered_list.add_child(join_button)
