extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")
const NetworkScript = preload("res://script/singleton/network.gd")
const HostBoardScript = preload("res://script/scene/game/host_board.gd")

const TEST_PORT = 4299

func run(runner):
	await _test_enet_loopback_multiplayer(runner)

func _create_client_branch(runner, branch_name):
	var root_node = Node.new()
	root_node.name = branch_name
	runner.add_child(root_node)

	var multiplayer_api = SceneMultiplayer.new()
	multiplayer_api.root_path = root_node.get_path()
	runner.get_tree().set_multiplayer(multiplayer_api, root_node.get_path())

	var vw_node = Node.new()
	vw_node.name = "VW"
	root_node.add_child(vw_node)

	var net_node = NetworkScript.new()
	net_node.name = "network"
	vw_node.add_child(net_node)

	return {
		root = root_node,
		multiplayer_api = multiplayer_api,
		network = net_node
	}

func _destroy_client_branch(runner, branch):
	if branch.network != null:
		branch.network.stop_network()
	if branch.root != null and is_instance_valid(branch.root):
		runner.get_tree().set_multiplayer(null, branch.root.get_path())
		runner.remove_child(branch.root)
		branch.root.free()

func _wait_until(runner, predicate, max_frames = 180):
	for _frame in range(max_frames):
		if predicate.call():
			return true
		await runner.get_tree().process_frame
	return predicate.call()

