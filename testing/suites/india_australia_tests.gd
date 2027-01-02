extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const ResourceTrackGrid = preload("res://script/instance/ui/resource_track_grid.gd")
const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
const PlayerSummaryStrip = preload("res://script/instance/ui/player_summary_strip.gd")
const SetupRegionsStep = preload("res://script/instance/ui/setup_regions_step.gd")
const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")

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

func _create_india_match(ruleset_id = "original", seat_count = 3):
	return GameEngine.create_match({
		map_id = "india",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = _build_seats(seat_count)
	})

func _create_australia_match(ruleset_id = "original", seat_count = 3):
	return GameEngine.create_match({
		map_id = "australia",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = _build_seats(seat_count)
	})

func _structured_history_contains(state, action_type, fragment, detail_only = false):
	for entry in state.get("structured_history", []):
		if str(entry.get("action_type", "")) != str(action_type):
			continue
		var text = str(entry.get("detail", "")) if detail_only else str(entry.get("summary", "")) + " " + str(entry.get("detail", ""))
		if text.find(str(fragment)) >= 0:
			return true
	return false

func run(runner):
	_test_india_setup_and_map_data(runner)
	_test_india_step_gated_prices(runner)
	_test_india_round_robin_phase_three(runner)
	_test_india_garbage_efficiency(runner)
	_test_india_grid_outage_trigger(runner)
	_test_india_outage_penalty(runner)
	_test_india_mandatory_powering(runner)
	_test_india_final_round_outage_exception(runner)
	_test_india_ui_indicators(runner)
	_test_india_automa_round_robin(runner)
	_test_australia_setup_and_map_data(runner)
	_test_australia_uranium_mines(runner)
	_test_australia_uranium_export_sales(runner)
	_test_australia_end_game_final_sale(runner)
	_test_australia_co2_tax_shift(runner)
	_test_australia_global_connection_cap(runner)
	_test_australia_ui_indicators(runner)

func _test_india_setup_and_map_data(runner):
	var map_definition = VW.Database.get_map("india")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "India map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "India declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("india"), "India is selectable under Original")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("india"), "India is selectable under Recharged")
	runner.assert_true(map_definition.cities.has("bangalore a") and map_definition.cities.has("bangalore b"), "India map has split Bangalore cities")
	runner.assert_true(map_definition.cities.has("mumbai a") and map_definition.cities.has("mumbai b"), "India map has split Mumbai cities")
	runner.assert_true(map_definition.cities.has("delhi a") and map_definition.cities.has("delhi b"), "India map has split Delhi cities")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_india_match(ruleset_id, 3)
		var overrides = map_definition.rule_overrides
		runner.assert_true(state.map_id == "india", ruleset_id.capitalize() + " India match records map_id india")
		runner.assert_true(map_definition.start_resources == [1, 2, 2, 6], ruleset_id.capitalize() + " India start_resources is [1, 2, 2, 6]")
		runner.assert_true(ResourceMarket.max_supply_for(overrides, "uranium") == 8, ruleset_id.capitalize() + " India caps Uranium supply at 8")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " India Coal starts at 1..8 with 24 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 21 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 2, ruleset_id.capitalize() + " India Oil starts at 2..8 with 21 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 21 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 2, ruleset_id.capitalize() + " India Garbage starts at 2..8 with 21 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 7 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 6, ruleset_id.capitalize() + " India Uranium starts with 7 tokens on 6..16")
		for bin_entry in state.resource_market.uranium:
			var price = int(bin_entry.price)
			var expected_amount = 1 if price in [6, 7, 8, 10, 12, 14, 16] else 0
			if int(bin_entry.amount) != expected_amount:
				runner.assert_true(false, ruleset_id.capitalize() + " India Uranium bin " + str(price) + " amount mismatch")
		runner.assert_true(not state.actual_market.has(11) and not state.futures_market.has(11) and not state.draw_pile.has(11), ruleset_id.capitalize() + " India removes Plant #11 from market and deck")
		var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
		var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
		runner.assert_true(summary_original.find("round-robin") >= 0 and summary_original.find("grid power outage") >= 0, "India Original rules note explains round-robin and outage rules")
		runner.assert_true(summary_recharged.find("recharged") >= 0 and summary_recharged.find("plant #11") >= 0, "India Recharged rules note explains Recharged additions")
	var expected_refills = {
		"2": [[4, 1, 1, 1], [5, 2, 3, 1], [4, 2, 4, 1]],
		"3": [[4, 2, 1, 1], [5, 2, 3, 1], [4, 3, 4, 1]],
		"4": [[5, 2, 3, 1], [6, 3, 4, 2], [5, 4, 6, 1]],
		"5": [[6, 3, 4, 2], [7, 4, 5, 2], [6, 5, 7, 2]],
		"6": [[7, 4, 4, 2], [8, 5, 7, 3], [7, 6, 9, 2]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "India " + str(seat_key) + "P replenishment table matches card")

func _clear_low_price_bins(market, resource_type, minimum_price):
	for bin_entry in market.get(resource_type, []):
		if int(bin_entry.price) < int(minimum_price):
			bin_entry.amount = 0

func _test_india_step_gated_prices(runner):
	var state = _create_india_match("original", 3)
	state.phase = 3
	state.step = 1
	state.active_turn_position = 2
	state.turn_order = [0, 1, 2]
	state.phase_three_passed_seats = []
	for player in state.players:
		player.plants = [4]
		player.elektro = 200
	_clear_low_price_bins(state.resource_market, "coal", 4)
	runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, "coal", 3) == -1, "India Step 1 max price 3 blocks Coal price 4")
	runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, "coal", 5) == 4, "India Step 2 max price 5 allows Coal price 4")
	var step_one_buy = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(not step_one_buy.accepted and str(step_one_buy.get("message", "")).find("Step-locked") >= 0, "India Step 1 rejects buying a token on a space above 3")
	state.step = 2
	var step_two_buy = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(step_two_buy.accepted, "India Step 2 allows buying Coal price 4")
	runner.assert_true(GameEngine.active_seat(state) == 1, "India round-robin advances after a Step 2 purchase")
	_clear_low_price_bins(state.resource_market, "coal", 6)
	state.phase_three_passed_seats = []
	state.active_turn_position = 1
	var step_two_blocked = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(not step_two_blocked.accepted and str(step_two_blocked.get("message", "")).find("Step-locked") >= 0, "India Step 2 rejects buying a token on a space above 5")
	state.step = 3
	var step_three_buy = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(step_three_buy.accepted, "India Step 3 unlocks Coal price 6")
	var uranium_state = _create_india_match("original", 3)
	uranium_state.phase = 3
	uranium_state.step = 2
	uranium_state.active_turn_position = 0
	uranium_state.turn_order = [0, 1, 2]
	uranium_state.phase_three_passed_seats = []
	uranium_state.players[0].plants = [17]
	uranium_state.players[0].elektro = 500
	_clear_low_price_bins(uranium_state.resource_market, "uranium", 16)
	runner.assert_true(ResourceMarket.next_unit_price(uranium_state.resource_market, "uranium", 5) == -1, "India Step 2 max price 5 blocks Uranium price 16")
	runner.assert_true(ResourceMarket.next_unit_price(uranium_state.resource_market, "uranium", 16) == 16, "India Step 3 max price 16 unlocks Uranium price 16")
	var uranium_step_two = GameEngine.apply_action(uranium_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1 })
	runner.assert_true(not uranium_step_two.accepted, "India Step 2 rejects buying Uranium price 16")
	uranium_state.step = 3
	var uranium_step_three = GameEngine.apply_action(uranium_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1 })
	runner.assert_true(uranium_step_three.accepted, "India Step 3 allows buying Uranium price 16")
	var restock_state = _create_india_match("original", 3)
	for bin_entry in restock_state.resource_market.coal:
		bin_entry.amount = 0
	ResourceMarket.restock(restock_state.resource_market, "coal", 10, 0, 24)
	var coal_amounts = {}
	for bin_entry in restock_state.resource_market.coal:
		coal_amounts[int(bin_entry.price)] = int(bin_entry.amount)
	runner.assert_true(int(coal_amounts.get(8, 0)) == 3 and int(coal_amounts.get(7, 0)) == 3 and int(coal_amounts.get(6, 0)) == 3 and int(coal_amounts.get(5, 0)) == 1, "India restock fills highest locked spaces downward even in Step 1")

