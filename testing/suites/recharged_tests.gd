extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const RechargedTrust = preload("res://script/instance/rules/recharged_trust.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")

const COLORS = ["red", "blue", "green", "yellow", "purple", "orange"]

func _build_seats(seat_count):
	var seats = []
	for seat_index in range(int(seat_count)):
		seats.append({
			player_name = "Player " + str(seat_index + 1),
			color = COLORS[seat_index % COLORS.size()],
			control_mode = "local"
		})
	return seats

func _create_match(map_id, ruleset_id, seat_count):
	return GameEngine.create_match({
		map_id = map_id,
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = _build_seats(seat_count)
	})

func _history_contains(state, fragment):
	for entry in state.get("history", []):
		if str(entry).find(str(fragment)) >= 0:
			return true
	return false

func _tree_contains_text(node, fragment):
	if node is Label and str(node.text).find(str(fragment)) >= 0:
		return true
	for child in node.get_children():
		if _tree_contains_text(child, fragment):
			return true
	return false

func run(runner):
	_test_recharged_deck_setup(runner)
	_test_recharged_starting_garbage(runner)
	_test_germany_nuclear_phase_out(runner)
	_test_usa_coal_storage(runner)
	_test_discount_token(runner)
	_test_recharged_scaling_and_trust(runner)
	_test_recharged_ui_and_undo(runner)
	_test_recharged_automa_no_stall(runner)

func _test_recharged_deck_setup(runner):
	var base_deck = VW.Database.get_deck("base_game")
	var deck_plants = []
	var deck_plug = []
	var deck_socket = []
	for card in base_deck.cards:
		if int(card.number) <= 0:
			continue
		deck_plants.append(int(card.number))
		if int(card.number) <= 15:
			deck_plug.append(int(card.number))
		else:
			deck_socket.append(int(card.number))
	var expected_removed = { 2: [1, 5], 3: [2, 6], 4: [1, 3], 5: [0, 0], 6: [0, 0] }
	for seat_count in [2, 3, 4, 5, 6]:
		var state = _create_match("germany", "recharged", seat_count)
		var opening = state.actual_market + state.futures_market
		var opening_plug_only = true
		for market_plant in opening:
			if int(market_plant) < 3 or int(market_plant) > 15:
				opening_plug_only = false
				break
		runner.assert_true(opening.size() == 8 and opening_plug_only, "Recharged " + str(seat_count) + "P opening 8 plants all from plug cards 03..15")
		var sorted_opening = opening.duplicate()
		sorted_opening.sort()
		runner.assert_true(state.actual_market == sorted_opening.slice(0, 4) and state.futures_market == sorted_opening.slice(4, 8), "Recharged " + str(seat_count) + "P lowest 4 plug cards in Actual Market and highest 4 in Futures Market")
		runner.assert_true(int(state.draw_pile[0]) >= 3 and int(state.draw_pile[0]) <= 15, "Recharged " + str(seat_count) + "P set-aside plug card sits on top of draw pile")
		runner.assert_true(int(state.draw_pile[state.draw_pile.size() - 1]) == 0, "Recharged " + str(seat_count) + "P Step 3 card sits at bottom of draw pile")
		var present = {}
		for market_plant in opening:
			present[int(market_plant)] = true
		for pile_card in state.draw_pile:
			if int(pile_card) > 0:
				present[int(pile_card)] = true
		var missing_plug = 0
		for plug_plant in deck_plug:
			if not present.has(int(plug_plant)):
				missing_plug += 1
		var missing_socket = 0
		for socket_plant in deck_socket:
			if not present.has(int(socket_plant)):
				missing_socket += 1
		var expected_pair = expected_removed[int(seat_count)]
		runner.assert_true(missing_plug == int(expected_pair[0]) and missing_socket == int(expected_pair[1]), "Recharged " + str(seat_count) + "P removes exact " + str(expected_pair[0]) + " plug + " + str(expected_pair[1]) + " socket cards")
		runner.assert_true(present.size() == deck_plants.size() - int(expected_pair[0]) - int(expected_pair[1]), "Recharged " + str(seat_count) + "P deck accounting covers remaining plug and socket cards")