func _test_enet_loopback_multiplayer(runner):
	VW.Network.stop_network()
	var match_config = {
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "HostSeat", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
			{ player_name = "GuestA", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE },
			{ player_name = "GuestB", color = "green", control_mode = SeatRegistry.CONTROL_REMOTE }
		]
	}
	var created_match = VW.GameLibrary.create_new_game(match_config)
	created_match.players[1].elektro = 50
	created_match.players[2].elektro = 77

	var host_error = VW.Network.start_host(TEST_PORT, "ENet Loopback Test")
	runner.assert_true(host_error == OK, "ENet Host starts on loopback port")

	var host_board = HostBoardScript.new()
	runner.add_child(host_board)

	var client_a = _create_client_branch(runner, "ClientBranchA")
	var client_b = _create_client_branch(runner, "ClientBranchB")

	var roster_a = []
	var roster_b = []
	var results_a = []
	var results_b = []
	var sync_count_a = [0]
	var sync_count_b = [0]

	client_a.network.seat_roster_received.connect(func(seats, _assigned, _title): roster_a.assign(seats))
	client_b.network.seat_roster_received.connect(func(seats, _assigned, _title): roster_b.assign(seats))
	client_a.network.action_result_received.connect(func(res): results_a.append(res))
	client_b.network.action_result_received.connect(func(res): results_b.append(res))
	client_a.network.state_received.connect(func(_pub, _priv): sync_count_a[0] += 1)
	client_b.network.state_received.connect(func(_pub, _priv): sync_count_b[0] += 1)

	var err_a = client_a.network.start_client("127.0.0.1", TEST_PORT, "enet_dev_a", "Client A")
	var err_b = client_b.network.start_client("127.0.0.1", TEST_PORT, "enet_dev_b", "Client B")
	runner.assert_true(err_a == OK and err_b == OK, "Both ENet clients initiate loopback connection")

	var connected_both = await _wait_until(runner, func():
		return not roster_a.is_empty() and not roster_b.is_empty() and sync_count_a[0] >= 1 and sync_count_b[0] >= 1
	)
	runner.assert_true(connected_both, "ENet handshake and initial state_sync delivered to both clients")

	client_a.network.claim_seat(1)
	client_b.network.claim_seat(2)
	var claimed_both = await _wait_until(runner, func():
		return client_a.network.local_seat_index == 1 and client_b.network.local_seat_index == 2 and not client_a.network.last_private_state.is_empty() and not client_b.network.last_private_state.is_empty()
	)
	runner.assert_true(claimed_both, "ENet clients claim Seat 1 and Seat 2 with private state sync")

	runner.assert_true(int(client_a.network.last_private_state.get("seat_index", -1)) == 1 and int(client_a.network.last_private_state.get("elektro", -1)) == 50, "Client A receives only Seat 1 private Elektro (50E)")
	runner.assert_true(int(client_b.network.last_private_state.get("seat_index", -1)) == 2 and int(client_b.network.last_private_state.get("elektro", -1)) == 77, "Client B receives only Seat 2 private Elektro (77E)")
	runner.assert_true(not client_a.network.last_public_state.has("legal_actions") and not client_b.network.last_public_state.has("legal_actions"), "Public state omits private legal_actions")

	results_a.clear()
	var forged_payload = NetworkProtocol.build_action_request("forged_1", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }, 2)
	client_a.network._receive_client_packet.rpc_id(1, JSON.stringify(forged_payload))
	var got_forged_rejection = await _wait_until(runner, func(): return not results_a.is_empty())
	runner.assert_true(got_forged_rejection and not bool(results_a[0].get("accepted", true)) and str(results_a[0].get("error_code", "")) == NetworkProtocol.ERROR_NOT_YOUR_TURN, "ENet Host rejects forged cross-seat action from Client A")

	results_a.clear()
	client_a.network.send_action_request(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	var got_turn_rejection = await _wait_until(runner, func(): return not results_a.is_empty())
	runner.assert_true(got_turn_rejection and not bool(results_a[0].get("accepted", true)) and str(results_a[0].get("error_code", "")) == NetworkProtocol.ERROR_NOT_YOUR_TURN, "ENet Host rejects out-of-turn action from Client A")

	var before_host_sync_a = sync_count_a[0]
	var before_host_sync_b = sync_count_b[0]
	var host_nom = host_board._commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(bool(host_nom.get("accepted", false)), "Host commits Seat 0 nomination")
	var synced_after_host = await _wait_until(runner, func():
		return sync_count_a[0] > before_host_sync_a and sync_count_b[0] > before_host_sync_b and int(client_a.network.last_public_state.get("active_seat", -1)) == 1
	)
	runner.assert_true(synced_after_host, "ENet Host broadcasts active_seat=1 to both clients")

	results_a.clear()
	var before_a_pass_sync_b = sync_count_b[0]
	client_a.network.send_action_request(NetworkProtocol.ACTION_PASS_AUCTION, {})
	var client_a_committed = await _wait_until(runner, func():
		return not results_a.is_empty() and sync_count_b[0] > before_a_pass_sync_b and int(client_b.network.last_public_state.get("active_seat", -1)) == 2
	)
	runner.assert_true(client_a_committed and bool(results_a[0].get("accepted", false)), "Client A commits valid pass over ENet and Host broadcasts active_seat=2")

	client_a.network._peer.get_peer(1).peer_disconnect(0)
	var disconnected_on_host = false
	for _tick in range(50):
		var seat_one = VW.Network.seat_registry.get_seat(1)
		if seat_one != null and int(seat_one.peer_id) == 0 and not bool(seat_one.connected):
			disconnected_on_host = true
			break
		await runner.get_tree().create_timer(0.02).timeout
	client_a.network.stop_network()
	runner.assert_true(disconnected_on_host, "Host detects Client A ENet disconnect and unbinds peer")

	var reconnect_sync_a = [0]
	client_a.network.state_received.connect(func(_pub, _priv): reconnect_sync_a[0] += 1)
	var re_err = client_a.network.start_client("127.0.0.1", TEST_PORT, "enet_dev_a", "Client A Reconnected")
	runner.assert_true(re_err == OK, "Client A initiates ENet reconnect with same device_id")
	var reconnected_a = await _wait_until(runner, func():
		return client_a.network.local_seat_index == 1 and reconnect_sync_a[0] >= 1 and int(client_a.network.last_private_state.get("seat_index", -1)) == 1
	)
	runner.assert_true(reconnected_a, "Client A rebinds to Seat 1 by device_id with full state resync")

	var before_guest_act_a = sync_count_a[0]
	var before_guest_act_b = sync_count_b[0]
	var host_for_guest = host_board._commit_local_action(NetworkProtocol.ACTION_PASS_AUCTION, { confirm_hidden_info = true })
	runner.assert_true(bool(host_for_guest.get("accepted", false)), "Host acts on behalf of Guest Seat 2")
	var synced_after_guest = await _wait_until(runner, func():
		return sync_count_a[0] > before_guest_act_a and sync_count_b[0] > before_guest_act_b and int(client_a.network.last_public_state.get("active_seat", -1)) == 1 and created_match.players[0].plants.has(3)
	)
	runner.assert_true(synced_after_guest, "Host action on behalf of Seat 2 broadcasts auction win and next turn to all clients")
	runner.assert_true(client_a.network.last_private_state.has("plant_resources") and client_a.network.last_public_state.players[0].has("plant_resources"), "ENet state_sync includes plant_resources in public and private state")
	runner.assert_true(host_board._seat_role_label(1, created_match.players[1]) == "Guest Connected - Host Control Available", "Host header role label shows Guest Connected after Seat 1 claimed")
	runner.assert_true(host_board._turn_label.text.find("Guest Connected") >= 0, "Host turn banner updates immediately to Guest Connected when active seat is claimed")

	client_a.network.join_as_spectator()
	var became_spectator = await _wait_until(runner, func():
		return client_a.network.local_seat_index == NetworkProtocol.SPECTATOR_SEAT_INDEX
	)
	runner.assert_true(became_spectator, "Claimed client can switch to Spectator mode")
	runner.assert_true(host_board._seat_role_label(1, created_match.players[1]) == "Guest Offline - Host Control", "Host role label reverts to Guest Offline after client switches to spectator")

	client_b.network.stop_network(false)
	var seat2_offline = await _wait_until(runner, func():
		return host_board._seat_role_label(2, created_match.players[2]) == "Guest Offline - Host Control"
	)
	runner.assert_true(seat2_offline, "Host role label updates to Guest Offline when client disconnects")
	runner.assert_true(client_b.network.attempt_auto_reconnect(), "Client auto-reconnect initiates after disconnect")
	var seat2_reconnected = await _wait_until(runner, func():
		return client_b.network.local_seat_index == 2 and host_board._seat_role_label(2, created_match.players[2]) == "Guest Connected - Host Control Available"
	)
	runner.assert_true(seat2_reconnected, "Client auto-reconnect restores Seat 2 and Host role label updates to Guest Connected")

	_destroy_client_branch(runner, client_a)
	_destroy_client_branch(runner, client_b)
	runner.remove_child(host_board)
	host_board.free()
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	VW.Network.stop_network()
	VW.GameLibrary.delete_saved_game(created_match.game_id)
	runner.assert_true(VW.Network.mode == VW.Network.Mode.NONE and VW.Network.connected_peers.is_empty(), "ENet loopback cleanup leaves zero leaked peers")