func _test_india_round_robin_phase_three(runner):
	var state = _create_india_match("original", 3)
	state.phase = 3
	state.step = 3
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 2
	state.phase_three_passed_seats = []
	for player in state.players:
		player.plants = [4]
		player.elektro = 200
	var first_buy = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(first_buy.accepted, "India round-robin accepts a single-token purchase")
	runner.assert_true(GameEngine.active_seat(state) == 1, "India round-robin rotates reverse order to the next seat after a purchase")
	var multi_buy = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 2 })
	runner.assert_true(not multi_buy.accepted and str(multi_buy.get("message", "")).find("1 resource token") >= 0, "India round-robin rejects multi-token purchases")
	var second_buy = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(second_buy.accepted and GameEngine.active_seat(state) == 0, "India round-robin advances to seat 0 after seat 1 buys")
	var pass_zero = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_zero.accepted and state.phase_three_passed_seats.has(0), "India passing Phase 3 records the seat in phase_three_passed_seats")
	runner.assert_true(GameEngine.active_seat(state) == 2, "India round-robin skips the passed seat and wraps to seat 2")
	var saved_position = int(state.active_turn_position)
	state.active_turn_position = 0
	var passed_buy = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1 })
	runner.assert_true(not passed_buy.accepted and str(passed_buy.get("message", "")).find("already passed") >= 0, "India passed seat cannot buy again that round")
	state.active_turn_position = saved_position
	var pass_two = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_two.accepted and GameEngine.active_seat(state) == 1, "India round-robin moves to the last unpassed seat")
	var pass_one = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_one.accepted and int(state.phase) == 4, "India Phase 3 finishes when all seats passed")
	runner.assert_true(state.phase_three_passed_seats.size() == 3, "India tracks all passed seats for the round")

func _test_india_garbage_efficiency(runner):
	var state = _create_india_match("original", 3)
	var plant_twenty_four = VW.Database.get_plant_for_state(state, 24)
	runner.assert_true(ResourceMarket.plant_storage_capacity(plant_twenty_four) == 4, "India Plant #24 storage remains 4")
	runner.assert_true(not BureaucracyRules.can_power_plant_with_tokens(plant_twenty_four, ["garbage", "garbage"], state), "India Plant #24 cannot fire with 2 Garbage")
	runner.assert_true(BureaucracyRules.can_power_plant_with_tokens(plant_twenty_four, ["garbage", "garbage", "garbage"], state), "India Plant #24 fires with 3 Garbage")
	var storage_player = {"plants": [24], "plant_resources": {"24": ["garbage", "garbage", "garbage"]}, "stored_resources": { coal = 0, oil = 0, garbage = 3, uranium = 0 }}
	runner.assert_true(ResourceMarket.can_store_resource_on_plant(storage_player, "base_game", 24, "garbage", 1, state), "India Plant #24 with 3 Garbage can store 1 more token")
	storage_player["plant_resources"]["24"].append("garbage")
	runner.assert_true(not ResourceMarket.can_store_resource_on_plant(storage_player, "base_game", 24, "garbage", 1, state), "India Plant #24 with 4 Garbage is at storage capacity")
	state.phase = 5
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].plants = [24]
	state.players[0].plant_resources = {"24": ["garbage", "garbage", "garbage"]}
	state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 3, uranium = 0 }
	state.players[0].built_cities = ["city_a", "city_b", "city_c", "city_d"]
	state.players[0].elektro = 50
	var power_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [24] })
	runner.assert_true(power_result.accepted, "India Plant #24 powers 4 cities with 3 Garbage")
	runner.assert_true(int(state.players[0].last_powered_cities) == 4, "India Plant #24 records 4 powered cities")
	runner.assert_true(_structured_history_contains(state, "power_plants", "+1 low-efficiency rule", true), "India logs the Garbage firing cost rule")

func _test_india_grid_outage_trigger(runner):
	var state = _create_india_match("original", 2)
	var map_definition = VW.Database.get_map("india")
	state.phase = 4
	state.step = 3
	state.active_regions = map_definition.regions.keys()
	state.players[0].elektro = 1000
	state.round_new_cities_built = 0
	var city_ids = []
	for raw_city_id in map_definition.cities.keys():
		city_ids.append(str(raw_city_id))
		if city_ids.size() >= 5:
			break
	for city_id in city_ids:
		var build_result = GameEngine._build_single_city_step(state, 0, city_id, map_definition)
		if not bool(build_result.get("accepted", false)):
			runner.assert_true(false, "India setup build failed for " + city_id + ": " + str(build_result.get("message", "")))
	runner.assert_true(int(state.round_new_cities_built) == 5, "India increments round_new_cities_built for every built city")
	BureaucracyRules._finalize_phase_four(state, GameEngine)
	runner.assert_true(bool(state.grid_outage_active), "India triggers Grid Power Outage above 2 x players new cities")
	runner.assert_true(_structured_history_contains(state, "grid_outage", "[India] Grid Power Outage triggered (5 new cities built > 2 * 2 players)"), "India logs the Grid Power Outage trigger")
	var safe_state = _create_india_match("original", 2)
	safe_state.phase = 4
	safe_state.step = 3
	safe_state.round_new_cities_built = 4
	BureaucracyRules._finalize_phase_four(safe_state, GameEngine)
	runner.assert_true(not bool(safe_state.grid_outage_active), "India does not trigger outage at exactly 2 x players new cities")
	runner.assert_true(not _structured_history_contains(safe_state, "grid_outage", "Grid Power Outage triggered"), "India omits outage log when threshold not exceeded")
	var reset_state = _create_india_match("original", 2)
	reset_state.phase = 3
	reset_state.active_turn_position = 0
	reset_state.round_new_cities_built = 99
	reset_state.grid_outage_active = true
	reset_state.final_round_cash_bureaucracy = true
	GameEngine._advance_turn(reset_state)
	runner.assert_true(int(reset_state.phase) == 4 and int(reset_state.round_new_cities_built) == 0, "India resets round_new_cities_built at the start of Phase 4")
	runner.assert_true(not bool(reset_state.grid_outage_active) and not bool(reset_state.final_round_cash_bureaucracy), "India clears prior-round outage flags at the start of Phase 4")

