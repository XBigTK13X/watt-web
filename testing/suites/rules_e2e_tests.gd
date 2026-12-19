extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

func run(runner):
	_test_phase_one_and_two_rules(runner)
	_test_phase_three_rules(runner)
	_test_phase_four_rules(runner)
	_test_phase_four_multi_hop_cart_and_auto_complete(runner)
	_test_phase_five_and_endgame_rules(runner)

func _three_seat_config():
	return {
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" },
			{ player_name = "Carol", color = "green", control_mode = "local" }
		]
	}

func _test_phase_one_and_two_rules(runner):
	var match_state = GameEngine.create_match(_three_seat_config())
	match_state.players[0].built_cities = ["berlin", "hamburg"]
	match_state.players[0].plants = [4]
	match_state.players[1].built_cities = ["munich"]
	match_state.players[1].plants = [20]
	match_state.players[2].built_cities = ["berlin", "cologne"]
	match_state.players[2].plants = [10]
	GameEngine.determine_player_order(match_state)
	runner.assert_true(match_state.turn_order == [2, 0, 1], "Phase 1 sorts by cities then highest plant")

	var round_one_state = GameEngine.create_match(_three_seat_config())
	var pass_round_one = GameEngine.apply_action(round_one_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(not pass_round_one.accepted, "Round 1 mandatory buy rejects Phase 2 pass")

	var out_of_turn = GameEngine.apply_action(round_one_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(not out_of_turn.accepted and out_of_turn.error_code == NetworkProtocol.ERROR_NOT_YOUR_TURN, "Phase 2 rejects out-of-turn nomination")

	var open_three = GameEngine.apply_action(round_one_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	runner.assert_true(open_three.accepted and GameEngine.active_seat(round_one_state) == 1, "Nomination advances bidder to Seat 1")

	var under_bid = GameEngine.apply_action(round_one_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 3 })
	runner.assert_true(not under_bid.accepted and under_bid.error_code == NetworkProtocol.ERROR_ILLEGAL_ACTION, "Phase 2 rejects under-bid")

	round_one_state.players[1].elektro = 3
	var unaffordable_bid = GameEngine.apply_action(round_one_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 4 })
	runner.assert_true(not unaffordable_bid.accepted and unaffordable_bid.error_code == NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, "Phase 2 rejects unaffordable bid")
	round_one_state.players[1].elektro = 50

	var valid_bid = GameEngine.apply_action(round_one_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 4 })
	var pass_carol = GameEngine.apply_action(round_one_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	var pass_alice = GameEngine.apply_action(round_one_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(valid_bid.accepted and pass_carol.accepted and pass_alice.accepted, "3P auction resolves")
	runner.assert_true(round_one_state.players[1].plants == [3] and int(round_one_state.players[1].elektro) == 46, "Winner receives Plant #3 and pays 4E")
	runner.assert_true(GameEngine.active_seat(round_one_state) == 0, "Auctioneer retains turn after losing auction")

	var alice_buy = GameEngine.apply_action(round_one_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	var carol_pass_two = GameEngine.apply_action(round_one_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(alice_buy.accepted and carol_pass_two.accepted and round_one_state.players[0].plants == [4], "Alice wins Plant #4")

	var carol_buy = GameEngine.apply_action(round_one_state, 2, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 5 })
	runner.assert_true(carol_buy.accepted and int(round_one_state.phase) == 3, "Phase 2 ends after all 3 buy in Round 1")
	runner.assert_true(round_one_state.turn_order == [2, 0, 1], "Round 1 post-auction reorder sorts [Carol(#5), Alice(#4), Bob(#3)]")
	runner.assert_true(GameEngine.active_seat(round_one_state) == 1, "Phase 3 starts in reverse turn order at Bob")

	var clamp_state = GameEngine.create_match(_three_seat_config())
	clamp_state.round_number = 2
	clamp_state.players[0].plants = [4, 7, 9]
	clamp_state.players[0].plant_resources = {
		"4": ["coal", "coal", "coal", "coal"],
		"7": ["oil", "oil"],
		"9": []
	}
	ResourceMarket.sync_stored_resources_from_plants(clamp_state.players[0])
	clamp_state.actual_market = [5, 11, 12, 14]
	clamp_state.futures_market = [16, 17, 18, 19]
	var buy_fourth = GameEngine.apply_action(clamp_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 5 })
	GameEngine.apply_action(clamp_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(clamp_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(buy_fourth.accepted and bool(clamp_state.pending_plant_replacement.get("active", false)) and GameEngine.active_seat(clamp_state) == 0, "Winning 4th plant enters pending_plant_replacement for winner")
	var replace_result = GameEngine.apply_action(clamp_state, 0, NetworkProtocol.ACTION_REPLACE_PLANT, { discard_plant_number = 4 })
	runner.assert_true(replace_result.accepted and clamp_state.players[0].plants == [5, 7, 9] and not bool(clamp_state.pending_plant_replacement.get("active", false)), "ACTION_REPLACE_PLANT replaces chosen Plant #4 with #5")
	runner.assert_true(clamp_state.players[0].plant_resources.get("5", []) == ["coal", "coal", "coal", "coal"] and int(clamp_state.players[0].stored_resources.coal) == 4, "Discarded Plant #4 coal shifts automatically onto compatible Plant #5")

	var overflow_state = GameEngine.create_match(_three_seat_config())
	overflow_state.round_number = 2
	overflow_state.players[0].plants = [4, 7, 9]
	overflow_state.players[0].plant_resources = {
		"4": ["coal", "coal", "coal", "coal"],
		"7": [],
		"9": []
	}
	ResourceMarket.sync_stored_resources_from_plants(overflow_state.players[0])
	overflow_state.actual_market = [11, 12, 14, 15]
	overflow_state.futures_market = [16, 17, 18, 19]
	GameEngine.apply_action(overflow_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11 })
	GameEngine.apply_action(overflow_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(overflow_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(overflow_state, 0, NetworkProtocol.ACTION_REPLACE_PLANT, { discard_plant_number = 4 })
	runner.assert_true(overflow_state.players[0].plants == [7, 9, 11] and int(overflow_state.players[0].stored_resources.coal) == 0, "Unplaceable coal is returned to supply when no remaining or new plant accepts coal")

	var nosale_state = GameEngine.create_match(_three_seat_config())
	nosale_state.round_number = 2
	nosale_state.actual_market = [3, 4, 5, 6]
	nosale_state.futures_market = [7, 8, 9, 10]
	nosale_state.draw_pile = [0, 20, 21]
	GameEngine.apply_action(nosale_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(nosale_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(nosale_state, 2, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(not nosale_state.actual_market.has(3), "No-sale Phase 2 removes lowest plant #3")
	runner.assert_true(int(nosale_state.phase) == 3 and int(nosale_state.step) == 3 and nosale_state.futures_market.is_empty(), "Step 3 card drawn on no-sale removal activates at end of Phase 2")

func _test_phase_three_rules(runner):
	var state = GameEngine.create_match(_three_seat_config())
	state.phase = 3
	state.turn_order = [2, 0, 1]
	state.active_turn_position = 2
	state.players[1].plants = [5]
	state.players[1].elektro = 50
	runner.assert_true(GameEngine.active_seat(state) == 1, "Phase 3 begins at last player in turn_order")

	var multi_bin = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 4 })
	runner.assert_true(multi_bin.accepted and int(state.players[1].elektro) == 45, "Multi-bin coal purchase charges 1+1+1+2 = 5E")

	var hybrid_over_cap = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "oil", amount = 1 })
	runner.assert_true(not hybrid_over_cap.accepted and hybrid_over_cap.error_code == NetworkProtocol.ERROR_ILLEGAL_ACTION, "Hybrid plant #5 rejects oil beyond combined 4-fuel capacity")

	state.players[1].plant_resources["5"] = ["coal", "coal"]
	ResourceMarket.sync_stored_resources_from_plants(state.players[1])
	var hybrid_oil_ok = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "oil", amount = 2 })
	runner.assert_true(hybrid_oil_ok.accepted and int(state.players[1].stored_resources.oil) == 2, "Hybrid plant #5 accepts 2 coal + 2 oil")

	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(GameEngine.active_seat(state) == 0, "Phase 3 steps backward through turn_order")

	state.players[0].plants = [11]
	state.players[0].elektro = 5
	var poor_uranium = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1 })
	runner.assert_true(not poor_uranium.accepted and poor_uranium.error_code == NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, "Phase 3 rejects resource purchase when Elektro insufficient")

	state.players[0].elektro = 100
	for bin_entry in state.resource_market.uranium:
		bin_entry.amount = 0
	var empty_uranium = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1 })
	runner.assert_true(not empty_uranium.accepted and empty_uranium.error_code == NetworkProtocol.ERROR_ILLEGAL_ACTION, "Phase 3 rejects purchase when market stock is empty")

