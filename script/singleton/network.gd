extends Node

const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")

const DEFAULT_PORT = 4242
const DISCOVERY_PORT = 4243
const DISCOVERY_MAGIC = "WATT_WEB_DISCOVER"

enum Mode {
	NONE,
	HOST,
	CLIENT
}

signal peer_connected_to_host(peer_id, device_info)
signal peer_disconnected_from_host(peer_id, seat_index)
signal client_connected()
signal client_disconnected()
signal state_received(public_state, private_state)
signal action_result_received(result)
signal lan_host_discovered(host_info)
signal seat_roster_received(seats, assigned_seat, host_title)
signal seat_assigned_received(seat_index, accepted, message)
signal seat_roster_changed(seats)

var mode = Mode.NONE
var seat_registry = SeatRegistry.new()
var connected_peers = {}
var local_device_id = ""
var local_device_name = "Client Device"
var local_seat_index = -1
var last_public_state = {}
var last_private_state = {}

var _peer = null
var _discovery_server = null
var _discovery_client = null
var _discovery_active = false
var _action_validator = Callable()
var _state_provider = Callable()
var _host_title = "Watt Web Match"
var _host_port = DEFAULT_PORT
var _last_client_host_address = ""
var _last_client_port = DEFAULT_PORT
var _desired_seat_index = -1

func _ready():
	if local_device_id == "":
		local_device_id = "device_" + str(OS.get_unique_id()).sha256_text().substr(0, 12)
	set_process(true)

func _exit_tree():
	stop_lan_discovery()
	stop_network()

func _process(_delta):
	if mode == Mode.HOST:
		_poll_discovery_server()
	if _discovery_active:
		_poll_discovery_client()

func set_action_validator(validator):
	_action_validator = validator

func set_state_provider(provider):
	_state_provider = provider

func start_host(port = DEFAULT_PORT, host_title = "Watt Web Match"):
	stop_network()
	_host_port = int(port)
	_host_title = str(host_title)
	var enet_peer = ENetMultiplayerPeer.new()
	var error = enet_peer.create_server(_host_port, 16)
	if error != OK:
		if VW != null and VW.Log != null:
			VW.Log.error("Failed to start host on port " + str(_host_port) + " (error=" + str(error) + ")")
		return error
	_peer = enet_peer
	multiplayer.multiplayer_peer = _peer
	mode = Mode.HOST
	_connect_multiplayer_signals()
	_start_discovery_server()
	if VW != null and VW.Log != null:
		VW.Log.info("Host network started on port " + str(_host_port))
	return OK

func start_client(host_address, port = DEFAULT_PORT, device_id = "", device_name = "Android Client"):
	stop_network(false)
	_last_client_host_address = str(host_address).strip_edges()
	_last_client_port = int(port)
	if device_id != "":
		local_device_id = str(device_id)
	if device_name != "":
		local_device_name = str(device_name)
	var enet_peer = ENetMultiplayerPeer.new()
	var error = enet_peer.create_client(_last_client_host_address, _last_client_port)
	if error != OK:
		if VW != null and VW.Log != null:
			VW.Log.error("Failed to start client for " + _last_client_host_address + ":" + str(_last_client_port) + " (error=" + str(error) + ")")
		return error
	_peer = enet_peer
	multiplayer.multiplayer_peer = _peer
	mode = Mode.CLIENT
	_connect_multiplayer_signals()
	if VW != null and VW.Log != null:
		VW.Log.info("Client network connecting to " + _last_client_host_address + ":" + str(_last_client_port))
	return OK

func has_reconnect_target():
	return _last_client_host_address != ""

func get_last_client_host_address():
	return _last_client_host_address

func get_desired_seat_index():
	return _desired_seat_index

func attempt_auto_reconnect():
	if _last_client_host_address == "":
		return false
	if mode == Mode.HOST:
		return false
	var connected = mode == Mode.CLIENT and _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	if connected:
		return false
	return start_client(_last_client_host_address, _last_client_port, local_device_id, local_device_name) == OK

func stop_network(clear_session = true):
	if is_inside_tree() and multiplayer != null:
		_disconnect_multiplayer_signals()
	if _peer != null:
		_peer.close()
		_peer = null
	if is_inside_tree() and multiplayer != null and multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer = null
	if _discovery_server != null:
		_discovery_server.close()
		_discovery_server = null
	connected_peers.clear()
	local_seat_index = -1
	last_public_state = {}
	last_private_state = {}
	if clear_session:
		_last_client_host_address = ""
		_last_client_port = DEFAULT_PORT
		_desired_seat_index = -1
	if mode != Mode.NONE and VW != null and VW.Log != null:
		VW.Log.info("Network stopped (previous mode=" + str(mode) + ")")
	mode = Mode.NONE

