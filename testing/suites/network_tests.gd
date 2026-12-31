extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")

func run(runner):
	_test_networking_and_default_scene(runner)
	_test_live_host_handshake_and_multi_seat(runner)
	_test_spectator_client(runner)
	_test_protocol_undo_and_confirmation_details(runner)
	_test_seat_scoped_network_undo_and_state(runner)
	_test_client_confirmation_dialog_and_undo_ui(runner)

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

	var host_remote_pass = host_board._commit_local_action(NetworkProtocol.ACTION_PASS_AUCTION, { confirm_hidden_info = true })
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

func _test_protocol_undo_and_confirmation_details(runner):
	runner.assert_true(NetworkProtocol.is_valid_action_name("undo"), "NetworkProtocol recognizes undo as valid action")
	var plain_result = NetworkProtocol.build_action_result("req_plain", true, "", "OK")
	runner.assert_true(not plain_result.has("details"), "4-arg build_action_result omits empty details for backward compatibility")

	var confirm_result = NetworkProtocol.build_action_result(
		"req_conf",
		false,
		NetworkProtocol.ERROR_CONFIRMATION_REQUIRED,
		"Draws a power plant",
		{ confirmation_reasons = ["Draws a power plant"], action_name = "pass_auction", parameters = {} }
	)
	runner.assert_true(confirm_result.get("error_code", "") == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED, "build_action_result preserves ERROR_CONFIRMATION_REQUIRED")
	runner.assert_true(confirm_result.get("details", {}).get("confirmation_reasons", []) == ["Draws a power plant"], "build_action_result preserves confirmation_reasons in details")

	VW.Network.stop_network()
	VW.Network.mode = VW.Network.Mode.HOST
	VW.Network.seat_registry.configure_seats([
		{ player_name = "SeatZero", color = "red", control_mode = SeatRegistry.CONTROL_REMOTE },
		{ player_name = "SeatOne", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE }
	])
	VW.Network.seat_registry.assign_peer_to_seat(401, "dev_undo_a", 0)
	VW.Network.handle_host_message(402, NetworkProtocol.build_handshake("dev_spec", "Spectator"))
	VW.Network.handle_host_message(402, NetworkProtocol.build_seat_claim(NetworkProtocol.SPECTATOR_SEAT_INDEX))
	VW.Network.set_action_validator(func(_seat, _action, _params):
		return {
			accepted = false,
			error_code = NetworkProtocol.ERROR_CONFIRMATION_REQUIRED,
			message = "Draws a power plant",
			details = { confirmation_reasons = ["Draws a power plant"], action_name = "pass_auction", parameters = {} }
		}
	)
	var forwarded = VW.Network.handle_host_action_from_seat(0, NetworkProtocol.build_action_request("req_fwd", NetworkProtocol.ACTION_PASS_AUCTION, {}))
	runner.assert_true(str(forwarded.get("error_code", "")) == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED, "handle_host_action_from_seat preserves ERROR_CONFIRMATION_REQUIRED")
	runner.assert_true(forwarded.get("details", {}).get("confirmation_reasons", []) == ["Draws a power plant"], "handle_host_action_from_seat preserves details.confirmation_reasons")

	var spectator_undo = VW.Network.handle_host_message(402, NetworkProtocol.build_action_request("req_spec_undo", NetworkProtocol.ACTION_UNDO, {}))
	runner.assert_true(not bool(spectator_undo.get("accepted", true)) and str(spectator_undo.get("error_code", "")) == NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Spectator ACTION_UNDO is rejected")
	var unassigned_undo = VW.Network.handle_host_message(499, NetworkProtocol.build_action_request("req_unassigned_undo", NetworkProtocol.ACTION_UNDO, {}))
	runner.assert_true(not bool(unassigned_undo.get("accepted", true)) and str(unassigned_undo.get("error_code", "")) == NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Unassigned peer ACTION_UNDO is rejected")

	VW.Network.set_action_validator(Callable())
	VW.Network.stop_network()

func _test_seat_scoped_network_undo_and_state(runner):
	VW.Network.stop_network()
	var HostBoardScript = load("res://script/scene/game/host_board.gd")
	var created_match = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "RemoteZero", color = "red", control_mode = SeatRegistry.CONTROL_REMOTE },
			{ player_name = "RemoteOne", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE }
		]
	})
	var host_board = HostBoardScript.new()
	runner.add_child(host_board)

	var match_state = host_board._game_state
	match_state["phase"] = 3
	match_state["turn_order"] = [0, 1]
	match_state["active_turn_position"] = 0
	match_state["players"][0]["plants"] = [4]
	match_state["players"][1]["plants"] = [3]

	VW.Network.handle_host_message(501, NetworkProtocol.build_handshake("dev_zero", "Phone Zero"))
	VW.Network.handle_host_message(501, NetworkProtocol.build_seat_claim(0))
	VW.Network.handle_host_message(502, NetworkProtocol.build_handshake("dev_one", "Phone One"))
	VW.Network.handle_host_message(502, NetworkProtocol.build_seat_claim(1))

	var buy_result = VW.Network.handle_host_message(501, NetworkProtocol.build_action_request("req_buy_zero", NetworkProtocol.ACTION_BUY_RESOURCE, {
		placements = [{ resource = "coal", plant_number = 4 }],
		end_phase = true
	}))
	runner.assert_true(bool(buy_result.get("accepted", false)), "Seat 0 buys coal and ends Phase 3")
	runner.assert_true(GameEngine.active_seat(match_state) == 1, "Active seat advances to Seat 1 after Seat 0 ends Phase 3")

	var sync_zero = VW.Network.build_state_payload_for_seat(0)
	var sync_one = VW.Network.build_state_payload_for_seat(1)
	runner.assert_true(bool(sync_zero.private_state.get("can_undo", false)), "Seat 0 has private_state.can_undo == true")
	runner.assert_true(NetworkProtocol.ACTION_UNDO in sync_zero.private_state.get("legal_actions", []), "Seat 0 legal_actions includes undo even when not active seat")
	runner.assert_true(not bool(sync_one.private_state.get("can_undo", true)), "Seat 1 has private_state.can_undo == false")
	runner.assert_true(not (NetworkProtocol.ACTION_UNDO in sync_one.private_state.get("legal_actions", [])), "Seat 1 legal_actions does not include undo")

	var seat_one_undo = VW.Network.handle_host_message(502, NetworkProtocol.build_action_request("req_undo_one", NetworkProtocol.ACTION_UNDO, {}))
	runner.assert_true(not bool(seat_one_undo.get("accepted", true)) and str(seat_one_undo.get("error_code", "")) == NetworkProtocol.ERROR_ILLEGAL_ACTION, "Seat 1 cannot undo Seat 0 action")

	var seat_zero_undo = VW.Network.handle_host_message(501, NetworkProtocol.build_action_request("req_undo_zero", NetworkProtocol.ACTION_UNDO, {}))
	runner.assert_true(bool(seat_zero_undo.get("accepted", false)), "Seat 0 can undo own Phase 3 action after turn moved")
	runner.assert_true(int(match_state.get("phase", 0)) == 3 and GameEngine.active_seat(match_state) == 0, "Seat 0 undo restores Phase 3 and active seat 0")

	runner.remove_child(host_board)
	host_board.free()
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	VW.Network.stop_network()
	VW.GameLibrary.delete_saved_game(created_match.game_id)