func _test_recharged_starting_garbage(runner):
	for ruleset_id in ["original", "recharged"]:
		for map_id in ["germany", "united_states"]:
			var state = _create_match(map_id, ruleset_id, 3)
			var garbage_tokens = ResourceMarket.total_stock(state.resource_market, "garbage")
			var cheapest_price = ResourceMarket.next_unit_price(state.resource_market, "garbage")
			if ruleset_id == "recharged":
				runner.assert_true(garbage_tokens == 9 and cheapest_price == 6, "Recharged " + map_id + " starts Garbage at 6..8 (9 tokens)")
			else:
				runner.assert_true(garbage_tokens == 6 and cheapest_price == 7, "Original " + map_id + " keeps Garbage at 7..8 (6 tokens)")

func _test_germany_nuclear_phase_out(runner):
	for ruleset_id in ["recharged", "original"]:
		var state = _create_match("germany", ruleset_id, 3)
		state.actual_market = [39, 40, 42, 44]
		state.futures_market = []
		state.draw_pile = [45, 46, 0]
		state.discount_token = { active = false, plant_number = 0 }
		state.players[0].elektro = 100
		GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 39, bid = 39 })
		GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
		GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
		runner.assert_true(state.players[0].plants.has(39), ruleset_id.capitalize() + " Germany auction buys Plant #39")
		var phase_out_message = "[Germany - Recharged] Nuclear Phase-Out triggered by Plant #39: Uranium resupply halted"
		if ruleset_id == "recharged":
			runner.assert_true(bool(state.uranium_restock_disabled), "Recharged Germany Plant #39 sets uranium_restock_disabled")
			runner.assert_true(_history_contains(state, phase_out_message), "Recharged Germany logs Nuclear Phase-Out trigger reason")
		else:
			runner.assert_true(not bool(state.uranium_restock_disabled), "Original Germany Plant #39 does not disable Uranium resupply")
			runner.assert_true(not _history_contains(state, phase_out_message), "Original Germany omits Nuclear Phase-Out log")
		for bin_entry in state.resource_market.uranium:
			if int(bin_entry.price) == 14:
				bin_entry.amount = 0
		var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
		state.step = 1
		state.draw_pile = [20, 21, 22]
		BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
		var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
		if ruleset_id == "recharged":
			runner.assert_true(uranium_after == uranium_before, "Recharged Germany Phase 5 skips Uranium resupply after Plant #39")
		else:
			runner.assert_true(uranium_after > uranium_before, "Original Germany Phase 5 still resupplies Uranium after Plant #39")