func begin_lan_discovery():
	if _discovery_client != null:
		_discovery_client.close()
	_discovery_client = PacketPeerUDP.new()
	_discovery_client.set_broadcast_enabled(true)
	if _discovery_client.bind(0) == OK:
		_discovery_client.set_dest_address("255.255.255.255", DISCOVERY_PORT)
		_discovery_client.put_packet(DISCOVERY_MAGIC.to_utf8_buffer())
		_discovery_active = true

func stop_lan_discovery():
	_discovery_active = false
	if _discovery_client != null:
		_discovery_client.close()
		_discovery_client = null

func claim_seat(seat_index):
	if mode == Mode.CLIENT:
		_receive_client_packet.rpc_id(1, JSON.stringify(NetworkProtocol.build_seat_claim(seat_index)))

func join_as_spectator():
	claim_seat(NetworkProtocol.SPECTATOR_SEAT_INDEX)

func send_action_request(action_name, parameters = {}, seat_index = -1):
	var request_id = str(Time.get_ticks_usec())
	if mode == Mode.CLIENT:
		if local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX:
			action_result_received.emit(NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Spectators cannot commit actions"))
			return ""
		if local_seat_index < 0:
			action_result_received.emit(NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "No seat assigned to this client"))
			return ""
		if int(seat_index) >= 0 and int(seat_index) != local_seat_index:
			action_result_received.emit(NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_NOT_YOUR_TURN, "Cannot act for another seat"))
			return ""
		var client_payload = NetworkProtocol.build_action_request(request_id, action_name, parameters, local_seat_index)
		_receive_client_packet.rpc_id(1, JSON.stringify(client_payload))
		return request_id
	if mode == Mode.HOST:
		var target_seat = int(seat_index)
		if target_seat < 0:
			target_seat = int(_build_public_state().get("active_seat", -1))
		if target_seat < 0:
			action_result_received.emit(NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "No active seat"))
			return ""
		var host_payload = NetworkProtocol.build_action_request(request_id, action_name, parameters, target_seat)
		var result = handle_host_action_from_seat(target_seat, host_payload)
		action_result_received.emit(result)
		if bool(result.get("accepted", false)):
			broadcast_state()
		return request_id
	return ""

func _spectator_private_state():
	return {
		spectator = true,
		seat_index = NetworkProtocol.SPECTATOR_SEAT_INDEX,
		legal_actions = []
	}

func broadcast_state():
	if mode != Mode.HOST:
		return
	var public_state = _build_public_state()
	for peer_id in connected_peers.keys():
		var seat = seat_registry.get_seat_for_peer(peer_id)
		var is_spectator = seat == null and bool(connected_peers[peer_id].get("spectator", false))
		var private_state = _spectator_private_state() if is_spectator else _build_private_state(seat.seat_index if seat != null else -1)
		var sync_payload = NetworkProtocol.build_state_sync(public_state, private_state)
		_send_to_peer(peer_id, sync_payload)

