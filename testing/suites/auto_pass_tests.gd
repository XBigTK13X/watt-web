extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")

func run(runner):
	_test_auctions(runner)
	_test_resources(runner)
	_test_building(runner)
	_test_special_costs(runner)
	_test_automa_turns(runner)

func _match():
	return GameEngine.create_match({
		map_id = "sample_map",
		active_regions = ["north", "south"],
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red" },
			{ player_name = "Bob", color = "blue", control_mode = "remote" },
			{ player_name = "Carol", color = "green" }
		]
	})

func _test_auctions(runner):
	var state = _match()
	state.players[1].elektro = 3
	state.players[2].elektro = 7
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 6 })
	runner.assert_true(GameEngine.active_seat(state) == 2 and state.auction.passed_seats == [1], "Unfunded bidder passes and the next bidder can afford the exact raise")
	var entry = state.structured_history.back()
	runner.assert_true(entry.action_type == "auto_pass" and entry.seat_index == 1 and entry.summary.contains("not enough Elektro") and entry.detail.contains("7 Elektro"), "Auto-pass history identifies the bidder, reason and minimum cost")
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_AUCTION)
	runner.assert_true(GameEngine.active_seat(state) == 1 and not state.auction.active and state.players[1].auto_pass_round == 1, "Passing a bid preserves a cheaper nomination and the round reminder")
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(state.auction.active and not state.players[2].has("auto_pass_round"), "An ordinary pass has no insufficient funds reminder")

	state = _match()
	state.round_number = 2
	state.players[1].elektro = 2
	state.players[2].elektro = 0
	var prediction = GameEngine.submit_player_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	runner.assert_true(prediction.error_code == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED and state.history.is_empty() and not state.players[1].has("auto_pass_round"), "An automatic auction win predicts a draw without committing passes before confirmation")
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	runner.assert_true(state.players[0].plants == [4] and state.phase == 3 and state.auction.round_passed_seats == [1, 2], "Consecutive auto-passes settle the auction and skip unaffordable nominations")

func _test_resources(runner):
	var state = _match()
	state.phase = 3
	state.active_turn_position = 2
	state.players[1].plants = [3]
	state.players[1].elektro = 2
	state.players[0].plants = [4]
	state.players[0].elektro = 1
	GameEngine.submit_player_action(state, 2, NetworkProtocol.ACTION_PASS_PHASE)
	runner.assert_true(GameEngine.active_seat(state) == 0 and state.players[1].auto_pass_round == 1, "Cheaper incompatible fuel does not block a resource auto-pass")
	UndoManager.undo_last_action(state, 2)
	runner.assert_true(GameEngine.active_seat(state) == 2 and not state.players[1].has("auto_pass_round") and state.history.is_empty(), "Undo restores the skipped turn, log and reminder together")
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_PHASE)
	var too_many = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 2 })
	var single = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal" })
	runner.assert_true(not too_many.accepted and single.accepted and state.players[0].elektro == 0, "A player can buy a single unit for a two-unit plant after an oversized request")
	GameEngine.resume_turn(state)
	runner.assert_true(state.phase == 3 and GameEngine.active_seat(state) == 0 and not state.players[0].has("auto_pass_round"), "Spending the last Elektro keeps the current resource turn open")
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE)
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_PHASE)
	runner.assert_true(state.phase == 5 and state.players[0].auto_pass_round == 1 and state.structured_history.back().phase == 4, "The next building decision is checked even after an affordable resource turn")

	state = _match()
	state.phase = 3
	state.active_turn_position = 2
	state.players[2].plants = [3]
	state.players[2].elektro = 1
	GameEngine.resume_turn(state)
	runner.assert_true(GameEngine.active_seat(state) == 1 and state.players[2].auto_pass_round == 1, "Resuming a saved game skips an unaffordable turn that has not started")

func _test_building(runner):
	var state = _match()
	state.phase = 4
	state.active_turn_position = 2
	state.players[1].built_cities = ["alpha"]
	state.city_occupancy.alpha = [1]
	state.players[1].elektro = 17
	state.players[0].elektro = 10
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_PHASE)
	runner.assert_true(GameEngine.active_seat(state) == 0 and state.structured_history.back().detail.contains("18 Elektro"), "Building auto-pass includes the cheapest reachable connection")
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "bravo" })
	runner.assert_true(state.players[0].elektro == 0 and state.phase == 4 and not state.players[0].has("auto_pass_round"), "Building for the exact balance leaves the turn open")
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE)
	runner.assert_true(state.phase == 5 and GameEngine.active_seat(state) == 0, "Zero Elektro does not skip bureaucracy")

func _test_special_costs(runner):
	var state = _match()
	state.round_number = 2
	state.players[1].elektro = 5
	state.players[2].control_mode = "automa_frida"
	state.players[2].elektro = 0
	state.players[2].frida_side = 0
	state["frida_state"] = { phase_cards = [{ market1 = 1, ante1 = 3 }] }
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE)
	runner.assert_true(GameEngine.active_seat(state) == 2 and state.auction.round_passed_seats == [0, 1], "Opening costs include the ante and Frida remains exempt")

	state = _match()
	state.players[1].control_mode = "automa_robots"
	state.players[1].robot_profile = { ability = RobotsExpansion.ABILITY_HALF_BID }
	state.players[1].elektro = 2
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	runner.assert_true(GameEngine.active_seat(state) == 1, "A discounted robot bid stays available")
	state = _match()
	state.phase = 3
	state.active_turn_position = 0
	state.players[2].control_mode = "automa_robots"
	state.players[2].robot_profile = { ability = RobotsExpansion.ABILITY_FIRST_CITY_FREE }
	state.players[2].elektro = 0
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE)
	runner.assert_true(state.phase == 4 and GameEngine.active_seat(state) == 2, "A free first city stays available at zero Elektro")

func _test_automa_turns(runner):
	for mode in ["automa_robots", "automa_frida"]:
		for phase in [2, 3, 4]:
			var state = _match()
			state.round_number = 2
			state.phase = phase
			state.active_turn_position = 0 if phase == 2 else 2
			var player = state.players[1]
			player.control_mode = mode
			player.elektro = 0
			player.plants = [4]
			GameEngine.apply_action(state, GameEngine.active_seat(state), NetworkProtocol.ACTION_PASS_PHASE)
			runner.assert_true(GameEngine.active_seat(state) == 1 and not player.has("auto_pass_round"), mode + " keeps its own zero-Elektro turn in phase " + str(phase))

		var auction = _match()
		auction.players[1].control_mode = mode
		auction.players[1].elektro = 0
		GameEngine.apply_action(auction, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
		var acted = AutomaController.take_turn_if_automa(auction)
		var entry = auction.structured_history.back()
		runner.assert_true(acted and entry.action_type == NetworkProtocol.ACTION_PASS_AUCTION and entry.seat_index == 1 and not auction.players[1].has("auto_pass_round"), mode + " passes through its own bidding rules without a funds reminder")
