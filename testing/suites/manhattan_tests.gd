extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const RechargedTrust = preload("res://script/instance/rules/recharged_trust.gd")
const PurchaseRules = preload("res://script/instance/rules/purchase_rules.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")
const SetupMapStep = preload("res://script/instance/ui/setup_map_step.gd")
const SetupRegionsStep = preload("res://script/instance/ui/setup_regions_step.gd")
const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")

const COLORS = ["red", "blue", "green", "yellow", "purple", "orange"]

func _build_seats(seat_count, control_mode = "local"):
	var seats = []
	for seat_index in range(int(seat_count)):
		seats.append({
			player_name = "Player " + str(seat_index + 1),
			color = COLORS[seat_index % COLORS.size()],
			control_mode = control_mode
		})
	return seats

func _create_match(seat_count = 3, extra_config = {}):
	var config = {
		map_id = "manhattan",
		ruleset = "recharged",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = _build_seats(seat_count)
	}
	for config_key in extra_config.keys():
		config[config_key] = extra_config[config_key]
	return GameEngine.create_match(config)

func _structured_history_contains(state, action_type, fragment, detail_only = false):
	for entry in state.get("structured_history", []):
		if str(entry.get("action_type", "")) != str(action_type):
			continue
		var text = str(entry.get("detail", "")) if detail_only else str(entry.get("summary", "")) + " " + str(entry.get("detail", ""))
		if text.find(str(fragment)) >= 0:
			return true
	return false

func _count_structured_history(state, action_type, fragment):
	var count_value = 0
	for entry in state.get("structured_history", []):
		if str(entry.get("action_type", "")) != str(action_type):
			continue
		var text = str(entry.get("summary", "")) + " " + str(entry.get("detail", ""))
		if text.find(str(fragment)) >= 0:
			count_value += 1
	return count_value

func _latest_structured_history_entry(state, action_type):
	for entry_index in range(state.get("structured_history", []).size() - 1, -1, -1):
		var entry = state.structured_history[entry_index]
		if str(entry.get("action_type", "")) == str(action_type):
			return entry
	return {}

func _market_matches_fill(market, resource_type, minimum_price, maximum_price):
	for bin_entry in market.get(resource_type, []):
		var price = int(bin_entry.price)
		var amount = int(bin_entry.amount)
		var capacity = int(bin_entry.capacity)
		if price >= minimum_price and price <= maximum_price:
			if amount != capacity:
				return false
		elif price < minimum_price and amount != 0:
			return false
	return true

func _blocked_groups_from_state(state):
	var groups = {}
	var blocked_cities = state.get("blocked_cities", {})
	for city_id in blocked_cities.keys():
		var blocked_entry = blocked_cities[city_id]
		if typeof(blocked_entry) != TYPE_DICTIONARY:
			continue
		if str(blocked_entry.get("block_group", "neutral")) != "neutral":
			continue
		var block_color = str(blocked_entry.get("block_color", ""))
		if not groups.has(block_color):
			groups[block_color] = []
		groups[block_color].append(str(city_id))
	return groups

func _count_blocked_group(state, block_group):
	var count_value = 0
	for city_id in state.get("blocked_cities", {}).keys():
		var blocked_entry = state.blocked_cities[city_id]
		if typeof(blocked_entry) == TYPE_DICTIONARY and str(blocked_entry.get("block_group", "")) == str(block_group):
			count_value += 1
	return count_value

func _prepare_phase_two_state(state, actual_market, futures_market, draw_pile, discounted_plant = 0, round_number = 2):
	state.phase = 2
	state.step = 1
	state.round_number = int(round_number)
	state.turn_order = []
	for seat_index in range(state.players.size()):
		state.turn_order.append(seat_index)
		var player = state.players[seat_index]
		player.elektro = 100
		player.plants = []
		player.plant_resources = {}
		player.stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
		player.built_cities = []
		player.city_score = 0
		player.built_this_round = 0
	state.active_turn_position = 0
	state.actual_market = actual_market.duplicate()
	state.futures_market = futures_market.duplicate()
	state.draw_pile = draw_pile.duplicate()
	state.plant_discard_pile = []
	state.deck_depletion_count = 0
	state.all_market_buyable_next_round = false
	state.all_market_buyable = false
	state.pending_plant_replacement = { active = false }
	state.discount_token = { active = int(discounted_plant) > 0, plant_number = int(discounted_plant) }
	state.auction = {
		active = false,
		plant_number = 0,
		current_bid = 0,
		high_bidder_seat = -1,
		current_bidder_seat = -1,
		auctioneer_seat = -1,
		last_winner_seat = -1,
		passed_seats = [],
		awaiting_response_seats = [],
		player_bids = {},
		bought_this_round = [],
		bought_discounted_seat = -1,
		round_passed_seats = [],
		round_purchases = [],
		any_plant_sold_this_round = false
	}
	if state.has("trust"):
		state.trust.phase_two_triggered_round = 0
		state.trust.plants = []

func run(runner):
	_test_manhattan_map_and_deck_setup(runner)
	_test_manhattan_preblock_spaces(runner)
	_test_manhattan_discounted_bonus_buy(runner)
	_test_manhattan_transit_pathfinding(runner)
	_test_manhattan_three_stage_deck(runner)
	_test_manhattan_permanent_step_one_and_end_game(runner)
	_test_manhattan_trust_addendum(runner)
	await _test_manhattan_textures_and_rules_ui(runner)