func handle_host_message(peer_id, payload):
	var message_type = str(payload.get("type", ""))
	if message_type == NetworkProtocol.MESSAGE_HANDSHAKE:
		var device_id = str(payload.get("device_id", ""))
		var device_name = str(payload.get("device_name", "Remote Client"))
		connected_peers[peer_id] = {
			peer_id = peer_id,
			device_id = device_id,
			device_name = device_name
		}
		var rebound_seat = seat_registry.rebind_on_reconnect(peer_id, device_id)
		peer_connected_to_host.emit(peer_id, connected_peers[peer_id])
		var seats_roster = seat_registry.to_public_list()
		var ack = {
			type = NetworkProtocol.MESSAGE_HANDSHAKE_ACK,
			peer_id = peer_id,
			seat_index = rebound_seat,
			host_title = _host_title,
			seats = seats_roster
		}
		_send_to_peer(peer_id, ack)
		var public_state = _build_public_state()
		if rebound_seat != -1:
			_send_to_peer(peer_id, NetworkProtocol.build_seat_assigned(rebound_seat, true, "Reconnected to seat", seats_roster))
			var private_state = _build_private_state(rebound_seat)
			_send_to_peer(peer_id, NetworkProtocol.build_state_sync(public_state, private_state))
			seat_roster_changed.emit(seats_roster)
			broadcast_state()
		else:
			_send_to_peer(peer_id, NetworkProtocol.build_state_sync(public_state, {}))
		return ack
	if message_type == NetworkProtocol.MESSAGE_SEAT_CLAIM:
		var claimed_seat = int(payload.get("seat_index", -1))
		var peer_info = connected_peers.get(peer_id, {})
		var claim_device_id = str(peer_info.get("device_id", ""))
		if claimed_seat == NetworkProtocol.SPECTATOR_SEAT_INDEX:
			var previous_seat = seat_registry.unbind_peer(peer_id)
			if connected_peers.has(peer_id):
				connected_peers[peer_id]["spectator"] = true
			var seats_now = seat_registry.to_public_list()
			var spectator_response = NetworkProtocol.build_seat_assigned(NetworkProtocol.SPECTATOR_SEAT_INDEX, true, "Joined as spectator", seats_now)
			_send_to_peer(peer_id, spectator_response)
			_send_to_peer(peer_id, NetworkProtocol.build_state_sync(_build_public_state(), _spectator_private_state()))
			if previous_seat >= 0:
				peer_disconnected_from_host.emit(peer_id, previous_seat)
				seat_roster_changed.emit(seats_now)
				broadcast_state()
			return spectator_response
		var existing_seat = seat_registry.get_seat_for_peer(peer_id)
		if existing_seat != null and existing_seat.seat_index != claimed_seat:
			var locked_response = NetworkProtocol.build_seat_assigned(existing_seat.seat_index, false, "Already locked to seat " + str(existing_seat.seat_index + 1), seat_registry.to_public_list())
			_send_to_peer(peer_id, locked_response)
			return locked_response
		var assigned_ok = seat_registry.assign_peer_to_seat(peer_id, claim_device_id, claimed_seat)
		var seats_after = seat_registry.to_public_list()
		if assigned_ok:
			if connected_peers.has(peer_id):
				connected_peers[peer_id]["spectator"] = false
			var assigned_response = NetworkProtocol.build_seat_assigned(claimed_seat, true, "Assigned to seat " + str(claimed_seat + 1), seats_after)
			_send_to_peer(peer_id, assigned_response)
			seat_roster_changed.emit(seats_after)
			broadcast_state()
			return assigned_response
		var unavailable_response = NetworkProtocol.build_seat_assigned(-1, false, "Seat is unavailable", seats_after)
		_send_to_peer(peer_id, unavailable_response)
		return unavailable_response
	if message_type == NetworkProtocol.MESSAGE_ACTION_REQUEST:
		var seat = seat_registry.get_seat_for_peer(peer_id)
		var request_id = str(payload.get("request_id", ""))
		if seat == null:
			var is_spectator = bool(connected_peers.get(peer_id, {}).get("spectator", false))
			var denied_message = "Spectators cannot commit actions" if is_spectator else "No seat assigned to this client"
			var denied = NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, denied_message)
			_send_to_peer(peer_id, denied)
			return denied
		var requested_seat = int(payload.get("seat_index", -1))
		if requested_seat >= 0 and requested_seat != seat.seat_index:
			var wrong_seat = NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_NOT_YOUR_TURN, "Cannot act for another seat")
			_send_to_peer(peer_id, wrong_seat)
			return wrong_seat
		var result = handle_host_action_from_seat(seat.seat_index, payload)
		_send_to_peer(peer_id, result)
		if result.accepted:
			broadcast_state()
		return result
	return {}

func handle_host_action_from_seat(seat_index, payload):
	var request_id = str(payload.get("request_id", ""))
	var action_name = str(payload.get("action", ""))
	if not NetworkProtocol.is_valid_action_name(action_name):
		return NetworkProtocol.build_action_result(request_id, false, NetworkProtocol.ERROR_UNKNOWN_ACTION, "Unsupported action: " + action_name)
	if _action_validator.is_valid():
		var validation = _action_validator.call(seat_index, action_name, payload.get("parameters", {}))
		var accepted = bool(validation.get("accepted", false))
		var error_code = str(validation.get("error_code", ""))
		var message = str(validation.get("message", ""))
		var details = validation.get("details", {})
		return NetworkProtocol.build_action_result(request_id, accepted, error_code, message, details)
	return NetworkProtocol.build_action_result(request_id, true, "", "Action accepted")

func build_state_payload_for_seat(seat_index):
	return NetworkProtocol.build_state_sync(_build_public_state(), _build_private_state(seat_index))

func _build_public_state():
	if _state_provider.is_valid():
		var provided = _state_provider.call(-1)
		if typeof(provided) == TYPE_DICTIONARY and provided.has("public_state"):
			return provided.public_state
	return {
		host_title = _host_title,
		seats = seat_registry.to_public_list(),
		phase = "setup",
		step = 1
	}

func _build_private_state(seat_index):
	if seat_index < 0:
		return {}
	if _state_provider.is_valid():
		var provided = _state_provider.call(seat_index)
		if typeof(provided) == TYPE_DICTIONARY and provided.has("private_state"):
			return provided.private_state
	var seat = seat_registry.get_seat(seat_index)
	if seat == null:
		return {}
	return {
		seat_index = seat_index,
		player_name = seat.player_name,
		color = seat.color,
		elektro = 50,
		plants = [],
		legal_actions = []
	}

func _send_to_peer(peer_id, payload):
	if mode == Mode.HOST and multiplayer.has_multiplayer_peer() and connected_peers.has(peer_id):
		if multiplayer.get_peers().has(peer_id):
			_receive_host_packet.rpc_id(peer_id, JSON.stringify(payload))