func _test_usa_coal_storage(runner):
	var state = _create_match("united_states", "recharged", 3)
	runner.assert_true(int(state.usa_coal_storage) == 0, "Recharged USA starts with empty Coal Storage Space")
	state.phase = 5
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].plants = [4]
	state.players[0].plant_resources = { "4": ["coal", "coal"] }
	state.players[0].stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
	var power_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [4] })
	runner.assert_true(power_result.accepted and int(state.usa_coal_storage) == 2, "Recharged USA burned Coal moves to Coal Storage Space")

	var refill_state = _create_match("united_states", "recharged", 3)
	refill_state.usa_coal_storage = 2
	for bin_entry in refill_state.resource_market.coal:
		bin_entry.amount = 0
	refill_state.draw_pile = [20, 21, 22]
	refill_state.step = 1
	BureaucracyRules._restock_resources_and_cycle_market(refill_state, GameEngine)
	runner.assert_true(ResourceMarket.total_stock(refill_state.resource_market, "coal") == 4 and int(refill_state.usa_coal_storage) == 0, "Recharged USA Phase 5 Coal resupply draws from Coal Storage Space")

	var buy_state = _create_match("united_states", "recharged", 3)
	buy_state.phase = 3
	buy_state.turn_order = [0, 1, 2]
	buy_state.active_turn_position = 0
	buy_state.usa_coal_storage = 2
	for bin_entry in buy_state.resource_market.coal:
		bin_entry.amount = 0
	buy_state.players[0].plants = [4]
	buy_state.players[0].plant_resources = { "4": [] }
	buy_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	buy_state.players[0].elektro = 50
	var storage_buy = GameEngine.apply_action(buy_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1, plant_number = 4 })
	runner.assert_true(
		bool(storage_buy.accepted)
		and int(buy_state.players[0].elektro) == 42
		and int(buy_state.usa_coal_storage) == 1
		and int(buy_state.players[0].stored_resources.coal) == 1,
		"Recharged USA Phase 3 buys Coal from Coal Storage Space for 8 Elektro when spaces 1..8 are depleted"
	)
	runner.assert_true(_history_contains(buy_state, "[USA - Recharged] Bought Coal from Coal Storage Space for 8E"), "Recharged USA storage purchase logs exact message")

	var market_buy_state = _create_match("united_states", "recharged", 3)
	market_buy_state.phase = 3
	market_buy_state.turn_order = [0, 1, 2]
	market_buy_state.active_turn_position = 0
	market_buy_state.usa_coal_storage = 2
	market_buy_state.resource_market.coal[0].amount = 1
	market_buy_state.players[0].plants = [4]
	market_buy_state.players[0].plant_resources = { "4": [] }
	market_buy_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	market_buy_state.players[0].elektro = 50
	var market_buy = GameEngine.apply_action(market_buy_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1, plant_number = 4 })
	runner.assert_true(bool(market_buy.accepted) and int(market_buy_state.players[0].elektro) == 49 and int(market_buy_state.usa_coal_storage) == 2, "Recharged USA uses market Coal before Coal Storage Space")

	var original_state = _create_match("united_states", "original", 3)
	original_state.phase = 5
	original_state.turn_order = [0, 1, 2]
	original_state.active_turn_position = 0
	original_state.players[0].plants = [4]
	original_state.players[0].plant_resources = { "4": ["coal", "coal"] }
	original_state.players[0].stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
	GameEngine.apply_action(original_state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [4] })
	runner.assert_true(int(original_state.usa_coal_storage) == 0, "Original USA does not use Coal Storage Space")