func _test_manhattan_map_and_deck_setup(runner):
	var map_definition = VW.Database.get_map("manhattan")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Manhattan map is enabled")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("manhattan"), "Manhattan is selectable under Recharged ruleset")
	runner.assert_true(not VW.Database.list_maps(false, false, "original").has("manhattan"), "Manhattan is hidden under Original ruleset")
	runner.assert_true(map_definition.supports_ruleset("recharged") and not map_definition.supports_ruleset("original"), "Manhattan declares only the Recharged edition")
	runner.assert_true(map_definition.regions.size() == 1 and map_definition.cities.size() == 64, "Manhattan has one huge region and 64 building spaces")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [3, 3, 6, 10], "Manhattan starting resources are [3, 3, 6, 10]")
	runner.assert_true(map_definition.is_adjacency_symmetric(), "Manhattan building space adjacencies are symmetric")
	var all_single_slot = true
	var all_costs_in_range = true
	for city_id in map_definition.cities.keys():
		var city = map_definition.cities[city_id]
		if city.slot_costs.size() != 1 or city.slot_min_steps != [1]:
			all_single_slot = false
		if int(city.slot_costs[0]) < 10 or int(city.slot_costs[0]) > 40:
			all_costs_in_range = false
	runner.assert_true(all_single_slot, "Manhattan spaces allow exactly one house from Step 1")
	runner.assert_true(all_costs_in_range, "Manhattan printed building costs stay within 10..40 Elektro")
	var expected_end_game = { "2": 18, "3": 17, "4": 17, "5": 15, "6": 14 }
	for seat_key in expected_end_game.keys():
		var count_info = map_definition.player_count_info.get(seat_key, {})
		runner.assert_true(int(count_info.get("end_game_cities", 0)) == int(expected_end_game[seat_key]), "Manhattan " + str(seat_key) + "P end-game threshold is " + str(expected_end_game[seat_key]))
		var refill_table = count_info.get("refill", [])
		runner.assert_true(refill_table.size() == 3 and refill_table[0] == refill_table[1] and refill_table[1] == refill_table[2], "Manhattan " + str(seat_key) + "P refill rates stay constant across all steps")
	runner.assert_true(map_definition.rule_overrides.get("deck_mode", "") == "manhattan_recharged", "Manhattan uses manhattan_recharged deck mode")
	runner.assert_true(bool(map_definition.rule_overrides.get("permanent_step_one", false)), "Manhattan enables permanent Step 1")
	runner.assert_true(bool(map_definition.rule_overrides.get("manhattan_preblock_spaces", false)), "Manhattan enables pre-game space blocking")
	runner.assert_true(bool(map_definition.rule_overrides.get("discounted_plant_grants_bonus_buy", false)), "Manhattan enables discounted plant bonus buy")
	runner.assert_true(str(map_definition.rule_overrides.get("connection_cost_mode", "")) == "manhattan_transit", "Manhattan enables transit pathfinding mode")
	runner.assert_true(str(map_definition.rule_overrides.get("deck_lifecycle_mode", "")) == "manhattan_three_stage", "Manhattan enables three-stage deck lifecycle")
	var summary_lower = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_lower.find("permanent step 1") >= 0 and summary_lower.find("transit") >= 0 and summary_lower.find("discard") >= 0 and summary_lower.find("block") >= 0, "Manhattan rules summary explains Step 1, transit, blocking, and discard pile")

	for seat_count in [2, 3, 4, 5, 6]:
		var state = _create_match(seat_count)
		var combined_cards = []
		for market_plant in state.actual_market:
			combined_cards.append(int(market_plant))
		for market_plant in state.futures_market:
			combined_cards.append(int(market_plant))
		var draw_cards = []
		for draw_plant in state.draw_pile:
			draw_cards.append(int(draw_plant))
		runner.assert_true(not combined_cards.has(0) and not draw_cards.has(0), "Manhattan " + str(seat_count) + "P removes the Step 3 card completely")
		var opening = state.actual_market + state.futures_market
		var expected_opening = opening.duplicate()
		expected_opening.sort()
		runner.assert_true(opening.size() == 8 and expected_opening == opening, "Manhattan " + str(seat_count) + "P deals 8 plants sorted ascending")
		runner.assert_true(state.actual_market == expected_opening.slice(0, 4) and state.futures_market == expected_opening.slice(4, 8), "Manhattan " + str(seat_count) + "P splits opening market 4 Actual / 4 Future")
		var opening_plug_only = true
		for market_plant in opening:
			if int(market_plant) < 3 or int(market_plant) > 15:
				opening_plug_only = false
		runner.assert_true(opening_plug_only, "Manhattan " + str(seat_count) + "P opening market consists of plug-back plants 03..15")
		runner.assert_true(state.draw_pile.size() >= 27 and int(state.draw_pile[0]) >= 3 and int(state.draw_pile[0]) <= 15, "Manhattan " + str(seat_count) + "P leaves the 9th plug card on top of the draw pile")
		var combined_all = combined_cards + draw_cards
		var expected_total = 35 if int(seat_count) <= 3 else 38
		runner.assert_true(combined_all.size() == expected_total, "Manhattan " + str(seat_count) + "P has " + str(expected_total) + " cards in play after 4 plug removals")
		for removed_plant in [20, 22, 37]:
			if int(seat_count) <= 3:
				runner.assert_true(not combined_all.has(int(removed_plant)), "Manhattan " + str(seat_count) + "P removes Plant #" + str(removed_plant))
			else:
				runner.assert_true(combined_all.has(int(removed_plant)), "Manhattan " + str(seat_count) + "P keeps Plant #" + str(removed_plant))
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 18 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 3, "Manhattan " + str(seat_count) + "P Coal starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, "Manhattan " + str(seat_count) + "P Oil starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 9 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 6, "Manhattan " + str(seat_count) + "P Garbage starts at 6..8 with 9 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 4 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 10, "Manhattan " + str(seat_count) + "P Uranium starts at 10..16 with 4 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 3, 8) and _market_matches_fill(state.resource_market, "oil", 3, 8), "Manhattan " + str(seat_count) + "P Coal/Oil fill spaces 3..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 6, 8) and _market_matches_fill(state.resource_market, "uranium", 10, 16), "Manhattan " + str(seat_count) + "P Garbage fills 6..8 and Uranium fills 10..16")
		runner.assert_true(_structured_history_contains(state, "map_setup", "[Manhattan] Deck setup"), "Manhattan " + str(seat_count) + "P logs deck setup")