func _test_phase_four_rules(runner):
	var sample_map = VW.Database.get_map("sample_map")
	var state = GameEngine.create_match({
		map_id = "sample_map",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" },
			{ player_name = "Carol", color = "green", control_mode = "local" }
		]
	})
	state.phase = 4
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 2
	state.players[0].elektro = 200
	state.players[1].elektro = 200
	state.players[2].elektro = 200
	state.actual_market = [3, 4, 5, 6]
	state.futures_market = [7, 8, 9, 10]
	state.draw_pile = [13, 14, 15, 16]

	var first_build = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "alpha" })
	runner.assert_true(first_build.accepted and int(state.players[2].elektro) == 190, "Step 1 first slot costs 10E")
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(GameEngine.active_seat(state) == 1, "Phase 4 steps in reverse turn order")

	var blocked_second_slot = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "alpha" })
	runner.assert_true(not blocked_second_slot.accepted, "Step 1 blocks 2nd occupant in same city")

	state.step = 2
	var step_two_build = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "alpha" })
	runner.assert_true(step_two_build.accepted and int(state.players[1].elektro) == 185, "Step 2 second slot costs 15E")

	var blocked_third_slot = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "alpha" })
	runner.assert_true(not blocked_third_slot.accepted, "Step 2 blocks duplicate or 3rd occupant in same city")

	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	state.step = 3
	var step_three_build = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "alpha" })
	runner.assert_true(step_three_build.accepted and int(state.players[0].elektro) == 180, "Step 3 third slot costs 20E")

	var target_city = ""
	for candidate_city in sample_map.cities.keys():
		if candidate_city != "alpha" and state.active_regions.has(sample_map.cities[candidate_city].region_id):
			target_city = candidate_city
			break
	var direct_path_cost = MapGraph.city_build_cost(sample_map, state, 2, target_city)
	var expected_path = MapGraph.shortest_connection_path(sample_map, ["alpha"], target_city, state.active_regions)
	runner.assert_true(target_city != "" and direct_path_cost >= 10 and direct_path_cost == int(expected_path.cost) + 10, "Dijkstra connection cost matches shortest path + slot cost")

	var step_config = _three_seat_config()
	step_config["active_regions"] = ["region_1", "region_2", "region_3"]
	var step_state = GameEngine.create_match(step_config)
	step_state.phase = 4
	step_state.step = 1
	step_state.turn_order = [0, 1, 2]
	step_state.active_turn_position = 0
	step_state.actual_market = [5, 6, 7, 8]
	step_state.futures_market = [9, 10, 11, 12]
	step_state.draw_pile = [14, 15, 16, 17, 18]
	step_state.players[0].elektro = 500
	step_state.players[0].built_cities = ["flensburg", "kiel", "hamburg", "lubeck", "schwerin", "rostock"]
	var build_seventh = GameEngine.apply_action(step_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "bremen" })
	runner.assert_true(build_seventh.accepted, "7th city built")
	runner.assert_true(not step_state.actual_market.has(5) and not step_state.actual_market.has(6) and not step_state.actual_market.has(7), "Plants <= max_cities (7) removed immediately on build")

	GameEngine.apply_action(step_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(step_state.phase) == 5 and int(step_state.step) == 2, "Step 2 triggers at end of Phase 4 when max_cities >= 7")
	runner.assert_true(not step_state.actual_market.has(8), "Step 2 trigger removes lowest market plant (#8)")

	step_state.phase = 4
	step_state.active_turn_position = 0
	for city_idx in range(10):
		step_state.players[0].built_cities.append("synthetic_" + str(city_idx))
	GameEngine.apply_action(step_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(step_state.end_game_triggered), "End game triggers when max_cities >= 17 in 3P")

