extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")

func run(runner):
	_test_networking_and_default_scene(runner)
	_test_live_host_handshake_and_multi_seat(runner)
	_test_spectator_client(runner)

func _test_networking_and_default_scene(runner):
	var registry = SeatRegistry.new()
	registry.configure_seats([
		{ player_name = "Local", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
		{ player_name = "Remote", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE }
	])
	registry.assign_peer_to_seat(77, "phone_1", 1)
	registry.unbind_peer(77)
	runner.assert_true(registry.rebind_on_reconnect(88, "phone_1") == 1, "Seat hot-swap reconnects to seat 1")
	runner.assert_true(VW.Scenes.FIRST_SCENE == VW.Scenes.MAIN_MENU, "Default FIRST_SCENE is MAIN_MENU")

func _test_live_host_handshake_and_multi_seat(runner):
	var HostBoardScript = load("res://script/scene/game/host_board.gd")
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
	var host_board = HostBoardScript.new()
	runner.add_child(host_board)

	runner.assert_true(VW.Network.mode == VW.Network.Mode.HOST, "HostBoard starts ENet Host mode")
	var state_for_seat_one = VW.Network.build_state_payload_for_seat(1)
	var public_state = state_for_seat_one.get("public_state", {})
	var private_state_one = state_for_seat_one.get("private_state", {})
	runner.assert_true(int(public_state.get("active_seat", -1)) == 0 and public_state.has("actual_market") and public_state.has("history"), "Host state provider populates public_state")
	runner.assert_true(int(private_state_one.get("seat_index", -1)) == 1 and int(private_state_one.get("elektro", 0)) == 50, "Host state provider populates per-seat private_state")

	var handshake_a = VW.Network.handle_host_message(101, NetworkProtocol.build_handshake("dev_a", "Phone A"))
	runner.assert_true(int(handshake_a.get("seat_index", -1)) == -1 and handshake_a.get("seats", []).size() == 3, "Handshake returns seat roster before claim")
	var handshake_b = VW.Network.handle_host_message(102, NetworkProtocol.build_handshake("dev_b", "Phone B"))
	runner.assert_true(int(handshake_b.get("seat_index", -1)) == -1, "Second client handshake starts unassigned")

	var claim_a = VW.Network.handle_host_message(101, NetworkProtocol.build_seat_claim(1))
	runner.assert_true(bool(claim_a.get("accepted", false)) and int(claim_a.get("seat_index", -1)) == 1, "Client A claims Seat 1")
	var steal_a = VW.Network.handle_host_message(102, NetworkProtocol.build_seat_claim(1))
	runner.assert_true(not bool(steal_a.get("accepted", true)), "Client B cannot steal occupied Seat 1")
	var switch_a = VW.Network.handle_host_message(101, NetworkProtocol.build_seat_claim(2))
	runner.assert_true(not bool(switch_a.get("accepted", true)), "Client A is locked to Seat 1")
	var claim_b = VW.Network.handle_host_message(102, NetworkProtocol.build_seat_claim(2))
	runner.assert_true(bool(claim_b.get("accepted", false)) and int(claim_b.get("seat_index", -1)) == 2, "Client B claims Seat 2")

	var unassigned_request = VW.Network.handle_host_message(103, NetworkProtocol.build_action_request("r0", NetworkProtocol.ACTION_PASS_PHASE, {}))
	runner.assert_true(not bool(unassigned_request.get("accepted", true)) and str(unassigned_request.get("error_code", "")) == NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Unassigned peer rejected with NO_SEAT_ASSIGNED")

	var out_of_seat_request = VW.Network.handle_host_message(101, NetworkProtocol.build_action_request("r1", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }, 2))
	runner.assert_true(not bool(out_of_seat_request.get("accepted", true)) and str(out_of_seat_request.get("error_code", "")) == NetworkProtocol.ERROR_NOT_YOUR_TURN, "Forced out-of-seat request rejected with NOT_YOUR_TURN")

	var out_of_turn_request = VW.Network.handle_host_message(101, NetworkProtocol.build_action_request("r2", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }))
	runner.assert_true(not bool(out_of_turn_request.get("accepted", true)) and str(out_of_turn_request.get("error_code", "")) == NetworkProtocol.ERROR_NOT_YOUR_TURN, "Client A out-of-turn request rejected with NOT_YOUR_TURN")

	var host_local_nomination = host_board._commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(bool(host_local_nomination.get("accepted", false)), "Host plays Seat 0 (Local)")
	runner.assert_true(GameEngine.active_seat(created_match) == 1, "Turn advances to Seat 1 (Guest A)")

	var remote_bid = VW.Network.handle_host_message(101, NetworkProtocol.build_action_request("r3", NetworkProtocol.ACTION_PASS_AUCTION, {}))
	runner.assert_true(bool(remote_bid.get("accepted", false)), "Client A commits action on its own turn")
	runner.assert_true(GameEngine.active_seat(created_match) == 2, "Turn advances to Seat 2 (Guest B)")

	var host_remote_pass = host_board._commit_local_action(NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(bool(host_remote_pass.get("accepted", false)), "Host can act on behalf of Guest Seat 2")
	runner.assert_true(GameEngine.active_seat(created_match) == 1, "Auction resolves to Seat 0 and turn advances to Seat 1")

	var host_via_network = VW.Network.send_action_request(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	runner.assert_true(host_via_network != "" and bool(created_match.auction.active), "Host send_action_request uses active seat instead of hardcoded seat 0")

	runner.remove_child(host_board)
	host_board.free()
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	VW.Network.stop_network()
	VW.GameLibrary.delete_saved_game(created_match.game_id)
	runner.assert_true(VW.Network.mode == VW.Network.Mode.NONE, "stop_network resets Host mode to NONE")

func _test_spectator_client(runner):
	VW.Network.stop_network()
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var host_board = HostBoard.new()
	host_board._game_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Host Seat", color = "red", control_mode = "local" },
			{ player_name = "Remote Seat", color = "blue", control_mode = "local" }
		]
	})
	VW.Network.mode = VW.Network.Mode.HOST
	VW.Network.seat_registry.configure_seats(host_board._game_state.players)
	VW.Network.set_state_provider(Callable(host_board, "_provide_network_state"))
	VW.Network.set_action_validator(Callable(host_board, "_validate_and_apply_network_action"))

	var ack = VW.Network.handle_host_message(301, NetworkProtocol.build_handshake("spectator-dev", "Tablet Spectator"))
	runner.assert_true(int(ack.get("seat_index", -99)) == -1, "Spectator handshake starts unassigned")

	var spectator_assigned = VW.Network.handle_host_message(301, NetworkProtocol.build_seat_claim(NetworkProtocol.SPECTATOR_SEAT_INDEX))
	runner.assert_true(bool(spectator_assigned.get("accepted", false)) and int(spectator_assigned.get("seat_index", 0)) == NetworkProtocol.SPECTATOR_SEAT_INDEX, "Client can join as spectator")
	runner.assert_true(VW.Network.seat_registry.get_seat_for_peer(301) == null, "Spectator does not occupy any player seat")

	var denied_action = VW.Network.handle_host_message(301, NetworkProtocol.build_action_request("req_spec_1", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }, 0))
	runner.assert_true(not bool(denied_action.get("accepted", true)) and str(denied_action.get("error_code", "")) == NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Spectator action request is rejected")

	var state_payload = host_board._provide_network_state(-1)
	var ClientScreen = load("res://script/scene/game/client_screen.gd")
	var client_screen = ClientScreen.new()
	runner.add_child(client_screen)
	client_screen.apply_state(state_payload.public_state, { spectator = true, seat_index = NetworkProtocol.SPECTATOR_SEAT_INDEX, legal_actions = [] })
	runner.assert_true(client_screen._plant_market_panel._read_only and client_screen._resource_market_panel._read_only, "Spectator ClientScreen locks Plant and Resource markets to read-only")
	runner.assert_true(client_screen._plant_market_panel._actual_row.get_child_count() == 4, "Spectator ClientScreen displays full actual plant market")
	runner.assert_true(client_screen._dashboard_view._status_label.text.begins_with("Spectator (Read-Only)"), "Spectator Dashboard displays Spectator Read-Only status")
	client_screen.queue_free()

	VW.Network.stop_network()
	host_board.queue_free()