func _test_india_outage_penalty(runner):
	var state = _create_india_match("original", 2)
	state.phase = 5
	state.turn_order = [0, 1]
	state.active_turn_position = 0
	state.grid_outage_active = true
	state.players[0].plants = [13]
	state.players[0].plant_resources = {"13": []}
	state.players[0].built_cities = ["one", "two", "three", "four", "five"]
	state.players[0].elektro = 50
	var power_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [13] })
	runner.assert_true(power_result.accepted, "India Phase 5 outage power action accepted")
	runner.assert_true(int(state.players[0].elektro) == 57, "India outage penalty subtracts 3 Elektro per built city from Phase 5 payout")
	runner.assert_true(_structured_history_contains(state, "grid_outage_penalty", "[India] Grid Outage penalty: -15E (3E x 5 cities)"), "India logs the Grid Outage penalty")
	var pass_state = _create_india_match("original", 2)
	pass_state.phase = 5
	pass_state.turn_order = [0, 1]
	pass_state.active_turn_position = 0
	pass_state.grid_outage_active = true
	pass_state.players[0].plants = []
	pass_state.players[0].built_cities = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
	pass_state.players[0].elektro = 50
	var pass_result = GameEngine.apply_action(pass_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_result.accepted and int(pass_state.players[0].elektro) == 50, "India outage penalty floors Phase 5 payout at 0 Elektro")
	runner.assert_true(_structured_history_contains(pass_state, "grid_outage_penalty", "[India] Grid Outage penalty: -30E (3E x 10 cities)"), "India logs floored outage penalty")

func _test_india_mandatory_powering(runner):
	var state = _create_india_match("original", 3)
	state.phase = 5
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].plants = [5, 24]
	state.players[0].plant_resources = {
		"5": ["coal", "coal"],
		"24": ["garbage", "garbage", "garbage"]
	}
	state.players[0].stored_resources = { coal = 2, oil = 0, garbage = 3, uranium = 0 }
	state.players[0].built_cities = ["city_a", "city_b", "city_c", "city_d"]
	state.players[0].elektro = 50
	runner.assert_true(BureaucracyRules.max_powerable_cities(state.players[0], state) == 5, "India max_powerable_cities finds optimal subset of 5 cities")
	var underpowered = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [5] })
	runner.assert_true(not underpowered.accepted and str(underpowered.get("message", "")).find("Mandatory full powering") >= 0, "India rejects under-powering when resources permit more")
	var pass_rejected = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(not pass_rejected.accepted and str(pass_rejected.get("message", "")).find("Mandatory full powering") >= 0, "India rejects passing Phase 5 when powering is possible")
	var powered = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [24] })
	runner.assert_true(powered.accepted and int(state.players[0].last_powered_cities) == 4, "India accepts a maximum-powering submission")
	var passable_state = _create_india_match("original", 3)
	passable_state.phase = 5
	passable_state.turn_order = [0, 1, 2]
	passable_state.active_turn_position = 0
	passable_state.players[0].plants = [24]
	passable_state.players[0].plant_resources = {"24": []}
	passable_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	passable_state.players[0].built_cities = ["city_a", "city_b", "city_c", "city_d"]
	passable_state.players[0].elektro = 50
	var pass_allowed = GameEngine.apply_action(passable_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(pass_allowed.accepted, "India allows passing Phase 5 when max powerable cities is 0")
	var panel_state = _create_india_match("original", 3)
	panel_state.phase = 5
	panel_state.turn_order = [0, 1, 2]
	panel_state.active_turn_position = 0
	panel_state.players[0].plants = [5, 24]
	panel_state.players[0].plant_resources = {"5": [], "24": ["garbage", "garbage", "garbage"]}
	panel_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 3, uranium = 0 }
	panel_state.players[0].built_cities = ["city_a", "city_b", "city_c", "city_d"]
	panel_state.players[0].elektro = 50
	var panel = BureaucracyPanel.new()
	runner.add_child(panel)
	panel.set_state(panel_state)
	runner.assert_true(panel._selected_plants.has(24), "India BureaucracyPanel pre-selects a valid maximum-powering set")
	panel.queue_free()

func _test_india_final_round_outage_exception(runner):
	var state = _create_india_match("original", 2)
	var map_definition = VW.Database.get_map("india")
	state.phase = 4
	state.step = 2
	var built_cities = []
	for raw_city_id in map_definition.cities.keys():
		built_cities.append(str(raw_city_id))
		if built_cities.size() >= 21:
			break
	state.players[0].built_cities = built_cities
	state.players[0].city_score = 21
	state.players[0].elektro = 50
	state.round_new_cities_built = 5
	BureaucracyRules._finalize_phase_four(state, GameEngine)
	runner.assert_true(bool(state.end_game_triggered), "India final-round test triggers end game")
	runner.assert_true(bool(state.grid_outage_active), "India final-round test triggers Grid Power Outage")
	runner.assert_true(bool(state.final_round_cash_bureaucracy), "India sets final-round cash Bureaucracy exception")
	runner.assert_true(_structured_history_contains(state, "grid_outage", "[India] Final-round Grid Power Outage triggered: resolving cash Bureaucracy with penalty before final standings"), "India logs final-round outage exception")
	state.phase = 5
	state.turn_order = [0, 1]
	state.active_turn_position = 0
	state.players[0].plants = [30, 31, 32, 40]
	state.players[0].plant_resources = {
		"30": ["garbage", "garbage", "garbage", "garbage"],
		"31": ["coal", "coal", "coal"],
		"32": ["oil", "oil", "oil"],
		"40": ["oil", "oil"]
	}
	state.players[0].stored_resources = { coal = 3, oil = 5, garbage = 4, uranium = 0 }
	var power_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [30, 31, 32, 40] })
	runner.assert_true(power_result.accepted, "India final-round exception resolves a cash-paying Phase 5")
	runner.assert_true(int(state.players[0].elektro) == 137, "India final-round exception pays city income minus 3E per city penalty")
	runner.assert_true(_structured_history_contains(state, "grid_outage_penalty", "[India] Grid Outage penalty: -63E (3E x 21 cities)"), "India final-round exception logs outage penalty")
	BureaucracyRules._finalize_end_game(state, GameEngine)
	runner.assert_true(bool(state.finished) and int(state.standings[0].elektro) == 137, "India final standings use the post-penalty cash before determining the winner")