func _test_phase_four_multi_hop_cart_and_auto_complete(runner):
	var match_config = _three_seat_config()
	match_config["active_regions"] = ["region_1", "region_2", "region_3"]
	var state = GameEngine.create_match(match_config)
	state.phase = 4
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 2
	state.players[0].elektro = 60
	state.players[1].elektro = 50
	state.players[2].elektro = 50

	var seat_two_purchase = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_BUILD_CITY, {
		city_ids = ["flensburg", "lubeck"],
		end_phase = true
	})
	runner.assert_true(
		bool(seat_two_purchase.accepted)
		and int(state.players[2].elektro) == 22
		and state.players[2].built_cities.has("flensburg")
		and state.players[2].built_cities.has("lubeck")
		and int(state.phase) == 4
		and GameEngine.active_seat(state) == 1,
		"E2E Phase 4: first-turn 2-hop cart (flensburg + lubeck = 28E) builds both cities and auto-advances turn to seat 1"
	)

	var seat_one_pass = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(seat_one_pass.accepted) and GameEngine.active_seat(state) == 0, "E2E Phase 4: seat 1 pass advances turn to seat 0")

	var seat_zero_purchase = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, {
		city_ids = ["bremen", "wilhelmshaven"],
		end_phase = true
	})
	runner.assert_true(
		bool(seat_zero_purchase.accepted)
		and int(state.players[0].elektro) == 29
		and state.players[0].built_cities.size() == 2
		and int(state.phase) == 5
		and GameEngine.active_seat(state) == 0,
		"E2E Phase 4: last player purchase with end_phase=true exits Phase 4 into Phase 5 automatically"
	)

