extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")

func _create_two_player_match():
	return GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})

func run(runner):
	_test_snapshot_stack_and_reference_preservation(runner)
	_test_atomic_batch_commits(runner)
	_test_hidden_info_prediction(runner)
	_test_confirmation_gate_and_automa_tracking(runner)
	_test_persistence_and_legacy_save(runner)

func _test_snapshot_stack_and_reference_preservation(runner):
	var match_state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var initial_elektro = int(match_state.players[0].elektro)
	var initial_turn_position = int(match_state.active_turn_position)
	var initial_sequence = int(match_state.action_seq)

	UndoManager.capture_snapshot(match_state, 0, "step_one", "First change")
	match_state.players[0].elektro = 42
	match_state.active_turn_position = 1
	match_state.action_seq = initial_sequence + 1

	UndoManager.capture_snapshot(match_state, 0, "step_two", "Second change")
	match_state.players[0].elektro = 17
	match_state.action_seq = initial_sequence + 2

	runner.assert_true(match_state.undo_stack.size() == 2, "UndoManager pushes two snapshots onto undo_stack")
	runner.assert_true(UndoManager.can_undo(match_state, 0) and not UndoManager.can_undo(match_state, 1), "UndoManager.can_undo enforces actor_seat when requesting_seat >= 0")

	var first_undo = UndoManager.undo_last_action(match_state, 0)
	runner.assert_true(bool(first_undo.accepted), "First undo_last_action succeeds")
	runner.assert_true(int(match_state.players[0].elektro) == 42 and int(match_state.active_turn_position) == 1, "First undo restores intermediate elektro and turn position")
	runner.assert_true(match_state.undo_stack.size() == 1, "First undo leaves 1 snapshot on undo_stack")
	runner.assert_true(int(match_state.action_seq) > initial_sequence + 2, "First undo increases action_seq monotonically")

	var sequence_after_first = int(match_state.action_seq)
	var second_undo = UndoManager.undo_last_action(match_state, 0)
	runner.assert_true(bool(second_undo.accepted), "Second undo_last_action succeeds")
	runner.assert_true(int(match_state.players[0].elektro) == initial_elektro and int(match_state.active_turn_position) == initial_turn_position, "Second undo restores initial elektro and turn position")
	runner.assert_true(match_state.undo_stack.is_empty(), "Second undo empties undo_stack")
	runner.assert_true(int(match_state.action_seq) > sequence_after_first, "Second undo increases action_seq monotonically")
	runner.assert_true(is_same(match_state, VW.GameLibrary.active_game), "Undo restores in-place keeping VW.GameLibrary.active_game reference identical")
	VW.GameLibrary.delete_saved_game(match_state.game_id)

func _test_atomic_batch_commits(runner):
	var match_state = _create_two_player_match()
	match_state.phase = 4
	match_state.turn_order = [0, 1]
	match_state.active_turn_position = 1
	match_state.players[1].elektro = 15

	var germany = VW.Database.get_map("germany")
	var region_cities = []
	for city_key in germany.cities.keys():
		if match_state.active_regions.has(germany.cities[city_key].region_id):
			region_cities.append(city_key)
	var first_city = str(region_cities[0])
	var second_city = str(region_cities[1])

	var failed_batch = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUILD_CITY, {
		city_ids = [first_city, second_city]
	})
	runner.assert_true(not bool(failed_batch.accepted) and match_state.players[1].built_cities.is_empty() and int(match_state.players[1].elektro) == 15, "Atomic city batch rejects entire cart when second city is unaffordable")

	match_state.players[1].elektro = 100
	var success_batch = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUILD_CITY, {
		city_ids = [first_city, second_city]
	})
	runner.assert_true(bool(success_batch.accepted) and match_state.players[1].built_cities.size() == 2, "Atomic city batch builds 2 connected cities in one apply_action call")

	match_state.phase = 3
	match_state.active_turn_position = 1
	match_state.players[1].plants = [4]
	var resource_result = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, {
		placements = [{ resource = "coal", plant_number = 4 }],
		end_phase = true
	})
	runner.assert_true(bool(resource_result.accepted) and int(match_state.active_turn_position) == 0 and int(match_state.players[1].stored_resources.coal) == 1, "Atomic buy_resource with end_phase=true buys resource and advances Phase 3 turn")