func _test_india_ui_indicators(runner):
	var state = _create_india_match("original", 3)
	state.phase = 3
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 2
	state.phase_three_passed_seats = []
	state.players[2].plants = [4]
	state.players[2].elektro = 100
	var map_definition = VW.Database.get_map("india")
	var grid = GridContainer.new()
	runner.add_child(grid)
	var bin_cells = ResourceTrackGrid.rebuild_market_grid(map_definition, grid, state, {}, func(_resource_type): pass)
	var locked_cell = bin_cells.get("coal:4", null)
	runner.assert_true(locked_cell != null and bool(locked_cell.get_meta("step_locked", false)), "India ResourceTrackGrid marks Step 1 locked Coal price 4")
	runner.assert_true(locked_cell != null and locked_cell.find_child("step_lock_label_coal_4", true, false) != null, "India ResourceTrackGrid renders a LOCKED label on Step-locked spaces")
	grid.queue_free()
	var panel = ResourceMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(map_definition, state)
	panel._on_resource_row_activated("coal")
	panel._on_resource_row_activated("coal")
	runner.assert_true(panel._pending_placements.size() == 1, "India ResourceMarketPanel limits the cart to 1 token in round-robin mode")
	runner.assert_true(str(panel._warning_text).find("Round-robin") >= 0, "India ResourceMarketPanel warns about the single-token round-robin rule")
	panel.queue_free()
	_clear_low_price_bins(state.resource_market, "coal", 4)
	var locked_panel = ResourceMarketPanel.new()
	runner.add_child(locked_panel)
	locked_panel.set_state(map_definition, state)
	runner.assert_true(not locked_panel._can_add_resource("coal"), "India ResourceMarketPanel disables a Step-locked resource")
	locked_panel._on_resource_row_activated("coal")
	runner.assert_true(str(locked_panel._warning_text).find("Step-locked") >= 0, "India ResourceMarketPanel warns that a price space is Step-locked")
	locked_panel.queue_free()
	var rules_view = RulesReferenceModal.create_embedded_panel(state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Step-Gated Resource Market Prices") >= 0 and rules_text.find("Round-Robin Single-Token Phase 3") >= 0, "India RulesReferenceModal explains Step-gated and round-robin rules")
	runner.assert_true(rules_text.find("Low-Efficiency Garbage Plants") >= 0 and rules_text.find("Mandatory Maximum Powering") >= 0 and rules_text.find("Grid Overload / Power Outage") >= 0, "India RulesReferenceModal explains Garbage, outage, and mandatory powering rules")
	rules_view.free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "india",
		ruleset = "original",
		phase = 4,
		step = 2,
		deck_id = "base_game",
		round_number = 2,
		active_seat = 0,
		turn_order = [0, 1, 2],
		active_turn_position = 0,
		actual_market = [],
		futures_market = [],
		resource_market = state.resource_market.duplicate(true),
		players = state.players.duplicate(true),
		round_new_cities_built = 7,
		grid_outage_active = false,
		action_seq = 0
	}
	var private_state = {
		seat_index = 0,
		elektro = 100,
		plants = [],
		plant_resources = {},
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		built_cities = []
	}
	dashboard.update_state(public_state, private_state)
	runner.assert_true(dashboard._outage_banner_label.visible and str(dashboard._outage_banner_label.text).find("GRID OVERLOAD WARNING") >= 0, "India ClientDashboardView shows Phase 4 grid overload warning banner")
	public_state["phase"] = 5
	public_state["grid_outage_active"] = true
	public_state["active_seat"] = 1
	dashboard.update_state(public_state, private_state)
	runner.assert_true(dashboard._outage_banner_label.visible and str(dashboard._outage_banner_label.text).find("GRID POWER OUTAGE") >= 0, "India ClientDashboardView shows Phase 5 outage banner")
	dashboard.queue_free()

func _test_india_automa_round_robin(runner):
	var state = _create_india_match("original", 3)
	state.phase = 3
	state.step = 3
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 2
	state.phase_three_passed_seats = []
	var robot_player = state.players[2]
	robot_player.control_mode = "automa_robots"
	robot_player.robot_profile = RobotsExpansion.create_default_profile(0)
	robot_player.plants = [4]
	robot_player.plant_resources = {}
	robot_player.stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	robot_player.elektro = 200
	var acted = AutomaController.take_turn_if_automa(state)
	runner.assert_true(acted, "India robot takes a Phase 3 round-robin turn")
	var total_fuel = 0
	for token in robot_player.get("plant_resources", {}).get("4", []):
		if str(token) == "coal":
			total_fuel += 1
	runner.assert_true(total_fuel == 1, "India robot buys at most 1 resource token per round-robin turn")
	runner.assert_true(GameEngine.active_seat(state) == 1 and int(state.phase) == 3, "India robot round-robin advances to the next reverse-order seat")