@rpc("any_peer", "reliable")
func _receive_client_packet(json_text):
	if mode != Mode.HOST:
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var parsed = NetworkProtocol.normalize_json_numbers(JSON.parse_string(json_text))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	handle_host_message(sender_id, parsed)

@rpc("authority", "reliable")
func _receive_host_packet(json_text):
	var parsed = NetworkProtocol.normalize_json_numbers(JSON.parse_string(json_text))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var message_type = str(parsed.get("type", ""))
	if message_type == NetworkProtocol.MESSAGE_HANDSHAKE_ACK:
		local_seat_index = int(parsed.get("seat_index", -1))
		if local_seat_index >= 0:
			_desired_seat_index = local_seat_index
		elif _desired_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX:
			join_as_spectator()
		elif _desired_seat_index >= 0:
			claim_seat(_desired_seat_index)
		seat_roster_received.emit(parsed.get("seats", []), local_seat_index, str(parsed.get("host_title", "")))
	elif message_type == NetworkProtocol.MESSAGE_SEAT_ASSIGNED:
		var assigned_ok = bool(parsed.get("accepted", false))
		var assigned_seat = int(parsed.get("seat_index", -1))
		if assigned_ok:
			local_seat_index = assigned_seat
			_desired_seat_index = assigned_seat
		seat_assigned_received.emit(assigned_seat, assigned_ok, str(parsed.get("message", "")))
		if parsed.has("seats"):
			seat_roster_received.emit(parsed.get("seats", []), local_seat_index, "")
	elif message_type == NetworkProtocol.MESSAGE_STATE_SYNC:
		last_public_state = parsed.get("public_state", {})
		var incoming_private = parsed.get("private_state", {})
		var is_spectator_sync = local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX and typeof(incoming_private) == TYPE_DICTIONARY and bool(incoming_private.get("spectator", false))
		if not is_spectator_sync and (local_seat_index < 0 or (typeof(incoming_private) == TYPE_DICTIONARY and not incoming_private.is_empty() and int(incoming_private.get("seat_index", -1)) != local_seat_index)):
			incoming_private = {}
		last_private_state = incoming_private
		state_received.emit(last_public_state, last_private_state)
	elif message_type == NetworkProtocol.MESSAGE_ACTION_RESULT:
		action_result_received.emit(parsed)

func _connect_multiplayer_signals():
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func _disconnect_multiplayer_signals():
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	if multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.disconnect(_on_connected_to_server)
	if multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)

func _on_peer_connected(peer_id):
	if mode == Mode.HOST:
		connected_peers[peer_id] = {
			peer_id = peer_id,
			device_id = "",
			device_name = "Pending Handshake"
		}

func _on_peer_disconnected(peer_id):
	if mode == Mode.HOST:
		connected_peers.erase(peer_id)
		var unbound_seat = seat_registry.unbind_peer(peer_id)
		if unbound_seat >= 0:
			seat_roster_changed.emit(seat_registry.to_public_list())
		peer_disconnected_from_host.emit(peer_id, unbound_seat)

func _on_connected_to_server():
	if mode == Mode.CLIENT:
		var handshake = NetworkProtocol.build_handshake(local_device_id, local_device_name)
		_receive_client_packet.rpc_id(1, JSON.stringify(handshake))
		client_connected.emit()

func _on_server_disconnected():
	if mode == Mode.CLIENT:
		client_disconnected.emit()

func _start_discovery_server():
	_discovery_server = PacketPeerUDP.new()
	_discovery_server.bind(DISCOVERY_PORT)

func _poll_discovery_server():
	if _discovery_server == null:
		return
	while _discovery_server.get_available_packet_count() > 0:
		var packet_text = _discovery_server.get_packet().get_string_from_utf8()
		var remote_ip = _discovery_server.get_packet_ip()
		var remote_port = _discovery_server.get_packet_port()
		if packet_text == DISCOVERY_MAGIC:
			var response = JSON.stringify({
				host_title = _host_title,
				port = _host_port,
				seat_count = seat_registry.seats.size()
			})
			_discovery_server.set_dest_address(remote_ip, remote_port)
			_discovery_server.put_packet(response.to_utf8_buffer())

func _poll_discovery_client():
	if _discovery_client == null:
		return
	while _discovery_client.get_available_packet_count() > 0:
		var packet_text = _discovery_client.get_packet().get_string_from_utf8()
		var remote_ip = _discovery_client.get_packet_ip()
		var parsed = NetworkProtocol.normalize_json_numbers(JSON.parse_string(packet_text))
		if typeof(parsed) == TYPE_DICTIONARY:
			parsed["address"] = remote_ip
			lan_host_discovered.emit(parsed)