func _test_discount_token(runner):
	var state = _create_match("germany", "recharged", 3)
	var discounted_plant = int(state.discount_token.plant_number)
	runner.assert_true(bool(state.discount_token.active) and discounted_plant == int(state.actual_market[0]), "Recharged Round 1 discount token placed on lowest Actual Market plant")
	runner.assert_true(_history_contains(state, "[Recharged] Discount token placed on Plant #" + str(discounted_plant) + " (min bid 1E)"), "Discount token placement logs exact message")
	runner.assert_true(GameEngine.plant_minimum_cost(state, discounted_plant) == 1 and int(GameEngine.market_minimum_costs(state).get(str(discounted_plant), 0)) == 1, "Discounted plant minimum bid is 1 Elektro")
	var select_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = discounted_plant })
	runner.assert_true(select_result.accepted and int(state.auction.current_bid) == 1, "Discounted plant opens auction at 1 Elektro")
	runner.assert_true(_history_contains(state, "(discounted min bid 1E)"), "Auction log notes discounted min bid")
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(state.players[0].plants.has(discounted_plant) and int(state.players[0].elektro) == 49, "Discounted plant bought for 1 Elektro")
	runner.assert_true(not bool(state.discount_token.active), "Buying discounted plant clears discount token")

	var draw_state = _create_match("germany", "recharged", 3)
	draw_state.actual_market = [5, 20, 30, 40]
	draw_state.futures_market = []
	draw_state.discount_token = { active = true, plant_number = 5 }
	draw_state.draw_pile = [4, 45, 0]
	PlantMarket.draw_replacement(draw_state, 0, GameEngine)
	runner.assert_true(not bool(draw_state.discount_token.active), "Lower replacement draw clears discount token")
	runner.assert_true(not draw_state.actual_market.has(4) and not draw_state.futures_market.has(4), "Lower drawn Plant #4 removed from game")
	runner.assert_true(draw_state.futures_market.has(45) and int(draw_state.draw_pile[0]) == 0, "Draw immediately replaces removed lower card")
	runner.assert_true(_history_contains(draw_state, "[Recharged] Removed drawn Plant #4 (lower than discounted Plant #5) and cleared discount token"), "Lower replacement removal logs exact message")

	var end_state = _create_match("germany", "recharged", 3)
	end_state.round_number = 2
	end_state.actual_market = [5, 20, 30, 40]
	end_state.futures_market = []
	end_state.draw_pile = [45, 46, 47, 0]
	end_state.discount_token = { active = true, plant_number = 5 }
	end_state.players[0].elektro = 100
	GameEngine.apply_action(end_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 20, bid = 20 })
	GameEngine.apply_action(end_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(end_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(bool(end_state.discount_token.active), "Discount token stays active when a different plant is bought")
	GameEngine.apply_action(end_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(end_state, 2, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(end_state.phase) == 3, "Phase 2 ends after other plants sell and passes")
	runner.assert_true(not bool(end_state.discount_token.active), "End of Phase 2 clears unbought discount token")
	runner.assert_true(not end_state.actual_market.has(5) and not end_state.futures_market.has(5), "Unbought discounted plant removed at end of Phase 2 even with other sales")
	runner.assert_true(end_state.actual_market.has(45) and end_state.actual_market.has(46), "End of Phase 2 draws replacement for unbought discounted plant")
	runner.assert_true(_history_contains(end_state, "[Recharged] Removed unbought discounted Plant #5 at end of Phase 2"), "Unbought discounted removal logs exact message")

	var obso_state = _create_match("germany", "recharged", 3)
	obso_state.actual_market = [3, 4, 5, 6]
	obso_state.futures_market = [7, 8, 9, 10]
	obso_state.draw_pile = [11, 12, 0]
	var removed_obsolete = PlantMarket.remove_plants_at_or_below(obso_state, 10, GameEngine)
	runner.assert_true(not removed_obsolete and obso_state.actual_market == [3, 4, 5, 6] and obso_state.futures_market == [7, 8, 9, 10], "Recharged disables city-count obsolescence removal")

	var germany_definition = VW.Database.get_map("germany")
	var saved_overrides = germany_definition.rule_overrides.duplicate(true)
	germany_definition.rule_overrides["disable_discount_token"] = true
	var disabled_state = _create_match("germany", "recharged", 3)
	runner.assert_true(not bool(disabled_state.discount_token.active) and not _history_contains(disabled_state, "Discount token placed"), "Map disable_discount_token suppresses discount token")
	germany_definition.rule_overrides = saved_overrides

func _test_recharged_scaling_and_trust(runner):
	var germany_definition = VW.Database.get_map("germany")
	var recharged_two_info = MatchSetupRules._player_count_info(germany_definition, 2, "recharged")
	var original_two_info = MatchSetupRules._player_count_info(germany_definition, 2, "original")
	runner.assert_true(int(recharged_two_info.max_plants) == 3 and int(recharged_two_info.step_two_cities) == 7 and int(recharged_two_info.end_game_cities) == 18, "Recharged 2P scaling uses 3 max plants, 7 Step 2 cities, 18 end-game cities")
	runner.assert_true(int(recharged_two_info.removed_plug) == 1 and int(recharged_two_info.removed_socket) == 5, "Recharged 2P scaling removes 1 plug and 5 socket cards")
	runner.assert_true(int(original_two_info.max_plants) == 4 and int(original_two_info.step_two_cities) == 10 and int(original_two_info.end_game_cities) == 21, "Original 2P scaling remains untouched")

	var state = _create_match("germany", "recharged", 2)
	var trust_state = state.get("trust", {})
	runner.assert_true(int(trust_state.get("houses_total", 0)) == 16 and int(trust_state.get("supply_houses", 0)) == 10, "Trust starts with 16 houses and 10 supply houses after setup")
	runner.assert_true(trust_state.has("plants") and trust_state.has("built_cities") and trust_state.has("blocked_second_slots"), "Trust state tracks plants, built cities, and blocked second slots")
	runner.assert_true(int(trust_state.get("order_position", 0)) == 1 and trust_state.built_cities.size() == 6, "Trust is always 2nd in player order with 6 setup cities")
	var setup_trust_cities = trust_state.built_cities.duplicate()
	var visited = {}
	var queue = [str(setup_trust_cities[0])]
	visited[str(setup_trust_cities[0])] = true
	while not queue.is_empty():
		var current_city = str(queue.pop_front())
		for edge in germany_definition.adjacency.get(current_city, []):
			var neighbor_id = str(edge.target)
			if setup_trust_cities.has(neighbor_id) and not visited.has(neighbor_id):
				visited[neighbor_id] = true
				queue.append(neighbor_id)
	runner.assert_true(visited.size() == 6, "Trust setup houses occupy 6 adjacent cities")
	var blocks_step_one = true
	for trust_city in setup_trust_cities:
		if MapGraph.city_build_cost(germany_definition, state, 0, str(trust_city)) >= 0:
			blocks_step_one = false
			break
	runner.assert_true(blocks_step_one, "Trust setup houses block their cities during Step 1")
	state.step = 2
	runner.assert_true(MapGraph.city_build_cost(germany_definition, state, 0, str(setup_trust_cities[0])) == 15, "Trust setup houses allow 15 Elektro second slot in Step 2")

	var claim_state = _create_match("germany", "recharged", 2)
	claim_state.actual_market = [5, 20, 30, 40]
	claim_state.futures_market = []
	claim_state.draw_pile = [45, 46, 0]
	claim_state.discount_token = { active = false, plant_number = 0 }
	claim_state.players[0].elektro = 100
	claim_state.players[1].elektro = 100
	GameEngine.apply_action(claim_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 20, bid = 20 })
	GameEngine.apply_action(claim_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(claim_state.trust.plants == [45], "Trust claims biggest Current Market plant after first human purchase")
	runner.assert_true(not claim_state.actual_market.has(45) and claim_state.actual_market.has(46), "Trust claim draws a replacement plant")
	runner.assert_true(_history_contains(claim_state, "[Recharged - Trust] Claimed Plant #45 from Current Market"), "Trust plant claim logs exact message")

	var cap_state = _create_match("germany", "recharged", 2)
	cap_state.actual_market = [5, 15, 25, 35]
	cap_state.futures_market = []
	cap_state.draw_pile = [40, 42, 44, 0]
	cap_state.discount_token = { active = false, plant_number = 0 }
	cap_state.trust.plants = [10, 20, 30]
	cap_state.trust.phase_two_triggered_round = 0
	cap_state.players[0].elektro = 100
	cap_state.players[1].elektro = 100
	GameEngine.apply_action(cap_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 5, bid = 5 })
	GameEngine.apply_action(cap_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(cap_state.trust.plants == [20, 30, 40], "Trust with 3 plants scraps smallest when new plant is strictly greater")

	var skip_state = _create_match("germany", "recharged", 2)
	skip_state.actual_market = [5, 10, 15, 20]
	skip_state.futures_market = []
	skip_state.draw_pile = [42, 44, 46, 0]
	skip_state.discount_token = { active = false, plant_number = 0 }
	skip_state.trust.plants = [44, 46, 50]
	skip_state.trust.phase_two_triggered_round = 0
	skip_state.players[0].elektro = 100
	skip_state.players[1].elektro = 100
	GameEngine.apply_action(skip_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 5, bid = 5 })
	GameEngine.apply_action(skip_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(skip_state.trust.plants == [44, 46, 50] and not _history_contains(skip_state, "[Recharged - Trust] Claimed"), "Trust skips plant when 3-plant limit candidate is not strictly greater")

	var pass_claim_state = _create_match("germany", "recharged", 2)
	pass_claim_state.round_number = 2
	pass_claim_state.actual_market = [5, 10, 15, 20]
	pass_claim_state.futures_market = []
	pass_claim_state.draw_pile = [42, 44, 46, 0]
	pass_claim_state.discount_token = { active = false, plant_number = 0 }
	pass_claim_state.trust.phase_two_triggered_round = 0
	GameEngine.apply_action(pass_claim_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_claim_state.trust.plants == [20], "Trust claims biggest plant after first human passes Phase 2")

	var consume_state = _create_match("germany", "recharged", 2)
	consume_state.phase = 3
	consume_state.turn_order = [0, 1]
	consume_state.active_turn_position = 1
	consume_state.trust.plants = [5, 4]
	consume_state.trust.phase_three_resolved_round = 0
	consume_state.trust.taken_fuel = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var coal_before = ResourceMarket.total_stock(consume_state.resource_market, "coal")
	var oil_before = ResourceMarket.total_stock(consume_state.resource_market, "oil")
	GameEngine.apply_action(consume_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(
		int(consume_state.trust.taken_fuel.coal) == 3
		and int(consume_state.trust.taken_fuel.oil) == 1
		and coal_before - ResourceMarket.total_stock(consume_state.resource_market, "coal") == 3
		and oil_before - ResourceMarket.total_stock(consume_state.resource_market, "oil") == 1,
		"Trust Phase 3 consumes exact fuel with Hybrid starting Coal alternation"
	)
	runner.assert_true(int(consume_state.active_turn_position) == 0 and _history_contains(consume_state, "[Recharged - Trust] Consumed 3 coal, 1 oil from resource market"), "Trust Phase 3 acts between human reverse-order turns and logs consumption")

	var shortage_state = _create_match("germany", "recharged", 2)
	shortage_state.phase = 3
	shortage_state.turn_order = [0, 1]
	shortage_state.active_turn_position = 1
	shortage_state.trust.plants = [5]
	shortage_state.trust.phase_three_resolved_round = 0
	shortage_state.trust.taken_fuel = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	for bin_entry in shortage_state.resource_market.coal:
		bin_entry.amount = 0
	GameEngine.apply_action(shortage_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(shortage_state.trust.taken_fuel.oil) == 2, "Trust Phase 3 takes available fallback fuel when preferred Hybrid fuel is short")

	var build_state = _create_match("germany", "recharged", 2)
	build_state.phase = 4
	build_state.step = 1
	build_state.turn_order = [0, 1]
	build_state.active_turn_position = 0
	var build_city = ""
	for city_id in germany_definition.cities.keys():
		var city_region = str(germany_definition.cities[city_id].region_id)
		if build_state.active_regions.has(city_region) and not build_state.trust.built_cities.has(city_id):
			build_city = str(city_id)
			break
	var build_result = GameEngine.apply_action(build_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = build_city })
	runner.assert_true(build_result.accepted, "Trust test human city build succeeds")
	runner.assert_true(build_state.city_occupancy.get(build_city, []).has(RechargedTrust.TRUST_OCCUPANT), "Trust places 15E house on human's newly connected empty city")
	runner.assert_true(int(build_state.trust.supply_houses) == 9 and build_state.trust.blocked_second_slots.has(build_city), "Trust blocking reduces supply houses and records blocked slot")
	runner.assert_true(_history_contains(build_state, "[Recharged - Trust] Blocked 15E slot in " + str(germany_definition.cities[build_city].name)), "Trust Phase 4 block logs exact message")
	build_state.step = 2
	runner.assert_true(MapGraph.city_build_cost(germany_definition, build_state, 1, build_city) < 0, "Trust 15E house blocks opponent in Step 2")
	build_state.step = 3
	runner.assert_true(MapGraph.city_build_cost(germany_definition, build_state, 1, build_city) == 20, "Trust 15E house stops blocking opponent in Step 3")

	var return_state = _create_match("united_states", "recharged", 2)
	return_state.phase = 5
	return_state.turn_order = [0, 1]
	return_state.active_turn_position = 0
	return_state.trust.taken_fuel = { coal = 2, oil = 1, garbage = 0, uranium = 0 }
	return_state.usa_coal_storage = 0
	GameEngine.apply_action(return_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(return_state.usa_coal_storage) == 2 and int(return_state.trust.taken_fuel.coal) == 0 and int(return_state.trust.taken_fuel.oil) == 0, "Trust Phase 5 returns Coal to USA Coal Storage Space and clears taken fuel")
	return_state.trust.built_cities = ["city_1", "city_2", "city_3", "city_4", "city_5", "city_6", "city_7", "city_8", "city_9", "city_10", "city_11", "city_12", "city_13", "city_14", "city_15", "city_16", "city_17", "city_18"]
	runner.assert_true(GameEngine._max_connected_cities(return_state) == 0, "Trust cities never count toward Step 2 or end-game thresholds")

func _test_recharged_ui_and_undo(runner):
	var ui_state = _create_match("germany", "recharged", 3)
	var market_panel = PlantMarketPanel.new()
	runner.add_child(market_panel)
	market_panel.set_state(ui_state)
	var discounted_plant = int(ui_state.discount_token.plant_number)
	var discounted_card = market_panel._plant_cards.get(discounted_plant, null)
	var discounted_slot = discounted_card.get_parent() if discounted_card != null else null
	var discount_badge = discounted_slot.find_child("discount_token_badge", true, false) if discounted_slot != null else null
	runner.assert_true(discount_badge != null and _tree_contains_text(discount_badge, "1E DISCOUNT"), "PlantMarketPanel displays 1E DISCOUNT badge on discounted plant")
	runner.assert_true(discounted_card != null and int(discounted_card.get_meta("minimum_cost", 0)) == 1, "PlantMarketPanel discounted card uses 1 Elektro minimum cost")
	market_panel.queue_free()

	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var dashboard_public = {
		map_id = "germany",
		ruleset = "recharged",
		deck_id = "base_game",
		step = 1,
		phase = 2,
		round_number = 1,
		active_seat = 0,
		actual_market = ui_state.actual_market.duplicate(),
		futures_market = ui_state.futures_market.duplicate(),
		discount_token = ui_state.discount_token.duplicate(true),
		usa_coal_storage = 0,
		resource_market = ui_state.resource_market.duplicate(true),
		city_occupancy = {},
		players = [
			{ seat_index = 0, player_name = "Alice", color = "red", control_mode = "local", elektro = 50, plants = [], stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }, built_cities = [] }
		],
		auction = { active = false },
		action_seq = 0
	}
	var dashboard_private = {
		seat_index = 0,
		player_name = "Alice",
		color = "red",
		elektro = 50,
		plants = [],
		plant_resources = {},
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		built_cities = []
	}
	dashboard.update_state(dashboard_public, dashboard_private)
	runner.assert_true(_tree_contains_text(dashboard._phase_actions_box, "1E DISCOUNT"), "ClientDashboardView renders 1E DISCOUNT badge on discounted plant")

	var coal_public = dashboard_public.duplicate(true)
	coal_public["map_id"] = "united_states"
	coal_public["usa_coal_storage"] = 3
	coal_public["discount_token"] = { active = false, plant_number = 0 }
	dashboard.update_state(coal_public, dashboard_private)
	runner.assert_true(str(dashboard._resources_label.text).find("USA Coal Storage: 3") >= 0, "ClientDashboardView shows USA Coal Storage availability")
	dashboard.queue_free()

	var coal_state = _create_match("united_states", "recharged", 3)
	coal_state.phase = 3
	coal_state.turn_order = [0, 1, 2]
	coal_state.active_turn_position = 0
	coal_state.usa_coal_storage = 4
	for bin_entry in coal_state.resource_market.coal:
		bin_entry.amount = 0
	coal_state.players[0].plants = [4]
	coal_state.players[0].plant_resources = { "4": [] }
	coal_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(VW.Database.get_map("united_states"), coal_state)
	runner.assert_true(resource_panel._coal_storage_label.visible and str(resource_panel._coal_storage_label.text).find("USA Coal Storage Space: 4 coal") >= 0, "ResourceMarketPanel shows USA Coal Storage indicator")
	runner.assert_true(resource_panel._can_add_resource("coal"), "ResourceMarketPanel enables Coal row from Coal Storage when market depleted")
	resource_panel._on_resource_row_activated("coal")
	runner.assert_true(int(resource_panel._pending_cart.coal) == 1 and resource_panel._cart_total_cost() == 8, "ResourceMarketPanel stages Coal Storage purchase at 8 Elektro")
	resource_panel.queue_free()

	var rules_state = _create_match("united_states", "recharged", 2)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Recharged Rules") >= 0 and rules_text.find("Discount Token") >= 0 and rules_text.find("USA Coal Storage Space") >= 0 and rules_text.find("Against the Trust") >= 0, "RulesReferenceModal shows active Recharged rules notes")
	rules_view.free()
	var original_rules_state = _create_match("united_states", "original", 2)
	var original_rules_view = RulesReferenceModal.create_embedded_panel(original_rules_state, -1)
	var original_rules_text = str(original_rules_view._rules_label.text)
	runner.assert_true(original_rules_text.find("Recharged Rules") < 0 and original_rules_text.find("Against the Trust") < 0, "Original RulesReferenceModal omits Recharged notes")
	original_rules_view.free()

	var undo_draw_state = _create_match("germany", "recharged", 3)
	undo_draw_state.actual_market = [5, 20, 30, 40]
	undo_draw_state.futures_market = []
	undo_draw_state.discount_token = { active = true, plant_number = 5 }
	undo_draw_state.draw_pile = [4, 45, 0]
	var before_undo_draw = UndoManager._copy_state_without_undo_stack(undo_draw_state)
	PlantMarket.draw_replacement(undo_draw_state, 0, GameEngine)
	runner.assert_true(UndoManager.detect_hidden_reveal_between(before_undo_draw, undo_draw_state), "UndoManager detects hidden reveal from discount-token replacement draw")

	var undo_trust_state = _create_match("germany", "recharged", 2)
	undo_trust_state.actual_market = [5, 20, 30, 40]
	undo_trust_state.futures_market = []
	undo_trust_state.draw_pile = [45, 46, 0]
	undo_trust_state.discount_token = { active = false, plant_number = 0 }
	undo_trust_state.players[0].elektro = 100
	undo_trust_state.players[1].elektro = 100
	GameEngine.apply_action(undo_trust_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 20, bid = 20 })
	var trust_prediction = UndoManager.predict_hidden_info_reveal(undo_trust_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(bool(trust_prediction.valid) and bool(trust_prediction.reveals_hidden_info), "UndoManager predicts hidden reveal when Trust claim draws replacement")
	var before_trust_claim = UndoManager._copy_state_without_undo_stack(undo_trust_state)
	GameEngine.apply_action(undo_trust_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(UndoManager.detect_hidden_reveal_between(before_trust_claim, undo_trust_state), "UndoManager detects hidden reveal from Trust plant claim replacement")

func _test_recharged_automa_no_stall(runner):
	var frida_state = GameEngine.create_match({
		map_id = "germany",
		ruleset = "recharged",
		deck_id = "base_game",
		seats = [
			{ player_name = "Human", color = "yellow", control_mode = "local" },
			{ player_name = "Frida", color = "red", control_mode = "automa_frida" }
		]
	})
	runner.assert_true(not frida_state.has("trust"), "Recharged Frida match does not enable Trust by default")
	var frida_acted = AutomaController.take_turn_if_automa(frida_state)
	runner.assert_true(frida_acted, "Recharged Frida takes a turn without stalling")

	var robot_state = GameEngine.create_match({
		map_id = "united_states",
		ruleset = "recharged",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Robot 1", color = "red", control_mode = "automa_robots", robot_profile = RobotsExpansion.create_default_profile(0) },
			{ player_name = "Robot 2", color = "blue", control_mode = "automa_robots", robot_profile = RobotsExpansion.create_default_profile(1) },
			{ player_name = "Robot 3", color = "green", control_mode = "automa_robots", robot_profile = RobotsExpansion.create_default_profile(2) }
		]
	})
	var robot_steps = 0
	while robot_steps < 20 and not bool(robot_state.finished) and AutomaController.take_turn_if_automa(robot_state):
		robot_steps += 1
	runner.assert_true(robot_steps > 5, "Recharged Robots expansion progresses through turns without stalling")
