extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

func run(runner):
	_test_maps_and_decks(runner)
	_test_base_game_v1(runner)
	_test_frida_automa(runner)
	_test_robots_expansion(runner)
	_test_json_resume_normalization(runner)

func _test_maps_and_decks(runner):
	var germany = VW.Database.get_map("germany")
	var united_states = VW.Database.get_map("united_states")
	runner.assert_true(germany != null and germany.cities.size() == 42 and germany.is_adjacency_symmetric(), "Germany map 42 cities symmetric")
	runner.assert_true(united_states != null and united_states.cities.size() == 42 and united_states.is_adjacency_symmetric(), "United States map 42 cities symmetric")
	runner.assert_true(not VW.Database.list_maps().has("sample_map"), "sample_map hidden from default list_maps()")
	runner.assert_true(VW.Database.get_deck("base_game").cards.size() == 43, "base_game deck 43 cards")
	runner.assert_true(int(germany.player_count_info["5"].refill[1][3]) == 2 and int(germany.player_count_info["5"].refill[2][3]) == 3, "Germany 5P refill matches v1 rules")
	runner.assert_true(int(united_states.player_count_info["5"].refill[1][3]) == 2 and int(united_states.player_count_info["5"].refill[2][3]) == 3, "USA 5P refill matches v1 rules")

func _test_base_game_v1(runner):
	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	runner.assert_true(match_state.active_regions.size() == 3, "2P Germany uses 3 active regions")
	runner.assert_true(match_state.actual_market == [3, 4, 5, 6] and match_state.futures_market == [7, 8, 9, 10], "Initial plant market 3-6 actual, 7-10 future")
	runner.assert_true(int(match_state.draw_pile[0]) == 13 and int(match_state.draw_pile[match_state.draw_pile.size() - 1]) == 0, "Plant 13 on top and Step 3 on bottom of draw pile")

	var pass_round_one = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(not pass_round_one.accepted, "Round 1 mandatory buy blocks passing Phase 2")

	var nomination = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	var bid_result = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 5 })
	var pass_result = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(nomination.accepted and bid_result.accepted and pass_result.accepted and match_state.players[1].plants.has(4), "Phase 2 auction completes")
	runner.assert_true(GameEngine.active_seat(match_state) == 0, "Auctioneer retains turn when another player wins")
	runner.assert_true(ResourceMarket.can_store_resource(match_state.players[1], "base_game", "coal", 4), "Coal storage allows 4")
	runner.assert_true(not ResourceMarket.can_store_resource(match_state.players[1], "base_game", "coal", 5), "Coal storage blocks 5")

	var nomination_two = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(nomination_two.accepted and int(match_state.phase) == 3, "Phase 2 completes after all buy in Round 1")

	match_state.phase = 2
	match_state.step = 1
	match_state.draw_pile = [0, 20, 21]
	PlantMarket.draw_replacement(match_state, 0)
	runner.assert_true(int(match_state.step) == 1 and bool(match_state.step_three_pending) and match_state.futures_market.has(0), "Step 3 card drawn in Phase 2 defers Step 3 until end of Phase 2")
	PlantMarket.finalize_step_three_if_pending(match_state)
	runner.assert_true(int(match_state.step) == 3 and not bool(match_state.step_three_pending) and match_state.futures_market.is_empty(), "Step 3 activates and clears futures market")

	var sample_map = VW.Database.get_map("sample_map")
	var sample_match = GameEngine.create_match({
		map_id = "sample_map",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	runner.assert_true(MapGraph.city_build_cost(sample_map, sample_match, 0, "alpha") == 10, "First city build cost is 10")

func _test_frida_automa(runner):
	var frida_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Human", color = "yellow", control_mode = "local" },
			{ player_name = "Frida L", color = "red", control_mode = "automa_frida" },
			{ player_name = "Frida R", color = "blue", control_mode = "automa_frida" }
		]
	})
	runner.assert_true(frida_match.active_regions.size() == 3, "1P + 2 Frida uses 3P regions")
	var left_ran = AutomaController.take_turn_if_automa(frida_match)
	runner.assert_true(left_ran and frida_match.players[1].plants.size() == 1, "Frida Left claims Turn 1 plant before human")
	runner.assert_true(not frida_match.get("history", []).is_empty(), "Frida Turn 1 claim records action history")
	runner.assert_true(GameEngine.active_seat(frida_match) == 0, "Human acts after Frida Left in Turn 1")

	var frida_player = frida_match.players[1]
	frida_player.plants = [10]
	frida_match.actual_market = [5, 15, 16, 17]
	AutomaController._frida_claim_plant_directly(frida_match, 1, 5)
	runner.assert_true(frida_player.plants == [10, 5], "Frida tucks lower plant underneath top plant")
	AutomaController._frida_claim_plant_directly(frida_match, 1, 15)
	runner.assert_true(frida_player.plants == [15, 10, 5], "Frida places higher plant on top of stack")
	AutomaController._frida_claim_plant_directly(frida_match, 1, 16)
	runner.assert_true(frida_player.plants == [16, 15, 10], "Frida discards bottom plant when exceeding 3")

	var initial_coal = ResourceMarket.total_stock(frida_match.resource_market, "coal")
	frida_match.phase = 3
	frida_match.active_turn_position = frida_match.turn_order.find(1)
	frida_match.frida_state.phase_cards[1] = { resource1 = 1, resource2 = 1 }
	frida_player.plants = [4]
	AutomaController.take_turn_if_automa(frida_match)
	runner.assert_true(ResourceMarket.total_stock(frida_match.resource_market, "coal") < initial_coal, "Frida Phase 3 removes coal from market")
	runner.assert_true(int(frida_player.stored_resources.coal) == 0, "Frida does not store personal resource tokens")