func _test_hidden_info_prediction(runner):
	var base_state = _create_two_player_match()
	var before_json = JSON.stringify(base_state)
	var illegal_prediction = UndoManager.predict_hidden_info_reveal(base_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(not bool(illegal_prediction.valid) and not bool(illegal_prediction.reveals_hidden_info), "Illegal action returns valid=false and reveals_hidden_info=false")
	runner.assert_true(JSON.stringify(base_state) == before_json, "predict_hidden_info_reveal leaves state bit-for-bit unchanged")

	var pass_auction_state = _create_two_player_match()
	pass_auction_state.auction.bought_this_round = [0]
	pass_auction_state.active_turn_position = 1
	var immediate_select = UndoManager.predict_hidden_info_reveal(pass_auction_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(bool(immediate_select.valid) and bool(immediate_select.reveals_hidden_info), "Trigger 1: immediate auction win on select_plant_for_auction predicts hidden reveal")

	var active_auction_state = _create_two_player_match()
	GameEngine.apply_action(active_auction_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	var pass_win_prediction = UndoManager.predict_hidden_info_reveal(active_auction_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(bool(pass_win_prediction.valid) and bool(pass_win_prediction.reveals_hidden_info), "Trigger 2: closing pass_auction predicts hidden reveal")

	var defer_state = active_auction_state.duplicate(true)
	defer_state.players[0].plants = [4, 5, 6, 7]
	var defer_prediction = UndoManager.predict_hidden_info_reveal(defer_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(bool(defer_prediction.valid) and not bool(defer_prediction.reveals_hidden_info), "Deferral: pass_auction at max_plants defers draw to replace_plant")

	GameEngine.apply_action(defer_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	var replace_prediction = UndoManager.predict_hidden_info_reveal(defer_state, 0, NetworkProtocol.ACTION_REPLACE_PLANT, { discard_plant_number = 4 })
	runner.assert_true(bool(replace_prediction.valid) and bool(replace_prediction.reveals_hidden_info), "Trigger 3: replace_plant predicts hidden reveal")

	var all_pass_state = _create_two_player_match()
	all_pass_state.round_number = 2
	GameEngine.apply_action(all_pass_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	var last_pass_prediction = UndoManager.predict_hidden_info_reveal(all_pass_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(last_pass_prediction.valid) and bool(last_pass_prediction.reveals_hidden_info), "Trigger 4: last pass in Phase 2 with no plants sold predicts hidden reveal")

	var build_remove_state = _create_two_player_match()
	build_remove_state.phase = 4
	build_remove_state.turn_order = [0, 1]
	build_remove_state.active_turn_position = 1
	var germany = VW.Database.get_map("germany")
	var valid_cities = []
	for city_key in germany.cities.keys():
		if build_remove_state.active_regions.has(germany.cities[city_key].region_id):
			valid_cities.append(city_key)
	build_remove_state.players[1].built_cities = [str(valid_cities[0]), str(valid_cities[1])]
	build_remove_state.players[1].city_score = 2
	build_remove_state.actual_market = [3, 4, 5, 6]
	var build_prediction = UndoManager.predict_hidden_info_reveal(build_remove_state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = str(valid_cities[2]) })
	runner.assert_true(bool(build_prediction.valid) and bool(build_prediction.reveals_hidden_info), "Trigger 5: build_city reaching obsolete plant number predicts hidden reveal")

	var step_two_state = _create_two_player_match()
	step_two_state.phase = 4
	step_two_state.turn_order = [0, 1]
	step_two_state.active_turn_position = 0
	step_two_state.players[0].city_score = 10
	var step_two_prediction = UndoManager.predict_hidden_info_reveal(step_two_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(step_two_prediction.valid) and bool(step_two_prediction.reveals_hidden_info), "Trigger 6: Phase 4 pass triggering Step 2 predicts hidden reveal")

	var phase_five_state = _create_two_player_match()
	phase_five_state.phase = 5
	phase_five_state.turn_order = [0, 1]
	phase_five_state.active_turn_position = 1
	var phase_five_prediction = UndoManager.predict_hidden_info_reveal(phase_five_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(phase_five_prediction.valid) and bool(phase_five_prediction.reveals_hidden_info), "Trigger 7: Phase 5 last player pass cycling market predicts hidden reveal")

	var empty_pile_state = phase_five_state.duplicate(true)
	empty_pile_state.draw_pile = []
	var empty_pile_prediction = UndoManager.predict_hidden_info_reveal(empty_pile_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(empty_pile_prediction.valid) and not bool(empty_pile_prediction.reveals_hidden_info), "Empty draw_pile Step 1-2 market cycle does not falsely predict hidden reveal")

func _test_confirmation_gate_and_automa_tracking(runner):
	var match_state = _create_two_player_match()
	var bid_result = GameEngine.submit_player_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(bool(bid_result.accepted) and match_state.undo_stack.size() == 1, "Non-hidden submit_player_action applies and pushes snapshot")

	var unconfirmed_pass = GameEngine.submit_player_action(match_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(not bool(unconfirmed_pass.accepted) and str(unconfirmed_pass.error_code) == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED, "Hidden-info action without confirm_hidden_info returns ERROR_CONFIRMATION_REQUIRED")
	runner.assert_true(match_state.undo_stack.size() == 1 and bool(match_state.auction.active), "Unconfirmed hidden-info action preserves state and undo_stack")

	var confirmed_pass = GameEngine.submit_player_action(match_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, { confirm_hidden_info = true })
	runner.assert_true(bool(confirmed_pass.accepted) and match_state.undo_stack.is_empty(), "Confirmed hidden-info action applies and clears undo_stack")

	var robot_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{
				player_name = "Bot",
				color = "blue",
				control_mode = "automa_robots",
				robot_profile = {
					first_city = RobotsExpansion.FIRST_CITY_RANDOM_CHOICE,
					auction = RobotsExpansion.AUCTION_CHEAPEST_RESOURCES,
					resources = RobotsExpansion.RESOURCE_NORMAL,
					build = RobotsExpansion.BUILD_ALL_CITIES,
					ability = ""
				}
			}
		]
	})
	robot_state.phase = 3
	robot_state.turn_order = [0, 1]
	robot_state.active_turn_position = 1
	robot_state.players[1].plants = [4]
	UndoManager.capture_snapshot(robot_state, 0, "human_action", "Human action")
	AutomaController.take_turn_if_automa(robot_state)
	runner.assert_true(robot_state.undo_stack.size() == 1, "Deterministic Robot Phase 3 turn preserves human undo_stack")

	robot_state.phase = 4
	robot_state.active_turn_position = 1
	AutomaController.take_turn_if_automa(robot_state)
	runner.assert_true(robot_state.undo_stack.is_empty(), "Robot random first city selection clears undo_stack")

	var frida_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Frida", color = "green", control_mode = "automa_frida" }
		]
	})
	frida_state.phase = 3
	frida_state.turn_order = [0, 1]
	frida_state.active_turn_position = 1
	UndoManager.capture_snapshot(frida_state, 0, "human_action", "Human action")
	AutomaController.take_turn_if_automa(frida_state)
	runner.assert_true(frida_state.undo_stack.is_empty(), "Frida drawing round cards clears undo_stack")

func _test_persistence_and_legacy_save(runner):
	var match_state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var game_id = str(match_state.game_id)
	GameEngine.submit_player_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	GameEngine.submit_player_action(match_state, 1, NetworkProtocol.ACTION_PLACE_BID, { increment = 1 })
	VW.GameLibrary.save_active_game()

	var reloaded = VW.GameLibrary.resume_game(game_id)
	runner.assert_true(reloaded != null and UndoManager.can_undo(reloaded), "Reloaded match preserves undo_stack and can_undo is true")
	var undo_result = UndoManager.undo_last_action(reloaded)
	runner.assert_true(bool(undo_result.accepted) and int(reloaded.auction.current_bid) == 3, "Undoing after reload restores exact pre-action bid state")
	VW.GameLibrary.delete_saved_game(game_id)

	var legacy_state = _create_two_player_match()
	legacy_state.erase("undo_stack")
	var legacy_id = str(legacy_state.game_id)
	var legacy_file = FileAccess.open("user://games/" + legacy_id + ".json", FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(legacy_state, "\t"))
	legacy_file.close()
	var resumed_legacy = VW.GameLibrary.resume_game(legacy_id)
	runner.assert_true(resumed_legacy != null and resumed_legacy.has("undo_stack") and typeof(resumed_legacy.undo_stack) == TYPE_ARRAY and resumed_legacy.undo_stack.is_empty(), "Legacy save without undo_stack resumes cleanly with empty undo_stack")
	VW.GameLibrary.delete_saved_game(legacy_id)