func _test_australia_setup_and_map_data(runner):
	var map_definition = VW.Database.get_map("australia")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Australia map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Australia declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("australia"), "Australia is selectable under Original")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("australia"), "Australia is selectable under Recharged")
	runner.assert_true(map_definition.cities.has("melbourne a") and map_definition.cities.has("melbourne b"), "Australia map has split Melbourne cities")
	runner.assert_true(map_definition.cities.has("sydney a") and map_definition.cities.has("sydney b"), "Australia map has split Sydney cities")
	runner.assert_true(bool(map_definition.rule_overrides.get("allow_non_adjacent_regions", false)), "Australia allows non-adjacent regions")
	runner.assert_true(bool(map_definition.rule_overrides.get("nuclear_plants_are_uranium_mines", false)), "Australia uses Uranium Mines")
	runner.assert_true(bool(map_definition.rule_overrides.get("step_three_co2_tax", false)), "Australia uses Step 3 CO2 Tax")
	runner.assert_true(int(map_definition.rule_overrides.get("global_connection_cost_cap", 0)) == 20, "Australia has 20 Elektro global connection cap")
	runner.assert_true(MatchSetupRules.are_regions_connected(map_definition, ["region_1", "region_4"]) and MatchSetupRules.are_regions_connected(map_definition, ["region_1", "region_4", "region_2"]), "Australia accepts non-adjacent region selections")
	var expected_region_counts = {"2": 2, "3": 3, "4": 4, "5": 5, "6": 5}
	for seat_key in expected_region_counts.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(int(count_info.get("regions", 0)) == int(expected_region_counts[seat_key]), "Australia " + str(seat_key) + "P region count is " + str(expected_region_counts[seat_key]))
	var expected_refills = {
		"2": [[3, 2, 1, -1], [4, 3, 2, -2], [3, 4, 3, -3]],
		"3": [[4, 2, 1, -1], [5, 3, 2, -2], [4, 4, 3, -3]],
		"4": [[5, 3, 2, -2], [6, 5, 3, -2], [4, 6, 4, -4]],
		"5": [[7, 3, 3, -2], [9, 5, 5, -3], [6, 6, 6, -5]],
		"6": [[7, 3, 3, -3], [10, 5, 5, -3], [7, 6, 6, -6]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Australia " + str(seat_key) + "P replenishment table matches card")
	var regions_step = SetupRegionsStep.new()
	runner.add_child(regions_step)
	regions_step.configure(map_definition, 2, false, "original")
	runner.assert_true(regions_step.required_region_count == 2, "Australia SetupRegionsStep requires 2 regions in 2P")
	regions_step._on_region_button_toggled(true, "region_1", regions_step.region_buttons["region_1"])
	regions_step._on_region_button_toggled(true, "region_4", regions_step.region_buttons["region_4"])
	runner.assert_true(regions_step.chosen_regions.has("region_1") and regions_step.chosen_regions.has("region_4") and regions_step.is_selection_valid(), "Australia SetupRegionsStep accepts non-adjacent regions")
	regions_step.queue_free()
	for ruleset_id in ["original", "recharged"]:
		var state = _create_australia_match(ruleset_id, 3)
		runner.assert_true(state.map_id == "australia", ruleset_id.capitalize() + " Australia match records map_id australia")
		runner.assert_true(map_definition.start_resources == [1, 3, 4, 0], ruleset_id.capitalize() + " Australia start_resources is [1, 3, 4, 0]")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.total_stock(state.resource_market, "garbage") == 15, ruleset_id.capitalize() + " Australia resources start with 24 Coal, 18 Oil, 15 Garbage")
		runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, "coal") == 1 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 4, ruleset_id.capitalize() + " Australia starts at Coal 1, Oil 3, Garbage 4")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 0 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == -1, ruleset_id.capitalize() + " Australia standard Uranium market is empty and unbuyable")
		for resource_type in ["coal", "oil", "garbage"]:
			var bins = state.resource_market.get(resource_type, [])
			runner.assert_true(bins.size() == 10, ruleset_id.capitalize() + " Australia " + resource_type + " has 10 price spaces")
			for bin_entry in bins:
				var price_value = int(bin_entry.get("price", 0))
				var expected_active = price_value <= 8
				if bool(bin_entry.get("active", true)) != expected_active:
					runner.assert_true(false, ruleset_id.capitalize() + " Australia " + resource_type + " space " + str(price_value) + " active flag mismatch")
		runner.assert_true(typeof(state.uranium_export_market) == TYPE_ARRAY and state.uranium_export_market.size() == 12, ruleset_id.capitalize() + " Australia initializes 12-space Uranium Export Market")
		var all_export_spaces_full = true
		for export_amount in state.uranium_export_market:
			if int(export_amount) != 1:
				all_export_spaces_full = false
		runner.assert_true(all_export_spaces_full and AustraliaRules.highest_available_export_space(state) == 0, ruleset_id.capitalize() + " Australia export market starts full with export price 0")
		runner.assert_true(state.uranium_sales_active == false and state.players[0].uranium_mines == [], ruleset_id.capitalize() + " Australia initializes sales flag and empty uranium_mines")
		runner.assert_true(not state.actual_market.has(17) and not state.futures_market.has(17) and not state.draw_pile.has(17), ruleset_id.capitalize() + " Australia removes Plant #17 from market and deck")
		var summary_text = map_definition.get_rules_summary_for_ruleset(ruleset_id).to_lower()
		runner.assert_true(summary_text.find("non-adjacent") >= 0 and summary_text.find("uranium") >= 0 and summary_text.find("co2") >= 0 and summary_text.find("20 elektro") >= 0, ruleset_id.capitalize() + " Australia rules note summarizes map rules")

func _test_australia_uranium_mines(runner):
	var state = _create_australia_match("original", 3)
	state.phase = 2
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].plants = [5, 13, 20]
	state.players[0].elektro = 500
	state.players[0].uranium_mines = []
	state.actual_market = [34, 28]
	state.auction.active = true
	state.auction.plant_number = 34
	state.auction.current_bid = 34
	state.auction.high_bidder_seat = 0
	state.auction["current_bidder_seat"] = 0
	state.auction["auctioneer_seat"] = 0
	AuctionRules._complete_auction(state, GameEngine)
	runner.assert_true(state.players[0].uranium_mines.has(34), "Australia buying Nuclear plant #34 records it as a Uranium Mine")
	runner.assert_true(AustraliaRules.regular_plant_numbers(state.players[0], state).size() == 3, "Australia Uranium Mine does not count toward max_plants")
	runner.assert_true(not bool(state.pending_plant_replacement.get("active", false)), "Australia buying a Uranium Mine never triggers plant replacement")
	runner.assert_true(int(state.players[0].elektro) == 466, "Australia Uranium Mine costs its bid")
	runner.assert_true(GameEngine._highest_plant(state.players[0]) == 34, "Australia highest plant includes Uranium Mine for Phase 1 tiebreakers")
	runner.assert_true(_structured_history_contains(state, "auction_won", "[Australia] Acquired Uranium Mine #34 (does not count toward plant limit)", true), "Australia logs Uranium Mine purchase on auction win")
	runner.assert_true(state.players[0].get("plant_resources", {}).get("34", []) == [], "Australia Uranium Mine stores 0 fuel")
	var mine_definition = VW.Database.get_plant_for_state(state, 34)
	runner.assert_true(ResourceMarket.plant_storage_capacity(mine_definition, state) == 0, "Australia Uranium Mine fuel capacity is 0")
	runner.assert_true(not ResourceMarket.can_store_resource_on_plant(state.players[0], state.deck_id, 34, "uranium", 1, state), "Australia cannot store fuel on Uranium Mine")
	runner.assert_true(not BureaucracyRules.can_power_plant_with_tokens(mine_definition, [], state), "Australia Uranium Mine cannot be powered and supplies 0 cities")
	var preview = BureaucracyRules.preview_power_plants(state, 0, [34], {})
	runner.assert_true(int(preview.get("powered_cities_raw", 0)) == 0, "Australia Uranium Mine preview generates 0 electricity")
	state.auction.active = true
	state.auction.plant_number = 28
	state.auction.current_bid = 28
	state.auction.high_bidder_seat = 0
	state.auction["current_bidder_seat"] = 0
	state.auction["auctioneer_seat"] = 0
	state.actual_market = [28]
	AuctionRules._complete_auction(state, GameEngine)
	runner.assert_true(state.players[0].uranium_mines.has(28) and state.players[0].uranium_mines.has(34), "Australia allows unlimited Uranium Mine ownership")
	runner.assert_true(AustraliaRules.regular_plant_numbers(state.players[0], state).size() == 3, "Australia owning two Uranium Mines keeps regular plant count at max_plants")
	var robot_state = _create_australia_match("original", 3)
	robot_state.actual_market = [34]
	var robot_player = robot_state.players[2]
	robot_player.control_mode = "automa_robots"
	robot_player.robot_profile = RobotsExpansion.create_default_profile(0)
	runner.assert_true(not RobotsExpansion.filter_auction_candidates(robot_state, robot_player).has(34), "Australia Robots skip Uranium Mines in auction candidates")
	runner.assert_true(not bool(AuctionRules.can_player_buy_plant(robot_state, 2, 34).get("allowed", true)), "Australia Robots cannot buy Uranium Mines")