func _test_manhattan_preblock_spaces(runner):
	var map_definition = VW.Database.get_map("manhattan")
	var expected_neutral = { 2: 28, 3: 28, 4: 14, 5: 0, 6: 0 }
	for seat_count in [2, 3, 4, 5, 6]:
		var state = _create_match(seat_count)
		var neutral_count = _count_blocked_group(state, "neutral")
		runner.assert_true(neutral_count == int(expected_neutral[seat_count]), "Manhattan " + str(seat_count) + "P blocks " + str(expected_neutral[seat_count]) + " neutral spaces")
		var occupancy_neutral_count = 0
		for city_id in state.city_occupancy.keys():
			var occupants = state.city_occupancy[city_id]
			if typeof(occupants) == TYPE_ARRAY and occupants.size() == 1 and int(occupants[0]) == ManhattanRules.NEUTRAL_OCCUPANT:
				occupancy_neutral_count += 1
		runner.assert_true(occupancy_neutral_count == neutral_count, "Manhattan " + str(seat_count) + "P stores neutral blocked occupants in city_occupancy")
		if int(seat_count) <= 4:
			var groups = _blocked_groups_from_state(state)
			var expected_colors = 2 if int(seat_count) <= 3 else 1
			runner.assert_true(groups.size() == expected_colors, "Manhattan " + str(seat_count) + "P uses " + str(expected_colors) + " neutral blocking color(s)")
			var validation = ManhattanRules.validate_blocked_spaces(map_definition, seat_count, groups)
			runner.assert_true(bool(validation.valid), "Manhattan " + str(seat_count) + "P blocked spaces obey exact 3/3/2/2/2/2 cost quota")
			for color_key in groups.keys():
				runner.assert_true(groups[color_key].size() == 14, "Manhattan " + str(seat_count) + "P " + str(color_key) + " blocks 14 spaces")
			runner.assert_true(_structured_history_contains(state, "map_setup", "[Manhattan] Blocked " + str(expected_neutral[seat_count]) + " spaces"), "Manhattan " + str(seat_count) + "P logs pre-game blocking")
		else:
			runner.assert_true(state.get("blocked_cities", {}).is_empty(), "Manhattan " + str(seat_count) + "P skips pre-game blocking with all spaces open")

	var auto_groups = ManhattanRules.auto_select_blocked_space_groups(map_definition, 3)
	var configured_groups = {}
	for color_key in auto_groups.keys():
		var reversed_group = auto_groups[color_key].duplicate()
		reversed_group.reverse()
		configured_groups[color_key] = reversed_group
	var configured_state = _create_match(3, { blocked_spaces = configured_groups })
	var configured_ok = true
	for color_key in configured_groups.keys():
		for city_id in configured_groups[color_key]:
			var blocked_entry = configured_state.blocked_cities.get(str(city_id), {})
			if str(blocked_entry.get("block_color", "")) != str(color_key):
				configured_ok = false
	runner.assert_true(configured_ok and _count_blocked_group(configured_state, "neutral") == 28, "Manhattan create_match honors config-passed blocked_spaces")

	var invalid_groups = { "neutral_1": auto_groups["neutral_1"].duplicate() }
	var first_group = invalid_groups["neutral_1"]
	for city_id in auto_groups["neutral_2"].slice(0, 12):
		first_group.append(str(city_id))
	invalid_groups["neutral_1"] = first_group.slice(0, 14)
	var invalid_validation = ManhattanRules.validate_blocked_spaces(map_definition, 3, invalid_groups)
	runner.assert_true(not bool(invalid_validation.valid) and str(invalid_validation.error) != "", "Manhattan pre-block validation rejects wrong quotas")

	var blocked_state = _create_match(3)
	var blocked_city_id = str(blocked_state.blocked_cities.keys()[0])
	runner.assert_true(MapGraph.city_build_cost(map_definition, blocked_state, 0, blocked_city_id) == -1, "Manhattan blocked space cannot be built on")
	blocked_state.phase = 4
	blocked_state.step = 1
	blocked_state.active_turn_position = 0
	blocked_state.players[0].elektro = 100
	var blocked_build = GameEngine.apply_action(blocked_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = blocked_city_id })
	runner.assert_true(not bool(blocked_build.get("accepted", true)), "Manhattan build action rejects blocked spaces")

	var transit_state = _create_match(5)
	transit_state.phase = 4
	transit_state.step = 1
	transit_state.active_turn_position = 0
	transit_state.players[0].elektro = 100
	transit_state.players[0].built_cities = ["bowling_green"]
	transit_state.city_occupancy["bowling_green"] = [0]
	transit_state.city_occupancy["battery_park"] = [-1]
	transit_state.blocked_cities["battery_park"] = { block_color = "neutral_1", block_group = "neutral", block_cost = 35, is_neutral = true }
	var transit_cost = MapGraph.city_build_cost(map_definition, transit_state, 0, "meatpacking")
	runner.assert_true(transit_cost == 30, "Manhattan blocked space can still be transited for 5 Elektro")
	var transit_build = GameEngine.apply_action(transit_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "meatpacking" })
	runner.assert_true(bool(transit_build.get("accepted", false)), "Manhattan allows building past a blocked intermediate space")
	runner.assert_true(_structured_history_contains(transit_state, NetworkProtocol.ACTION_BUILD_CITY, "[Manhattan] Transit through 2 space(s) (10E) + building cost 20E = total 30E"), "Manhattan transit build logs exact transit total")