func _test_phase_five_and_endgame_rules(runner):
	var expected_payouts = [10, 22, 33, 44, 54, 64, 73, 82, 90, 98, 105, 112, 118, 124, 129, 134, 138, 142, 145, 148, 150]
	runner.assert_true(BureaucracyRules.BUREAUCRACY_PAYOUTS == expected_payouts, "Bureaucracy payout table matches Power Grid v1 exactly")

	var state = GameEngine.create_match(_three_seat_config())
	state.phase = 5
	state.step = 1
	state.turn_order = [2, 0, 1]
	state.active_turn_position = 0
	state.players[2].plants = [5]
	state.players[2].built_cities = ["berlin", "hamburg", "munich"]
	state.players[2].stored_resources = { coal = 1, oil = 1, garbage = 0, uranium = 0 }
	state.players[2].elektro = 10
	state.actual_market = [10, 11, 12, 14]
	state.futures_market = [15, 16, 17, 25]
	state.draw_pile = [20, 21]

	var power_hybrid = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [5] })
	runner.assert_true(power_hybrid.accepted and int(state.players[2].elektro) == 32, "Hybrid plant #5 burns 1 oil + 1 coal to power 1 city for +22E")
	runner.assert_true(int(state.players[2].stored_resources.coal) == 0 and int(state.players[2].stored_resources.oil) == 0, "Hybrid fuel consumed completely")
	runner.assert_true(GameEngine.active_seat(state) == 0, "Phase 5 advances in forward turn order")

	var alloc_state = GameEngine.create_match(_three_seat_config())
	alloc_state.phase = 5
	alloc_state.turn_order = [0, 1, 2]
	alloc_state.active_turn_position = 0
	alloc_state.players[0].plants = [4, 5]
	alloc_state.players[0].built_cities = ["berlin", "hamburg"]
	alloc_state.players[0].plant_resources = {
		"4": ["coal"],
		"5": ["coal", "coal", "oil", "oil"]
	}
	ResourceMarket.sync_stored_resources_from_plants(alloc_state.players[0])
	var preview_no_borrow = BureaucracyRules.preview_power_plants(alloc_state, 0, [4])
	runner.assert_true(preview_no_borrow.fired_plants.is_empty(), "Plant #4 with 1 coal cannot borrow coal stored on Plant #5")
	var power_allocated = GameEngine.apply_action(alloc_state, 0, NetworkProtocol.ACTION_POWER_PLANTS, {
		plants = [5],
		fuel_allocations = { "5": ["coal", "oil"] }
	})
	runner.assert_true(power_allocated.accepted and alloc_state.players[0].plant_resources["5"] == ["coal", "oil"], "Hybrid plant #5 burns exact player-allocated 1 coal + 1 oil and leaves 1 coal + 1 oil")

	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	state.players[1].plants = [10, 15, 20, 25, 36]
	state.players[1].plant_resources = {
		"10": ["coal", "coal", "coal", "coal"],
		"15": ["coal", "coal", "coal", "coal"],
		"20": ["coal", "coal", "coal", "coal", "coal", "coal"],
		"25": ["coal", "coal", "coal", "coal"],
		"36": ["coal", "coal", "coal", "coal"]
	}
	ResourceMarket.sync_stored_resources_from_plants(state.players[1])
	for bin_entry in state.resource_market.coal:
		bin_entry.amount = 0
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 2, "Resource restock bounded by 24 total coal supply")
	runner.assert_true(int(state.draw_pile[state.draw_pile.size() - 1]) == 25, "Step 1 Bureaucracy cycles highest plant #25 to bottom of draw pile")

	state.phase = 5
	state.step = 3
	state.turn_order = [2, 0, 1]
	state.active_turn_position = 0
	state.actual_market = [10, 12, 14, 16, 18, 20]
	state.futures_market = []
	state.draw_pile = [22]
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	runner.assert_true(not state.actual_market.has(10) and not state.draw_pile.has(10), "Step 3 Bureaucracy removes lowest plant #10 from game")

	var tie_state = GameEngine.create_match(_three_seat_config())
	tie_state.phase = 5
	tie_state.end_game_triggered = true
	tie_state.turn_order = [0, 1, 2]
	tie_state.active_turn_position = 0
	tie_state.players[0].plants = [13]
	tie_state.players[0].built_cities = ["a", "b", "c", "d"]
	tie_state.players[0].elektro = 40
	tie_state.players[1].plants = [13]
	tie_state.players[1].built_cities = ["e", "f", "g"]
	tie_state.players[1].elektro = 40
	tie_state.players[2].plants = [13]
	tie_state.players[2].built_cities = ["h", "i", "j"]
	tie_state.players[2].elektro = 55

	GameEngine.apply_action(tie_state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [13] })
	GameEngine.apply_action(tie_state, 1, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [13] })
	GameEngine.apply_action(tie_state, 2, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [13] })
	runner.assert_true(bool(tie_state.finished), "End game finalizes after final Bureaucracy")
	runner.assert_true(int(tie_state.standings[0].seat_index) == 2, "End game tie-breaker 2: higher Elektro wins on tied powered cities")
	runner.assert_true(int(tie_state.standings[1].seat_index) == 0, "End game tie-breaker 3: more built cities breaks Elektro tie")

	var pass_state = GameEngine.create_match(_three_seat_config())
	pass_state.phase = 5
	pass_state.turn_order = [0, 1, 2]
	pass_state.active_turn_position = 0
	pass_state.players[0].plants = [4, 13]
	pass_state.players[0].built_cities = ["berlin"]
	pass_state.players[0].stored_resources = { coal = 3, oil = 0, garbage = 0, uranium = 0 }
	pass_state.players[0].elektro = 25
	var preview = BureaucracyRules.preview_power_plants(pass_state, 0, [4])
	runner.assert_true(int(preview.used_resources.coal) == 2 and int(preview.remaining_resources.coal) == 1 and int(preview.capped_powered) == 1 and int(preview.payout) == 22, "BureaucracyRules.preview_power_plants computes used resources, remaining fuel, capped cities, and payout")
	var pass_bureaucracy = GameEngine.apply_action(pass_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_bureaucracy.accepted and int(pass_state.players[0].elektro) == 35 and int(pass_state.players[0].stored_resources.coal) == 3, "Passing Phase 5 awards 10 Elektro and preserves stored resources")