func _test_australia_uranium_export_sales(runner):
	var state = _create_australia_match("original", 2)
	state.phase = 5
	state.step = 1
	state.round_number = 1
	state.turn_order = [0, 1]
	state.active_turn_position = 1
	state.players[0].elektro = 0
	state.players[1].elektro = 0
	state.players[0].built_cities = []
	state.players[1].built_cities = []
	state.players[0].plants = []
	state.players[1].plants = []
	state.players[0].uranium_mines = [11, 23]
	state.players[1].uranium_mines = [28]
	state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0]
	state.uranium_sales_active = false
	state.uranium_sales_pending_seats = []
	state.uranium_sales_completed_round = 0
	state.uranium_foreign_demand_round = 0
	var power_result = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	runner.assert_true(power_result.accepted, "Australia Phase 5 powering completes before sales")
	runner.assert_true(bool(state.uranium_sales_active), "Australia starts Uranium Sales sub-phase after city powering")
	runner.assert_true(AustraliaRules.uranium_sales_pending_seats(state) == [1, 0], "Australia Uranium Sales iterate mine owners in reverse turn order")
	var baseline_one = int(state.players[1].elektro)
	var baseline_zero = int(state.players[0].elektro)
	var first_sale = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_SELL_URANIUM, { sell = true })
	runner.assert_true(first_sale.accepted, "Australia accepts first reverse-order Uranium sale")
	runner.assert_true(int(state.players[1].elektro) == baseline_one + 48, "Australia first seller pays units x highest available export space (4 x 12 = 48)")
	runner.assert_true(AustraliaRules.export_market_space_amount(state, 12) == 1 and AustraliaRules.export_market_space_amount(state, 11) == 0, "Australia seller places 1 token per mine on highest available export space")
	runner.assert_true(_structured_history_contains(state, "sell_uranium", "[Australia] Sold 4 Uranium units at 12E/unit = +48E (placed 1 token(s) on Uranium export track)"), "Australia logs Uranium sale payout")
	var second_sale = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELL_URANIUM, { sell = true })
	runner.assert_true(second_sale.accepted, "Australia accepts second reverse-order Uranium sale")
	runner.assert_true(int(state.players[0].elektro) == baseline_zero + 55, "Australia second seller uses lowered export price (5 x 11 = 55)")
	runner.assert_true(AustraliaRules.export_market_space_amount(state, 11) == 1 and AustraliaRules.export_market_space_amount(state, 10) == 1 and AustraliaRules.export_market_space_amount(state, 12) == 1, "Australia seller places 1 token per owned mine (not per unit produced)")
	runner.assert_true(not bool(state.uranium_sales_active), "Australia ends Uranium Sales sub-phase after all mine owners act")
	runner.assert_true(int(state.round_number) == 2 and int(state.phase) == 2, "Australia finishes Phase 5 into next round after sales")
	runner.assert_true(AustraliaRules.export_market_space_amount(state, 1) == 0, "Australia foreign demand removes tokens from cheapest occupied export spaces")
	runner.assert_true(_structured_history_contains(state, "foreign_uranium_demand", "[Australia] Foreign Uranium demand removed 1 token(s) from cheapest export spaces"), "Australia logs foreign Uranium demand removal")
	var full_state = _create_australia_match("original", 2)
	full_state.phase = 5
	full_state.turn_order = [0, 1]
	full_state.active_turn_position = 0
	full_state.players[0].elektro = 0
	full_state.players[0].built_cities = []
	full_state.players[0].plants = []
	full_state.players[0].uranium_mines = [28]
	full_state.uranium_sales_active = true
	full_state.uranium_sales_pending_seats = [0]
	full_state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	var full_sale = GameEngine.apply_action(full_state, 0, NetworkProtocol.ACTION_SELL_URANIUM, { sell = true })
	runner.assert_true(full_sale.accepted and int(full_state.players[0].elektro) == 0, "Australia full export market sells at 0E without out-of-bounds placement")
	runner.assert_true(_structured_history_contains(full_state, "sell_uranium", "at 0E/unit = +0E (placed 0 token(s) on Uranium export track)"), "Australia full export market logs 0 placements cleanly")
	var hold_state = _create_australia_match("original", 2)
	hold_state.phase = 5
	hold_state.turn_order = [0, 1]
	hold_state.active_turn_position = 0
	hold_state.players[0].elektro = 50
	hold_state.players[0].built_cities = []
	hold_state.players[0].plants = []
	hold_state.players[0].uranium_mines = [28]
	hold_state.uranium_sales_active = true
	hold_state.uranium_sales_pending_seats = [0]
	hold_state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0]
	var hold_result = GameEngine.apply_action(hold_state, 0, NetworkProtocol.ACTION_SELL_URANIUM, { sell = false })
	runner.assert_true(hold_result.accepted and int(hold_state.players[0].elektro) == 50, "Australia player may Hold Uranium without payout")
	runner.assert_true(AustraliaRules.export_market_space_amount(hold_state, 12) == 0, "Australia holding Uranium places no export tokens")

func _test_australia_end_game_final_sale(runner):
	var state = _create_australia_match("original", 2)
	state.phase = 5
	state.step = 1
	state.round_number = 1
	state.end_game_triggered = true
	state.turn_order = [0, 1]
	state.active_turn_position = 0
	state.players[0].elektro = 0
	state.players[1].elektro = 0
	state.players[0].built_cities = []
	state.players[1].built_cities = []
	state.players[0].plants = []
	state.players[1].plants = []
	state.players[0].uranium_mines = [11]
	state.players[1].uranium_mines = []
	state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0]
	state.uranium_sales_active = false
	state.uranium_sales_pending_seats = []
	state.uranium_sales_completed_round = 0
	state.uranium_foreign_demand_round = 0
	runner.assert_true(GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] }).accepted, "Australia end-game first seat powers cities for no cash")
	runner.assert_true(int(state.phase) == 5 and not bool(state.uranium_sales_active), "Australia end-game waits for all city powering before final sale")
	runner.assert_true(GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] }).accepted, "Australia end-game last seat completes city powering")
	runner.assert_true(bool(state.uranium_sales_active) and GameEngine.active_seat(state) == 0, "Australia end-game starts one final Uranium sale in reverse order")
	runner.assert_true(GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELL_URANIUM, { sell = true }).accepted, "Australia end-game final Uranium sale accepts Sell")
	runner.assert_true(bool(state.finished), "Australia end-game finalizes after final Uranium sale")
	runner.assert_true(int(state.players[0].elektro) == 24, "Australia end-game final sale adds Elektro to final tiebreaker money")
	runner.assert_true(int(state.standings[0].elektro) == 24, "Australia final standings use post-sale Elektro")
	runner.assert_true(_structured_history_contains(state, "sell_uranium", "[Australia] Sold 2 Uranium units at 12E/unit = +24E (placed 1 token(s) on Uranium export track)"), "Australia logs end-game final Uranium sale")
	var auto_state = _create_australia_match("original", 2)
	auto_state.phase = 5
	auto_state.step = 1
	auto_state.round_number = 1
	auto_state.end_game_triggered = true
	auto_state.players[0].elektro = 0
	auto_state.players[1].elektro = 0
	auto_state.players[0].uranium_mines = [11]
	auto_state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0]
	BureaucracyRules._finalize_end_game(auto_state, GameEngine)
	runner.assert_true(int(auto_state.players[0].elektro) == 24 and int(auto_state.standings[0].elektro) == 24, "Australia direct end-game finalization resolves final Uranium sale before standings (elektro=" + str(auto_state.players[0].elektro) + " standings=" + str(auto_state.standings) + ")")