func _test_manhattan_discounted_bonus_buy(runner):
	var state = _create_match(3)
	_prepare_phase_two_state(state, [10, 20, 30, 40], [25, 35, 45, 50], [5, 6, 7, 8, 9, 12], 10)
	var first_select = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 1 })
	runner.assert_true(bool(first_select.get("accepted", false)), "Manhattan discounted plant opens at 1 Elektro")
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(state.players[0].plants.has(10), "Manhattan seat buys discounted Plant #10")
	runner.assert_true(int(state.auction.get("bought_discounted_seat", -1)) == 0, "Manhattan discounted buyer tracked in bought_discounted_seat")
	runner.assert_true(not state.auction.bought_this_round.has(0), "Manhattan discounted buyer is not added to bought_this_round")
	var bonus_message = "[Manhattan] Bought discounted Plant #10: seat may purchase 1 additional plant this round"
	runner.assert_true(_structured_history_contains(state, "manhattan_bonus_buy", bonus_message), "Manhattan logs discounted bonus second purchase")
	runner.assert_true(GameEngine.active_seat(state) == 0, "Manhattan discounted buyer keeps turn eligibility for a second purchase")
	runner.assert_true(state.actual_market.has(20), "Manhattan second plant remains available in Actual Market")
	var second_select = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 20, bid = 20 })
	runner.assert_true(bool(second_select.get("accepted", false)), "Manhattan discounted buyer may open a second auction in the same Phase 2")
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(state.players[0].plants.has(20) and state.players[0].plants.has(10), "Manhattan discounted buyer purchases a second plant in the same Phase 2")
	runner.assert_true(state.auction.bought_this_round.has(0) and int(state.auction.get("bought_discounted_seat", -1)) == -1, "Manhattan discounted buyer is marked done after second purchase")
	runner.assert_true(_count_structured_history(state, "manhattan_bonus_buy", "[Manhattan] Bought discounted Plant #") == 1, "Manhattan bonus log fires only for the discounted purchase")

	var plain_state = _create_match(3)
	_prepare_phase_two_state(plain_state, [10, 20, 30, 40], [25, 35, 45, 50], [5, 6, 7, 8], 10)
	GameEngine.apply_action(plain_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 20, bid = 20 })
	GameEngine.apply_action(plain_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(plain_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(plain_state.players[0].plants.has(20) and plain_state.auction.bought_this_round.has(0), "Manhattan non-discounted purchase marks buyer done after 1 plant")
	runner.assert_true(int(plain_state.auction.get("bought_discounted_seat", -1)) == -1 and not _structured_history_contains(plain_state, "manhattan_bonus_buy", "Bought discounted Plant"), "Manhattan non-discounted purchase grants no bonus buy")

	var pass_state = _create_match(3)
	_prepare_phase_two_state(pass_state, [10, 20, 30, 40], [25, 35, 45, 50], [5, 6, 7, 8], 10)
	GameEngine.apply_action(pass_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 1 })
	GameEngine.apply_action(pass_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(pass_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	var pass_result = GameEngine.apply_action(pass_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(pass_result.get("accepted", false)), "Manhattan discounted buyer may pass instead of second purchase")
	runner.assert_true(pass_state.auction.bought_this_round.has(0) and int(pass_state.auction.get("bought_discounted_seat", -1)) == -1, "Manhattan discounted buyer added to bought_this_round on pass")

	var replacement_state = _create_match(3)
	_prepare_phase_two_state(replacement_state, [10, 20, 30, 40], [25, 35, 45, 50], [5, 6, 7, 8], 10)
	replacement_state.players[0].plants = [3, 4, 5]
	GameEngine.apply_action(replacement_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 1 })
	GameEngine.apply_action(replacement_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(replacement_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(bool(replacement_state.pending_plant_replacement.get("active", false)), "Manhattan discounted purchase with 3 plants requests replacement")
	var replace_result = GameEngine.apply_action(replacement_state, 0, NetworkProtocol.ACTION_REPLACE_PLANT, { discard_plant_number = 3 })
	runner.assert_true(bool(replace_result.get("accepted", false)), "Manhattan replacement completes")
	runner.assert_true(int(replacement_state.auction.get("bought_discounted_seat", -1)) == 0 and not replacement_state.auction.bought_this_round.has(0), "Manhattan bonus eligibility survives plant replacement")
	runner.assert_true(_structured_history_contains(replacement_state, "manhattan_bonus_buy", "[Manhattan] Bought discounted Plant #10: seat may purchase 1 additional plant this round"), "Manhattan replacement path logs bonus second purchase")

func _test_manhattan_transit_pathfinding(runner):
	var map_definition = VW.Database.get_map("manhattan")
	var direct_path = MapGraph.shortest_connection_path(map_definition, ["bowling_green"], "battery_park", [])
	runner.assert_true(int(direct_path.cost) == 0 and direct_path.path == ["bowling_green", "battery_park"], "Manhattan directly adjacent expansion has 0 connection cost")
	var worked_path = MapGraph.shortest_connection_path(map_definition, ["bowling_green"], "meatpacking", [])
	runner.assert_true(int(worked_path.cost) == 10 and int(worked_path.get("transit_spaces", -1)) == 2, "Manhattan unweighted BFS charges 5 Elektro per transited space (2 spaces = 10E)")
	runner.assert_true(worked_path.path == ["bowling_green", "battery_park", "soho", "meatpacking"], "Manhattan shortest transit path traverses 1 blocked and 1 empty space")

	var state = _create_match(5)
	state.phase = 4
	state.step = 1
	state.active_turn_position = 0
	state.players[0].elektro = 100
	state.players[0].built_cities = ["bowling_green"]
	state.city_occupancy["bowling_green"] = [0]
	state.city_occupancy["battery_park"] = [-1]
	state.blocked_cities["battery_park"] = { block_color = "neutral_1", block_group = "neutral", block_cost = 35, is_neutral = true }
	runner.assert_true(MapGraph.city_build_cost(map_definition, state, 0, "meatpacking") == 30, "Manhattan worked example costs 2 * 5 + 20 = 30 Elektro")
	var staged_cart = MapGraph.calculate_staged_cart(map_definition, state, 0, ["bowling_green"], ["meatpacking"])
	runner.assert_true(bool(staged_cart.valid) and int(staged_cart.total_cost) == 30 and int(staged_cart.items[0].connection_cost) == 10, "Manhattan calculate_staged_cart charges transit 10E + building 20E")
	var first_house_state = _create_match(5)
	first_house_state.phase = 4
	first_house_state.step = 1
	first_house_state.active_turn_position = 0
	first_house_state.players[0].elektro = 100
	runner.assert_true(MapGraph.city_build_cost(map_definition, first_house_state, 0, "meatpacking") == 20, "Manhattan first house pays only printed building cost")
	var adjacent_state = _create_match(5)
	adjacent_state.phase = 4
	adjacent_state.step = 1
	adjacent_state.active_turn_position = 0
	adjacent_state.players[0].elektro = 100
	adjacent_state.players[0].built_cities = ["bowling_green"]
	adjacent_state.city_occupancy["bowling_green"] = [0]
	runner.assert_true(MapGraph.city_build_cost(map_definition, adjacent_state, 0, "battery_park") == 35, "Manhattan directly adjacent house pays only printed building cost 35E")
	var build_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "meatpacking" })
	runner.assert_true(bool(build_result.get("accepted", false)) and int(state.players[0].elektro) == 70, "Manhattan worked example build charges 30 Elektro")
	var build_detail = str(build_result.get("detail", ""))
	runner.assert_true(build_detail.find("[Manhattan] Transit through 2 space(s) (10E) + building cost 20E = total 30E") >= 0, "Manhattan build log reports exact transit formula")

	var robot_state = _create_match(5)
	robot_state.phase = 4
	robot_state.step = 1
	robot_state.active_turn_position = 0
	var robot_player = robot_state.players[0]
	robot_player["control_mode"] = "automa_robots"
	robot_player["robot_profile"] = RobotsExpansion.create_default_profile(0)
	robot_player["elektro"] = 100
	robot_player["built_cities"] = ["bowling_green"]
	robot_state.city_occupancy["bowling_green"] = [0]
	robot_state.city_occupancy["battery_park"] = [-1]
	runner.assert_true(PurchaseRules.city_cost(map_definition, robot_state, robot_player, "meatpacking") == 30, "Manhattan Robots use transit hop cost 30 Elektro")

	var hover_state = _create_match(5)
	hover_state.phase = 4
	hover_state.step = 1
	hover_state.active_turn_position = 0
	hover_state.players[0].elektro = 100
	hover_state.players[0].built_cities = ["bowling_green"]
	hover_state.city_occupancy["bowling_green"] = [0]
	hover_state.city_occupancy["battery_park"] = [-1]
	hover_state.blocked_cities["battery_park"] = { block_color = "neutral_1", block_group = "neutral", block_cost = 35, is_neutral = true }
	var board_view = MapBoardView.new()
	runner.add_child(board_view)
	board_view.set_state(map_definition, hover_state)
	board_view._on_city_focused("meatpacking")
	runner.assert_true(str(board_view._tooltip_label.text).find("Transit 2 space(s) (10E) + building 20E = 30E") >= 0, "Manhattan map hover path preview reports transit count and cost")
	runner.assert_true(board_view._hover_connection_path.size() == 4, "Manhattan map hover path preview stores the transit path")
	board_view.queue_free()

func _test_manhattan_three_stage_deck(runner):
	var stage_one_state = _create_match(5)
	stage_one_state.phase = 5
	stage_one_state.step = 1
	stage_one_state.actual_market = [10, 15, 20, 25]
	stage_one_state.futures_market = [30, 40, 45, 50]
	stage_one_state.draw_pile = [16, 18, 22, 24]
	stage_one_state.plant_discard_pile = []
	stage_one_state.deck_depletion_count = 0
	BureaucracyRules._restock_resources_and_cycle_market(stage_one_state, GameEngine)
	runner.assert_true(stage_one_state.plant_discard_pile.has(45) and stage_one_state.plant_discard_pile.has(50) and stage_one_state.plant_discard_pile.size() == 2, "Manhattan Stage 1 Phase 5 moves the 2 largest Future plants to discard pile")
	runner.assert_true(not stage_one_state.futures_market.has(45) and not stage_one_state.futures_market.has(50) and stage_one_state.actual_market.size() + stage_one_state.futures_market.size() == 8, "Manhattan Stage 1 draws 2 replacement plants into the market")
	runner.assert_true(stage_one_state.draw_pile == [22, 24], "Manhattan Stage 1 draws replacements from the top of the power plant stack")
	runner.assert_true(_structured_history_contains(stage_one_state, "market_cycle", "[Manhattan] Stage 1 cycle: moved 2 largest Future plants to discard pile"), "Manhattan Stage 1 logs exact discard cycling message")

	var first_depletion_state = _create_match(3)
	first_depletion_state.phase = 5
	first_depletion_state.step = 1
	first_depletion_state.actual_market = [10, 15, 20, 25]
	first_depletion_state.futures_market = [30, 42, 45, 50]
	first_depletion_state.draw_pile = [16]
	first_depletion_state.plant_discard_pile = [32, 34, 36, 38]
	first_depletion_state.deck_depletion_count = 0
	first_depletion_state.all_market_buyable_next_round = false
	first_depletion_state.all_market_buyable = false
	BureaucracyRules._restock_resources_and_cycle_market(first_depletion_state, GameEngine)
	runner.assert_true(int(first_depletion_state.deck_depletion_count) == 1, "Manhattan first depletion increments deck_depletion_count to 1")
	runner.assert_true(first_depletion_state.plant_discard_pile.is_empty(), "Manhattan first depletion clears the discard pile after reshuffling")
	runner.assert_true(first_depletion_state.draw_pile.size() == 5, "Manhattan first depletion reshuffles discard pile and finishes the pending second draw")
	runner.assert_true(_structured_history_contains(first_depletion_state, "manhattan_deck_depletion", "[Manhattan] Deck depleted (1st time): reshuffled discard pile into new stack; Phase 5 now tucks 1 largest plant"), "Manhattan first depletion logs exact reshuffle message")

	var stage_two_state = _create_match(3)
	stage_two_state.phase = 5
	stage_two_state.step = 1
	stage_two_state.actual_market = [10, 15, 20, 25]
	stage_two_state.futures_market = [30, 35, 40, 45]
	stage_two_state.draw_pile = [12, 14]
	stage_two_state.plant_discard_pile = []
	stage_two_state.deck_depletion_count = 1
	stage_two_state.all_market_buyable_next_round = false
	stage_two_state.all_market_buyable = false
	BureaucracyRules._restock_resources_and_cycle_market(stage_two_state, GameEngine)
	runner.assert_true(not stage_two_state.futures_market.has(45) and not stage_two_state.actual_market.has(45), "Manhattan Stage 2 removes the 1 largest Future plant from market")
	runner.assert_true(stage_two_state.draw_pile.has(45) and int(stage_two_state.draw_pile[stage_two_state.draw_pile.size() - 1]) == 45, "Manhattan Stage 2 tucks the largest Future plant below the draw pile")
	runner.assert_true(int(stage_two_state.draw_pile[0]) == 14, "Manhattan Stage 2 still draws 1 replacement from the top of the stack")
	runner.assert_true(_structured_history_contains(stage_two_state, "market_cycle", "[Manhattan] Stage 2 cycle: tucked 1 largest Future plant below draw pile"), "Manhattan Stage 2 logs tuck cycling message")

	var second_depletion_state = _create_match(3)
	second_depletion_state.phase = 2
	second_depletion_state.step = 1
	second_depletion_state.actual_market = [10, 15, 20, 25]
	second_depletion_state.futures_market = [30, 40, 45, 50]
	second_depletion_state.draw_pile = [16]
	second_depletion_state.plant_discard_pile = []
	second_depletion_state.deck_depletion_count = 1
	second_depletion_state.all_market_buyable_next_round = false
	second_depletion_state.all_market_buyable = false
	PlantMarket.draw_replacement(second_depletion_state, 0, GameEngine)
	runner.assert_true(int(second_depletion_state.deck_depletion_count) == 2, "Manhattan second depletion increments deck_depletion_count to 2")
	runner.assert_true(bool(second_depletion_state.all_market_buyable_next_round) and not bool(second_depletion_state.all_market_buyable), "Manhattan second depletion schedules all market plants buyable next round")
	runner.assert_true(_structured_history_contains(second_depletion_state, "manhattan_deck_depletion", "[Manhattan] Deck depleted (2nd time): all market plants become buyable next round; Phase 5 now removes smallest plant"), "Manhattan second depletion logs exact message")

	second_depletion_state.actual_market = [10, 20, 30, 40]
	second_depletion_state.futures_market = [45, 50]
	second_depletion_state.discount_token = { active = false, plant_number = 0 }
	RechargedRules.begin_phase_two(second_depletion_state, GameEngine)
	runner.assert_true(second_depletion_state.actual_market == [10, 20, 30, 40, 45, 50] and second_depletion_state.futures_market.is_empty(), "Manhattan next round Phase 2 moves all market plants into buyable Actual Market")
	runner.assert_true(bool(second_depletion_state.all_market_buyable) and not bool(second_depletion_state.all_market_buyable_next_round), "Manhattan all_market_buyable becomes active next round")
	runner.assert_true(bool(second_depletion_state.discount_token.active) and int(second_depletion_state.discount_token.plant_number) == 10, "Manhattan discount token still targets lowest plant in full market")
	runner.assert_true(_structured_history_contains(second_depletion_state, "manhattan_market_buyable", "[Manhattan] Entire power plant market now buyable"), "Manhattan logs entire market becoming buyable")

	var stage_three_state = _create_match(3)
	stage_three_state.phase = 5
	stage_three_state.step = 1
	stage_three_state.actual_market = [10, 15, 20, 25, 30]
	stage_three_state.futures_market = []
	stage_three_state.draw_pile = [35, 40]
	stage_three_state.plant_discard_pile = []
	stage_three_state.deck_depletion_count = 2
	stage_three_state.all_market_buyable_next_round = false
	stage_three_state.all_market_buyable = true
	BureaucracyRules._restock_resources_and_cycle_market(stage_three_state, GameEngine)
	runner.assert_true(not stage_three_state.actual_market.has(10) and stage_three_state.actual_market == [15, 20, 25, 30], "Manhattan Stage 3 Phase 5 removes the smallest market plant out of play")
	runner.assert_true(stage_three_state.draw_pile == [35, 40], "Manhattan Stage 3 removal does not draw a replacement")
	runner.assert_true(_structured_history_contains(stage_three_state, "market_cycle", "[Manhattan] Stage 3 cycle: removed smallest Plant #10 from game"), "Manhattan Stage 3 logs exact smallest removal message")

	var empty_state = _create_match(3)
	_prepare_phase_two_state(empty_state, [], [], [], 0, 2)
	empty_state.all_market_buyable = true
	empty_state.deck_depletion_count = 2
	for player in empty_state.players:
		player.elektro = 0
	var empty_pass = GameEngine.apply_action(empty_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(bool(empty_pass.get("accepted", false)), "Manhattan empty-market Phase 2 accepts pass cleanly")
	runner.assert_true(int(empty_state.phase) >= 3 and empty_state.auction.round_purchases.is_empty(), "Manhattan empty-market Phase 2 skips cleanly with no purchases possible")

func _test_manhattan_permanent_step_one_and_end_game(runner):
	var map_definition = VW.Database.get_map("manhattan")
	var thresholds = { 2: 18, 3: 17, 4: 17, 5: 15, 6: 14 }
	for seat_count in [2, 3, 4, 5, 6]:
		var end_threshold = int(thresholds[seat_count])
		runner.assert_true(GameEngine.end_game_city_threshold(_create_match(seat_count), map_definition) == end_threshold, "Manhattan " + str(seat_count) + "P end-game threshold resolves to " + str(end_threshold))
		var below_state = _create_match(seat_count)
		below_state.phase = 4
		below_state.step = 1
		below_state.end_game_triggered = false
		below_state.grid_outage_active = false
		below_state.round_new_cities_built = 0
		var below_cities = []
		for built_index in range(end_threshold - 1):
			below_cities.append("space_" + str(built_index))
		below_state.players[0].built_cities = below_cities
		BureaucracyRules._finalize_phase_four(below_state, GameEngine)
		runner.assert_true(int(below_state.step) == 1 and not bool(below_state.end_game_triggered), "Manhattan " + str(seat_count) + "P stays Step 1 below end-game threshold")
		var at_state = _create_match(seat_count)
		at_state.phase = 4
		at_state.step = 1
		at_state.end_game_triggered = false
		at_state.grid_outage_active = false
		at_state.round_new_cities_built = 0
		var at_cities = []
		for built_index in range(end_threshold):
			at_cities.append("space_" + str(built_index))
		at_state.players[0].built_cities = at_cities
		BureaucracyRules._finalize_phase_four(at_state, GameEngine)
		runner.assert_true(int(at_state.step) == 1 and bool(at_state.end_game_triggered), "Manhattan " + str(seat_count) + "P ends at threshold while staying in Step 1")
	var far_state = _create_match(3)
	far_state.phase = 4
	far_state.step = 3
	far_state.end_game_triggered = false
	far_state.players[0].built_cities = []
	for built_index in range(30):
		far_state.players[0].built_cities.append("space_" + str(built_index))
	BureaucracyRules._finalize_phase_four(far_state, GameEngine)
	runner.assert_true(int(far_state.step) == 1 and bool(far_state.end_game_triggered), "Manhattan permanent Step 1 prevents Step 2 and Step 3 transitions")

func _test_manhattan_trust_addendum(runner):
	var map_definition = VW.Database.get_map("manhattan")
	var trust_state = _create_match(2)
	runner.assert_true(RechargedTrust.has_trust(trust_state), "Manhattan Recharged 2P creates the Trust opponent")
	runner.assert_true(int(trust_state.trust.houses_total) == 16 and int(trust_state.trust.order_house) == 1, "Manhattan Trust gets 16 houses plus 1 order house")
	runner.assert_true(int(trust_state.trust.supply_houses) == 10, "Manhattan Trust leaves 10 houses in supply after setup blocks")
	runner.assert_true(_count_blocked_group(trust_state, "neutral") == 28, "Manhattan 2P places 28 neutral blocks before Trust blocks")
	runner.assert_true(_count_blocked_group(trust_state, "trust") == 6, "Manhattan 2P places 6 additional Trust setup blocks")
	var trust_setup_costs = []
	for city_id in trust_state.blocked_cities.keys():
		var blocked_entry = trust_state.blocked_cities[city_id]
		if str(blocked_entry.get("block_group", "")) == "trust":
			trust_setup_costs.append(int(blocked_entry.get("block_cost", 0)))
	trust_setup_costs.sort()
	runner.assert_true(trust_setup_costs == [10, 15, 20, 25, 30, 35], "Manhattan Trust setup blocks follow 10 / 15+20 / 25+30 / 35 cost sequence")
	runner.assert_true(_structured_history_contains(trust_state, "trust_setup", "[Manhattan - Trust] Placed 6 setup houses"), "Manhattan Trust setup logs alternating sequence")

	var human_build_state = _create_match(2)
	human_build_state.phase = 4
	human_build_state.step = 1
	human_build_state.turn_order = [0, 1]
	human_build_state.active_turn_position = 0
	human_build_state.players[0].elektro = 100
	var build_city_id = ""
	for candidate_city_id in map_definition.cities.keys():
		var normalized_city_id = str(candidate_city_id)
		if MapGraph.city_build_cost(map_definition, human_build_state, 0, normalized_city_id) >= 0 and ManhattanRules.city_building_cost(map_definition, normalized_city_id) == 20:
			build_city_id = normalized_city_id
			break
	runner.assert_true(build_city_id != "", "Manhattan 2P has an open 20E building space")
	var trust_before = []
	for blocked_city_id in human_build_state.blocked_cities.keys():
		if str(human_build_state.blocked_cities[blocked_city_id].get("block_group", "")) == "trust":
			trust_before.append(str(blocked_city_id))
	var human_build_result = GameEngine.apply_action(human_build_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = build_city_id })
	runner.assert_true(bool(human_build_result.get("accepted", false)), "Manhattan 2P human builds on open space")
	runner.assert_true(int(human_build_state.trust.supply_houses) == 9, "Manhattan Trust spends 1 supply house after human connects a building space")
	var new_trust_city_id = ""
	for blocked_city_id in human_build_state.blocked_cities.keys():
		var blocked_entry = human_build_state.blocked_cities[blocked_city_id]
		if str(blocked_entry.get("block_group", "")) == "trust" and not trust_before.has(str(blocked_city_id)):
			new_trust_city_id = str(blocked_city_id)
			break
	runner.assert_true(new_trust_city_id != "", "Manhattan Trust places a house on an empty space after human builds")
	if new_trust_city_id != "":
		var response_cost = int(human_build_state.blocked_cities[new_trust_city_id].get("block_cost", 0))
		runner.assert_true(response_cost >= 20 and response_cost <= 25, "Manhattan Trust response uses same or next higher building cost")
		runner.assert_true(human_build_state.city_occupancy[new_trust_city_id] == [RechargedTrust.TRUST_OCCUPANT], "Manhattan Trust response occupies the space permanently")
	runner.assert_true(_structured_history_contains(human_build_state, "trust_block", "[Manhattan - Trust] Blocked"), "Manhattan Trust response logs blocked space message")

	var discounted_trust_state = _create_match(2)
	_prepare_phase_two_state(discounted_trust_state, [10, 20, 30, 40], [25, 35, 45, 50], [5, 6, 7, 8], 10)
	GameEngine.apply_action(discounted_trust_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 1 })
	GameEngine.apply_action(discounted_trust_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(discounted_trust_state.players[0].plants.has(10), "Manhattan 2P starting player buys discounted Plant #10 first")
	runner.assert_true(discounted_trust_state.trust.plants.size() >= 1, "Manhattan Trust immediately takes its plant after discounted first purchase")
	runner.assert_true(int(discounted_trust_state.auction.get("bought_discounted_seat", -1)) == 0, "Manhattan starting player remains bonus eligible after Trust claim")
	runner.assert_true(not discounted_trust_state.auction.bought_this_round.has(0) and not discounted_trust_state.auction.bought_this_round.has(1), "Manhattan both humans remain eligible to buy 1 plant")
	runner.assert_true(not discounted_trust_state.auction.round_passed_seats.has(1), "Manhattan second human is not treated as passed")

func _test_manhattan_textures_and_rules_ui(runner):
	var map_definition = VW.Database.get_map("manhattan")
	runner.assert_true(VW.Assets.get_map_base_texture("manhattan") != null, "Manhattan base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("manhattan") != null, "Manhattan preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("manhattan") != null, "Manhattan overlay map texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("manhattan") != null, "Manhattan region mask texture loads")
	var setup_map = SetupMapStep.new()
	runner.add_child(setup_map)
	setup_map.configure_for_ruleset("original")
	runner.assert_true(not setup_map.map_cards.has("manhattan"), "Manhattan hidden in SetupMapStep under Original ruleset")
	setup_map.configure_for_ruleset("recharged")
	runner.assert_true(setup_map.map_cards.has("manhattan"), "Manhattan shown in SetupMapStep under Recharged ruleset")
	setup_map.queue_free()
	var setup_regions = SetupRegionsStep.new()
	runner.add_child(setup_regions)
	await runner.get_tree().process_frame
	setup_regions.configure(map_definition, 3, true, "recharged")
	runner.assert_true(setup_regions.preblock_mode and str(setup_regions.auto_select_button.text) == "Auto-Block", "Manhattan setup shows pre-block mode with Auto-Block button")
	runner.assert_true(not setup_regions.is_selection_valid(), "Manhattan pre-block selection starts invalid before blocks placed")
	setup_regions.auto_select_button.pressed.emit()
	var selected_blocks = setup_regions.get_blocked_spaces()
	var selected_block_count = 0
	for color_key in selected_blocks.keys():
		selected_block_count += selected_blocks[color_key].size()
	runner.assert_true(selected_block_count == 28 and setup_regions.is_selection_valid(), "Manhattan Auto-Block fills exact 28-space quota and validates")
	var first_blocked_city = str(setup_regions.blocked_cities.keys()[0])
	setup_regions._on_map_city_clicked(first_blocked_city)
	runner.assert_true(setup_regions.blocked_cities.size() == 27 and not setup_regions.is_selection_valid(), "Manhattan interactive space toggle updates block selection")
	setup_regions.queue_free()

	var state = _create_match(3)
	var rules_view = RulesReferenceModal.create_embedded_panel(state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Permanent Step 1") >= 0 and rules_text.find("Pre-Game Space Blocking") >= 0, "Manhattan RulesReferenceModal explains permanent Step 1 and space blocking")
	runner.assert_true(rules_text.find("Discounted Plant Bonus Buy") >= 0 and rules_text.find("Transit Pathfinding") >= 0, "Manhattan RulesReferenceModal explains bonus buy and transit pathfinding")
	runner.assert_true(rules_text.find("Manhattan Deck Stage: Stage 1") >= 0 and rules_text.find("Discard pile: 0 plant") >= 0, "Manhattan RulesReferenceModal shows Stage 1 and discard pile count")
	rules_view.free()
	state.deck_depletion_count = 2
	state.plant_discard_pile = [30, 35]
	state.all_market_buyable = true
	var late_rules_view = RulesReferenceModal.create_embedded_panel(state, -1)
	var late_rules_text = str(late_rules_view._rules_label.text)
	runner.assert_true(late_rules_text.find("Stage 3") >= 0 and late_rules_text.find("Discard pile: 2 plant") >= 0, "Manhattan RulesReferenceModal shows Stage 3 and discard pile count")
	late_rules_view.free()
	runner.assert_true(str(RechargedRules.status_summary(state)).find("Manhattan Deck: Stage 3") >= 0, "Manhattan status summary reports current deck stage")

	var board_view = MapBoardView.new()
	runner.add_child(board_view)
	board_view.set_state(map_definition, state)
	var blocked_city_id = str(state.blocked_cities.keys()[0])
	var blocked_plaque = board_view._city_plaques.get(blocked_city_id, null)
	runner.assert_true(blocked_plaque != null and blocked_plaque.find_child("BlockedHouse", true, false) != null, "Manhattan MapBoardView renders neutral blocked houses")
	board_view.queue_free()

	var client_map = ClientMapView.new()
	runner.add_child(client_map)
	var public_state = {
		map_id = "manhattan",
		phase = 4,
		step = 1,
		active_seat = 0,
		active_regions = state.active_regions.duplicate(),
		city_occupancy = state.city_occupancy.duplicate(true),
		blocked_cities = state.blocked_cities.duplicate(true),
		players = state.players.duplicate(true)
	}
	var private_state = { seat_index = 0, elektro = 100, built_cities = [] }
	client_map.update_state(public_state, private_state)
	var client_blocked_plaque = client_map._city_plaques.get(blocked_city_id, null)
	runner.assert_true(client_blocked_plaque != null and client_blocked_plaque.find_child("BlockedHouse", true, false) != null, "Manhattan ClientMapView renders neutral blocked houses")
	client_map._selected_city_id = blocked_city_id
	client_map._refresh_selected_city_ui()
	runner.assert_true(str(client_map._inspect_label.text).find("Blocked (neutral house)") >= 0, "Manhattan ClientMapView inspect label reports blocked space")
	client_map.queue_free()
	await runner.get_tree().process_frame