func _test_client_confirmation_dialog_and_undo_ui(runner):
	VW.Settings.load()
	VW.Chrome.set_gamepad_active(true)
	VW.Network.stop_network()
	var HostBoardScript = load("res://script/scene/game/host_board.gd")
	var ClientScreenScript = load("res://script/scene/game/client_screen.gd")
	var created_match = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "HostZero", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
			{ player_name = "ClientOne", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE }
		]
	})
	var host_board = HostBoardScript.new()
	runner.add_child(host_board)

	VW.Network.handle_host_message(601, NetworkProtocol.build_handshake("dev_client_one", "Client One"))
	VW.Network.handle_host_message(601, NetworkProtocol.build_seat_claim(1))

	var nomination = VW.Network.handle_host_message(601, NetworkProtocol.build_action_request("req_nom", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }, 0))
	runner.assert_true(not bool(nomination.get("accepted", true)), "Client One cannot nominate for Seat 0")
	var host_nom = host_board._commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(bool(host_nom.get("accepted", false)), "Host nominates plant 3 for Seat 0")

	var pass_without_confirm = VW.Network.handle_host_message(601, NetworkProtocol.build_action_request("req_pass_auction", NetworkProtocol.ACTION_PASS_AUCTION, {}))
	runner.assert_true(not bool(pass_without_confirm.get("accepted", true)), "Auction-completing pass without confirmation is rejected")
	runner.assert_true(str(pass_without_confirm.get("error_code", "")) == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED, "Host returns ERROR_CONFIRMATION_REQUIRED for plant draw")

	var client_screen = ClientScreenScript.new()
	runner.add_child(client_screen)
	var initial_payload = VW.Network.build_state_payload_for_seat(1)
	client_screen.apply_state(initial_payload.public_state, initial_payload.private_state)
	runner.assert_true(client_screen._undo_button != null and client_screen._undo_button.disabled, "Client Undo button starts disabled when can_undo is false")

	client_screen._on_action_result(pass_without_confirm)
	runner.assert_true(client_screen._confirmation_dialog != null and is_instance_valid(client_screen._confirmation_dialog), "ClientScreen opens ConfirmationDialog on ERROR_CONFIRMATION_REQUIRED")
	runner.assert_true(client_screen._confirmation_dialog.get_cancel_button().has_focus(), "Client immediately focuses Cancel")
	runner.assert_true(client_screen._confirmation_dialog.get_ok_button().icon == VW.Assets.get_gamepad_trigger_texture("right"), "Client Confirm shows Right Trigger")
	client_screen._confirmation_dialog.canceled.emit()
	runner.assert_true(client_screen._feedback_label.text == "Action cancelled.", "Canceling confirmation dialog updates feedback without mutating host")
	runner.assert_true(bool(host_board._game_state.auction.active), "Host auction remains active after client cancels confirmation")

	VW.Settings.change("gamepad_controls", "permanent_action", JOY_BUTTON_Y)
	VW.Settings.apply_keybinds()
	client_screen._on_action_result(pass_without_confirm)
	var confirmed_payload = client_screen._pending_confirmation_payload.duplicate(true)
	runner.assert_true(str(confirmed_payload.get("action_name", "")) == NetworkProtocol.ACTION_PASS_AUCTION, "Pending confirmation payload stores action_name")
	runner.assert_true(client_screen._confirmation_dialog.get_ok_button().icon == VW.Assets.get_gamepad_button_texture(JOY_BUTTON_Y), "Client Confirm reflects the rebound Permanent Action")
	var permanent_button = InputEventJoypadButton.new()
	permanent_button.button_index = JOY_BUTTON_Y
	permanent_button.pressed = true
	runner.get_viewport().push_input(permanent_button)
	runner.assert_true(client_screen._confirmation_dialog == null and client_screen._feedback_label.text.begins_with("Sent confirmed action"), "Rebound Permanent Action submits the pending client action")
	VW.Settings.reset_bindings_to_default()
	VW.Chrome.set_gamepad_active(false)
	runner.assert_true(not host_board._game_state.auction.active and created_match.players[0].plants.has(3), "Host accepts the client's confirmed pass and completes the auction")

	var after_confirm_payload = VW.Network.build_state_payload_for_seat(1)
	runner.assert_true(not bool(after_confirm_payload.private_state.get("can_undo", true)), "Host clears can_undo after hidden info reveal")
	client_screen.apply_state(after_confirm_payload.public_state, after_confirm_payload.private_state)
	runner.assert_true(client_screen._undo_button.disabled, "Client Undo button remains disabled after hidden info reveal")

	var undo_public_state = after_confirm_payload.public_state.duplicate(true)
	undo_public_state["action_seq"] = int(undo_public_state.get("action_seq", 0)) + 1
	undo_public_state["last_action_event"] = {
		seq = undo_public_state["action_seq"],
		action_type = "undo",
		summary = "Undid buy coal"
	}
	client_screen._update_client_visual_feedback(undo_public_state, 1, false)
	runner.assert_true(client_screen._action_ribbon_label.text == "Undid buy coal", "Client action ribbon displays undo summary cleanly")

	runner.remove_child(client_screen)
	client_screen.free()
	runner.remove_child(host_board)
	host_board.free()
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	VW.Network.stop_network()
	VW.GameLibrary.delete_saved_game(created_match.game_id)