func _test_australia_co2_tax_shift(runner):
	var state = _create_australia_match("original", 3)
	state.step = 1
	state.step_three_pending = true
	for resource_type in ["coal", "oil", "garbage"]:
		for bin_entry in state.resource_market.get(resource_type, []):
			var price_value = int(bin_entry.get("price", 0))
			if price_value <= 8:
				bin_entry["active"] = true
			if price_value == 1 or price_value == 2:
				bin_entry["amount"] = 3
			elif price_value >= 9:
				bin_entry["amount"] = 0
				bin_entry["active"] = false
	var finalized = PlantMarket.finalize_step_three_if_pending(state, GameEngine)
	runner.assert_true(finalized and int(state.step) == 3 and bool(state.co2_tax_activated), "Australia activates deferred Step 3 CO2 Tax")
	for resource_type in ["coal", "oil", "garbage"]:
		var bins_by_price = {}
		for bin_entry in state.resource_market.get(resource_type, []):
			bins_by_price[int(bin_entry.get("price", 0))] = bin_entry
		runner.assert_true(not bool(bins_by_price[1].get("active", true)) and not bool(bins_by_price[2].get("active", true)), "Australia CO2 Tax disables " + resource_type + " spaces 1-2")
		runner.assert_true(int(bins_by_price[1].get("amount", 0)) == 0 and int(bins_by_price[2].get("amount", 0)) == 0, "Australia CO2 Tax clears " + resource_type + " spaces 1-2")
		runner.assert_true(bool(bins_by_price[9].get("active", false)) and bool(bins_by_price[10].get("active", false)), "Australia CO2 Tax enables " + resource_type + " spaces 9-10")
		runner.assert_true(int(bins_by_price[9].get("amount", 0)) == 3 and int(bins_by_price[10].get("amount", 0)) == 3, "Australia CO2 Tax shifts 6 cheapest " + resource_type + " tokens onto spaces 9-10")
	runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, "coal") == 3, "Australia CO2 Tax buying skips disabled spaces 1-2")
	runner.assert_true(_structured_history_contains(state, "co2_tax", "[Australia] Step 3 CO2 Tax: disabled spaces 1-2, unlocked spaces 9-10, shifted cheapest tokens"), "Australia logs Step 3 CO2 Tax shift")
	var immediate_state = _create_australia_match("original", 3)
	immediate_state.phase = 5
	immediate_state.draw_pile = [0, 5, 6]
	immediate_state.actual_market = [3, 4, 7, 8]
	immediate_state.futures_market = [9, 10, 11, 12]
	PlantMarket.draw_replacement(immediate_state, 0, GameEngine)
	runner.assert_true(int(immediate_state.step) == 3 and bool(immediate_state.co2_tax_activated), "Australia activates immediate Step 3 CO2 Tax when Step 3 card is drawn")
	var grid = GridContainer.new()
	runner.add_child(grid)
	var locked_cells = ResourceTrackGrid.rebuild_market_grid(VW.Database.get_map("australia"), grid, _create_australia_match("original", 3), {}, func(_resource_type): pass)
	runner.assert_true(locked_cells.has("coal:10") and not locked_cells.has("coal:16"), "Australia ResourceTrackGrid renders 10-space CO2 tax resource track")
	runner.assert_true(bool(locked_cells["coal:10"].get_meta("co2_tax_locked", false)) and bool(locked_cells["coal:10"].get_meta("step_locked", false)), "Australia ResourceTrackGrid marks spaces 9-10 locked in Steps 1-2")
	runner.assert_true(locked_cells["coal:10"].find_child("co2_tax_lock_label_coal_10", true, false) != null, "Australia ResourceTrackGrid renders lock label on space 10")
	grid.queue_free()
	var grid_step_three = GridContainer.new()
	runner.add_child(grid_step_three)
	var disabled_state = _create_australia_match("original", 3)
	disabled_state.step = 3
	var disabled_cells = ResourceTrackGrid.rebuild_market_grid(VW.Database.get_map("australia"), grid_step_three, disabled_state, {}, func(_resource_type): pass)
	runner.assert_true(bool(disabled_cells["coal:1"].get_meta("co2_tax_disabled", false)) and bool(disabled_cells["coal:1"].get_meta("disabled", false)), "Australia ResourceTrackGrid marks spaces 1-2 disabled in Step 3")
	runner.assert_true(disabled_cells["coal:1"].find_child("co2_tax_disabled_label_coal_1", true, false) != null, "Australia ResourceTrackGrid renders disabled label on space 1 in Step 3")
	runner.assert_true(not bool(disabled_cells["coal:10"].get_meta("disabled", true)), "Australia ResourceTrackGrid enables spaces 9-10 in Step 3")
	grid_step_three.queue_free()
	var export_grid = GridContainer.new()
	runner.add_child(export_grid)
	var export_state = _create_australia_match("original", 3)
	export_state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0]
	var export_cells = ResourceTrackGrid.rebuild_uranium_export_grid(export_state, export_grid)
	runner.assert_true(export_cells.size() == 12 and bool(export_cells[12].get_meta("current_export_price", false)), "Australia ResourceTrackGrid renders 12-space Uranium Export Market with current export price")
	export_grid.queue_free()