func _test_robots_expansion(runner):
	var profiles = RobotsExpansion.create_random_profiles(2)
	runner.assert_true(profiles.size() == 2 and profiles[0].first_city != RobotsExpansion.FIRST_CITY_EARLY_CHOICE_ALL and profiles[1].first_city != RobotsExpansion.FIRST_CITY_EARLY_CHOICE_ALL, "2+ Robots exclude FIRST_CITY_EARLY_CHOICE_ALL")

	var robot_match = GameEngine.create_match({
		map_id = "united_states",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{
				player_name = "Robot 1",
				color = "red",
				control_mode = "automa_robots",
				robot_profile = RobotsExpansion.create_default_profile(0)
			},
			{
				player_name = "Robot 2",
				color = "blue",
				control_mode = "automa_robots",
				robot_profile = RobotsExpansion.create_default_profile(1)
			},
			{
				player_name = "Robot 3",
				color = "green",
				control_mode = "automa_robots",
				robot_profile = RobotsExpansion.create_default_profile(2)
			}
		]
	})
	runner.assert_true(int(robot_match.players[0].elektro) == 100, "ABILITY_START_100_ELEKTRO initializes Robot with 100E")
	GameEngine.determine_player_order(robot_match)
	runner.assert_true(int(robot_match.turn_order[robot_match.turn_order.size() - 1]) == 1, "ABILITY_ALWAYS_LAST_ORDER places Robot 2 last in turn order")

	var steps = 0
	while steps < 25 and not bool(robot_match.finished) and AutomaController.take_turn_if_automa(robot_match):
		steps += 1
	runner.assert_true(steps > 10 and int(robot_match.round_number) >= 2, "Robots expansion simulates full round cleanly")

	for map_id in ["united_states", "germany"]:
		var map_def = VW.Database.get_map(map_id)
		for target_count in [3, 4]:
			var distinct_subsets = {}
			var all_valid = true
			for _trial in range(32):
				var picked = MatchSetupRules._select_active_regions(map_def, target_count)
				if picked.size() != target_count or not MatchSetupRules.are_regions_connected(map_def, picked):
					all_valid = false
					break
				var sorted_copy = picked.duplicate()
				sorted_copy.sort()
				distinct_subsets[",".join(sorted_copy)] = true
			runner.assert_true(all_valid, map_id + " (" + str(target_count) + " regions) selections are all valid and connected")
			runner.assert_true(distinct_subsets.size() >= 3, map_id + " (" + str(target_count) + " regions) produces multiple distinct subsets across 32 trials")

func _test_json_resume_normalization(runner):
	var created_game = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var game_id = str(created_game.game_id)
	VW.GameLibrary.suspend_active_game()
	var resumed_game = VW.GameLibrary.resume_game(game_id)
	runner.assert_true(resumed_game != null and typeof(resumed_game.actual_market[0]) == TYPE_INT, "Resumed game normalizes actual_market entries to int")
	var nomination = GameEngine.apply_action(resumed_game, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = int(resumed_game.actual_market[0]) })
	runner.assert_true(bool(nomination.get("accepted", false)), "Resumed game accepts plant nomination from actual_market")
	VW.GameLibrary.delete_saved_game(game_id)

	var per_plant_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	per_plant_state.phase = 3
	per_plant_state.turn_order = [0, 1]
	per_plant_state.active_turn_position = 0
	per_plant_state.players[0].plants = [4, 5]
	per_plant_state.players[0].elektro = 100
	var buy_on_five = GameEngine.apply_action(per_plant_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1, plant_number = 5 })
	runner.assert_true(buy_on_five.accepted and per_plant_state.players[0].plant_resources.get("5", []) == ["coal"] and per_plant_state.players[0].plant_resources.get("4", []) == [], "Buying coal with target plant_number=5 stores it specifically on Plant #5")
	var bad_plant = GameEngine.apply_action(per_plant_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "oil", amount = 1, plant_number = 4 })
	runner.assert_true(not bad_plant.accepted, "Buying oil onto incompatible coal Plant #4 is rejected")
	GameEngine.apply_action(per_plant_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 3, plant_number = 5 })
	var full_plant = GameEngine.apply_action(per_plant_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1, plant_number = 5 })
	runner.assert_true(not full_plant.accepted, "Buying coal onto full Plant #5 (4/4) is rejected")
	runner.assert_true(int(per_plant_state.players[0].stored_resources.get("coal", 0)) == 4, "stored_resources coal total matches per-plant storage")

	var legacy_player = {
		plants = [4, 5],
		stored_resources = { coal = 5, oil = 2, garbage = 0, uranium = 0 }
	}
	ResourceMarket.ensure_plant_resources(legacy_player, "base_game")
	runner.assert_true(legacy_player.plant_resources["4"] == ["coal", "coal", "coal", "coal"] and legacy_player.plant_resources["5"].size() == 3, "Legacy stored_resources migrates cleanly onto compatible owned plants")