func _test_australia_global_connection_cap(runner):
	var state = _create_australia_match("original", 3)
	var map_definition = VW.Database.get_map("australia")
	state.phase = 4
	state.step = 1
	state.active_regions = map_definition.regions.keys()
	state.players[0].elektro = 200
	state.players[0].built_cities = ["hobart"]
	state.players[0].city_score = 1
	var capped_path = MapGraph.shortest_connection_path(map_definition, ["hobart"], "darwin", state.active_regions)
	runner.assert_true(int(capped_path.cost) == 20 and bool(capped_path.get("used_global_cap", false)), "Australia shortest path caps connection cost at 20 Elektro")
	runner.assert_true(MapGraph.city_build_cost(map_definition, state, 0, "darwin") == 30, "Australia city cost uses capped 20E connection plus slot cost")
	var near_path = MapGraph.shortest_connection_path(map_definition, ["hobart"], "launceston", state.active_regions)
	runner.assert_true(int(near_path.cost) == 5 and not bool(near_path.get("used_global_cap", false)), "Australia printed paths under 20E stay uncapped")
	var staged_cart = MapGraph.calculate_staged_cart(map_definition, state, 0, ["hobart"], ["darwin"])
	runner.assert_true(bool(staged_cart.valid) and int(staged_cart.total_cost) == 30 and int(staged_cart.items[0].connection_cost) == 20, "Australia staged cart caps connection cost at 20 Elektro")
	var build_result = GameEngine._build_single_city_step(state, 0, "darwin", map_definition)
	runner.assert_true(bool(build_result.get("accepted", false)) and int(state.players[0].elektro) == 170, "Australia building to any active-region city pays capped 20E connection + slot")
	runner.assert_true(str(build_result.get("detail", "")).find("[Australia] Used 20E global connection cap to reach Darwin") >= 0, "Australia build detail explains 20E global connection cap")
	runner.assert_true(_structured_history_contains(state, "global_connection_cap", "[Australia] Used 20E global connection cap to reach Darwin"), "Australia logs global connection cap usage")
	var robot_state = _create_australia_match("original", 3)
	robot_state.phase = 4
	robot_state.step = 1
	robot_state.active_regions = map_definition.regions.keys()
	var robot_player = robot_state.players[2]
	robot_player.control_mode = "automa_robots"
	robot_player.robot_profile = RobotsExpansion.create_default_profile(0)
	robot_player.built_cities = ["hobart"]
	robot_player.elektro = 200
	runner.assert_true(RobotsExpansion._city_cost_for_robot(map_definition, robot_state, robot_player, "darwin") == 30, "Australia Robot city cost uses 20E global connection cap")

func _test_australia_ui_indicators(runner):
	var map_definition = VW.Database.get_map("australia")
	var state = _create_australia_match("original", 3)
	state.phase = 5
	state.step = 1
	state.players[0].uranium_mines = [11, 23]
	state.uranium_export_market = [1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0]
	state.uranium_sales_active = true
	state.uranium_sales_pending_seats = [0]
	var market_state = _create_australia_match("original", 3)
	market_state.phase = 3
	var market_panel = ResourceMarketPanel.new()
	runner.add_child(market_panel)
	market_panel.set_state(map_definition, market_state)
	runner.assert_true(market_panel._uranium_export_label.visible and str(market_panel._uranium_export_label.text).find("Uranium Export Market") >= 0 and str(market_panel._uranium_export_label.text).find("Export Price") >= 0, "Australia ResourceMarketPanel renders Uranium Export Market and current price")
	runner.assert_true(market_panel._uranium_export_grid.get_child_count() == 12, "Australia ResourceMarketPanel renders 12-space export track")
	runner.assert_true(not market_panel._can_add_resource("uranium"), "Australia ResourceMarketPanel disables standard Uranium buying")
	market_panel.queue_free()
	var bureaucracy_panel = BureaucracyPanel.new()
	runner.add_child(bureaucracy_panel)
	bureaucracy_panel.set_state(state)
	runner.assert_true(bureaucracy_panel._uranium_sales_panel.visible, "Australia BureaucracyPanel shows Uranium Sales prompt during sub-phase")
	runner.assert_true(str(bureaucracy_panel._uranium_sales_label.text).find("Uranium Sales") >= 0 and str(bureaucracy_panel._uranium_sales_label.text).find("5 units") >= 0, "Australia BureaucracyPanel shows mines, units, and export price")
	runner.assert_true(not bureaucracy_panel._sell_uranium_button.disabled and not bureaucracy_panel._hold_uranium_button.disabled, "Australia BureaucracyPanel enables Sell and Hold Uranium buttons")
	var captured_payloads = []
	bureaucracy_panel.sell_uranium_requested.connect(func(payload): captured_payloads.append(payload))
	bureaucracy_panel._sell_uranium_button.pressed.emit()
	bureaucracy_panel._hold_uranium_button.pressed.emit()
	runner.assert_true(captured_payloads.size() == 2 and bool(captured_payloads[0].sell) and not bool(captured_payloads[1].sell), "Australia BureaucracyPanel Sell and Hold buttons emit sell_uranium payloads")
	bureaucracy_panel.queue_free()
	var summary = PlayerSummaryStrip.new()
	runner.add_child(summary)
	summary.set_state(state)
	var mine_labels = summary.find_children("uranium_mines_label", "Label", true, false)
	var found_mine_text = false
	for mine_label_node in mine_labels:
		if str(mine_label_node.text).find("#11") >= 0 and str(mine_label_node.text).find("#23") >= 0:
			found_mine_text = true
	runner.assert_true(found_mine_text, "Australia PlayerSummaryStrip renders owned Uranium Mines badge/list")
	summary.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "australia",
		ruleset = "original",
		phase = 5,
		step = 1,
		deck_id = "base_game",
		round_number = 1,
		active_seat = 0,
		turn_order = [0, 1, 2],
		active_turn_position = 0,
		actual_market = [],
		futures_market = [],
		resource_market = state.resource_market.duplicate(true),
		uranium_export_market = state.uranium_export_market.duplicate(),
		uranium_sales_active = true,
		uranium_sales_pending_seats = [0],
		players = state.players.duplicate(true),
		action_seq = 0
	}
	var private_state = {
		seat_index = 0,
		elektro = 100,
		plants = [11, 23],
		plant_resources = {},
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		uranium_mines = [11, 23],
		built_cities = []
	}
	dashboard.update_state(public_state, private_state)
	runner.assert_true(dashboard._uranium_export_label.visible and str(dashboard._uranium_export_label.text).find("Uranium Export Market") >= 0 and str(dashboard._uranium_export_label.text).find("12E") >= 0, "Australia ClientDashboardView renders export market and export price")
	runner.assert_true(dashboard._uranium_mines_label.visible and str(dashboard._uranium_mines_label.text).find("Uranium Mines") >= 0 and str(dashboard._uranium_mines_label.text).find("#11") >= 0, "Australia ClientDashboardView renders owned Uranium Mines")
	runner.assert_true(dashboard._sell_uranium_button != null and dashboard._hold_uranium_button != null, "Australia ClientDashboardView renders Sell and Hold Uranium prompt")
	var dashboard_actions = []
	dashboard.action_requested.connect(func(action_name, parameters): dashboard_actions.append({ action_name = action_name, parameters = parameters }))
	dashboard._sell_uranium_button.pressed.emit()
	runner.assert_true(dashboard_actions.size() == 1 and str(dashboard_actions[0].action_name) == "sell_uranium" and bool(dashboard_actions[0].parameters.sell), "Australia ClientDashboardView Sell button emits sell_uranium action")
	dashboard.queue_free()
	var rules_view = RulesReferenceModal.create_embedded_panel(state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Non-Adjacent Region Selection") >= 0 and rules_text.find("Uranium Mines") >= 0 and rules_text.find("Uranium Export Market") >= 0, "Australia RulesReferenceModal explains non-adjacent regions, mines, and export market")
	runner.assert_true(rules_text.find("Step 3 CO2 Tax") >= 0 and rules_text.find("Global Connection Cap") >= 0, "Australia RulesReferenceModal explains CO2 tax and 20E connection cap")
	rules_view.free()
