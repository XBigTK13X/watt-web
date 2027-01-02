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
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")
const ActionLogModal = preload("res://script/instance/ui/action_log_modal.gd")
const SetupMapStep = preload("res://script/instance/ui/setup_map_step.gd")
const SetupRegionsStep = preload("res://script/instance/ui/setup_regions_step.gd")
const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
const ResourceTrackGrid = preload("res://script/instance/ui/resource_track_grid.gd")
const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
const MapDefinition = preload("res://script/instance/data/map_definition.gd")
const MapRulesSummaryBuilder = preload("res://script/instance/rules/map_rules_summary_builder.gd")
const MiddleEastRules = preload("res://script/instance/rules/middle_east_rules.gd")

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

func _create_match(map_id, ruleset_id, deck_id, seat_count):
	return GameEngine.create_match({
		map_id = map_id,
		ruleset = ruleset_id,
		deck_id = deck_id,
		preserve_initial_order = true,
		seats = _build_seats(seat_count)
	})

func _tree_contains_text(node, fragment):
	if node is Label and str(node.text).find(str(fragment)) >= 0:
		return true
	if node is Button and str(node.text).find(str(fragment)) >= 0:
		return true
	for child in node.get_children():
		if _tree_contains_text(child, fragment):
			return true
	return false

func _create_south_africa_match(ruleset_id, seat_count = 3):
	return GameEngine.create_match({
		map_id = "south_africa",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = ["region_1", "region_2", "region_3", "region_4", "region_5"],
		seats = _build_seats(seat_count)
	})

func _assert_south_africa_starting_market(runner, ruleset_id):
	var state = _create_south_africa_match(ruleset_id, 3)
	runner.assert_true(str(state.map_id) == "south_africa", ruleset_id.capitalize() + " South Africa match records map_id south_africa")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " South Africa Coal starts at 1..8 with 24 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 15 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 4, ruleset_id.capitalize() + " South Africa Oil starts at 4..8 with 15 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 12 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 5, ruleset_id.capitalize() + " South Africa Garbage starts at 5..8 with 12 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 3 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 12, ruleset_id.capitalize() + " South Africa Uranium starts at 12..16 with 3 tokens")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 1, 8), ruleset_id.capitalize() + " South Africa Coal bins fill 1..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 4, 8), ruleset_id.capitalize() + " South Africa Oil bins fill 4..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 5, 8), ruleset_id.capitalize() + " South Africa Garbage bins fill 5..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 12, 16), ruleset_id.capitalize() + " South Africa Uranium bins fill 12..16")
	runner.assert_true(ResourceMarket.max_supply_for(VW.Database.get_map("south_africa").rule_overrides, "garbage") == 21 and ResourceMarket.max_supply_for(VW.Database.get_map("south_africa").rule_overrides, "uranium") == 11, ruleset_id.capitalize() + " South Africa resource pools cap Garbage at 21 and Uranium at 11")
	var visible_cards = state.actual_market + state.futures_market + state.draw_pile
	runner.assert_true(not visible_cards.has(7), ruleset_id.capitalize() + " South Africa setup removes Plant #07 from market and draw pile")
	runner.assert_true(_structured_history_contains(state, "map_setup", "Plant #07 removed from the game"), ruleset_id.capitalize() + " South Africa setup log records Plant #07 removal")

func _test_south_africa_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("south_africa")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "South Africa map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "South Africa map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("south_africa"), "South Africa is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("south_africa"), "South Africa is selectable under Recharged ruleset")
	runner.assert_true(int(map_definition.star_rating) == 3, "South Africa declares 3-star rating")
	runner.assert_true(map_definition.regions.size() == 5, "South Africa graph has 5 regions")
	for region_id in ["region_1", "region_2", "region_3", "region_4", "region_5"]:
		var configured_name = str(map_definition.regions.get(region_id, {}).get("display_name", "")).strip_edges()
		runner.assert_true(configured_name != "" and configured_name != "Region " + region_id.substr(7), "South Africa labels " + region_id + " with a geographic display_name")
	runner.assert_true(VW.Assets.get_map_base_texture("south_africa") != null, "South Africa base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("south_africa") != null, "South Africa preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("south_africa") != null, "South Africa overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("south_africa") != null, "South Africa region mask texture loads")
	_assert_south_africa_starting_market(runner, "original")
	_assert_south_africa_starting_market(runner, "recharged")
	var overrides = map_definition.rule_overrides
	runner.assert_true(overrides.get("remove_plants", []) == [7], "South Africa rule overrides remove Plant #07")
	runner.assert_true(bool(overrides.get("coal_storage_enabled", false)), "South Africa rule overrides enable Coal Storage Space")
	runner.assert_true(overrides.get("international_flag_cities", []) == ["zimbabwe", "mozambique", "botswana", "namibia", "eswatini", "lesotho"], "South Africa rule overrides list the six international flag cities")
	var twin_pairs = [["cape town a", "cape town b"], ["durban a", "durban b"], ["johannesburg a", "johannesburg b"], ["pretoria a", "pretoria b"]]
	for pair in twin_pairs:
		var found_zero_cost = false
		for neighbor_entry in map_definition.adjacency.get(str(pair[0]), []):
			if str(neighbor_entry.target) == str(pair[1]) and int(neighbor_entry.cost) == 0:
				found_zero_cost = true
		runner.assert_true(found_zero_cost, "South Africa twin metropolis " + str(pair[0]) + " links to " + str(pair[1]) + " at 0 Elektro")
	var flag_city_ids = ["zimbabwe", "mozambique", "botswana", "namibia", "eswatini", "lesotho"]
	for flag_city_id in flag_city_ids:
		var flag_city = map_definition.cities.get(flag_city_id, {})
		runner.assert_true(MapGraph.is_international_flag_city(map_definition, flag_city_id), "South Africa marks " + flag_city_id + " as an international flag city")
		runner.assert_true(flag_city.get("slot_costs", []) == [0] and flag_city.get("slot_min_steps", []) == [1] and int(flag_city.get("max_connections", 0)) == 1, "South Africa flag " + flag_city_id + " has one 0 Elektro slot available from Step 1")
		var has_thirty_edge = false
		for neighbor_entry in map_definition.adjacency.get(flag_city_id, []):
			if int(neighbor_entry.cost) == 30:
				has_thirty_edge = true
		runner.assert_true(has_thirty_edge, "South Africa flag " + flag_city_id + " connects by a 30 Elektro edge")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	for summary_text in [summary_original, summary_recharged]:
		runner.assert_true(summary_text.find("#07") >= 0 and summary_text.find("8 elektro") >= 0 and summary_text.find("30 elektro") >= 0 and summary_text.find("coal storage") >= 0 and summary_text.find("supply table") >= 0, "South Africa rules summary explains #07 removal, Coal Storage, flags, and supply table")
		runner.assert_true(summary_text.find("trust") < 0, "South Africa rules summary omits Trust mode notes")
	for ruleset_id in ["original", "recharged"]:
		var sections = MapRulesSummaryBuilder.build_sections(map_definition, ruleset_id)
		var ordered_text = ""
		for section_entry in sections:
			for item_text in section_entry.items:
				ordered_text += str(item_text) + "\n"
		var removed_index = ordered_text.find("#07")
		var starting_index = ordered_text.find("Starting market: Coal 1..8, Oil 4..8, Garbage 5..8, Uranium 12..16")
		var storage_index = ordered_text.find("Coal Storage Space")
		var twin_index = ordered_text.find("4 twin metropolises")
		var flags_index = ordered_text.find("6 international flags")
		runner.assert_true(removed_index >= 0 and starting_index >= 0 and storage_index >= 0 and twin_index >= 0 and flags_index >= 0, ruleset_id.capitalize() + " South Africa canonical summary includes #07 removal, starting market, Coal Storage, twin metropolises, and international flags")
		runner.assert_true(removed_index < starting_index and starting_index < storage_index and storage_index < twin_index and twin_index < flags_index, ruleset_id.capitalize() + " South Africa canonical summary keeps rules in canonical order")
		var ordered_lower = ordered_text.to_lower()
		runner.assert_true(ordered_lower.find("trust") < 0 and ordered_lower.find("original") < 0 and ordered_lower.find("recharged") < 0, ruleset_id.capitalize() + " South Africa canonical summary omits Trust and ruleset cross-talk")
	var original_state = _create_south_africa_match("original", 3)
	var original_modal = RulesReferenceModal.create_embedded_panel(original_state, -1)
	var original_modal_text = str(original_modal._rules_label.text)
	runner.assert_true(original_modal_text.find("#07") >= 0 and original_modal_text.find("Starting market") >= 0 and original_modal_text.find("Coal Storage Space") >= 0 and original_modal_text.find("4 twin metropolises") >= 0 and original_modal_text.find("6 international flags") >= 0, "South Africa Original RulesReferenceModal renders map-specific rules")
	runner.assert_true(original_modal_text.find("8 Elektro") >= 0 and original_modal_text.find("30 Elektro") >= 0 and original_modal_text.find("Zimbabwe") >= 0 and original_modal_text.find("Cape Town") >= 0, "South Africa Original RulesReferenceModal explains Coal Storage, flags, and twin metropolises")
	runner.assert_true(original_modal_text.find("USA") < 0 and original_modal_text.find("Recharged Rules") < 0 and original_modal_text.find("Against the Trust") < 0 and original_modal_text.find("Trust") < 0, "South Africa Original RulesReferenceModal omits USA, Recharged, and Trust cross-talk")
	original_modal.free()
	var recharged_state = _create_south_africa_match("recharged", 3)
	var recharged_modal = RulesReferenceModal.create_embedded_panel(recharged_state, -1)
	var recharged_modal_text = str(recharged_modal._rules_label.text)
	runner.assert_true(recharged_modal_text.find("#07") >= 0 and recharged_modal_text.find("Starting market") >= 0 and recharged_modal_text.find("Coal Storage Space") >= 0 and recharged_modal_text.find("4 twin metropolises") >= 0 and recharged_modal_text.find("6 international flags") >= 0, "South Africa Recharged RulesReferenceModal renders map-specific rules")
	runner.assert_true(recharged_modal_text.find("8 Elektro") >= 0 and recharged_modal_text.find("30 Elektro") >= 0 and recharged_modal_text.find("Zimbabwe") >= 0 and recharged_modal_text.find("Cape Town") >= 0, "South Africa Recharged RulesReferenceModal explains Coal Storage, flags, and twin metropolises")
	runner.assert_true(recharged_modal_text.find("USA") < 0 and recharged_modal_text.find("Trust") < 0, "South Africa Recharged RulesReferenceModal omits USA and Trust cross-talk")
	recharged_modal.free()
	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("south_africa", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders South Africa card preview under Original")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("south_africa", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders South Africa card preview under Recharged")
	map_step.queue_free()

func _test_south_africa_coal_storage(runner):
	var map_definition = VW.Database.get_map("south_africa")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_south_africa_match(ruleset_id, 3)
		runner.assert_true(RechargedRules.usa_coal_storage_active(state), ruleset_id.capitalize() + " South Africa activates Coal Storage Space")
		runner.assert_true(int(state.usa_coal_storage) == 0, ruleset_id.capitalize() + " South Africa starts with empty Coal Storage Space")
		state.phase = 5
		state.turn_order = [0, 1, 2]
		state.active_turn_position = 0
		state.players[0].plants = [4]
		state.players[0].plant_resources = { "4": ["coal", "coal"] }
		state.players[0].stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
		var power_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [4] })
		runner.assert_true(bool(power_result.get("accepted", false)) and int(state.usa_coal_storage) == 2, ruleset_id.capitalize() + " South Africa burned Coal moves to Coal Storage Space")
		var refill_state = _create_south_africa_match(ruleset_id, 3)
		refill_state.usa_coal_storage = 2
		for bin_entry in refill_state.resource_market.coal:
			bin_entry.amount = 0
		refill_state.draw_pile = [20, 21, 22, 0]
		refill_state.step = 1
		BureaucracyRules._restock_resources_and_cycle_market(refill_state, GameEngine)
		runner.assert_true(ResourceMarket.total_stock(refill_state.resource_market, "coal") == 4 and int(refill_state.usa_coal_storage) == 0, ruleset_id.capitalize() + " South Africa Phase 5 Coal resupply draws from Coal Storage Space")
		var buy_state = _create_south_africa_match(ruleset_id, 3)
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
			bool(storage_buy.get("accepted", false))
			and int(buy_state.players[0].elektro) == 42
			and int(buy_state.usa_coal_storage) == 1
			and int(buy_state.players[0].stored_resources.coal) == 1,
			ruleset_id.capitalize() + " South Africa Phase 3 buys Coal from Coal Storage Space for 8 Elektro when spaces 1..8 are depleted"
		)
		runner.assert_true(_structured_history_contains(buy_state, NetworkProtocol.ACTION_BUY_RESOURCE, "[South Africa] Bought Coal from Coal Storage Space for 8 Elektro"), ruleset_id.capitalize() + " South Africa storage purchase logs exact message")
		var market_buy_state = _create_south_africa_match(ruleset_id, 3)
		market_buy_state.phase = 3
		market_buy_state.turn_order = [0, 1, 2]
		market_buy_state.active_turn_position = 0
		market_buy_state.usa_coal_storage = 2
		for bin_entry in market_buy_state.resource_market.coal:
			bin_entry.amount = 0
		market_buy_state.resource_market.coal[0].amount = 1
		market_buy_state.players[0].plants = [4]
		market_buy_state.players[0].plant_resources = { "4": [] }
		market_buy_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
		market_buy_state.players[0].elektro = 50
		var market_buy = GameEngine.apply_action(market_buy_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 1, plant_number = 4 })
		runner.assert_true(bool(market_buy.get("accepted", false)) and int(market_buy_state.players[0].elektro) == 49 and int(market_buy_state.usa_coal_storage) == 2, ruleset_id.capitalize() + " South Africa uses market Coal before Coal Storage Space")
		var panel_state = _create_south_africa_match(ruleset_id, 3)
		panel_state.phase = 3
		panel_state.turn_order = [0, 1, 2]
		panel_state.active_turn_position = 0
		panel_state.usa_coal_storage = 2
		for bin_entry in panel_state.resource_market.coal:
			bin_entry.amount = 0
		panel_state.players[0].plants = [4]
		panel_state.players[0].plant_resources = { "4": [] }
		panel_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
		panel_state.players[0].elektro = 50
		var resource_panel = ResourceMarketPanel.new()
		runner.add_child(resource_panel)
		resource_panel.set_state(map_definition, panel_state)
		runner.assert_true(resource_panel._coal_storage_label.visible and str(resource_panel._coal_storage_label.text).find("South Africa Coal Storage Space: 2 coal") >= 0, ruleset_id.capitalize() + " ResourceMarketPanel shows South Africa Coal Storage indicator")
		runner.assert_true(resource_panel._can_add_resource("coal"), ruleset_id.capitalize() + " ResourceMarketPanel enables Coal row from Coal Storage when market depleted")
		resource_panel._on_resource_row_activated("coal")
		runner.assert_true(int(resource_panel._pending_cart.coal) == 1 and resource_panel._cart_total_cost() == 8, ruleset_id.capitalize() + " ResourceMarketPanel stages Coal Storage purchase at 8 Elektro")
		resource_panel.queue_free()
		var dashboard = ClientDashboardView.new()
		runner.add_child(dashboard)
		var public_state = {
			map_id = "south_africa",
			ruleset = ruleset_id,
			deck_id = "base_game",
			phase = 3,
			round_number = 1,
			step = 1,
			active_seat = 0,
			usa_coal_storage = 2,
			resource_market = panel_state.resource_market.duplicate(true),
			players = [
				{ seat_index = 0, player_name = "Player 1", color = "red", control_mode = "local", elektro = 50, built_cities = [] },
				{ seat_index = 1, player_name = "Player 2", color = "blue", control_mode = "local", elektro = 50, built_cities = [] },
				{ seat_index = 2, player_name = "Player 3", color = "green", control_mode = "local", elektro = 50, built_cities = [] }
			]
		}
		var private_state = {
			seat_index = 0,
			elektro = 50,
			plants = [4],
			plant_resources = { "4": [] },
			stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
			built_cities = []
		}
		dashboard.update_state(public_state, private_state)
		runner.assert_true(str(dashboard._resources_label.text).find("South Africa Coal Storage: 2") >= 0, ruleset_id.capitalize() + " ClientDashboardView shows South Africa Coal Storage availability")
		runner.assert_true(_tree_contains_text(dashboard._phase_actions_box, "Buy Coal (Storage 8E)"), ruleset_id.capitalize() + " ClientDashboardView offers Coal Storage purchase at 8 Elektro")
		dashboard.queue_free()

func _test_south_africa_international_flags(runner):
	var map_definition = VW.Database.get_map("south_africa")
	var flag_neighbors = {
		"zimbabwe": "musina",
		"mozambique": "mbombela",
		"botswana": "rustenburg",
		"namibia": "springbok",
		"eswatini": "germiston",
		"lesotho": "bloemfontein"
	}
	for ruleset_id in ["original", "recharged"]:
		var empty_state = _create_south_africa_match(ruleset_id, 3)
		empty_state.phase = 4
		empty_state.step = 1
		empty_state.turn_order = [0, 1, 2]
		empty_state.active_turn_position = 0
		empty_state.players[0].elektro = 100
		for flag_city_id in flag_neighbors.keys():
			runner.assert_true(MapGraph.city_build_cost(map_definition, empty_state, 0, flag_city_id) == -1, ruleset_id.capitalize() + " South Africa rejects " + flag_city_id + " as a first house")
		var rejected_first_house = GameEngine.apply_action(empty_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "zimbabwe" })
		runner.assert_true(not bool(rejected_first_house.get("accepted", true)), ruleset_id.capitalize() + " South Africa rejects building the very first house on an international flag")
		var staged_first_flag = MapGraph.calculate_staged_cart(map_definition, empty_state, 0, [], ["zimbabwe"])
		runner.assert_true(not bool(staged_first_flag.valid), ruleset_id.capitalize() + " South Africa staged cart rejects an international flag as the first house")
		var build_state = _create_south_africa_match(ruleset_id, 3)
		build_state.phase = 4
		build_state.step = 1
		build_state.turn_order = [0, 1, 2]
		build_state.active_turn_position = 0
		build_state.players[0].elektro = 100
		build_state.players[0].built_cities = ["musina"]
		build_state.players[0].city_score = 1
		build_state.city_occupancy["musina"] = [0]
		var build_result = GameEngine.apply_action(build_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "zimbabwe" })
		runner.assert_true(bool(build_result.get("accepted", false)), ruleset_id.capitalize() + " South Africa builds Zimbabwe from Musina")
		runner.assert_true(int(build_state.players[0].elektro) == 70 and int(build_state.players[0].city_score) == 2 and build_state.players[0].built_cities.has("zimbabwe"), ruleset_id.capitalize() + " South Africa Musina to Zimbabwe costs exactly 30 Elektro and increments connected cities")
		runner.assert_true(build_state.city_occupancy.get("zimbabwe", []) == [0], ruleset_id.capitalize() + " South Africa places the Zimbabwe flag house")
		runner.assert_true(_structured_history_contains(build_state, NetworkProtocol.ACTION_BUILD_CITY, "[South Africa] Built international connection to Zimbabwe (30E flat total)"), ruleset_id.capitalize() + " South Africa logs exact international flag build message")
		var second_state = _create_south_africa_match(ruleset_id, 3)
		second_state.phase = 4
		second_state.step = 3
		second_state.turn_order = [1, 0, 2]
		second_state.active_turn_position = 0
		second_state.players[1].elektro = 100
		second_state.players[1].built_cities = ["musina"]
		second_state.city_occupancy["zimbabwe"] = [0]
		runner.assert_true(MapGraph.city_build_cost(map_definition, second_state, 1, "zimbabwe") == -1, ruleset_id.capitalize() + " South Africa caps each international flag at one house across all Steps")
		var rejected_second_player = GameEngine.apply_action(second_state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "zimbabwe" })
		runner.assert_true(not bool(rejected_second_player.get("accepted", true)), ruleset_id.capitalize() + " South Africa rejects a second player on a claimed flag even in Step 3")
		for flag_city_id in flag_neighbors.keys():
			var adjacency_state = _create_south_africa_match(ruleset_id, 3)
			adjacency_state.players[0].built_cities = [str(flag_neighbors[flag_city_id])]
			adjacency_state.city_occupancy[str(flag_neighbors[flag_city_id])] = [0]
			runner.assert_true(MapGraph.city_build_cost(map_definition, adjacency_state, 0, flag_city_id) == 30, ruleset_id.capitalize() + " South Africa flag " + flag_city_id + " costs exactly 30 Elektro from its adjacent city")

func _test_south_africa_replenishment(runner):
	var map_definition = VW.Database.get_map("south_africa")
	var expected_refills = {
		"2": [[4, 1, 1, 1], [7, 2, 3, 1], [5, 1, 3, 2]],
		"3": [[4, 1, 1, 1], [7, 2, 3, 1], [5, 1, 3, 2]],
		"4": [[5, 2, 2, 2], [8, 3, 4, 2], [6, 2, 4, 3]],
		"5": [[6, 2, 3, 2], [9, 4, 4, 3], [7, 3, 5, 3]],
		"6": [[7, 4, 3, 2], [10, 5, 6, 3], [8, 4, 6, 4]]
	}
	for ruleset_id in ["original", "recharged"]:
		for seat_key in expected_refills.keys():
			var count_info = GameEngine._player_count_info(map_definition, int(seat_key), ruleset_id)
			runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], ruleset_id.capitalize() + " South Africa " + str(seat_key) + "P refill table matches the South Africa Resource Supply Table")
	var state = _create_south_africa_match("original", 4)
	state.step = 2
	state.draw_pile = [20, 21, 22, 0]
	for _drain_index in range(8):
		ResourceMarket.buy_one(state.resource_market, "coal")
	for _drain_index in range(3):
		ResourceMarket.buy_one(state.resource_market, "oil")
	for _drain_index in range(4):
		ResourceMarket.buy_one(state.resource_market, "garbage")
	for _drain_index in range(2):
		ResourceMarket.buy_one(state.resource_market, "uranium")
	var coal_before = ResourceMarket.total_stock(state.resource_market, "coal")
	var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
	var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
	var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var coal_after = ResourceMarket.total_stock(state.resource_market, "coal")
	var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
	var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
	var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
	runner.assert_true(coal_after - coal_before == 8, "South Africa 4P Step 2 replenishes 8 Coal tokens")
	runner.assert_true(oil_after - oil_before == 3, "South Africa 4P Step 2 replenishes 3 Oil tokens")
	runner.assert_true(garbage_after - garbage_before == 4, "South Africa 4P Step 2 replenishes 4 Garbage tokens")
	runner.assert_true(uranium_after - uranium_before == 2, "South Africa 4P Step 2 replenishes 2 Uranium tokens")
	var refill_entry = _latest_structured_history_entry(state, "resource_refill")
	var refill_detail = str(refill_entry.get("detail", ""))
	runner.assert_true(refill_detail.find("coal +8") >= 0 and refill_detail.find("oil +3") >= 0 and refill_detail.find("garbage +4") >= 0 and refill_detail.find("uranium +2") >= 0, "South Africa 4P Step 2 refill log reports South Africa supply table rates")

func _structured_history_contains(state, action_type, fragment, detail_only = false):
	for entry in state.get("structured_history", []):
		if str(entry.get("action_type", "")) != str(action_type):
			continue
		var text = str(entry.get("detail", "")) if detail_only else str(entry.get("summary", "")) + " " + str(entry.get("detail", ""))
		if text.find(str(fragment)) >= 0:
			return true
	return false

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

func _assert_italy_starting_market(runner, ruleset_id):
	var state = _create_match("italy", ruleset_id, "base_game", 3)
	runner.assert_true(str(state.map_id) == "italy", ruleset_id.capitalize() + " Italy match records map_id italy")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 18 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 3, ruleset_id.capitalize() + " Italy Coal starts at 3..8 with 18 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 15 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 4, ruleset_id.capitalize() + " Italy Oil starts at 4..8 with 15 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 12 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 5, ruleset_id.capitalize() + " Italy Garbage starts at 5..8 with 12 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 2 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 14, ruleset_id.capitalize() + " Italy Uranium starts at 14..16 with 2 tokens")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 3, 8), ruleset_id.capitalize() + " Italy Coal bins fill 3..8 only")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 4, 8), ruleset_id.capitalize() + " Italy Oil bins fill 4..8 only")
	runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 5, 8), ruleset_id.capitalize() + " Italy Garbage bins fill 5..8 only")
	runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 14, 16), ruleset_id.capitalize() + " Italy Uranium bins fill 14 and 16 only")

func _buy_trigger_plant(state, trigger_plant, draw_cards):
	state.actual_market = [trigger_plant, 40, 42, 44]
	state.futures_market = []
	state.draw_pile = draw_cards.duplicate()
	state.discount_token = { active = false, plant_number = 0 }
	state.players[0].elektro = 100
	GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = trigger_plant, bid = trigger_plant })
	GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})

func _clear_uranium_market(state):
	for bin_entry in state.resource_market.uranium:
		bin_entry.amount = 0

func _run_phase_five_restock(state):
	state.step = 1
	state.draw_pile = [20, 21, 22, 0]
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)

func run(runner):
	_test_italy_selectable_and_starting_market(runner)
	_test_italy_phase_out_rulesets(runner)
	_test_italy_rules_reference_status(runner)
	await _test_italy_map_and_textures(runner)
	_test_france_selectable_and_starting_market(runner)
	_test_france_deck_setup_overrides(runner)
	_test_france_paris_metropolis(runner)
	_test_france_setup_action_log(runner)
	_test_brazil_selectable_and_starting_market(runner)
	_test_brazil_deck_protection_and_setup(runner)
	_test_brazil_replenishment_and_action_logs(runner)
	_test_brazil_resource_aliases(runner)
	_test_benelux_selectable_and_starting_market(runner)
	_test_benelux_map_rules_and_replenishment(runner)
	_test_benelux_ecological_promotion(runner)
	_test_benelux_accelerated_cycling(runner)
	_test_benelux_phase_five_refill(runner)
	_test_benelux_ui_market_support(runner)
	_test_spain_portugal_selectable_and_starting_market(runner)
	_test_spain_portugal_step_two_reserve_setup(runner)
	_test_spain_portugal_nuclear_ban_region_rules(runner)
	_test_spain_portugal_step_two_injection(runner)
	_test_spain_portugal_replenishment(runner)
	_test_spain_portugal_ui_nuclear_ban(runner)
	_test_central_europe_selectable_and_starting_market(runner)
	_test_central_europe_nuclear_ban_region_rules(runner)
	_test_central_europe_wien_garbage_discount(runner)
	_test_central_europe_wien_no_auto_pass(runner)
	_test_central_europe_replenishment(runner)
	_test_central_europe_trust_nuclear_skip(runner)
	_test_northern_europe_selectable_and_starting_market(runner)
	_test_northern_europe_plant_substitutions_and_nuclear_ban(runner)
	_test_northern_europe_full_map_step_two(runner)
	_test_northern_europe_dynamic_end_game_threshold(runner)
	_test_uk_ireland_selectable_and_starting_market(runner)
	_test_uk_ireland_region_contiguity(runner)
	_test_uk_ireland_early_step_three(runner)
	_test_uk_ireland_nuclear_ban(runner)
	_test_uk_ireland_dual_island_networks(runner)
	_test_uk_ireland_staged_cart_and_robots(runner)
	_test_russia_selectable_and_starting_market(runner)
	_test_russia_deck_setup_and_phase_rules(runner)
	_test_russia_first_pass_removal(runner)
	_test_russia_step_three_transition(runner)
	_test_russia_replenishment_rules_and_ui(runner)
	_test_china_selectable_and_starting_market(runner)
	_test_china_planned_deck_setup(runner)
	_test_china_phase_two_and_depletion(runner)
	_test_china_step_two_replacement(runner)
	_test_china_phase_five_refill(runner)
	_test_china_step_three_activation(runner)
	_test_china_trust_claim(runner)
	_test_japan_selectable_and_starting_market(runner)
	_test_japan_slot_metadata_and_helpers(runner)
	_test_japan_round_one_dual_networks(runner)
	_test_japan_round_two_expansion_and_network_starts(runner)
	_test_japan_small_city_slots(runner)
	_test_japan_trust_addendum(runner)
	_test_japan_city_slot_rendering(runner)
	_test_bremen_selectable_and_starting_market(runner)
	_test_bremen_fixed_plant_removals_and_resource_pools(runner)
	_test_bremen_flat_district_cost_pathfinding(runner)
	_test_bremen_small_district_and_thresholds(runner)
	_test_bremen_trust_addendum(runner)
	await _test_bremen_textures_and_ui(runner)
	_test_korea_selectable_and_starting_markets(runner)
	_test_korea_phase_three_lock(runner)
	_test_korea_phase_five_restock(runner)
	_test_korea_automa_single_market(runner)
	_test_korea_ui_market_support(runner)
	_test_quebec_selectable_and_starting_market(runner)
	_test_quebec_ecological_protection_and_top_cards(runner)
	_test_quebec_phase_five_market_cycle(runner)
	_test_quebec_phase_five_refill(runner)
	_test_south_africa_selectable_and_starting_market(runner)
	_test_south_africa_coal_storage(runner)
	_test_south_africa_international_flags(runner)
	_test_south_africa_replenishment(runner)
	_test_baden_wurttemberg_selectable_and_starting_market(runner)
	_test_baden_wurttemberg_swapped_phase_order(runner)
	_test_baden_wurttemberg_no_buy_removal(runner)
	_test_baden_wurttemberg_disabled_city_count_removal(runner)
	_test_baden_wurttemberg_transregional_cities(runner)
	_test_baden_wurttemberg_thresholds_and_replenishment(runner)
	_test_north_america_selectable_and_starting_market(runner)
	_test_north_america_nine_space_market_mechanics(runner)
	_test_north_america_ui_and_track_rendering(runner)
	_test_north_america_replenishment(runner)
	await _test_north_america_state_sync(runner)
	_test_europe_selectable_and_starting_market(runner)
	_test_europe_opening_market_and_step_two_shrink(runner)
	_test_europe_ui_rendering(runner)
	_test_europe_replenishment(runner)
	_test_middle_east_selectable_and_starting_market(runner)
	_test_middle_east_step_one_filter(runner)
	_test_middle_east_oil_relocation_and_unlimited_space_one(runner)
	_test_middle_east_step_triggers_and_cycle(runner)
	_test_middle_east_replenishment(runner)
	await _test_middle_east_state_persistence(runner)
	await _test_round_eight_persistence_and_sync_audit(runner)
	_test_setup_and_live_rules_reference_audit(runner)
	_test_cross_map_e2e_smoke(runner)

func _test_italy_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("italy")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Italy map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Italy map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("italy"), "Italy is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("italy"), "Italy is selectable under Recharged ruleset")
	_assert_italy_starting_market(runner, "original")
	_assert_italy_starting_market(runner, "recharged")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("coal on 3..8") >= 0 and summary_original.find("uranium at 14 and 16") >= 0, "Italy Original rules note explains tighter starting resources")
	runner.assert_true(summary_recharged.find("nuclear power phase-out") >= 0 and summary_recharged.find("#37") >= 0 and summary_recharged.find("#38") >= 0, "Italy Recharged rules note explains Nuclear Power Phase-Out plants")

func _test_italy_phase_out_rulesets(runner):
	var original_state = _create_match("italy", "original", "base_game", 3)
	_buy_trigger_plant(original_state, 37, [45, 46, 0])
	runner.assert_true(original_state.players[0].plants.has(37), "Original Italy auction buys Plant #37")
	runner.assert_true(not bool(original_state.uranium_restock_disabled), "Original Italy Plant #37 does not disable Uranium restocking")
	runner.assert_true(not _structured_history_contains(original_state, "recharged_phase_out", "Italy"), "Original Italy omits Nuclear Power Phase-Out trigger log")
	_clear_uranium_market(original_state)
	var original_uranium_before = ResourceMarket.total_stock(original_state.resource_market, "uranium")
	_run_phase_five_restock(original_state)
	var original_uranium_after = ResourceMarket.total_stock(original_state.resource_market, "uranium")
	runner.assert_true(original_uranium_after > original_uranium_before, "Original Italy Phase 5 still restocks Uranium after Plant #37")
	runner.assert_true(not _structured_history_contains(original_state, "resource_refill", "Italy Nuclear Phase-Out", true), "Original Italy refill log omits Nuclear Phase-Out reason")

	for deck_case in [
		{ deck_id = "base_game", trigger_plant = 37, draw_cards = [45, 46, 0] },
		{ deck_id = "new_plants_1", trigger_plant = 38, draw_cards = [46, 50, 0] }
	]:
		var ruleset_id = "recharged"
		var state = _create_match("italy", ruleset_id, str(deck_case.deck_id), 3)
		runner.assert_true(not bool(state.uranium_restock_disabled), "Recharged Italy " + str(deck_case.deck_id) + " starts with Uranium restocking enabled")
		_buy_trigger_plant(state, int(deck_case.trigger_plant), deck_case.draw_cards)
		runner.assert_true(state.players[0].plants.has(int(deck_case.trigger_plant)), "Recharged Italy " + str(deck_case.deck_id) + " auction buys Plant #" + str(deck_case.trigger_plant))
		runner.assert_true(bool(state.uranium_restock_disabled), "Recharged Italy " + str(deck_case.deck_id) + " Plant #" + str(deck_case.trigger_plant) + " sets uranium_restock_disabled")
		var expected_message = "[Italy - Recharged] Nuclear Power Phase-Out triggered by Plant #" + str(deck_case.trigger_plant) + ": Uranium will no longer be restocked"
		runner.assert_true(_structured_history_contains(state, "recharged_phase_out", expected_message), "Recharged Italy " + str(deck_case.deck_id) + " logs exact Nuclear Power Phase-Out reason in structured_history")
		runner.assert_true(RechargedRules.status_summary(state).find("Italy Nuclear Phase-Out: Uranium halted") >= 0, "Recharged Italy status summary reports active Nuclear Phase-Out")
		_clear_uranium_market(state)
		var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
		_run_phase_five_restock(state)
		var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
		runner.assert_true(uranium_after == uranium_before, "Recharged Italy " + str(deck_case.deck_id) + " Phase 5 skips Uranium restocking")
		runner.assert_true(_structured_history_contains(state, "resource_refill", "(Italy Nuclear Phase-Out: uranium halted)", true), "Recharged Italy " + str(deck_case.deck_id) + " Phase 5 log includes Italy Nuclear Phase-Out reason")

	var unbought_state = _create_match("italy", "recharged", "base_game", 3)
	runner.assert_true(not bool(unbought_state.uranium_restock_disabled), "Recharged Italy leaves Uranium restocking enabled when trigger Plant is not bought")
	_clear_uranium_market(unbought_state)
	var unbought_before = ResourceMarket.total_stock(unbought_state.resource_market, "uranium")
	_run_phase_five_restock(unbought_state)
	var unbought_after = ResourceMarket.total_stock(unbought_state.resource_market, "uranium")
	runner.assert_true(unbought_after > unbought_before, "Recharged Italy Phase 5 restocks Uranium normally while Plant is unbought")
	runner.assert_true(not _structured_history_contains(unbought_state, "resource_refill", "Italy Nuclear Phase-Out", true), "Recharged Italy refill log omits Nuclear Phase-Out reason while inactive")

func _test_italy_rules_reference_status(runner):
	var recharged_state = _create_match("italy", "recharged", "base_game", 3)
	_buy_trigger_plant(recharged_state, 37, [45, 46, 0])
	var recharged_view = RulesReferenceModal.create_embedded_panel(recharged_state, -1)
	var recharged_text = str(recharged_view._rules_label.text)
	runner.assert_true(recharged_text.find("Italian Nuclear Power Phase-Out") >= 0, "Italy Recharged RulesReferenceModal shows map rules note")
	runner.assert_true(recharged_text.find("Italy Nuclear Phase-Out active") >= 0 and recharged_text.find("Plant #37") >= 0, "Italy Recharged RulesReferenceModal shows active Nuclear Phase-Out status")
	recharged_view.free()

	var new_plants_state = _create_match("italy", "recharged", "new_plants_1", 3)
	_buy_trigger_plant(new_plants_state, 38, [46, 50, 0])
	var new_plants_view = RulesReferenceModal.create_embedded_panel(new_plants_state, -1)
	runner.assert_true(str(new_plants_view._rules_label.text).find("Plant #38") >= 0, "Italy Recharged RulesReferenceModal reports new_plants_1 Plant #38 trigger")
	new_plants_view.free()

	var original_state = _create_match("italy", "original", "base_game", 3)
	var original_view = RulesReferenceModal.create_embedded_panel(original_state, -1)
	var original_text = str(original_view._rules_label.text)
	runner.assert_true(original_text.find("Original: Italy starts with Coal on 3..8") >= 0, "Italy Original RulesReferenceModal shows starting resource note")
	runner.assert_true(original_text.find("Italy Nuclear Phase-Out active") < 0, "Italy Original RulesReferenceModal omits active Nuclear Phase-Out status")
	original_view.free()

func _test_italy_map_and_textures(runner):
	var map_definition = VW.Database.get_map("italy")
	runner.assert_true(map_definition.cities.size() == 42 and map_definition.regions.size() == 6, "Italy graph has 42 cities across 6 regions")
	runner.assert_true(map_definition.is_adjacency_symmetric(), "Italy graph adjacency is symmetric")
	runner.assert_true(VW.Assets.get_map_base_texture("italy") != null, "Italy base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("italy") != null, "Italy preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("italy") != null, "Italy overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("italy") != null, "Italy region mask texture loads")

	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("italy", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders Italy card preview under Original")
	runner.assert_true(original_card != null and original_card.star_rating_view != null and original_card.star_rating_view.rating == map_definition.star_rating, "SetupMapStep Italy card displays star rating")
	original_card.button.mouse_entered.emit()
	runner.assert_true(map_step.get_displayed_detail_text().find("3..8") >= 0, "SetupMapStep Italy Original hover panel shows tighter starting resources")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("italy", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders Italy card preview under Recharged")
	recharged_card.button.mouse_entered.emit()
	runner.assert_true(map_step.get_displayed_detail_text().find("Nuclear Power Phase-Out") >= 0, "SetupMapStep Italy Recharged hover panel shows Nuclear Power Phase-Out note")
	map_step.queue_free()

	var regions_step = SetupRegionsStep.new()
	runner.add_child(regions_step)
	regions_step.region_picker_map.size = Vector2(640, 480)
	regions_step.configure(map_definition, 4, true, "recharged")
	runner.assert_true(regions_step.required_region_count == 4 and regions_step.region_buttons.size() == 6, "SetupRegionsStep configures Italy regions")
	runner.assert_true(regions_step.region_picker_map._map_definition == map_definition, "SetupRegionsStep region picker receives Italy graph")
	runner.assert_true(regions_step.region_picker_map._map_base_rect != null and regions_step.region_picker_map._map_base_rect.texture != null, "SetupRegionsStep loads Italy base map texture")
	regions_step.queue_free()

	var previous_active_game = VW.GameLibrary.active_game
	var host_state = _create_match("italy", "recharged", "base_game", 3)
	VW.GameLibrary.active_game = host_state
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
	runner.add_child(board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	runner.assert_true(board._map_definition != null and board._map_definition.id == "italy", "HostBoard loads Italy map definition")
	runner.assert_true(board._map_view != null and board._map_view._map_base_rect != null, "HostBoard creates Italy map base rectangle")
	board._tab_container.current_tab = 0
	board._map_view._sync_map_base_rect()
	runner.assert_true(board._map_view._map_base_rect.texture != null and board._map_view._map_base_rect.visible, "HostBoard displays Italy base map texture")
	runner.assert_true(board._resource_market_panel != null and board._resource_market_panel._current_game_state != null and ResourceMarket.total_stock(board._resource_market_panel._current_game_state.resource_market, "coal") == 18, "HostBoard shows Italy starting Coal market")
	runner.remove_child(board)
	board.free()
	VW.GameLibrary.active_game = previous_active_game
	await runner.get_tree().process_frame

func _test_france_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("france")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "France map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "France map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("france"), "France is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("france"), "France is selectable under Recharged ruleset")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("france", ruleset_id, "base_game", 3)
		var uranium_bins = state.resource_market.uranium
		var expected_prices = [5, 6, 7, 8, 10, 12, 14, 16]
		var populated_prices = []
		for bin_entry in uranium_bins:
			if int(bin_entry.amount) > 0:
				populated_prices.append(int(bin_entry.price))
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 8, ruleset_id.capitalize() + " France starting Uranium stock is 8 tokens")
		runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, "uranium") == 5, ruleset_id.capitalize() + " France starting Uranium price is 5 Elektro")
		runner.assert_true(populated_prices == expected_prices, ruleset_id.capitalize() + " France Uranium tokens occupy spaces 5, 6, 7, 8, 10, 12, 14, and 16")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("paris") >= 0 and summary_original.find("0 elektro") >= 0 and summary_original.find("#13") >= 0 and summary_original.find("#11") >= 0, "France Original rules note explains Paris, Plant #13 removal, and Plant #11 placement")
	runner.assert_true(summary_recharged.find("opening") >= 0 and summary_recharged.find("top of the draw pile") >= 0, "France Recharged rules note distinguishes Plant #11 opening-market placement from Original top-of-deck placement")
	runner.assert_true(summary_original.find("uranium starts at 5") >= 0 and summary_recharged.find("uranium starts at 5") >= 0, "France rules notes explain Uranium starts at 5 Elektro")

func _test_france_deck_setup_overrides(runner):
	for seat_count in [2, 3, 4, 5]:
		var original_state = _create_match("france", "original", "base_game", seat_count)
		var original_cards = original_state.actual_market + original_state.futures_market + original_state.draw_pile
		runner.assert_true(not original_cards.has(13), "Original France " + str(seat_count) + "P removes Plant #13 from market and deck")
		runner.assert_true(int(original_state.draw_pile[0]) == 11, "Original France " + str(seat_count) + "P places Plant #11 at draw_pile[0]")
		runner.assert_true(original_state.draw_pile.count(11) == 1, "Original France " + str(seat_count) + "P keeps exactly one Plant #11 in the draw pile")
	for seat_count in [2, 3, 4, 5]:
		var recharged_state = _create_match("france", "recharged", "base_game", seat_count)
		var recharged_market = recharged_state.actual_market + recharged_state.futures_market
		var recharged_cards = recharged_market + recharged_state.draw_pile
		runner.assert_true(not recharged_cards.has(13), "Recharged France " + str(seat_count) + "P removes Plant #13 from market and deck")
		runner.assert_true(recharged_market.has(11), "Recharged France " + str(seat_count) + "P places Plant #11 in the opening 8-card market")
		runner.assert_true(not recharged_state.draw_pile.has(11), "Recharged France " + str(seat_count) + "P does not leave Plant #11 in the draw pile")
		runner.assert_true(recharged_market.size() == 8, "Recharged France " + str(seat_count) + "P opens with 8 market plants")
		var recharged_sorted = recharged_market.duplicate()
		recharged_sorted.sort()
		runner.assert_true(recharged_market == recharged_sorted, "Recharged France " + str(seat_count) + "P sorts opening market ascending")
	for deck_id in ["new_plants_1", "new_plants_2"]:
		var original_alt_state = _create_match("france", "original", deck_id, 3)
		var original_alt_cards = original_alt_state.actual_market + original_alt_state.futures_market + original_alt_state.draw_pile
		runner.assert_true(not original_alt_cards.has(13) and int(original_alt_state.draw_pile[0]) == 11, "Original France " + deck_id + " applies Plant #13 removal and Plant #11 top card")
		var recharged_alt_state = _create_match("france", "recharged", deck_id, 3)
		var recharged_alt_market = recharged_alt_state.actual_market + recharged_alt_state.futures_market
		runner.assert_true(recharged_alt_market.has(11) and not recharged_alt_market.has(13), "Recharged France " + deck_id + " applies Plant #13 removal and Plant #11 opening market placement")

func _test_france_paris_metropolis(runner):
	var map_definition = VW.Database.get_map("france")
	for city_id in ["paris a", "paris b", "paris c"]:
		runner.assert_true(map_definition.cities.has(city_id), "France map includes Paris node " + city_id)
	var paris_edges = {}
	for city_id in ["paris a", "paris b", "paris c"]:
		for edge in map_definition.adjacency.get(city_id, []):
			if str(edge.target) in ["paris a", "paris b", "paris c"]:
				paris_edges[str(city_id) + "->" + str(edge.target)] = int(edge.cost)
	runner.assert_true(int(paris_edges.get("paris a->paris b", -1)) == 0 and int(paris_edges.get("paris a->paris c", -1)) == 0 and int(paris_edges.get("paris b->paris c", -1)) == 0, "France Paris nodes connect with 0 Elektro edges")
	var state = GameEngine.create_match({
		map_id = "france",
		ruleset = "original",
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = ["region_1"],
		seats = _build_seats(3)
	})
	state.phase = 4
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].elektro = 100
	for city_id in ["paris a", "paris b", "paris c"]:
		var before_elektro = int(state.players[0].elektro)
		var result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = city_id })
		runner.assert_true(bool(result.get("accepted", false)), "France allows building in " + city_id)
		runner.assert_true(int(state.players[0].elektro) == before_elektro - 10, "France " + city_id + " charges 0 connection plus 10 Elektro slot cost")
		runner.assert_true(str(result.get("detail", "")).find("Connection 0 elektro + Slot 10 elektro") >= 0, "France " + city_id + " logs 0 connection and standard slot cost")
	runner.assert_true(state.players[0].built_cities.size() == 3, "France allows one house in each of the three Paris nodes")
	runner.assert_true(int(state.players[0].elektro) == 70, "France charges 30 Elektro total for all three Step 1 Paris nodes")
	var duplicate_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "paris a" })
	runner.assert_true(not bool(duplicate_result.get("accepted", true)), "France rejects a second house in the same Paris node during Step 1")

func _test_france_setup_action_log(runner):
	var original_state = _create_match("france", "original", "base_game", 3)
	runner.assert_true(_structured_history_contains(original_state, "map_setup", "Plant #13 removed from the game"), "Original France setup log explains Plant #13 removal")
	runner.assert_true(_structured_history_contains(original_state, "map_setup", "Plant #11 placed on top of the draw pile"), "Original France setup log explains Plant #11 top-of-draw-pile placement")
	runner.assert_true(_structured_history_contains(original_state, "map_setup", "France setup", true), "Original France setup log includes France setup detail")
	var recharged_state = _create_match("france", "recharged", "base_game", 3)
	runner.assert_true(_structured_history_contains(recharged_state, "map_setup", "Plant #13 removed from the game"), "Recharged France setup log explains Plant #13 removal")
	runner.assert_true(_structured_history_contains(recharged_state, "map_setup", "Plant #11 placed in the opening market"), "Recharged France setup log explains Plant #11 opening-market placement")
	runner.assert_true(_structured_history_contains(recharged_state, "map_setup", "initial 8-card market", true), "Recharged France setup log includes opening market detail")


func _garbage_plant_numbers(deck_id):
	var deck = VW.Database.get_deck(deck_id)
	var garbage_numbers = []
	for deck_card in deck.cards:
		if deck_card.is_step_three:
			continue
		var is_garbage_plant = str(deck_card.fuel_type) == "garbage"
		if not is_garbage_plant and str(deck_card.fuel_type).begins_with("hybrid_"):
			is_garbage_plant = deck_card.accepted_fuels.has("garbage")
		if is_garbage_plant:
			garbage_numbers.append(int(deck_card.number))
	return garbage_numbers

func _latest_structured_history_entry(state, action_type):
	var structured_history = state.get("structured_history", [])
	for entry_index in range(structured_history.size() - 1, -1, -1):
		var entry = structured_history[entry_index]
		if str(entry.get("action_type", "")) == str(action_type):
			return entry
	return {}

func _test_brazil_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("brazil")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Brazil map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Brazil map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("brazil"), "Brazil is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("brazil"), "Brazil is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [1, 3, 7, 14], "Brazil Original start_resources_by_edition places Biogas at 7 Elektro")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [1, 3, 6, 14], "Brazil Recharged start_resources_by_edition places Biogas at 6 Elektro")

	var original_state = _create_match("brazil", "original", "base_game", 3)
	runner.assert_true(ResourceMarket.total_stock(original_state.resource_market, "garbage") == 6 and ResourceMarket.next_unit_price(original_state.resource_market, "garbage") == 7, "Brazil Original Biogas starts at 7..8 with 6 tokens")
	runner.assert_true(_market_matches_fill(original_state.resource_market, "garbage", 7, 8), "Brazil Original Biogas bins fill 7..8 only")

	var recharged_state = _create_match("brazil", "recharged", "base_game", 3)
	runner.assert_true(ResourceMarket.total_stock(recharged_state.resource_market, "garbage") == 9 and ResourceMarket.next_unit_price(recharged_state.resource_market, "garbage") == 6, "Brazil Recharged Biogas starts at 6..8 with 9 tokens")
	runner.assert_true(_market_matches_fill(recharged_state.resource_market, "garbage", 6, 8), "Brazil Recharged Biogas bins fill 6..8 only")

	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("biogas") >= 0 and summary_original.find("7 elektro") >= 0 and summary_original.find("#13") >= 0 and summary_original.find("#14") >= 0, "Brazil Original rules note explains Biogas start and #13/#14 draw-pile setup")
	runner.assert_true(summary_recharged.find("biogas") >= 0 and summary_recharged.find("6 elektro") >= 0 and summary_recharged.find("#06") >= 0 and summary_recharged.find("#14") >= 0 and summary_recharged.find("opening") >= 0, "Brazil Recharged rules note explains Biogas start and #06/#14 opening market setup")

func _test_brazil_deck_protection_and_setup(runner):
	var garbage_numbers = _garbage_plant_numbers("base_game")
	runner.assert_true(garbage_numbers.size() == 6, "Base game deck lists six Garbage plants for Brazil protection checks")
	for repeat_index in range(3):
		for seat_count in [2, 3, 4]:
			var original_state = _create_match("brazil", "original", "base_game", seat_count)
			runner.assert_true(int(original_state.draw_pile[0]) == 13 and int(original_state.draw_pile[1]) == 14, "Original Brazil " + str(seat_count) + "P places Plant #13 then Plant #14 at draw_pile[0..1]")
			runner.assert_true(int(original_state.draw_pile[original_state.draw_pile.size() - 1]) == 0, "Original Brazil " + str(seat_count) + "P places Step 3 card at the bottom of draw_pile")
			var original_present = original_state.actual_market + original_state.futures_market + original_state.draw_pile
			for garbage_number in garbage_numbers:
				runner.assert_true(original_present.has(garbage_number), "Original Brazil " + str(seat_count) + "P protects Plant #" + str(garbage_number) + " from random removal")
			var recharged_state = _create_match("brazil", "recharged", "base_game", seat_count)
			var recharged_market = recharged_state.actual_market + recharged_state.futures_market
			runner.assert_true(recharged_market.size() == 8 and recharged_market.has(6) and recharged_market.has(14), "Recharged Brazil " + str(seat_count) + "P opens with Plants #06 and #14 in the 8-card market")
			var recharged_present = recharged_market + recharged_state.draw_pile
			for garbage_number in garbage_numbers:
				runner.assert_true(recharged_present.has(garbage_number), "Recharged Brazil " + str(seat_count) + "P protects Plant #" + str(garbage_number) + " from random removal")

	var original_log_state = _create_match("brazil", "original", "base_game", 3)
	runner.assert_true(_structured_history_contains(original_log_state, "map_setup", "Biogas (Garbage)"), "Original Brazil setup log names Biogas (Garbage)")
	runner.assert_true(_structured_history_contains(original_log_state, "map_setup", "protected from random removal"), "Original Brazil setup log explains Biogas protection")
	runner.assert_true(_structured_history_contains(original_log_state, "map_setup", "Plant #13, Plant #14 placed on top of the draw pile"), "Original Brazil setup log explains Plant #13/#14 top-of-draw-pile setup")
	var recharged_log_state = _create_match("brazil", "recharged", "base_game", 3)
	runner.assert_true(_structured_history_contains(recharged_log_state, "map_setup", "Biogas (Garbage)"), "Recharged Brazil setup log names Biogas (Garbage)")
	runner.assert_true(_structured_history_contains(recharged_log_state, "map_setup", "protected from random removal"), "Recharged Brazil setup log explains Biogas protection")
	runner.assert_true(_structured_history_contains(recharged_log_state, "map_setup", "Plant #06, Plant #14 placed in the opening market"), "Recharged Brazil setup log explains Plant #06/#14 opening market setup")

func _test_brazil_replenishment_and_action_logs(runner):
	var map_definition = VW.Database.get_map("brazil")
	var expected_refills = {
		"2": [[1, 3, 2, 1], [2, 4, 3, 1], [3, 5, 4, 1]],
		"3": [[1, 3, 2, 1], [2, 4, 4, 1], [3, 5, 2, 1]],
		"4": [[2, 4, 3, 1], [3, 5, 4, 2], [4, 6, 5, 2]],
		"5": [[3, 5, 4, 2], [3, 7, 5, 2], [5, 5, 6, 3]],
		"6": [[3, 7, 5, 2], [5, 9, 6, 3], [6, 6, 7, 3]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Brazil " + str(seat_key) + "P refill table matches map rules")

	var three_player_state = _create_match("brazil", "original", "base_game", 3)
	three_player_state.step = 3
	three_player_state.draw_pile = [20, 21, 22, 0]
	var garbage_before = ResourceMarket.total_stock(three_player_state.resource_market, "garbage")
	BureaucracyRules._restock_resources_and_cycle_market(three_player_state, GameEngine)
	var garbage_after = ResourceMarket.total_stock(three_player_state.resource_market, "garbage")
	runner.assert_true(garbage_after - garbage_before == 2, "Brazil 3P Step 3 replenishes 2 Biogas tokens")
	var three_player_refill = _latest_structured_history_entry(three_player_state, "resource_refill")
	runner.assert_true(str(three_player_refill.get("detail", "")).find("Biogas +2") >= 0, "Brazil 3P Step 3 refill log uses Biogas label")

	var five_player_state = _create_match("brazil", "original", "base_game", 5)
	five_player_state.step = 2
	five_player_state.draw_pile = [20, 21, 22, 0]
	for _drain_index in range(7):
		ResourceMarket.buy_one(five_player_state.resource_market, "oil")
	var oil_before = ResourceMarket.total_stock(five_player_state.resource_market, "oil")
	BureaucracyRules._restock_resources_and_cycle_market(five_player_state, GameEngine)
	var oil_after = ResourceMarket.total_stock(five_player_state.resource_market, "oil")
	runner.assert_true(oil_after - oil_before == 7, "Brazil 5P Step 2 replenishes 7 Oil tokens")
	var five_player_refill = _latest_structured_history_entry(five_player_state, "resource_refill")
	runner.assert_true(str(five_player_refill.get("detail", "")).find("oil +7") >= 0, "Brazil 5P Step 2 refill log reports oil +7")

	var buy_state = _create_match("brazil", "original", "base_game", 3)
	buy_state.phase = 3
	buy_state.turn_order = [0, 1, 2]
	buy_state.active_turn_position = 0
	buy_state.players[0].elektro = 100
	buy_state.players[0].plants = [14]
	var buy_result = GameEngine.apply_action(buy_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "garbage", amount = 1, plant_number = 14 })
	runner.assert_true(bool(buy_result.get("accepted", false)), "Brazil garbage purchase succeeds for Biogas plant #14")
	var buy_log = _latest_structured_history_entry(buy_state, NetworkProtocol.ACTION_BUY_RESOURCE)
	var buy_summary = str(buy_log.get("summary", ""))
	var buy_detail = str(buy_log.get("detail", ""))
	runner.assert_true(buy_summary.find("Biogas") >= 0 and buy_detail.find("Biogas") >= 0, "Brazil resource-buy action log uses Biogas label")
	runner.assert_true(buy_summary.find("garbage") < 0 and buy_detail.find("garbage") < 0, "Brazil resource-buy action log keeps Garbage out of display strings")

	var burn_state = _create_match("brazil", "original", "base_game", 3)
	burn_state.phase = 5
	burn_state.turn_order = [0, 1, 2]
	burn_state.active_turn_position = 0
	burn_state.players[0].plants = [14]
	burn_state.players[0].plant_resources = { "14": ["garbage", "garbage"] }
	burn_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 2, uranium = 0 }
	burn_state.players[0].built_cities = ["city_one", "city_two"]
	var burn_result = GameEngine.apply_action(burn_state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [14] })
	runner.assert_true(bool(burn_result.get("accepted", false)), "Brazil powering plant #14 burns Biogas")
	var burn_log = _latest_structured_history_entry(burn_state, "power_plants")
	runner.assert_true(str(burn_log.get("detail", "")).find("2 Biogas") >= 0, "Brazil burn action log uses Biogas label")

func _test_brazil_resource_aliases(runner):
	var map_definition = VW.Database.get_map("brazil")
	var recharged_state = _create_match("brazil", "recharged", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(recharged_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Refill (Coal / Oil / Biogas / Uranium)") >= 0, "Brazil Rules Reference refill row uses Biogas label")
	runner.assert_true(rules_text.find("starting Biogas at 6 Elektro") >= 0, "Brazil Recharged Rules Reference note uses Biogas label")
	rules_view.free()

	var market_state = _create_match("brazil", "original", "base_game", 3)
	market_state.phase = 3
	market_state.players[0].elektro = 100
	market_state.players[0].plants = [14]
	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(map_definition, market_state)
	var garbage_button = resource_panel._track_grid.find_child("row_button_garbage", true, false)
	runner.assert_true(garbage_button != null and garbage_button.text == "Biogas", "Brazil ResourceMarketPanel labels Garbage row as Biogas")
	resource_panel.queue_free()

	var owned_card = OwnedPlantCard.new()
	runner.add_child(owned_card)
	owned_card.setup(VW.Database.get_plant("base_game", 14), "base_game", { card_size = Vector2(104, 136), stored_tokens = [], map_definition = map_definition })
	var alias_label = owned_card.find_child("ResourceAliasLabel", true, false)
	runner.assert_true(alias_label != null and str(alias_label.text).find("Biogas") >= 0, "Brazil OwnedPlantCard displays Biogas fuel label")
	runner.assert_true(str(owned_card.tooltip_text).find("Biogas") >= 0, "Brazil OwnedPlantCard exposes Biogas fuel tooltip")
	owned_card.queue_free()

func _benelux_history_count(state, action_type, fragment):
	var match_count = 0
	for entry in state.get("structured_history", []):
		if str(entry.get("action_type", "")) != str(action_type):
			continue
		var text = str(entry.get("summary", "")) + " " + str(entry.get("detail", ""))
		if text.find(str(fragment)) >= 0:
			match_count += 1
	return match_count

func _count_nominate_buttons(node):
	var total_count = 0
	for child in node.get_children():
		if child is BaseButton and child.has_meta("minimum_cost"):
			total_count += 1
		total_count += _count_nominate_buttons(child)
	return total_count

func _test_benelux_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("benelux")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Benelux map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Benelux map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("benelux"), "Benelux is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("benelux"), "Benelux is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [3, 1, 7, 14], "Benelux Original start_resources place Oil at 1 and Coal at 3 Elektro")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [3, 1, 7, 14], "Benelux Recharged start_resources place Oil at 1 and Coal at 3 Elektro")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("benelux", ruleset_id, "base_game", 3)
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 18 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 3, ruleset_id.capitalize() + " Benelux Coal starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 24 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 1, ruleset_id.capitalize() + " Benelux Oil starts at 1..8 with 24 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 6 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 7, ruleset_id.capitalize() + " Benelux Garbage starts at 7..8 with 6 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 2 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 14, ruleset_id.capitalize() + " Benelux Uranium starts at 14 and 16 with 2 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 3, 8), ruleset_id.capitalize() + " Benelux Coal bins fill 3..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "oil", 1, 8), ruleset_id.capitalize() + " Benelux Oil bins fill 1..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 7, 8), ruleset_id.capitalize() + " Benelux Garbage bins fill 7..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 14, 16), ruleset_id.capitalize() + " Benelux Uranium bins fill 14 and 16 only")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("ecological") >= 0 and summary_original.find("5 plants") >= 0 and summary_original.find("lowest") >= 0, "Benelux Original rules note explains ecological 5-plant Actual Market and lowest-plant cycling")
	runner.assert_true(summary_recharged.find("ecological") >= 0 and summary_recharged.find("5 plants") >= 0 and summary_recharged.find("south belgium") >= 0, "Benelux Recharged rules note explains ecological promotion and combined South Belgium region")

func _test_benelux_map_rules_and_replenishment(runner):
	var map_definition = VW.Database.get_map("benelux")
	runner.assert_true(map_definition.regions.size() == 5, "Benelux map has 5 regions with South Belgium and Luxembourg combined")
	var expected_regions = { "2": 3, "3": 3, "4": 4, "5": 5, "6": 5 }
	var expected_refills = {
		"2": [[2, 3, 1, 1], [2, 4, 2, 1], [4, 3, 3, 1]],
		"3": [[2, 4, 1, 1], [3, 5, 2, 1], [4, 3, 3, 1]],
		"4": [[3, 5, 2, 1], [4, 6, 3, 2], [5, 4, 4, 2]],
		"5": [[4, 5, 3, 2], [5, 7, 3, 2], [6, 5, 5, 3]],
		"6": [[5, 7, 3, 2], [6, 9, 5, 3], [7, 6, 6, 3]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(int(count_info.get("regions", 0)) == int(expected_regions[seat_key]), "Benelux " + str(seat_key) + "P active region scaling matches 5-region map")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Benelux " + str(seat_key) + "P refill table matches map rules")
	var overrides = map_definition.rule_overrides
	runner.assert_true(bool(overrides.get("promote_lowest_future_ecological", false)), "Benelux enables ecological Future Market promotion")
	runner.assert_true(bool(overrides.get("remove_lowest_in_all_steps", false)), "Benelux enables lowest-plant removal in all steps")
	var state = _create_match("benelux", "original", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("South Belgium and Luxembourg") >= 0, "Benelux RulesReferenceModal shows map rules note")
	rules_view.free()

func _test_benelux_ecological_promotion(runner):
	for ruleset_id in ["original", "recharged"]:
		for step_value in [1, 2]:
			var state = _create_match("benelux", ruleset_id, "base_game", 3)
			state.phase = 2
			state.step = step_value
			state.actual_market = [3, 4, 5, 6]
			state.futures_market = [13, 14, 15, 16]
			state.draw_pile = [20, 21, 22, 0]
			state.structured_history = []
			state.history = []
			state.action_seq = 0
			PlantMarket.sort_market(state, GameEngine)
			runner.assert_true(state.actual_market == [3, 4, 5, 6, 13] and state.actual_market.size() == 5, ruleset_id.capitalize() + " Benelux Step " + str(step_value) + " promotes Ecological Plant #13 into a 5-card Actual Market")
			runner.assert_true(state.futures_market == [14, 15, 16] and state.futures_market.size() == 3, ruleset_id.capitalize() + " Benelux Step " + str(step_value) + " leaves 3 cards in Future Market")
			var promotion_log = "[Benelux] Promoted Ecological Plant #13 from Future Market into Actual Market (5 plants available)"
			runner.assert_true(_benelux_history_count(state, "market_promotion", promotion_log) == 1, ruleset_id.capitalize() + " Benelux Step " + str(step_value) + " logs ecological promotion once")
			PlantMarket.sort_market(state, GameEngine)
			runner.assert_true(_benelux_history_count(state, "market_promotion", promotion_log) == 1, ruleset_id.capitalize() + " Benelux Step " + str(step_value) + " avoids duplicate promotion logs on re-sort")
			state.players[0].elektro = 100
			state.turn_order = [0, 1, 2]
			state.active_turn_position = 0
			state.auction.active = false
			var nominate_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 13, bid = 13 })
			runner.assert_true(bool(nominate_result.get("accepted", false)) and int(state.auction.plant_number) == 13, ruleset_id.capitalize() + " Benelux Step " + str(step_value) + " allows nominating promoted Plant #13 for auction")
	var non_ecological_state = _create_match("benelux", "original", "base_game", 3)
	non_ecological_state.step = 1
	non_ecological_state.actual_market = [3, 4, 5, 6]
	non_ecological_state.futures_market = [7, 8, 9, 10]
	PlantMarket.sort_market(non_ecological_state, GameEngine)
	runner.assert_true(non_ecological_state.actual_market.size() == 4 and non_ecological_state.futures_market.size() == 4, "Benelux keeps a 4-card Actual Market when slot 5 is non-ecological")
	var double_ecological_state = _create_match("benelux", "original", "base_game", 3)
	double_ecological_state.step = 1
	double_ecological_state.actual_market = [3, 4, 5, 6]
	double_ecological_state.futures_market = [13, 18, 19, 20]
	PlantMarket.sort_market(double_ecological_state, GameEngine)
	runner.assert_true(double_ecological_state.actual_market.size() == 5 and double_ecological_state.actual_market.has(13) and not double_ecological_state.actual_market.has(18), "Benelux promotes only the single lowest ecological Future Market plant")

func _test_benelux_accelerated_cycling(runner):
	for step_value in [1, 2]:
		var state = _create_match("benelux", "original", "base_game", 3)
		state.step = step_value
		state.actual_market = [3, 4, 5, 6]
		state.futures_market = [7, 8, 9, 10]
		state.draw_pile = [20, 21, 22, 0]
		state.structured_history = []
		state.history = []
		state.action_seq = 0
		PlantMarket.cycle_bureaucracy_market(state, GameEngine)
		var combined = state.actual_market + state.futures_market
		runner.assert_true(not combined.has(3) and not state.draw_pile.has(3), "Benelux Step " + str(step_value) + " cycling removes lowest Plant #3 from the game")
		runner.assert_true(not state.draw_pile.has(10) and combined.has(10), "Benelux Step " + str(step_value) + " cycling does not tuck highest Plant #10 under draw_pile")
		runner.assert_true(combined.has(20) and state.draw_pile == [21, 22, 0], "Benelux Step " + str(step_value) + " cycling draws one replacement from draw_pile")
		runner.assert_true(_structured_history_contains(state, "market_cycle", "[Benelux] Removed lowest Plant #3 from game (Benelux Step 1/2 accelerated cycling)"), "Benelux Step " + str(step_value) + " cycling logs accelerated cycling reason")
	var base_state = _create_match("germany", "original", "base_game", 3)
	base_state.step = 1
	base_state.actual_market = [3, 4, 5, 6]
	base_state.futures_market = [7, 8, 9, 10]
	base_state.draw_pile = [20, 21, 22, 0]
	PlantMarket.cycle_bureaucracy_market(base_state, GameEngine)
	runner.assert_true(base_state.draw_pile.has(10), "Non-Benelux Step 1 cycling still moves highest Plant #10 to bottom of draw_pile")

func _test_benelux_phase_five_refill(runner):
	var state = _create_match("benelux", "original", "base_game", 6)
	state.step = 2
	state.draw_pile = [20, 21, 22, 0]
	for _drain_index in range(9):
		ResourceMarket.buy_one(state.resource_market, "oil")
	var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
	runner.assert_true(oil_after - oil_before == 9, "Benelux 6P Step 2 replenishes 9 Oil tokens")
	var refill_entry = _latest_structured_history_entry(state, "resource_refill")
	runner.assert_true(str(refill_entry.get("detail", "")).find("oil +9") >= 0, "Benelux 6P Step 2 refill log reports oil +9")

func _test_benelux_ui_market_support(runner):
	var state = _create_match("benelux", "original", "base_game", 3)
	state.phase = 2
	state.actual_market = [3, 4, 5, 6, 13]
	state.futures_market = [14, 15, 16]
	var panel = PlantMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(state)
	runner.assert_true(panel._actual_row.get_child_count() == 5, "PlantMarketPanel displays 5 Actual Market cards for Benelux")
	runner.assert_true(panel._futures_row.get_child_count() == 3, "PlantMarketPanel displays 3 Future Market cards for Benelux")
	var promoted_card = panel._plant_cards.get(13, null)
	runner.assert_true(promoted_card != null and promoted_card.focus_mode == Control.FOCUS_ALL, "PlantMarketPanel makes promoted Plant #13 focusable for gamepad navigation")
	runner.assert_true(str(panel._step_label.text).find("5-plant actual market") >= 0, "PlantMarketPanel labels dynamic 5-plant Actual Market")
	runner.assert_true(panel._market_card_size.x > 0 and panel._market_card_size.x <= 142 and panel._market_card_size.y > 0, "PlantMarketPanel applies responsive card sizing for 5-card Actual Market")
	panel.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		phase = 2,
		round_number = 2,
		deck_id = "base_game",
		active_seat = 0,
		actual_market = [3, 4, 5, 6, 13],
		futures_market = [14, 15, 16],
		auction = { active = false }
	}
	var private_state = { seat_index = 0, elektro = 100, plants = [] }
	dashboard.update_state(public_state, private_state)
	runner.assert_true(_count_nominate_buttons(dashboard._phase_actions_box) == 5, "ClientDashboardView displays 5 nominate card buttons for a 5-card Actual Market")
	var all_nominate_focusable = true
	for child in dashboard._phase_actions_box.get_children():
		if child is BaseButton and child.has_meta("minimum_cost") and child.focus_mode != Control.FOCUS_ALL:
			all_nominate_focusable = false
	runner.assert_true(all_nominate_focusable, "ClientDashboardView keeps all 5 nominate cards focusable for gamepad navigation")
	runner.assert_true(dashboard._nominate_card_size.x > 0 and dashboard._nominate_card_size.x <= 118, "ClientDashboardView applies responsive card sizing for 5-card Actual Market")
	dashboard.queue_free()

func _find_nominate_button_by_cost(node, target_minimum_cost):
	for child in node.get_children():
		if child is BaseButton and child.has_meta("minimum_cost") and int(child.get_meta("minimum_cost")) == int(target_minimum_cost):
			return child
		var nested_button = _find_nominate_button_by_cost(child, target_minimum_cost)
		if nested_button != null:
			return nested_button
	return null

func _assert_spain_portugal_starting_market(runner, ruleset_id):
	var state = _create_match("spain_portugal", ruleset_id, "base_game", 3)
	runner.assert_true(str(state.map_id) == "spain_portugal", ruleset_id.capitalize() + " Spain & Portugal match records map_id spain_portugal")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " Spain & Portugal Coal starts at 1..8 with 24 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, ruleset_id.capitalize() + " Spain & Portugal Oil starts at 3..8 with 18 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 9 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 6, ruleset_id.capitalize() + " Spain & Portugal Garbage starts at 6..8 with 9 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 8 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 5, ruleset_id.capitalize() + " Spain & Portugal Uranium starts at 5..16 with 8 tokens")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 1, 8), ruleset_id.capitalize() + " Spain & Portugal Coal bins fill 1..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 3, 8), ruleset_id.capitalize() + " Spain & Portugal Oil bins fill 3..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 6, 8), ruleset_id.capitalize() + " Spain & Portugal Garbage bins fill 6..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 5, 16), ruleset_id.capitalize() + " Spain & Portugal Uranium bins fill 5..16")

func _test_spain_portugal_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("spain_portugal")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Spain & Portugal map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Spain & Portugal map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("spain_portugal"), "Spain & Portugal is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("spain_portugal"), "Spain & Portugal is selectable under Recharged ruleset")
	_assert_spain_portugal_starting_market(runner, "original")
	_assert_spain_portugal_starting_market(runner, "recharged")
	var overrides = map_definition.rule_overrides
	var allowed_regions = overrides.get("nuclear_allowed_regions", [])
	runner.assert_true(allowed_regions == ["region_1", "region_2", "region_3", "region_4", "region_5"], "Spain & Portugal allows Nuclear plants in all five Spain regions")
	runner.assert_true(not allowed_regions.has("region_6"), "Spain & Portugal excludes Portugal region_6 from Nuclear plant regions")
	runner.assert_true(str(map_definition.regions["region_6"].get("display_name", "")) == "Portugal", "Spain & Portugal labels region_6 as Portugal")
	runner.assert_true(str(overrides.get("nuclear_ban_reason", "")) == "Nuclear plants require at least 1 city in Spain", "Spain & Portugal configures the regional Nuclear ban reason")
	var configured_reserve_plants = []
	for raw_reserve_plant in overrides.get("step_two_reserve_plants", []):
		configured_reserve_plants.append(int(raw_reserve_plant))
	runner.assert_true(configured_reserve_plants == [18, 22, 27], "Spain & Portugal configures Step 2 reserve Plants #18, #22, and #27")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("nuclear ban") >= 0 and summary_original.find("#18, #22, and #27") >= 0 and summary_original.find("0 uranium") >= 0, "Spain & Portugal Original rules note explains Nuclear ban, reserve plants, and Step 1 Uranium")
	runner.assert_true(summary_recharged.find("nuclear ban") >= 0 and summary_recharged.find("#18, #22, and #27") >= 0 and summary_recharged.find("0 uranium") >= 0, "Spain & Portugal Recharged rules note explains Nuclear ban, reserve plants, and Step 1 Uranium")
	var rules_state = _create_match("spain_portugal", "original", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Regional Nuclear Ban") >= 0 and rules_text.find("Nuclear plants require at least 1 city in Spain") >= 0, "Spain & Portugal Rules Reference explains the regional Nuclear ban")
	runner.assert_true(rules_text.find("Step 2 Wind Power Reserve") >= 0 and rules_text.find("#18") >= 0 and rules_text.find("#27") >= 0, "Spain & Portugal Rules Reference explains the Step 2 Wind Power Reserve")
	rules_view.free()

func _test_spain_portugal_step_two_reserve_setup(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("spain_portugal", ruleset_id, "base_game", 3)
		var visible_cards = state.actual_market + state.futures_market + state.draw_pile
		for reserve_plant in [18, 22, 27]:
			runner.assert_true(not visible_cards.has(reserve_plant), ruleset_id.capitalize() + " Spain & Portugal setup excludes Plant #" + str(reserve_plant) + " from market and draw pile")
		runner.assert_true(state.step_two_reserve_plants == [18, 22, 27], ruleset_id.capitalize() + " Spain & Portugal stores reserve Plants #18, #22, and #27 in state")
		runner.assert_true(_structured_history_contains(state, "map_setup", "reserved for Step 2"), ruleset_id.capitalize() + " Spain & Portugal setup log explains the Step 2 reserve plants")

func _prepare_spain_portugal_nuclear_test_state(player_cities):
	var state = _create_match("spain_portugal", "original", "base_game", 3)
	state.phase = 2
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.actual_market = [11, 40, 42, 44]
	state.futures_market = [7, 8, 9, 10]
	state.draw_pile = [20, 21, 23, 0]
	state.auction.active = false
	state.auction.passed_seats = []
	state.auction.round_passed_seats = []
	state.auction.bought_this_round = []
	state.auction.current_bidder_seat = -1
	state.auction.high_bidder_seat = -1
	for seat_index in range(3):
		state.players[seat_index].elektro = 100
		state.players[seat_index].built_cities = player_cities[seat_index].duplicate()
	return state

func _test_spain_portugal_nuclear_ban_region_rules(runner):
	var blocked_state = _prepare_spain_portugal_nuclear_test_state([[], ["porto"], ["madrid"]])
	var rejected_empty_cities = GameEngine.apply_action(blocked_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(not bool(rejected_empty_cities.get("accepted", true)) and str(rejected_empty_cities.get("message", "")).find("Nuclear plants require at least 1 city in Spain") >= 0, "Spain & Portugal rejects a player with 0 cities from nominating Nuclear Plant #11")
	blocked_state.turn_order = [1, 0, 2]
	blocked_state.active_turn_position = 0
	var rejected_portugal_cities = GameEngine.apply_action(blocked_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(not bool(rejected_portugal_cities.get("accepted", true)) and str(rejected_portugal_cities.get("message", "")).find("Nuclear plants require at least 1 city in Spain") >= 0, "Spain & Portugal rejects a Portugal-only player from nominating Nuclear Plant #11")
	blocked_state.turn_order = [2, 0, 1]
	blocked_state.active_turn_position = 0
	var accepted_spain_nomination = GameEngine.apply_action(blocked_state, 2, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(bool(accepted_spain_nomination.get("accepted", false)) and blocked_state.players[2].plants.has(11), "Spain & Portugal accepts a player with a city in Spain nominating Nuclear Plant #11")
	var auto_pass_count = 0
	for history_entry in blocked_state.structured_history:
		if str(history_entry.get("action_type", "")) == "auto_pass" and str(history_entry.get("summary", "")) == "[Spain & Portugal] Auto-passed Nuclear auction (no city in Spain)":
			auto_pass_count += 1
	runner.assert_true(auto_pass_count == 2, "Spain & Portugal auto-passes both ineligible opponents with the regional Nuclear ban log")
	runner.assert_true(blocked_state.auction.passed_seats.has(0) and blocked_state.auction.passed_seats.has(1), "Spain & Portugal excludes ineligible opponents from the Nuclear auction")

	var bid_state = _prepare_spain_portugal_nuclear_test_state([["madrid"], ["barcelona"], ["lisboa"]])
	var opened_nuclear_auction = GameEngine.apply_action(bid_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(bool(opened_nuclear_auction.get("accepted", false)) and bool(bid_state.auction.active), "Spain & Portugal opens Nuclear auction when a Spain city owner nominates Plant #11")
	runner.assert_true(GameEngine.active_seat(bid_state) == 1 and not bid_state.auction.passed_seats.has(1), "Spain & Portugal passes over the Portugal-only opponent to the eligible Spain bidder")
	runner.assert_true(bid_state.auction.passed_seats.has(2) and _structured_history_contains(bid_state, "auto_pass", "[Spain & Portugal] Auto-passed Nuclear auction (no city in Spain)"), "Spain & Portugal auto-passes the Portugal-only opponent during Nuclear bidding")
	var accepted_spain_bid = GameEngine.apply_action(bid_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 12 })
	runner.assert_true(bool(accepted_spain_bid.get("accepted", false)) and int(bid_state.auction.high_bidder_seat) == 1, "Spain & Portugal accepts a bid from a player with a city in Spain")
	var rejected_portugal_bid = AuctionRules._handle_place_bid(bid_state, 2, { amount = 13 }, GameEngine)
	runner.assert_true(not bool(rejected_portugal_bid.get("accepted", true)) and str(rejected_portugal_bid.get("message", "")).find("Nuclear plants require at least 1 city in Spain") >= 0, "Spain & Portugal rejects a bid from a Portugal-only player on Nuclear Plant #11")

func _test_spain_portugal_step_two_injection(runner):
	var state = _create_match("spain_portugal", "original", "base_game", 3)
	state.step = 1
	state.phase = 4
	state.actual_market = [30, 31, 32, 33]
	state.futures_market = [34, 35, 36, 37]
	state.draw_pile = [40, 41, 42, 0]
	state.step_two_reserve_plants = [18, 22, 27]
	state.players[0].built_cities = ["madrid", "barcelona", "valencia", "sevilla", "bilbao", "malaga", "murcia"]
	state.structured_history = []
	state.action_seq = 0
	BureaucracyRules._finalize_phase_four(state, GameEngine)
	var visible_cards = state.actual_market + state.futures_market
	runner.assert_true(int(state.step) == 2, "Spain & Portugal triggers Step 2 at 7 cities in 3P")
	runner.assert_true(state.step_two_reserve_plants.is_empty(), "Spain & Portugal clears the Step 2 reserve list after injection")
	runner.assert_true(not visible_cards.has(30), "Spain & Portugal Step 2 removes the lowest Plant #30 before drawing")
	runner.assert_true(visible_cards.has(18), "Spain & Portugal Step 2 draws Plant #18 first into the market")
	runner.assert_true(state.draw_pile.size() >= 2 and int(state.draw_pile[0]) == 22 and int(state.draw_pile[1]) == 27, "Spain & Portugal places Plants #22 then #27 next on top of draw pile")
	runner.assert_true(_structured_history_contains(state, "step_two_reserve", "[Spain & Portugal] Step 2 Wind Power Reserve injected Plants #18, #22, #27 on top of draw deck"), "Spain & Portugal logs the Step 2 Wind Power Reserve injection")

func _test_spain_portugal_replenishment(runner):
	var map_definition = VW.Database.get_map("spain_portugal")
	var expected_refills = {
		"2": [[3, 2, 1, 0], [4, 3, 2, 2], [2, 5, 3, 1]],
		"3": [[4, 2, 1, 0], [7, 3, 3, 2], [3, 5, 3, 1]],
		"4": [[4, 3, 2, 0], [6, 4, 3, 4], [3, 6, 4, 1]],
		"5": [[5, 4, 2, 0], [7, 5, 3, 5], [4, 7, 5, 1]],
		"6": [[6, 5, 3, 0], [8, 7, 5, 5], [4, 9, 6, 2]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Spain & Portugal " + str(seat_key) + "P refill table matches map rules")
	var state = _create_match("spain_portugal", "original", "base_game", 3)
	state.step = 1
	state.draw_pile = [20, 21, 23, 0]
	for bin_entry in state.resource_market.uranium:
		bin_entry.amount = 0
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var step_one_uranium = ResourceMarket.total_stock(state.resource_market, "uranium")
	runner.assert_true(step_one_uranium == 0, "Spain & Portugal Step 1 Phase 5 refill adds 0 Uranium")
	var step_one_refill = _latest_structured_history_entry(state, "resource_refill")
	runner.assert_true(str(step_one_refill.get("detail", "")).to_lower().find("uranium +0") >= 0, "Spain & Portugal Step 1 refill log reports uranium +0")
	state.step = 2
	state.draw_pile = [20, 21, 23, 0]
	for bin_entry in state.resource_market.uranium:
		bin_entry.amount = 0
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var step_two_uranium = ResourceMarket.total_stock(state.resource_market, "uranium")
	runner.assert_true(step_two_uranium == 2, "Spain & Portugal 3P Step 2 Phase 5 refill adds 2 Uranium")
	var step_two_refill = _latest_structured_history_entry(state, "resource_refill")
	runner.assert_true(str(step_two_refill.get("detail", "")).to_lower().find("uranium +2") >= 0, "Spain & Portugal 3P Step 2 refill log reports uranium +2")

func _test_spain_portugal_ui_nuclear_ban(runner):
	var state = _prepare_spain_portugal_nuclear_test_state([[], ["porto"], ["madrid"]])
	var panel = PlantMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(state)
	var restricted_button = panel._plant_cards.get(11, null)
	runner.assert_true(restricted_button != null and restricted_button.disabled and str(restricted_button.tooltip_text).find("Nuclear plants require at least 1 city in Spain") >= 0, "PlantMarketPanel disables a restricted Nuclear plant with a regional ban tooltip")
	var ban_badge = restricted_button.get_parent().find_child("nuclear_ban_badge", false, false) if restricted_button != null else null
	runner.assert_true(ban_badge != null, "PlantMarketPanel displays a NUCLEAR BAN badge on restricted Nuclear plants")
	panel.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "spain_portugal",
		ruleset = "original",
		deck_id = "base_game",
		phase = 2,
		round_number = 2,
		step = 1,
		active_seat = 0,
		actual_market = [11, 40, 42, 44],
		futures_market = [7, 8, 9, 10],
		auction = { active = false },
		players = [
			{ seat_index = 0, built_cities = [] },
			{ seat_index = 1, built_cities = ["porto"] },
			{ seat_index = 2, built_cities = ["madrid"] }
		]
	}
	var private_state = { seat_index = 0, elektro = 100, plants = [] }
	dashboard.update_state(public_state, private_state)
	var dashboard_nuclear_button = _find_nominate_button_by_cost(dashboard._phase_actions_box, 11)
	runner.assert_true(dashboard_nuclear_button != null and dashboard_nuclear_button.disabled and str(dashboard_nuclear_button.tooltip_text).find("Nuclear plants require at least 1 city in Spain") >= 0, "ClientDashboardView disables a restricted Nuclear plant card for the active player")
	runner.assert_true(dashboard_nuclear_button != null and bool(dashboard_nuclear_button.get_meta("nuclear_restricted", false)), "ClientDashboardView marks the restricted Nuclear plant card with nuclear restriction metadata")
	dashboard.queue_free()

func _assert_central_europe_starting_market(runner, ruleset_id):
	var state = _create_match("central_europe", ruleset_id, "base_game", 3)
	runner.assert_true(str(state.map_id) == "central_europe", ruleset_id.capitalize() + " Central Europe match records map_id central_europe")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " Central Europe Coal starts at 1..8 with 24 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, ruleset_id.capitalize() + " Central Europe Oil starts at 3..8 with 18 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 6 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 7, ruleset_id.capitalize() + " Central Europe Garbage starts at 7..8 with 6 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 5 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 8, ruleset_id.capitalize() + " Central Europe Uranium starts at 8..16 with 5 tokens")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 1, 8), ruleset_id.capitalize() + " Central Europe Coal bins fill 1..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 3, 8), ruleset_id.capitalize() + " Central Europe Oil bins fill 3..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 7, 8), ruleset_id.capitalize() + " Central Europe Garbage bins fill 7..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 8, 16), ruleset_id.capitalize() + " Central Europe Uranium bins fill 8..16")

func _test_central_europe_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("central_europe")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Central Europe map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Central Europe map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("central_europe"), "Central Europe is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("central_europe"), "Central Europe is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [1, 3, 7, 8], "Central Europe Original start_resources place Uranium at 8 Elektro")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [1, 3, 7, 8], "Central Europe Recharged start_resources place Uranium at 8 Elektro")
	_assert_central_europe_starting_market(runner, "original")
	_assert_central_europe_starting_market(runner, "recharged")
	var overrides = map_definition.rule_overrides
	runner.assert_true(overrides.get("nuclear_allowed_regions", []) == ["region_2", "region_3", "region_5"], "Central Europe allows Nuclear plants in Hungary, Czech Republic, and Slovakia regions")
	runner.assert_true(str(overrides.get("nuclear_ban_reason", "")) == "Nuclear plants require at least 1 city in Hungary, Czech Republic, or Slovakia", "Central Europe configures the regional Nuclear ban reason")
	var discount_config = overrides.get("city_resource_discounts", {}).get("wien", {})
	runner.assert_true(str(discount_config.get("resource", "")) == "garbage" and int(discount_config.get("discount", 0)) == 1 and int(discount_config.get("min_price", 0)) == 1, "Central Europe configures Wien Garbage discount with minimum 1 Elektro")
	runner.assert_true(str(discount_config.get("label", "")) == "Wien Garbage discount", "Central Europe labels Wien Garbage discount")
	var summary = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	runner.assert_true(summary.find("nuclear") >= 0 and summary.find("hungary") >= 0 and summary.find("wien") >= 0 and summary.find("8 elektro") >= 0, "Central Europe rules notes explain Nuclear ban, Wien discount, and Uranium start")
	var rules_state = _create_match("central_europe", "original", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Regional Nuclear Ban") >= 0 and rules_text.find("Hungary, Czech Republic, or Slovakia") >= 0, "Central Europe Rules Reference explains the regional Nuclear ban")
	runner.assert_true(rules_text.find("City Resource Discount") >= 0 and rules_text.find("Wien Garbage discount") >= 0 and rules_text.find("minimum 1 Elektro") >= 0, "Central Europe Rules Reference explains the Wien Garbage discount")
	rules_view.free()

func _prepare_central_europe_nuclear_state(player_cities):
	var state = _create_match("central_europe", "original", "base_game", 3)
	state.phase = 2
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.actual_market = [11, 40, 42, 44]
	state.futures_market = [7, 8, 9, 10]
	state.draw_pile = [20, 21, 23, 0]
	state.auction.active = false
	state.auction.passed_seats = []
	state.auction.round_passed_seats = []
	state.auction.bought_this_round = []
	state.auction.current_bidder_seat = -1
	state.auction.high_bidder_seat = -1
	for seat_index in range(3):
		state.players[seat_index].elektro = 100
		state.players[seat_index].built_cities = player_cities[seat_index].duplicate()
	return state

func _test_central_europe_nuclear_ban_region_rules(runner):
	var blocked_state = _prepare_central_europe_nuclear_state([[], ["gdynia", "wien"], ["bratislava"]])
	var rejected_empty_cities = GameEngine.apply_action(blocked_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(not bool(rejected_empty_cities.get("accepted", true)) and str(rejected_empty_cities.get("message", "")).find("Hungary, Czech Republic, or Slovakia") >= 0, "Central Europe rejects a player with 0 cities from nominating Nuclear Plant #11")
	blocked_state.turn_order = [1, 0, 2]
	blocked_state.active_turn_position = 0
	var rejected_poland_austria = GameEngine.apply_action(blocked_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(not bool(rejected_poland_austria.get("accepted", true)) and str(rejected_poland_austria.get("message", "")).find("Hungary, Czech Republic, or Slovakia") >= 0, "Central Europe rejects a Poland and Austria only player from nominating Nuclear Plant #11")
	blocked_state.turn_order = [2, 0, 1]
	blocked_state.active_turn_position = 0
	var accepted_slovakia = GameEngine.apply_action(blocked_state, 2, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(bool(accepted_slovakia.get("accepted", false)) and blocked_state.players[2].plants.has(11), "Central Europe accepts a Slovakia city owner nominating Nuclear Plant #11")
	var region_cases = [
		{ city_id = "gdynia", allowed = false },
		{ city_id = "warszawa", allowed = false },
		{ city_id = "wien", allowed = false },
		{ city_id = "linz", allowed = false },
		{ city_id = "budapest", allowed = true },
		{ city_id = "praha", allowed = true },
		{ city_id = "bratislava", allowed = true }
	]
	for case_entry in region_cases:
		blocked_state.players[0].built_cities = [str(case_entry.city_id)]
		var eligibility = AuctionRules.can_player_buy_plant(blocked_state, 0, 11)
		runner.assert_true(bool(eligibility.get("allowed", true)) == bool(case_entry.allowed), "Central Europe Nuclear eligibility for " + str(case_entry.city_id) + " matches its country region")
	var bid_state = _prepare_central_europe_nuclear_state([["budapest"], ["gdynia", "wien"], ["praha"]])
	var opened_nuclear_auction = GameEngine.apply_action(bid_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(bool(opened_nuclear_auction.get("accepted", false)) and bool(bid_state.auction.active), "Central Europe opens Nuclear auction when a Hungary city owner nominates Plant #11")
	var rejected_poland_bid = AuctionRules._handle_place_bid(bid_state, 1, { amount = 12 }, GameEngine)
	runner.assert_true(not bool(rejected_poland_bid.get("accepted", true)) and str(rejected_poland_bid.get("message", "")).find("Hungary, Czech Republic, or Slovakia") >= 0, "Central Europe rejects a bid from a Poland and Austria only player on Nuclear Plant #11")
	var accepted_allowed_bid = AuctionRules._handle_place_bid(bid_state, 2, { amount = 12 }, GameEngine)
	runner.assert_true(bool(accepted_allowed_bid.get("accepted", false)), "Central Europe accepts a bid from a Czech Republic city owner on Nuclear Plant #11")

func _prepare_central_europe_wien_state(garbage_price, plant_numbers = [30]):
	var state = _create_match("central_europe", "original", "base_game", 3)
	state.phase = 3
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].elektro = 100
	state.players[0].built_cities = ["wien"]
	state.players[0].plants = plant_numbers.duplicate()
	ResourceMarket.ensure_plant_resources(state.players[0], "base_game")
	if int(garbage_price) >= 0:
		for bin_entry in state.resource_market.garbage:
			bin_entry.amount = 0
			if int(bin_entry.price) == int(garbage_price):
				bin_entry.amount = 1
	return state

func _test_central_europe_wien_garbage_discount(runner):
	for garbage_price in range(1, 9):
		var state = _prepare_central_europe_wien_state(garbage_price)
		var before_elektro = int(state.players[0].elektro)
		var result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "garbage", amount = 1, plant_number = 30 })
		var expected_price = 1 if int(garbage_price) == 1 else int(garbage_price) - 1
		var expected_saved = int(garbage_price) - expected_price
		runner.assert_true(bool(result.get("accepted", false)), "Central Europe Wien buys Garbage from space " + str(garbage_price))
		runner.assert_true(int(state.players[0].elektro) == before_elektro - expected_price, "Central Europe Wien pays " + str(expected_price) + " Elektro for Garbage from space " + str(garbage_price))
		var log_entry = _latest_structured_history_entry(state, NetworkProtocol.ACTION_BUY_RESOURCE)
		var expected_note = "[Central Europe] Wien Garbage discount (-1E/garbage, min 1E) saved " + str(expected_saved) + "E"
		runner.assert_true(str(log_entry.get("detail", "")).find(expected_note) >= 0, "Central Europe Wien Garbage purchase logs discount note for space " + str(garbage_price))
	for resource_case in [
		{ resource = "coal", plant_number = 20 },
		{ resource = "oil", plant_number = 7 },
		{ resource = "uranium", plant_number = 11 }
	]:
		var resource_type = str(resource_case.resource)
		var state = _prepare_central_europe_wien_state(-1, [int(resource_case.plant_number)])
		var base_price = ResourceMarket.next_unit_price(state.resource_market, resource_type)
		var before_elektro = int(state.players[0].elektro)
		var result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = resource_type, amount = 1, plant_number = int(resource_case.plant_number) })
		runner.assert_true(bool(result.get("accepted", false)), "Central Europe Wien buys full price " + resource_type)
		runner.assert_true(int(state.players[0].elektro) == before_elektro - base_price, "Central Europe Wien pays full " + resource_type + " price")
		var log_entry = _latest_structured_history_entry(state, NetworkProtocol.ACTION_BUY_RESOURCE)
		runner.assert_true(str(log_entry.get("detail", "")).find("[Central Europe]") < 0, "Central Europe Wien " + resource_type + " purchase omits Garbage discount note")
	var non_wien_state = _prepare_central_europe_wien_state(7)
	non_wien_state.players[0].built_cities = ["warszawa"]
	var non_wien_before = int(non_wien_state.players[0].elektro)
	var non_wien_result = GameEngine.apply_action(non_wien_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "garbage", amount = 1, plant_number = 30 })
	runner.assert_true(bool(non_wien_result.get("accepted", false)) and int(non_wien_state.players[0].elektro) == non_wien_before - 7, "Central Europe player without Wien pays full Garbage price")
	var panel_state = _prepare_central_europe_wien_state(7)
	var map_definition = VW.Database.get_map("central_europe")
	var panel = ResourceMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(map_definition, panel_state)
	panel._on_resource_row_activated("garbage")
	runner.assert_true(panel._cart_total_cost() == 6, "Central Europe ResourceMarketPanel cart totals Wien discounted Garbage")
	panel.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "central_europe",
		ruleset = "original",
		deck_id = "base_game",
		phase = 3,
		round_number = 1,
		step = 1,
		active_seat = 0,
		resource_market = panel_state.resource_market.duplicate(true),
		players = [
			{ seat_index = 0, built_cities = ["wien"] },
			{ seat_index = 1, built_cities = [] },
			{ seat_index = 2, built_cities = [] }
		]
	}
	var private_state = {
		seat_index = 0,
		elektro = 100,
		plants = [30],
		built_cities = ["wien"],
		plant_resources = {},
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(public_state, private_state)
	var discounted_button = null
	for child in dashboard._phase_actions_box.get_children():
		if child is BaseButton and str(child.text).find("Buy Garbage (6E)") >= 0:
			discounted_button = child
			break
	runner.assert_true(discounted_button != null and not discounted_button.disabled, "Central Europe ClientDashboardView displays discounted Wien Garbage price")
	dashboard.queue_free()

func _test_central_europe_wien_no_auto_pass(runner):
	var six_elektro_state = _prepare_central_europe_wien_state(7)
	six_elektro_state.players[0].elektro = 6
	runner.assert_true(PurchaseRules._unaffordable_minimum(six_elektro_state, six_elektro_state.players[0]) == -1, "Central Europe Wien owner with 6 Elektro can afford discounted Garbage at space 7")
	GameEngine.resolve_auto_passes(six_elektro_state)
	runner.assert_true(GameEngine.active_seat(six_elektro_state) == 0, "Central Europe Wien owner with 6 Elektro is not auto-passed in Phase 3")
	runner.assert_true(not _structured_history_contains(six_elektro_state, "auto_pass", "Auto-passed"), "Central Europe Wien owner with 6 Elektro records no Phase 3 auto-pass")
	var five_elektro_state = _prepare_central_europe_wien_state(7)
	five_elektro_state.players[0].elektro = 5
	runner.assert_true(PurchaseRules._unaffordable_minimum(five_elektro_state, five_elektro_state.players[0]) == 6, "Central Europe Wien owner with 5 Elektro cannot afford discounted Garbage at space 7")

func _test_central_europe_replenishment(runner):
	var map_definition = VW.Database.get_map("central_europe")
	var expected_refills = {
		"2": [[4, 1, 1, 1], [5, 2, 3, 1], [3, 3, 3, 1]],
		"3": [[5, 2, 1, 1], [6, 2, 3, 1], [3, 3, 3, 1]],
		"4": [[6, 2, 2, 1], [7, 3, 4, 2], [5, 4, 4, 1]],
		"5": [[7, 3, 3, 2], [8, 4, 4, 2], [5, 5, 5, 2]],
		"6": [[8, 4, 3, 2], [9, 5, 5, 3], [6, 5, 6, 2]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Central Europe " + str(seat_key) + "P refill table matches map rules")
	var state = _create_match("central_europe", "original", "base_game", 3)
	state.step = 2
	state.draw_pile = [20, 21, 22, 0]
	for bin_entry in state.resource_market.garbage:
		bin_entry.amount = 0
	var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
	runner.assert_true(garbage_after - garbage_before == 3, "Central Europe 3P Step 2 Phase 5 refills 3 Garbage tokens")
	var refill_entry = _latest_structured_history_entry(state, "resource_refill")
	runner.assert_true(str(refill_entry.get("detail", "")).find("garbage +3") >= 0, "Central Europe 3P Step 2 refill log reports garbage +3")

func _test_central_europe_trust_nuclear_skip(runner):
	var blocked_state = _create_match("central_europe", "recharged", "base_game", 2)
	blocked_state.actual_market = [3, 4, 5, 11]
	blocked_state.futures_market = []
	blocked_state.draw_pile = [42, 44, 46, 0]
	blocked_state.discount_token = { active = false, plant_number = 0 }
	blocked_state.trust.plants = []
	blocked_state.trust.built_cities = ["warszawa", "gdynia"]
	blocked_state.structured_history = []
	blocked_state.history = []
	blocked_state.action_seq = 0
	var skipped = RechargedTrust.claim_phase_two_plant(blocked_state, GameEngine)
	runner.assert_true(not bool(skipped) and blocked_state.trust.plants.is_empty() and blocked_state.actual_market.has(11), "Central Europe Trust with no allowed region city skips Nuclear plant")
	runner.assert_true(_structured_history_contains(blocked_state, "trust_skip", "[Central Europe - Trust] Skipped Nuclear Plant #11 (no city in allowed region)"), "Central Europe Trust logs exact skipped Nuclear plant message")
	var allowed_state = _create_match("central_europe", "recharged", "base_game", 2)
	allowed_state.actual_market = [3, 4, 5, 11]
	allowed_state.futures_market = []
	allowed_state.draw_pile = [42, 44, 46, 0]
	allowed_state.discount_token = { active = false, plant_number = 0 }
	allowed_state.trust.plants = []
	allowed_state.trust.built_cities = ["budapest", "praha"]
	allowed_state.structured_history = []
	allowed_state.history = []
	allowed_state.action_seq = 0
	var claimed = RechargedTrust.claim_phase_two_plant(allowed_state, GameEngine)
	runner.assert_true(bool(claimed) and allowed_state.trust.plants == [11] and not allowed_state.actual_market.has(11), "Central Europe Trust with a city in an allowed region takes Nuclear plant")

func _create_northern_europe_match(ruleset_id, seat_count, active_regions):
	return GameEngine.create_match({
		map_id = "northern_europe",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = active_regions,
		seats = _build_seats(seat_count)
	})

func _test_northern_europe_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("northern_europe")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Northern Europe map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Northern Europe map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("northern_europe"), "Northern Europe is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("northern_europe"), "Northern Europe is selectable under Recharged ruleset")
	runner.assert_true(str(map_definition.regions["region_1"].get("display_name", "")) == "Baltic States", "Northern Europe labels region_1 as Baltic States")
	runner.assert_true(str(map_definition.regions["region_2"].get("display_name", "")) == "Sweden (South)", "Northern Europe labels region_2 as Sweden (South)")
	runner.assert_true(str(map_definition.regions["region_3"].get("display_name", "")) == "Denmark", "Northern Europe labels region_3 as Denmark")
	runner.assert_true(str(map_definition.regions["region_4"].get("display_name", "")) == "Norway", "Northern Europe labels region_4 as Norway")
	runner.assert_true(str(map_definition.regions["region_5"].get("display_name", "")) == "Finland", "Northern Europe labels region_5 as Finland")
	runner.assert_true(str(map_definition.regions["region_6"].get("display_name", "")) == "Sweden (North)", "Northern Europe labels region_6 as Sweden (North)")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("northern_europe", ruleset_id, "base_game", 3)
		runner.assert_true(str(state.map_id) == "northern_europe", ruleset_id.capitalize() + " Northern Europe match records map_id northern_europe")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 18 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 3, ruleset_id.capitalize() + " Northern Europe Coal starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, ruleset_id.capitalize() + " Northern Europe Oil starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 12 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 5, ruleset_id.capitalize() + " Northern Europe Garbage starts at 5..8 with 12 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 6 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 7, ruleset_id.capitalize() + " Northern Europe Uranium starts at 7..16 with 6 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 3, 8), ruleset_id.capitalize() + " Northern Europe Coal bins fill 3..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "oil", 3, 8), ruleset_id.capitalize() + " Northern Europe Oil bins fill 3..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 5, 8), ruleset_id.capitalize() + " Northern Europe Garbage bins fill 5..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 7, 16), ruleset_id.capitalize() + " Northern Europe Uranium bins fill 7..16 only")
		runner.assert_true(state.plant_overrides is Dictionary, ruleset_id.capitalize() + " Northern Europe stores state.plant_overrides")
		runner.assert_true(_structured_history_contains(state, "map_setup", "Substituted regional power plants for active regions"), ruleset_id.capitalize() + " Northern Europe setup log records regional plant substitutions")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("northern europe") >= 0 and summary_original.find("nuclear") >= 0 and summary_original.find("#10") >= 0 and summary_original.find("all cities") >= 0, "Northern Europe Original rules note explains substitutions, Nuclear Plant #10, and full-map Step 2")
	runner.assert_true(summary_recharged.find("northern europe") >= 0 and summary_recharged.find("nuclear") >= 0 and summary_recharged.find("18..22") >= 0, "Northern Europe Recharged rules note explains Nuclear rules and dynamic 2-player threshold")
	var rules_state = _create_northern_europe_match("original", 3, ["region_2", "region_3", "region_4"])
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Regional Nuclear Ban") >= 0 and rules_text.find("Sweden, Finland, or the Baltic States") >= 0, "Northern Europe Rules Reference explains the regional Nuclear ban")
	runner.assert_true(rules_text.find("Regional Plant Substitutions") >= 0 and rules_text.find("#10") >= 0, "Northern Europe Rules Reference explains regional plant substitutions")
	runner.assert_true(rules_text.find("Full-Map Step 2 Trigger") >= 0 and rules_text.find("Dynamic 2-Player End-Game Threshold") >= 0, "Northern Europe Rules Reference explains dynamic Step 2 and 2-player end-game triggers")
	rules_view.free()

func _test_northern_europe_plant_substitutions_and_nuclear_ban(runner):
	var selected_regions = ["region_2", "region_3", "region_4"]
	var selected_state = _create_northern_europe_match("original", 3, selected_regions)
	runner.assert_true(selected_state.plant_overrides.has("10"), "Selecting Sweden (South) activates replacement Plant #10 in state.plant_overrides")
	runner.assert_true(selected_state.plant_overrides.has("25"), "Selecting Sweden (South) activates replacement Plant #25 in state.plant_overrides")
	var replacement_ten = GameEngine.get_plant(selected_state, 10)
	runner.assert_true(replacement_ten != null and str(replacement_ten.fuel_type) == "uranium" and replacement_ten.accepted_fuels.has("uranium"), "Northern Europe state-aware lookup resolves Plant #10 as Nuclear (uranium)")
	runner.assert_true(int(replacement_ten.fuel_cost) == 2 and int(replacement_ten.cities_powered) == 3 and not bool(replacement_ten.is_ecological) and not bool(replacement_ten.is_hybrid), "Northern Europe Plant #10 uses replacement Nuclear 2 uranium -> 3 cities stats")
	runner.assert_true(selected_state.futures_market.has(10), "Original Northern Europe keeps replacement Nuclear Plant #10 in the initial Future Market")
	runner.assert_true(_structured_history_contains(selected_state, "map_setup", "[Northern Europe] Substituted regional power plants for active regions:"), "Northern Europe setup log includes exact substitution prefix")
	runner.assert_true(_structured_history_contains(selected_state, "map_setup", "Sweden (South) (#10, #25)"), "Northern Europe setup log lists Sweden (South) replacement plants")
	var owned_card = OwnedPlantCard.new()
	runner.add_child(owned_card)
	owned_card.setup(replacement_ten, "base_game", { card_size = Vector2(124, 162), stored_tokens = [] })
	var power_label = owned_card.find_child("power_output_label", true, false)
	var fuel_label = owned_card.find_child("fuel_cost_label", true, false)
	runner.assert_true(power_label != null and str(power_label.text) == "Powers 3 cities", "Northern Europe substituted Plant #10 card renders overridden cities powered")
	runner.assert_true(fuel_label != null and str(fuel_label.text) == "2x uranium", "Northern Europe substituted Plant #10 card renders overridden fuel type and cost")
	owned_card.queue_free()

	var recharged_state = _create_northern_europe_match("recharged", 3, selected_regions)
	runner.assert_true(recharged_state.plant_overrides.has("10"), "Recharged Northern Europe also activates replacement Plant #10 override")
	runner.assert_true(str(GameEngine.get_plant(recharged_state, 10).fuel_type) == "uranium", "Recharged Northern Europe state-aware lookup resolves Nuclear Plant #10")

	var ban_state = _create_northern_europe_match("original", 3, selected_regions)
	ban_state.phase = 2
	ban_state.step = 1
	ban_state.turn_order = [0, 1, 2]
	ban_state.active_turn_position = 0
	ban_state.actual_market = [10, 40, 42, 44]
	ban_state.futures_market = [7, 8, 9, 11]
	ban_state.draw_pile = [20, 21, 22, 0]
	ban_state.auction.active = false
	ban_state.auction.passed_seats = []
	ban_state.auction.round_passed_seats = []
	ban_state.auction.bought_this_round = []
	ban_state.auction.current_bidder_seat = -1
	ban_state.auction.high_bidder_seat = -1
	for seat_index in range(3):
		ban_state.players[seat_index].elektro = 100
	ban_state.players[0].built_cities = ["københavn"]
	ban_state.players[1].built_cities = ["oslo"]
	ban_state.players[2].built_cities = ["malmö"]
	var denmark_only = AuctionRules.can_player_buy_plant(ban_state, 0, 10)
	var norway_only = AuctionRules.can_player_buy_plant(ban_state, 1, 10)
	var sweden_city = AuctionRules.can_player_buy_plant(ban_state, 2, 10)
	runner.assert_true(not bool(denmark_only.get("allowed", true)) and str(denmark_only.get("reason", "")).find("Sweden") >= 0, "Northern Europe rejects Denmark-only player from buying replacement Nuclear Plant #10")
	runner.assert_true(not bool(norway_only.get("allowed", true)) and str(norway_only.get("reason", "")).find("Sweden") >= 0, "Northern Europe rejects Norway-only player from buying replacement Nuclear Plant #10")
	runner.assert_true(bool(sweden_city.get("allowed", false)), "Northern Europe allows Sweden player to buy replacement Nuclear Plant #10")
	var rejected_auction = GameEngine.apply_action(ban_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 10 })
	runner.assert_true(not bool(rejected_auction.get("accepted", true)) and str(rejected_auction.get("message", "")).find("Sweden") >= 0, "Northern Europe blocks Denmark-only player from nominating Nuclear Plant #10")
	ban_state.turn_order = [2, 0, 1]
	ban_state.active_turn_position = 0
	var accepted_auction = GameEngine.apply_action(ban_state, 2, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 10 })
	runner.assert_true(bool(accepted_auction.get("accepted", false)), "Northern Europe allows Sweden player to nominate replacement Nuclear Plant #10")

	var deselected_state = _create_northern_europe_match("original", 3, ["region_3", "region_4", "region_5"])
	runner.assert_true(not deselected_state.plant_overrides.has("10"), "Deselecting Sweden (South) leaves Plant #10 unchanged in state.plant_overrides")
	var base_ten = GameEngine.get_plant(deselected_state, 10)
	runner.assert_true(base_ten != null and str(base_ten.fuel_type) == "coal" and int(base_ten.fuel_cost) == 2 and int(base_ten.cities_powered) == 2 and not bool(base_ten.is_override), "Deselecting Sweden (South) resolves base Plant #10 stats")
	runner.assert_true(not _structured_history_contains(deselected_state, "map_setup", "Sweden (South)"), "Deselecting Sweden (South) omits Sweden substitution from setup log")

func _test_northern_europe_full_map_step_two(runner):
	var active_regions = ["region_1", "region_2", "region_3"]
	var state = _create_northern_europe_match("original", 4, active_regions)
	var active_cities = []
	var map_definition = VW.Database.get_map("northern_europe")
	for city_id in map_definition.cities.keys():
		if active_regions.has(str(map_definition.cities[city_id].region_id)):
			active_cities.append(str(city_id))
	active_cities.sort()
	runner.assert_true(active_cities.size() == 21, "Northern Europe test setup has 21 cities across three active regions")
	state.step = 1
	state.phase = 4
	state.end_game_triggered = false
	state.city_occupancy = {}
	for player_index in range(4):
		state.players[player_index].built_cities = []
		state.players[player_index].city_score = 0
	for city_index in range(active_cities.size()):
		var city_id = active_cities[city_index]
		var seat_index = city_index % 4
		state.city_occupancy[city_id] = [seat_index]
		state.players[seat_index].built_cities.append(city_id)
		state.players[seat_index].city_score = state.players[seat_index].built_cities.size()
	var max_cities = GameEngine._max_connected_cities(state)
	runner.assert_true(max_cities < 7, "Northern Europe full-map Step 2 test keeps max connected cities below step_two_cities")
	BureaucracyRules._finalize_phase_four(state, GameEngine)
	runner.assert_true(int(state.step) == 2, "Northern Europe full-map occupancy triggers Step 2 even when max_cities is below step_two_cities")
	runner.assert_true(_structured_history_contains(state, "step_two", "All cities in active regions occupied"), "Northern Europe full-map Step 2 log explains all cities are occupied")
	runner.assert_true(_structured_history_contains(state, "step_two", "[Northern Europe] full-map Step 2 trigger"), "Northern Europe full-map Step 2 log includes Northern Europe reason")

	var incomplete_state = _create_northern_europe_match("original", 4, active_regions)
	incomplete_state.step = 1
	incomplete_state.phase = 4
	incomplete_state.city_occupancy = {}
	for city_index in range(active_cities.size() - 1):
		incomplete_state.city_occupancy[active_cities[city_index]] = [city_index % 4]
	BureaucracyRules._finalize_phase_four(incomplete_state, GameEngine)
	runner.assert_true(int(incomplete_state.step) == 1, "Northern Europe does not trigger full-map Step 2 while one active city is still empty")

func _test_northern_europe_dynamic_end_game_threshold(runner):
	var map_definition = VW.Database.get_map("northern_europe")
	var state = _create_northern_europe_match("original", 2, ["region_1", "region_2", "region_3"])
	var active_city_count = GameEngine.active_region_city_count(state.active_regions, map_definition)
	runner.assert_true(active_city_count == 21 and GameEngine.end_game_city_threshold(state, map_definition) == active_city_count, "Northern Europe 2-player end-game threshold matches active-region city count")
	for region_size in [6, 7, 8]:
		var fake_cities = []
		for region_index in range(3):
			for city_index in range(region_size):
				fake_cities.append({
					id = "city_" + str(region_index) + "_" + str(city_index),
					name = "City " + str(region_index) + "-" + str(city_index),
					region_id = "region_" + str(region_index),
					position = [0.0, 0.0],
					max_connections = 3
				})
		var fake_map = MapDefinition.from_dictionary({
			id = "northern_europe_test_" + str(region_size),
			display_name = "Northern Europe Test",
			editions = ["original", "recharged"],
			player_count_info = {
				"2": { regions = 3, removed_plants = 8, max_plants = 4, step_two_cities = 10, end_game_cities = 21, refill = [[3, 2, 1, 2], [4, 3, 2, 2], [2, 1, 3, 1]] }
			},
			regions = {
				region_0 = { name = "Region 0" },
				region_1 = { name = "Region 1" },
				region_2 = { name = "Region 2" }
			},
			cities = fake_cities,
			rule_overrides = { two_player_end_game_all_cities = true }
		})
		var fake_state = {
			ruleset = "original",
			active_regions = ["region_0", "region_1", "region_2"],
			players = [{ seat_index = 0 }, { seat_index = 1 }]
		}
		runner.assert_true(GameEngine.end_game_city_threshold(fake_state, fake_map) == region_size * 3, "Northern Europe dynamic 2-player threshold uses total active-region city count " + str(region_size * 3))
		var fixed_state = {
			ruleset = "original",
			active_regions = ["region_0", "region_1", "region_2"],
			players = [{ seat_index = 0 }, { seat_index = 1 }]
		}
		var fixed_rule_map = MapDefinition.from_dictionary({
			id = "northern_europe_fixed_" + str(region_size),
			player_count_info = {
				"2": { regions = 3, removed_plants = 8, max_plants = 4, step_two_cities = 10, end_game_cities = 21, refill = [[3, 2, 1, 2], [4, 3, 2, 2], [2, 1, 3, 1]] }
			},
			regions = {
				region_0 = { name = "Region 0" },
				region_1 = { name = "Region 1" },
				region_2 = { name = "Region 2" }
			},
			cities = fake_cities,
			rule_overrides = { two_player_end_game_all_cities = false }
		})
		runner.assert_true(GameEngine.end_game_city_threshold(fixed_state, fixed_rule_map) == 21, "Northern Europe without dynamic override keeps fixed 2-player end-game threshold 21")
	var end_state = _create_northern_europe_match("original", 2, ["region_1", "region_2", "region_3"])
	end_state.phase = 4
	end_state.step = 2
	end_state.end_game_triggered = false
	var map_definition_for_end = VW.Database.get_map("northern_europe")
	var ordered_cities = []
	for city_id in map_definition_for_end.cities.keys():
		if end_state.active_regions.has(str(map_definition_for_end.cities[city_id].region_id)):
			ordered_cities.append(str(city_id))
	ordered_cities.sort()
	end_state.players[0].built_cities = ordered_cities.slice(0, ordered_cities.size() - 1)
	end_state.players[0].city_score = end_state.players[0].built_cities.size()
	end_state.players[1].built_cities = []
	BureaucracyRules._finalize_phase_four(end_state, GameEngine)
	runner.assert_true(not bool(end_state.end_game_triggered), "Northern Europe 2-player match does not end one city before the active-region city count")
	end_state.players[0].built_cities = ordered_cities.duplicate()
	end_state.players[0].city_score = ordered_cities.size()
	BureaucracyRules._finalize_phase_four(end_state, GameEngine)
	runner.assert_true(bool(end_state.end_game_triggered), "Northern Europe 2-player match ends at the active-region city count")

func _create_uk_ireland_match(ruleset_id, seat_count, active_regions = []):
	return GameEngine.create_match({
		map_id = "uk_ireland",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = active_regions,
		seats = _build_seats(seat_count)
	})

func _prepare_uk_ireland_nuclear_state(player_cities):
	var state = _create_uk_ireland_match("original", 3, ["region_2", "region_3", "region_5"])
	state.phase = 2
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.actual_market = [11, 40, 42, 44]
	state.futures_market = [7, 8, 9, 10]
	state.draw_pile = [20, 21, 23, 0]
	state.auction.active = false
	state.auction.passed_seats = []
	state.auction.round_passed_seats = []
	state.auction.bought_this_round = []
	state.auction.current_bidder_seat = -1
	state.auction.high_bidder_seat = -1
	for seat_index in range(3):
		state.players[seat_index].elektro = 100
		state.players[seat_index].built_cities = player_cities[seat_index].duplicate()
	return state

func _test_uk_ireland_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("uk_ireland")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "UK & Ireland map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "UK & Ireland map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("uk_ireland"), "UK & Ireland is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("uk_ireland"), "UK & Ireland is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [1, 3, 5, 0], "UK & Ireland Original start_resources place Uranium at 0")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [1, 3, 5, 0], "UK & Ireland Recharged start_resources place Uranium at 0")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("uk_ireland", ruleset_id, "base_game", 3)
		runner.assert_true(str(state.map_id) == "uk_ireland", ruleset_id.capitalize() + " UK & Ireland match records map_id uk_ireland")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " UK & Ireland Coal starts at 1..8 with 24 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, ruleset_id.capitalize() + " UK & Ireland Oil starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 12 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 5, ruleset_id.capitalize() + " UK & Ireland Garbage starts at 5..8 with 12 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 0 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == -1, ruleset_id.capitalize() + " UK & Ireland Uranium starts completely empty")
		var all_uranium_bins_empty = true
		for bin_entry in state.resource_market.uranium:
			if int(bin_entry.amount) != 0:
				all_uranium_bins_empty = false
		runner.assert_true(all_uranium_bins_empty, ruleset_id.capitalize() + " UK & Ireland Uranium bins all start at 0 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 1, 8), ruleset_id.capitalize() + " UK & Ireland Coal bins fill 1..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "oil", 3, 8), ruleset_id.capitalize() + " UK & Ireland Oil bins fill 3..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 5, 8), ruleset_id.capitalize() + " UK & Ireland Garbage bins fill 5..8")
		var refill_state = _create_match("uk_ireland", ruleset_id, "base_game", 6)
		refill_state.step = 2
		refill_state.draw_pile = [20, 21, 22, 0]
		BureaucracyRules._restock_resources_and_cycle_market(refill_state, GameEngine)
		runner.assert_true(ResourceMarket.total_stock(refill_state.resource_market, "uranium") == 4, ruleset_id.capitalize() + " UK & Ireland 6P Step 2 Phase 5 restocks 4 Uranium tokens")
		var populated_uranium_prices = []
		for bin_entry in refill_state.resource_market.uranium:
			if int(bin_entry.amount) > 0:
				populated_uranium_prices.append(int(bin_entry.price))
		runner.assert_true(populated_uranium_prices == [10, 12, 14, 16], ruleset_id.capitalize() + " UK & Ireland Phase 5 restocks Uranium onto space 16 downward")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("uranium 0") >= 0 and summary_original.find("step 3") >= 0 and summary_original.find("20 elektro") >= 0 and summary_original.find("republic of ireland") >= 0, "UK & Ireland Original rules note explains empty Uranium, early Step 3, sea crossing, and Nuclear ban")
	runner.assert_true(summary_recharged.find("uranium 0") >= 0 and summary_recharged.find("trust") >= 0 and summary_recharged.find("2 plants") >= 0 and summary_recharged.find("20 elektro") >= 0, "UK & Ireland Recharged rules note explains Trust Nuclear ban, early Step 3, and sea crossing")
	var rules_state = _create_uk_ireland_match("original", 3, ["region_2", "region_5", "region_6"])
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Regional Nuclear Ban") >= 0 and rules_text.find("Scotland, Wales, England, or Northern Ireland") >= 0, "UK & Ireland Rules Reference explains the regional Nuclear ban")
	runner.assert_true(rules_text.find("Early Step 3") >= 0 and rules_text.find("2 plants underneath") >= 0, "UK & Ireland Rules Reference explains early Step 3 placement")
	runner.assert_true(rules_text.find("Two-Island Region Contiguity") >= 0 and rules_text.find("Great Britain and Ireland") >= 0, "UK & Ireland Rules Reference explains two-island region contiguity")
	runner.assert_true(rules_text.find("Dual-Island Networks (20 Elektro sea crossing)") >= 0, "UK & Ireland Rules Reference explains the 20 Elektro sea crossing")
	rules_view.free()

func _test_uk_ireland_region_contiguity(runner):
	var map_definition = VW.Database.get_map("uk_ireland")
	var expected_regions = {
		"region_1": ["Scotland", "great_britain"],
		"region_2": ["North England", "great_britain"],
		"region_3": ["Northern Ireland", "ireland"],
		"region_4": ["South England", "great_britain"],
		"region_5": ["Republic of Ireland", "ireland"],
		"region_6": ["Wales", "great_britain"]
	}
	for region_id in expected_regions.keys():
		var expected_entry = expected_regions[region_id]
		runner.assert_true(str(map_definition.regions[region_id].get("display_name", "")) == expected_entry[0], "UK & Ireland labels " + region_id + " as " + expected_entry[0])
		runner.assert_true(str(map_definition.regions[region_id].get("island_id", "")) == expected_entry[1], "UK & Ireland tags " + region_id + " with island " + expected_entry[1])
	runner.assert_true(MatchSetupRules.are_regions_connected(map_definition, ["region_5", "region_6", "region_2"]), "UK & Ireland accepts Republic of Ireland + Wales + North England")
	runner.assert_true(not MatchSetupRules.are_regions_connected(map_definition, ["region_5", "region_6", "region_1"]), "UK & Ireland rejects Republic of Ireland + Wales + Scotland")
	runner.assert_true(MatchSetupRules.are_regions_connected(map_definition, ["region_5", "region_2"]), "UK & Ireland accepts one region on each island")
	runner.assert_true(not MatchSetupRules.are_regions_connected(map_definition, ["region_6", "region_1"]), "UK & Ireland rejects disconnected Great Britain regions")
	runner.assert_true(MatchSetupRules.is_region_adjacent_to_any(map_definition, "region_5", ["region_6", "region_2"]), "UK & Ireland allows starting the second island during region selection")
	runner.assert_true(not MatchSetupRules.is_region_adjacent_to_any(map_definition, "region_1", ["region_6"]), "UK & Ireland rejects adding Scotland next to Wales only")
	runner.assert_true(MatchSetupRules.is_region_adjacent_to_any(map_definition, "region_2", ["region_6"]), "UK & Ireland allows adding North England next to Wales")
	for region_count in [3, 4, 5]:
		for repeat_index in range(12):
			var auto_regions = MatchSetupRules._select_active_regions(map_definition, region_count)
			runner.assert_true(auto_regions.size() == region_count and MatchSetupRules.are_regions_connected(map_definition, auto_regions), "UK & Ireland auto-selection builds " + str(region_count) + " valid island-contiguous regions")
	var regions_step = SetupRegionsStep.new()
	runner.add_child(regions_step)
	regions_step.configure(map_definition, 3, true, "original")
	regions_step._on_region_button_toggled(true, "region_5", regions_step.region_buttons["region_5"])
	regions_step._on_region_button_toggled(true, "region_6", regions_step.region_buttons["region_6"])
	regions_step._on_region_button_toggled(true, "region_1", regions_step.region_buttons["region_1"])
	runner.assert_true(not regions_step.chosen_regions.has("region_1"), "UK & Ireland region buttons reject Scotland when only Wales is active on Great Britain")
	regions_step._on_region_button_toggled(true, "region_2", regions_step.region_buttons["region_2"])
	runner.assert_true(regions_step.chosen_regions.has("region_2") and regions_step.is_selection_valid(), "UK & Ireland region buttons accept North England next to Wales")
	regions_step.auto_select_regions()
	runner.assert_true(regions_step.is_selection_valid() and MatchSetupRules.are_regions_connected(map_definition, regions_step.get_chosen_regions()), "UK & Ireland SetupRegionsStep auto-select keeps islands contiguous")
	regions_step.queue_free()

func _test_uk_ireland_early_step_three(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("uk_ireland", ruleset_id, "base_game", 3)
		var step_three_index = state.draw_pile.find(0)
		runner.assert_true(step_three_index == state.draw_pile.size() - 3, ruleset_id.capitalize() + " UK & Ireland places Step 3 at index draw_pile.size() - 3")
		runner.assert_true(step_three_index > 0 and state.draw_pile.count(0) == 1, ruleset_id.capitalize() + " UK & Ireland keeps one Step 3 card with cards above and below")
		var cards_underneath = state.draw_pile.slice(step_three_index + 1)
		runner.assert_true(cards_underneath.size() == 2 and int(cards_underneath[0]) > 0 and int(cards_underneath[1]) > 0, ruleset_id.capitalize() + " UK & Ireland leaves 2 power plants underneath Step 3")
		runner.assert_true(_structured_history_contains(state, "map_setup", "[UK & Ireland] Early Step 3 card placed with 2 plants underneath"), ruleset_id.capitalize() + " UK & Ireland logs early Step 3 placement")
	var shuffle_state = _create_match("uk_ireland", "original", "base_game", 3)
	shuffle_state.step = 1
	shuffle_state.phase = 2
	shuffle_state.actual_market = [3, 4, 5, 6]
	shuffle_state.futures_market = [7, 8, 9, 10]
	shuffle_state.draw_pile = [0, 30, 31, 40]
	shuffle_state.structured_history = []
	shuffle_state.history = []
	shuffle_state.action_seq = 0
	PlantMarket.draw_replacement(shuffle_state, 0, GameEngine)
	runner.assert_true(bool(shuffle_state.get("step_three_pending", false)), "UK & Ireland drawing Step 3 in Phase 2 defers Step 3 activation")
	var remaining_cards = shuffle_state.draw_pile.duplicate()
	remaining_cards.sort()
	runner.assert_true(remaining_cards == [30, 31, 40], "UK & Ireland Step 3 draw shuffles the 2 bottom plants together with cycled high plants")

func _test_uk_ireland_nuclear_ban(runner):
	var map_definition = VW.Database.get_map("uk_ireland")
	var overrides = map_definition.rule_overrides
	runner.assert_true(overrides.get("nuclear_allowed_regions", []) == ["region_1", "region_2", "region_3", "region_4", "region_6"], "UK & Ireland allows Nuclear plants everywhere except Republic of Ireland region_5")
	runner.assert_true(not overrides.get("nuclear_allowed_regions", []).has("region_5"), "UK & Ireland excludes Republic of Ireland from Nuclear regions")
	runner.assert_true(str(overrides.get("nuclear_ban_reason", "")) == "Nuclear plants require at least 1 city in Scotland, Wales, England, or Northern Ireland", "UK & Ireland configures the regional Nuclear ban reason")
	var blocked_state = _prepare_uk_ireland_nuclear_state([[], ["dublin"], ["belfast"]])
	var rejected_empty_cities = GameEngine.apply_action(blocked_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(not bool(rejected_empty_cities.get("accepted", true)) and str(rejected_empty_cities.get("message", "")).find("Scotland, Wales, England, or Northern Ireland") >= 0, "UK & Ireland rejects a player with 0 cities from nominating Nuclear Plant #11")
	blocked_state.turn_order = [1, 0, 2]
	blocked_state.active_turn_position = 0
	var rejected_republic_only = GameEngine.apply_action(blocked_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(not bool(rejected_republic_only.get("accepted", true)) and str(rejected_republic_only.get("message", "")).find("Scotland, Wales, England, or Northern Ireland") >= 0, "UK & Ireland rejects a Republic-of-Ireland-only player from nominating Nuclear Plant #11")
	var city_cases = [
		{ city_id = "dublin", allowed = false },
		{ city_id = "cork", allowed = false },
		{ city_id = "belfast", allowed = true },
		{ city_id = "derry", allowed = true },
		{ city_id = "london a", allowed = true },
		{ city_id = "glasgow", allowed = true },
		{ city_id = "swansea", allowed = true },
		{ city_id = "manchester", allowed = true }
	]
	for case_entry in city_cases:
		blocked_state.players[0].built_cities = [str(case_entry.city_id)]
		var eligibility = AuctionRules.can_player_buy_plant(blocked_state, 0, 11)
		runner.assert_true(bool(eligibility.get("allowed", true)) == bool(case_entry.allowed), "UK & Ireland Nuclear eligibility for " + str(case_entry.city_id) + " matches its island region")
	blocked_state.players[0].built_cities = ["dublin"]
	blocked_state.turn_order = [2, 0, 1]
	blocked_state.active_turn_position = 0
	blocked_state.players[2].built_cities = ["belfast"]
	var accepted_northern_ireland = GameEngine.apply_action(blocked_state, 2, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 11, bid = 11 })
	runner.assert_true(bool(accepted_northern_ireland.get("accepted", false)), "UK & Ireland accepts a Northern Ireland city owner nominating Nuclear Plant #11")

func _test_uk_ireland_dual_island_networks(runner):
	var map_definition = VW.Database.get_map("uk_ireland")
	var active_regions = ["region_2", "region_5", "region_6"]
	var crossing_path = MapGraph.shortest_connection_path(map_definition, ["dublin"], "swansea", active_regions)
	runner.assert_true(int(crossing_path.cost) == 20 and bool(crossing_path.sea_crossing) and crossing_path.path == ["swansea"], "UK & Ireland shortest connection path returns a 20 Elektro sea crossing to the second island")
	var normal_path = MapGraph.shortest_connection_path(map_definition, ["dublin", "cardiff"], "swansea", active_regions)
	runner.assert_true(int(normal_path.cost) == 7 and not bool(normal_path.sea_crossing) and normal_path.path == ["cardiff", "swansea"], "UK & Ireland shortest connection path uses printed edges once both islands are owned")
	var state = _create_uk_ireland_match("original", 3, active_regions)
	state.phase = 4
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].elektro = 100
	var first_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "dublin" })
	runner.assert_true(bool(first_result.get("accepted", false)) and int(state.players[0].elektro) == 90, "UK & Ireland first city on the starting island costs normal 10 Elektro slot")
	runner.assert_true(not _structured_history_contains(state, "sea_crossing", "Paid 20E sea crossing"), "UK & Ireland does not log a sea crossing for the first network")
	var crossing_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "swansea" })
	runner.assert_true(bool(crossing_result.get("accepted", false)) and int(state.players[0].elektro) == 60, "UK & Ireland first city on the opposite island charges 20 Elektro sea crossing plus slot")
	runner.assert_true(str(crossing_result.get("detail", "")).find("[UK & Ireland] Paid 20E sea crossing to start second island network") >= 0, "UK & Ireland build detail logs the sea crossing")
	runner.assert_true(_structured_history_contains(state, "sea_crossing", "[UK & Ireland] Paid 20E sea crossing to start second island network"), "UK & Ireland records the sea crossing action log entry")
	var second_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "cardiff" })
	runner.assert_true(bool(second_result.get("accepted", false)) and int(state.players[0].elektro) == 43, "UK & Ireland second city on that island uses normal printed edge cost")
	runner.assert_true(str(second_result.get("detail", "")).find("Connection 7 elektro + Slot 10 elektro") >= 0, "UK & Ireland second city detail reports the printed edge cost")
	var crossing_log_count = 0
	for history_entry in state.structured_history:
		if str(history_entry.get("action_type", "")) == "sea_crossing":
			crossing_log_count += 1
	runner.assert_true(crossing_log_count == 1, "UK & Ireland only charges and logs the sea crossing once")

func _test_uk_ireland_staged_cart_and_robots(runner):
	var map_definition = VW.Database.get_map("uk_ireland")
	var active_regions = ["region_2", "region_5", "region_6"]
	var state = _create_uk_ireland_match("original", 3, active_regions)
	state.phase = 4
	state.step = 1
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].elektro = 100
	state.players[0].built_cities = ["dublin"]
	state.city_occupancy["dublin"] = [0]
	var cart = MapGraph.calculate_staged_cart(map_definition, state, 0, ["dublin"], ["swansea", "cardiff"])
	runner.assert_true(bool(cart.valid), "UK & Ireland staged cart across the sea crossing is valid")
	runner.assert_true(int(cart.total_cost) == 47, "UK & Ireland staged cart totals 20 + 10 + 7 + 10 = 47 Elektro")
	runner.assert_true(cart.ordered_cities == ["swansea", "cardiff"], "UK & Ireland staged cart orders the sea-crossing city before its connected neighbor")
	runner.assert_true(cart.items.size() == 2, "UK & Ireland staged cart returns two city items")
	runner.assert_true(int(cart.items[0].connection_cost) == 20 and bool(cart.items[0].sea_crossing) and int(cart.items[0].cost) == 30, "UK & Ireland staged cart first item is the 20 Elektro sea crossing plus 10 slot")
	runner.assert_true(int(cart.items[1].connection_cost) == 7 and not bool(cart.items[1].sea_crossing) and int(cart.items[1].cost) == 17, "UK & Ireland staged cart second item uses the printed 7 Elektro edge")
	var multi_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_ids = ["swansea", "cardiff"] })
	runner.assert_true(bool(multi_result.get("accepted", false)) and int(state.players[0].elektro) == 53 and state.players[0].built_cities.size() == 3, "UK & Ireland multi-city commit charges the exact 47 Elektro staged total")
	runner.assert_true(_structured_history_contains(state, "sea_crossing", "[UK & Ireland] Paid 20E sea crossing to start second island network"), "UK & Ireland multi-city commit logs the sea crossing")
	var robot_state = _create_uk_ireland_match("original", 2, ["region_5", "region_6"])
	robot_state.step = 1
	robot_state.phase = 4
	robot_state.round_number = 2
	robot_state.turn_order = [0, 1]
	robot_state.active_turn_position = 0
	robot_state.city_occupancy = {}
	robot_state.city_occupancy["dublin"] = [1]
	var robot_player = robot_state.players[1]
	robot_player["control_mode"] = "automa_robots"
	robot_player["robot_profile"] = RobotsExpansion.create_default_profile(5)
	robot_player["built_cities"] = ["dublin"]
	robot_player["elektro"] = 100
	robot_player["built_this_round"] = 0
	runner.assert_true(RobotsExpansion._city_cost_for_robot(map_definition, robot_state, robot_player, "cardiff") == 30, "UK & Ireland Robots evaluate 20 + slot cost for starting the second network")
	runner.assert_true(RobotsExpansion._city_cost_for_robot(map_definition, robot_state, robot_player, "athlone") == 19, "UK & Ireland Robots evaluate normal printed costs within the starting island")
	for occupied_city_id in ["sligo", "galway", "athlone", "limerick", "waterford", "cork"]:
		robot_state.city_occupancy[occupied_city_id] = [0]
	var crossing_choice = RobotsExpansion.pick_next_city_with_reason(robot_state, robot_player)
	runner.assert_true(map_definition.city_island_id(str(crossing_choice.city_id)) == "great_britain", "UK & Ireland Robots choose the sea crossing when it is the only legal move")
	runner.assert_true(str(crossing_choice.reason).find("30") >= 0, "UK & Ireland Robots report the 30 Elektro crossing cost as the cheapest legal city")
	robot_state.city_occupancy.erase("athlone")
	var local_choice = RobotsExpansion.pick_next_city_with_reason(robot_state, robot_player)
	runner.assert_true(str(local_choice.city_id) == "athlone" and str(local_choice.reason).find("19") >= 0, "UK & Ireland Robots prefer a cheaper 19 Elektro same-island city over the sea crossing")

func _test_russia_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("russia")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Russia map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Russia map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("russia"), "Russia is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("russia"), "Russia is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [3, 1, 0, 6], "Russia Original start_resources are Coal 3, Oil 1, Garbage 0, Uranium 6")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [3, 1, 0, 6], "Russia Recharged start_resources are Coal 3, Oil 1, Garbage 0, Uranium 6")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("russia", ruleset_id, "base_game", 3)
		runner.assert_true(state.actual_market.size() == 3 and state.futures_market.size() == 3, ruleset_id.capitalize() + " Russia starts with a 3 Actual + 3 Future market")
		var opening_market = state.actual_market + state.futures_market
		var sorted_market = opening_market.duplicate()
		sorted_market.sort()
		runner.assert_true(opening_market == sorted_market and state.actual_market == sorted_market.slice(0, 3) and state.futures_market == sorted_market.slice(3, 6), ruleset_id.capitalize() + " Russia opening market is sorted ascending into 3 Actual and 3 Future plants")
		runner.assert_true(not opening_market.has(6) and not opening_market.has(14), ruleset_id.capitalize() + " Russia opening market omits Plants #06 and #14")
		var visible_cards = opening_market + state.draw_pile
		runner.assert_true(not visible_cards.has(6) and not visible_cards.has(14), ruleset_id.capitalize() + " Russia removes Plants #06 and #14 from the game")
		runner.assert_true(int(state.draw_pile[state.draw_pile.size() - 1]) == 0 and state.draw_pile.count(0) == 1, ruleset_id.capitalize() + " Russia places Step 3 at the bottom of the draw pile")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 18 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 3, ruleset_id.capitalize() + " Russia Coal starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 24 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 1, ruleset_id.capitalize() + " Russia Oil starts at 1..8 with 24 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 0 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == -1, ruleset_id.capitalize() + " Russia Garbage starts empty with 0 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 7 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 6, ruleset_id.capitalize() + " Russia Uranium starts at 6..16 with 7 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 3, 8), ruleset_id.capitalize() + " Russia Coal bins fill 3..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "oil", 1, 8), ruleset_id.capitalize() + " Russia Oil bins fill 1..8 only")
		runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 6, 16), ruleset_id.capitalize() + " Russia Uranium bins fill 6..16 only")
		var populated_uranium_prices = []
		for bin_entry in state.resource_market.uranium:
			if int(bin_entry.amount) > 0:
				populated_uranium_prices.append(int(bin_entry.price))
		runner.assert_true(populated_uranium_prices == [6, 7, 8, 10, 12, 14, 16], ruleset_id.capitalize() + " Russia Uranium occupies spaces 6, 7, 8, 10, 12, 14, and 16")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("#06") >= 0 and summary_original.find("#14") >= 0 and summary_original.find("garbage 0") >= 0 and summary_original.find("4 plants") >= 0, "Russia Original rules note explains deck removals, empty Garbage, and 4-plant Step 3 market")
	runner.assert_true(summary_recharged.find("discount token") >= 0 and summary_recharged.find("plug") >= 0 and summary_recharged.find("#06") >= 0 and summary_recharged.find("6/8/4/0/0") >= 0, "Russia Recharged rules note explains disabled discount token and plug/socket setup")

func _test_russia_deck_setup_and_phase_rules(runner):
	var expected_draw_sizes = {
		"original": { 2: 27, 3: 27, 4: 31, 5: 35, 6: 35 },
		"recharged": { 2: 29, 3: 27, 4: 31, 5: 35, 6: 35 }
	}
	for ruleset_id in ["original", "recharged"]:
		for seat_count in [2, 3, 4, 5, 6]:
			var state = _create_match("russia", ruleset_id, "base_game", seat_count)
			var expected_draw_size = int(expected_draw_sizes[ruleset_id][seat_count])
			runner.assert_true(state.actual_market.size() == 3 and state.futures_market.size() == 3, ruleset_id.capitalize() + " Russia " + str(seat_count) + "P starts with 3 Actual and 3 Future plants")
			runner.assert_true(state.draw_pile.size() == expected_draw_size, ruleset_id.capitalize() + " Russia " + str(seat_count) + "P leaves " + str(expected_draw_size) + " cards in draw_pile")
			var visible_cards = state.actual_market + state.futures_market + state.draw_pile
			runner.assert_true(not visible_cards.has(6) and not visible_cards.has(14), ruleset_id.capitalize() + " Russia " + str(seat_count) + "P removes Plants #06 and #14 before dealing")
			if ruleset_id == "recharged":
				var plug_cards_present = 0
				for card_number in visible_cards:
					if int(card_number) >= 3 and int(card_number) <= 15:
						plug_cards_present += 1
				runner.assert_true(plug_cards_present == 11, "Recharged Russia " + str(seat_count) + "P keeps all 11 remaining plug-back plants")
				var opening_are_plug_cards = true
				for market_plant in state.actual_market + state.futures_market:
					if int(market_plant) < 3 or int(market_plant) > 15:
						opening_are_plug_cards = false
				runner.assert_true(opening_are_plug_cards, "Recharged Russia " + str(seat_count) + "P deals top 6 plug-back plants into the opening market")
	var recharged_state = _create_match("russia", "recharged", "base_game", 3)
	runner.assert_true(not bool(recharged_state.discount_token.active) and int(recharged_state.discount_token.plant_number) == 0, "Recharged Russia does not place the discount token")
	runner.assert_true(not _structured_history_contains(recharged_state, "recharged_discount", "Discount token placed"), "Recharged Russia omits discount token placement log")
	var original_state = _create_match("russia", "original", "base_game", 3)
	original_state.actual_market = [3, 4, 5]
	original_state.futures_market = [7, 8, 9]
	original_state.draw_pile = [20, 21, 0]
	var obsolete_removed = PlantMarket.remove_plants_at_or_below(original_state, 10, GameEngine)
	runner.assert_true(not obsolete_removed and original_state.actual_market == [3, 4, 5] and original_state.futures_market == [7, 8, 9], "Original Russia disables city-count plant obsolescence removal")
	var no_buy_state = _create_match("russia", "original", "base_game", 3)
	no_buy_state.phase = 2
	no_buy_state.round_number = 2
	no_buy_state.actual_market = [3, 4, 5]
	no_buy_state.futures_market = [7, 8, 9]
	no_buy_state.draw_pile = [20, 21, 0]
	no_buy_state.auction.round_passed_seats = [0, 1, 2]
	no_buy_state.auction.bought_this_round = [0, 1, 2]
	no_buy_state.auction.any_plant_sold_this_round = false
	no_buy_state.auction["first_pass_removal_round"] = 2
	no_buy_state.structured_history = []
	no_buy_state.history = []
	AuctionRules._advance_phase_two_turn(no_buy_state, GameEngine)
	runner.assert_true(no_buy_state.actual_market.has(3) and no_buy_state.futures_market.has(9), "Original Russia disables end-of-Phase-2 all-pass plant removal")

func _test_russia_first_pass_removal(runner):
	var round_one_state = _create_match("russia", "original", "base_game", 3)
	var round_one_pass = GameEngine.apply_action(round_one_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(not bool(round_one_pass.get("accepted", true)), "Russia still forbids passing Phase 2 in Round 1")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("russia", ruleset_id, "base_game", 3)
		state.phase = 2
		state.step = 1
		state.round_number = 2
		state.turn_order = [0, 1, 2]
		state.active_turn_position = 0
		state.actual_market = [3, 4, 5]
		state.futures_market = [7, 8, 9]
		state.draw_pile = [20, 21, 22, 0]
		state.auction.active = false
		state.auction.bought_this_round = []
		state.auction.round_passed_seats = []
		state.auction.any_plant_sold_this_round = false
		state.structured_history = []
		state.history = []
		state.action_seq = 0
		for player in state.players:
			player.elektro = 100
		var pass_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
		runner.assert_true(bool(pass_result.get("accepted", false)), ruleset_id.capitalize() + " Russia Round 2 pass is accepted")
		var combined = state.actual_market + state.futures_market
		runner.assert_true(not combined.has(3) and not state.draw_pile.has(3), ruleset_id.capitalize() + " Russia first pass removes lowest Plant #3 from the game")
		runner.assert_true(combined.has(20) and state.draw_pile == [21, 22, 0], ruleset_id.capitalize() + " Russia first pass draws one replacement Plant #20 and re-sorts")
		runner.assert_true(state.actual_market == [4, 5, 7] and state.futures_market == [8, 9, 20], ruleset_id.capitalize() + " Russia first pass re-sorts remaining 3 Actual + 3 Future plants")
		runner.assert_true(_structured_history_contains(state, "market_removal", "[Russia] First pass in Round 2 removed lowest Plant #3 and drew a replacement"), ruleset_id.capitalize() + " Russia first pass logs exact [Russia] explanation")
		var removal_log_count = _benelux_history_count(state, "market_removal", "[Russia] First pass in Round 2")
		var second_pass_state = _create_match("russia", ruleset_id, "base_game", 3)
		second_pass_state.phase = 2
		second_pass_state.step = 1
		second_pass_state.round_number = 2
		second_pass_state.turn_order = [0, 1, 2]
		second_pass_state.active_turn_position = 1
		second_pass_state.actual_market = [4, 5, 7]
		second_pass_state.futures_market = [8, 9, 20]
		second_pass_state.draw_pile = [21, 22, 0]
		second_pass_state.auction["first_pass_removal_round"] = 2
		second_pass_state.structured_history = []
		second_pass_state.history = []
		second_pass_state.action_seq = 0
		second_pass_state.players[0].elektro = 100
		second_pass_state.players[1].elektro = 100
		second_pass_state.players[2].elektro = 100
		var second_pass_result = GameEngine.apply_action(second_pass_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
		runner.assert_true(bool(second_pass_result.get("accepted", false)), ruleset_id.capitalize() + " Russia second pass in the same round is accepted")
		runner.assert_true(second_pass_state.actual_market.has(4) and second_pass_state.draw_pile == [21, 22, 0], ruleset_id.capitalize() + " Russia only removes the smallest plant on the first pass of the round")
		runner.assert_true(_benelux_history_count(second_pass_state, "market_removal", "[Russia] First pass in Round 2") == 0, ruleset_id.capitalize() + " Russia does not repeat removal log on later passes in the round")
		runner.assert_true(removal_log_count == 1, ruleset_id.capitalize() + " Russia logs first-pass removal once")
		var next_round_state = _create_match("russia", ruleset_id, "base_game", 3)
		next_round_state.phase = 2
		next_round_state.step = 1
		next_round_state.round_number = 3
		next_round_state.turn_order = [0, 1, 2]
		next_round_state.active_turn_position = 0
		next_round_state.actual_market = [4, 5, 7]
		next_round_state.futures_market = [8, 9, 20]
		next_round_state.draw_pile = [21, 22, 0]
		next_round_state.auction["first_pass_removal_round"] = 2
		next_round_state.structured_history = []
		next_round_state.history = []
		next_round_state.action_seq = 0
		for player in next_round_state.players:
			player.elektro = 100
		var next_round_pass = GameEngine.apply_action(next_round_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
		runner.assert_true(bool(next_round_pass.get("accepted", false)) and not (next_round_state.actual_market + next_round_state.futures_market).has(4), ruleset_id.capitalize() + " Russia first-pass removal triggers again in a new round")
		runner.assert_true(_structured_history_contains(next_round_state, "market_removal", "[Russia] First pass in Round 3 removed lowest Plant #4 and drew a replacement"), ruleset_id.capitalize() + " Russia logs new round first-pass removal")

func _test_russia_step_three_transition(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("russia", ruleset_id, "base_game", 3)
		state.phase = 2
		state.step = 1
		state.round_number = 2
		state.actual_market = [4, 5, 7]
		state.futures_market = [8, 9]
		state.draw_pile = [0, 21, 22]
		state.structured_history = []
		state.history = []
		state.action_seq = 0
		PlantMarket.draw_replacement(state, 0, GameEngine)
		runner.assert_true(bool(state.get("step_three_pending", false)) and state.futures_market.has(0), ruleset_id.capitalize() + " Russia Step 3 draw in Phase 2 defers Step 3 activation with marker")
		PlantMarket.finalize_step_three_if_pending(state, GameEngine)
		runner.assert_true(int(state.step) == 3 and not bool(state.get("step_three_pending", false)), ruleset_id.capitalize() + " Russia Step 3 activates after Phase 2")
		runner.assert_true(state.actual_market == [5, 7, 8, 9] and state.actual_market.size() == 4 and state.futures_market.is_empty(), ruleset_id.capitalize() + " Russia Step 3 removes lowest Plant #4 and Step 3 card leaving 4 plants in Actual Market")
		runner.assert_true(_structured_history_contains(state, "step_three", "Step 3 activated"), ruleset_id.capitalize() + " Russia logs Step 3 activation")

func _test_russia_replenishment_rules_and_ui(runner):
	var map_definition = VW.Database.get_map("russia")
	var expected_refills = {
		"2": [[2, 3, 2, 1], [2, 4, 2, 1], [4, 3, 3, 1]],
		"3": [[2, 3, 2, 1], [3, 4, 2, 1], [4, 3, 3, 1]],
		"4": [[3, 5, 3, 1], [4, 6, 3, 2], [5, 4, 4, 2]],
		"5": [[4, 5, 4, 2], [5, 7, 3, 3], [6, 5, 5, 2]],
		"6": [[5, 7, 4, 2], [6, 9, 5, 3], [7, 6, 6, 3]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Russia " + str(seat_key) + "P refill table matches official Russia resource supply table")
		var recharged_count_info = GameEngine._player_count_info(map_definition, int(seat_key), "recharged")
		runner.assert_true(recharged_count_info.get("refill", []) == expected_refills[seat_key], "Russia Recharged " + str(seat_key) + "P refill table matches official Russia resource supply table")
	var rules_state = _create_match("russia", "recharged", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Restricted Plant Market: 3 Actual and 3 Futures plants in Steps 1-2, 4 plants in Step 3") >= 0, "Russia RulesReferenceModal shows restricted market sizes")
	runner.assert_true(rules_text.find("Discount Token: disabled on this map") >= 0, "Russia Recharged RulesReferenceModal shows disabled discount token")
	runner.assert_true(rules_text.find("First-Pass Market Removal") >= 0, "Russia RulesReferenceModal explains first-pass removal")
	rules_view.free()
	var ui_state = _create_match("russia", "original", "base_game", 3)
	ui_state.phase = 2
	ui_state.round_number = 2
	ui_state.actual_market = [4, 5, 7]
	ui_state.futures_market = [8, 9, 0]
	var panel = PlantMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(ui_state)
	runner.assert_true(panel._actual_row.get_child_count() == 3, "PlantMarketPanel displays 3 Actual Market cards for Russia")
	runner.assert_true(panel._futures_row.get_child_count() == 2, "PlantMarketPanel skips Step 3 marker and displays 2 Future Market cards for Russia")
	runner.assert_true(str(panel._step_label.text).find("3-plant actual market") >= 0, "PlantMarketPanel labels 3-plant actual market for Russia")
	var all_actual_focusable = true
	for plant_number in [4, 5, 7]:
		var market_card = panel._plant_cards.get(plant_number, null)
		if market_card == null or market_card.focus_mode != Control.FOCUS_ALL:
			all_actual_focusable = false
	runner.assert_true(all_actual_focusable, "PlantMarketPanel keeps all 3 Russia Actual Market cards focusable")
	ui_state.actual_market = [5, 7, 8, 9]
	ui_state.futures_market = []
	ui_state.step = 3
	panel.set_state(ui_state)
	runner.assert_true(panel._actual_row.get_child_count() == 4 and panel._futures_row.get_child_count() == 0, "PlantMarketPanel displays 4-card Step 3 market with no Future Market gaps")
	runner.assert_true(str(panel._step_label.text).find("4-card market") >= 0, "PlantMarketPanel labels 4-card market in Step 3")
	var all_step_three_focusable = true
	for plant_number in [5, 7, 8, 9]:
		var step_three_card = panel._plant_cards.get(plant_number, null)
		if step_three_card == null or step_three_card.focus_mode != Control.FOCUS_ALL:
			all_step_three_focusable = false
	runner.assert_true(all_step_three_focusable, "PlantMarketPanel keeps all 4 Russia Step 3 cards focusable")
	panel.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "russia",
		phase = 2,
		round_number = 2,
		deck_id = "base_game",
		active_seat = 0,
		actual_market = [4, 5, 7],
		futures_market = [8, 9, 20],
		auction = { active = false }
	}
	var private_state = { seat_index = 0, elektro = 100, plants = [] }
	dashboard.update_state(public_state, private_state)
	runner.assert_true(_count_nominate_buttons(dashboard._phase_actions_box) == 3, "ClientDashboardView displays 3 nominate card buttons for Russia Actual Market")
	var all_dashboard_focusable = true
	for child in dashboard._phase_actions_box.get_children():
		if child is BaseButton and child.has_meta("minimum_cost") and child.focus_mode != Control.FOCUS_ALL:
			all_dashboard_focusable = false
	runner.assert_true(all_dashboard_focusable, "ClientDashboardView keeps all 3 Russia nominate cards focusable")
	dashboard.queue_free()
	var step_three_dashboard = ClientDashboardView.new()
	runner.add_child(step_three_dashboard)
	var step_three_public_state = {
		map_id = "russia",
		phase = 2,
		step = 3,
		round_number = 2,
		deck_id = "base_game",
		active_seat = 0,
		actual_market = [5, 7, 8, 9],
		futures_market = [],
		auction = { active = false }
	}
	step_three_dashboard.update_state(step_three_public_state, private_state)
	runner.assert_true(_count_nominate_buttons(step_three_dashboard._phase_actions_box) == 4, "ClientDashboardView displays 4 nominate card buttons for Russia Step 3 market")
	var step_three_dashboard_focusable = true
	for child in step_three_dashboard._phase_actions_box.get_children():
		if child is BaseButton and child.has_meta("minimum_cost") and child.focus_mode != Control.FOCUS_ALL:
			step_three_dashboard_focusable = false
	runner.assert_true(step_three_dashboard_focusable, "ClientDashboardView keeps all 4 Russia Step 3 nominate cards focusable")
	step_three_dashboard.queue_free()

func _test_china_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("china")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "China map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "China map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("china"), "China is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("china"), "China is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [5, 5, 7, 0], "China Original start_resources are [5, 5, 7, 0]")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [5, 5, 7, 0], "China Recharged start_resources are [5, 5, 7, 0]")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("china", ruleset_id, "base_game", 3)
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 12 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 5, ruleset_id.capitalize() + " China Coal starts at 5..8 with 12 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 12 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 5, ruleset_id.capitalize() + " China Oil starts at 5..8 with 12 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 6 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 7, ruleset_id.capitalize() + " China Garbage starts at 7..8 with 6 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 0 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == -1, ruleset_id.capitalize() + " China Uranium starts empty with 0 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 5, 8), ruleset_id.capitalize() + " China Coal bins fill 5..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "oil", 5, 8), ruleset_id.capitalize() + " China Oil bins fill 5..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 7, 8), ruleset_id.capitalize() + " China Garbage bins fill 7..8")
		var all_uranium_empty = true
		for bin_entry in state.resource_market.uranium:
			if int(bin_entry.amount) != 0:
				all_uranium_empty = false
		runner.assert_true(all_uranium_empty, ruleset_id.capitalize() + " China Uranium bins are all empty")
	var expected_refills = {
		"2": [[4, 2, 2, 1], [4, 2, 2, 1], [3, 4, 1, 1]],
		"3": [[5, 3, 2, 1], [5, 3, 2, 1], [3, 4, 1, 1]],
		"4": [[6, 4, 3, 2], [6, 4, 3, 2], [4, 5, 2, 2]],
		"5": [[7, 5, 3, 3], [7, 5, 3, 3], [5, 6, 3, 2]],
		"6": [[9, 6, 5, 3], [9, 6, 5, 3], [6, 7, 3, 3]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "China " + str(seat_key) + "P refill table matches official China resource table")
		var recharged_info = GameEngine._player_count_info(map_definition, int(seat_key), "recharged")
		runner.assert_true(recharged_info.get("refill", []) == expected_refills[seat_key], "China Recharged " + str(seat_key) + "P refill table matches official China resource table")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("no future market") >= 0 and summary_original.find("planned economy") >= 0 and summary_original.find("5, 6") >= 0 and summary_original.find("step 3") >= 0, "China Original rules note explains no Future Market, planned deck, Round 1 deal, and Phase-5 Step 3")
	runner.assert_true(summary_recharged.find("trust") >= 0 and summary_recharged.find("discount token") >= 0 and summary_recharged.find("pruning") >= 0, "China Recharged rules note explains Trust, disabled discount token, and Phase 5 pruning")
	var rules_state = _create_match("china", "recharged", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("No Future Market") >= 0, "China Rules Reference explains No Future Market")
	runner.assert_true(rules_text.find("Planned-Economy Deck") >= 0, "China Rules Reference explains planned-economy deck")
	runner.assert_true(rules_text.find("Deferred Phase 2 Refill") >= 0, "China Rules Reference explains deferred Phase 2 refill")
	runner.assert_true(rules_text.find("Phase-5-Only Step 3") >= 0, "China Rules Reference explains Phase-5-only Step 3")
	runner.assert_true(rules_text.find("Discount Token: disabled on this map") >= 0, "China Recharged Rules Reference reports disabled discount token")
	rules_view.free()
	var setup_state = _create_match("china", "original", "base_game", 3)
	runner.assert_true(_structured_history_contains(setup_state, "map_setup", "planned-economy"), "China setup log explains planned-economy deck setup")

func _test_china_planned_deck_setup(runner):
	var expected_removed = {
		2: [3, 4, 9, 11, 16, 18, 20, 24, 30, 33, 46],
		3: [3, 4, 9, 11, 16, 18, 20, 24, 30, 33, 46],
		4: [3, 4, 11, 18, 24, 33, 46],
		5: [3, 4, 33],
		6: [3, 4, 33]
	}
	var expected_round_one = {
		"original_2": [5, 6],
		"recharged_2": [5, 6, 7],
		"original_3": [5, 6, 7],
		"recharged_3": [5, 6, 7],
		"original_4": [5, 6, 7, 8],
		"recharged_4": [5, 6, 7, 8],
		"original_5": [5, 6, 7, 8, 9],
		"recharged_5": [5, 6, 7, 8, 9],
		"original_6": [5, 6, 7, 8, 9, 10],
		"recharged_6": [5, 6, 7, 8, 9, 10]
	}
	for seat_count in [2, 3, 4, 5, 6]:
		for ruleset_id in ["original", "recharged"]:
			var state = _create_match("china", ruleset_id, "base_game", seat_count)
			var key = ruleset_id + "_" + str(seat_count)
			runner.assert_true(state.actual_market == expected_round_one[key], "China " + ruleset_id.capitalize() + " " + str(seat_count) + "P Round 1 market deals " + str(expected_round_one[key]))
			runner.assert_true(state.futures_market.is_empty(), "China " + ruleset_id.capitalize() + " " + str(seat_count) + "P starts with no Future Market")
			var visible_cards = state.actual_market + state.futures_market + state.draw_pile
			for removed_plant in expected_removed[seat_count]:
				runner.assert_true(not visible_cards.has(removed_plant), "China " + str(seat_count) + "P removes Plant #" + str(removed_plant))
			var low_block = []
			var middle_block = []
			var high_block = []
			var draw_pile = state.draw_pile
			var segment = 0
			for card_index in range(draw_pile.size()):
				var card_number = int(draw_pile[card_index])
				if segment == 0:
					if card_number >= 5 and card_number <= 30:
						low_block.append(card_number)
					else:
						segment = 1
				if segment == 1:
					if card_number == 0 or (card_number >= 31 and card_number <= 35):
						middle_block.append(card_number)
					else:
						segment = 2
				if segment == 2:
					high_block.append(card_number)
			var low_sorted = low_block.duplicate()
			low_sorted.sort()
			runner.assert_true(low_block == low_sorted, "China " + ruleset_id.capitalize() + " " + str(seat_count) + "P draw pile keeps remaining Plants #05..#30 in strict ascending order")
			var all_middle_numbers = []
			for middle_number in middle_block:
				all_middle_numbers.append(int(middle_number))
			var contains_step_three = all_middle_numbers.has(0)
			var middle_sorted = all_middle_numbers.duplicate()
			middle_sorted.sort()
			var expected_middle = [0, 31, 32, 34, 35]
			runner.assert_true(contains_step_three and middle_sorted == expected_middle, "China " + ruleset_id.capitalize() + " " + str(seat_count) + "P middle block contains shuffled Plants #31..#35 plus Step 3")
			var high_sorted = high_block.duplicate()
			high_sorted.sort()
			var expected_high = [36, 37, 38, 39, 40, 42, 44, 46, 50]
			if seat_count <= 4:
				expected_high = [36, 37, 38, 39, 40, 42, 44, 50]
			runner.assert_true(high_sorted == expected_high, "China " + ruleset_id.capitalize() + " " + str(seat_count) + "P bottom block contains shuffled Plants #36..#50")
	var repeated_state = _create_match("china", "original", "base_game", 3)
	var repeated_middle = []
	for middle_card in repeated_state.draw_pile:
		if int(middle_card) == 0 or (int(middle_card) >= 31 and int(middle_card) <= 35):
			repeated_middle.append(int(middle_card))
	runner.assert_true(repeated_middle.has(0) and repeated_middle.size() == 5, "China puts Step 3 inside the middle block rather than at deck bottom")

func _test_china_phase_two_and_depletion(runner):
	var original_state = _create_match("china", "original", "base_game", 3)
	for player_entry in original_state.players:
		player_entry.elektro = 100
	var original_pile = original_state.draw_pile.duplicate()
	var first_offer = int(original_state.actual_market[0])
	var purchase_result = GameEngine.apply_action(original_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = first_offer, bid = first_offer })
	runner.assert_true(bool(purchase_result.get("accepted", false)), "China Round 1 auction nomination is accepted")
	GameEngine.apply_action(original_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(original_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(original_state.players[0].plants.has(first_offer), "China Round 1 auction awards the first plant")
	runner.assert_true(original_state.actual_market == [6, 7], "China does not draw a replacement after a Phase 2 purchase in Step 1")
	runner.assert_true(original_state.draw_pile == original_pile, "China draw pile stays unchanged after a Round 1 purchase")
	runner.assert_true(original_state.futures_market.is_empty(), "China keeps an empty Future Market after a purchase")
	var second_offer = int(original_state.actual_market[0])
	GameEngine.apply_action(original_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = second_offer, bid = second_offer })
	GameEngine.apply_action(original_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(original_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	var third_offer = int(original_state.actual_market[0])
	GameEngine.apply_action(original_state, 2, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = third_offer, bid = third_offer })
	GameEngine.apply_action(original_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(original_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(int(original_state.phase) == 3, "China Round 1 advances cleanly to Phase 3 once all plants are bought")
	runner.assert_true(original_state.actual_market.is_empty(), "China Round 1 ends with an empty market")
	var depleted_state = _create_match("china", "original", "base_game", 3)
	depleted_state.phase = 2
	depleted_state.step = 1
	depleted_state.round_number = 2
	depleted_state.turn_order = [0, 1, 2]
	depleted_state.active_turn_position = 0
	depleted_state.actual_market = [10, 12]
	depleted_state.futures_market = []
	depleted_state.draw_pile = [13, 14, 15, 0]
	depleted_state.auction.active = false
	depleted_state.auction.bought_this_round = []
	depleted_state.auction.round_passed_seats = []
	depleted_state.auction.any_plant_sold_this_round = false
	depleted_state.structured_history = []
	depleted_state.history = []
	depleted_state.action_seq = 0
	for player_entry in depleted_state.players:
		player_entry.elektro = 100
	var depleted_pile = depleted_state.draw_pile.duplicate()
	GameEngine.apply_action(depleted_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 10 })
	GameEngine.apply_action(depleted_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(depleted_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(depleted_state.actual_market == [12] and depleted_state.draw_pile == depleted_pile, "China Round 2 purchase leaves one planned plant without refilling")
	GameEngine.apply_action(depleted_state, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 12, bid = 12 })
	GameEngine.apply_action(depleted_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(depleted_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(int(depleted_state.phase) == 3, "China advances remaining seats to Phase 3 when the market is depleted")
	runner.assert_true(_structured_history_contains(depleted_state, "market_depleted", "[China] Market depleted for this round; remaining seats advance to Phase 3"), "China logs market depletion note when the market empties early")

func _test_china_step_two_replacement(runner):
	var state = _create_match("china", "original", "base_game", 3)
	state.step = 1
	state.phase = 4
	state.actual_market = [8, 10, 12]
	state.futures_market = []
	state.draw_pile = [13, 14, 0]
	state.structured_history = []
	state.history = []
	state.action_seq = 0
	state.players[0].built_cities = ["a", "b", "c", "d", "e", "f", "g"]
	state.players[0].city_score = 7
	BureaucracyRules._finalize_phase_four(state, GameEngine)
	runner.assert_true(int(state.step) == 2, "China triggers Step 2 at 7 cities in 3P")
	runner.assert_true(state.actual_market == [10, 12, 13], "China Step 2 removes the smallest market plant and draws one planned replacement")
	runner.assert_true(state.draw_pile == [14, 0] and state.futures_market.is_empty(), "China Step 2 replacement consumes one card from the planned draw pile")
	runner.assert_true(_structured_history_contains(state, "step_two", "[China] Step 2 replaced lowest Plant #8 with next planned Plant #13"), "China Step 2 logs exact planned replacement message")
	var defer_state = _create_match("china", "original", "base_game", 3)
	defer_state.step = 1
	defer_state.phase = 4
	defer_state.actual_market = [8, 10, 12]
	defer_state.futures_market = []
	defer_state.draw_pile = [0, 31, 32, 34, 35]
	defer_state.structured_history = []
	defer_state.history = []
	defer_state.action_seq = 0
	defer_state.players[0].built_cities = ["a", "b", "c", "d", "e", "f", "g"]
	defer_state.players[0].city_score = 7
	BureaucracyRules._finalize_phase_four(defer_state, GameEngine)
	runner.assert_true(int(defer_state.step) == 2 and bool(defer_state.get("step_three_pending", false)), "China defers Step 3 activation when drawn during the Step 2 replacement")
	runner.assert_true(defer_state.actual_market == [10, 12], "China Step 2 leaves market at two plants when Step 3 card is drawn")
	defer_state.phase = 5
	BureaucracyRules._restock_resources_and_cycle_market(defer_state, GameEngine)
	runner.assert_true(int(defer_state.step) == 3 and defer_state.actual_market.size() == 4, "China activates pending Step 3 during Phase 5")
	runner.assert_true(_structured_history_contains(defer_state, "step_three", "[China] Step 3 activated in Phase 5 (4-plant market active; mid-auction refill enabled)"), "China logs Phase 5 Step 3 activation")

func _test_china_phase_five_refill(runner):
	var refill_cases = [
		{ seat_count = 2, target = 2, minimum = 1, initial = [10, 12, 14, 16], draw_cards = [20, 21, 22, 0], expected_market = [16, 20], expected_pruned = "[#10, #12, #14]", expected_drawn = 1 },
		{ seat_count = 3, target = 2, minimum = 1, initial = [10, 12, 14], draw_cards = [20, 21, 22, 0], expected_market = [14, 20], expected_pruned = "[#10, #12]", expected_drawn = 1 },
		{ seat_count = 4, target = 3, minimum = 2, initial = [10, 12, 14], draw_cards = [20, 21, 22, 0], expected_market = [14, 20, 21], expected_pruned = "[#10, #12]", expected_drawn = 2 },
		{ seat_count = 5, target = 4, minimum = 2, initial = [10, 12, 14, 16], draw_cards = [20, 21, 22, 0], expected_market = [14, 16, 20, 21], expected_pruned = "[#10, #12]", expected_drawn = 2 },
		{ seat_count = 6, target = 5, minimum = 3, initial = [10, 12, 14, 16], draw_cards = [20, 21, 22, 23, 0], expected_market = [14, 16, 20, 21, 22], expected_pruned = "[#10, #12]", expected_drawn = 3 }
	]
	for case_entry in refill_cases:
		var state = _create_match("china", "original", "base_game", int(case_entry.seat_count))
		state.phase = 5
		state.step = 1
		state.actual_market = case_entry.initial.duplicate()
		state.futures_market = []
		state.draw_pile = case_entry.draw_cards.duplicate()
		state.structured_history = []
		state.history = []
		state.action_seq = 0
		var highest_plant = 0
		for market_plant in state.actual_market:
			highest_plant = max(highest_plant, int(market_plant))
		BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
		runner.assert_true(state.actual_market == case_entry.expected_market, "China " + str(case_entry.seat_count) + "P Phase 5 refill draws at least " + str(case_entry.minimum) + " and prunes lowest plants to target " + str(case_entry.target))
		runner.assert_true(not state.actual_market.is_empty() and int(state.actual_market[state.actual_market.size() - 1]) >= highest_plant, "China " + str(case_entry.seat_count) + "P Step 1-2 refill never removes the largest plant")
		var refill_log = _latest_structured_history_entry(state, "market_cycle")
		var logged_summary = str(refill_log.get("summary", ""))
		runner.assert_true(logged_summary.find("[China] Phase 5 planned-economy refill drew " + str(int(case_entry.expected_drawn)) + " plant(s)") >= 0, "China " + str(case_entry.seat_count) + "P refill logs drawn plant count")
		runner.assert_true(logged_summary.find("pruned " + str(case_entry.expected_pruned)) >= 0 and logged_summary.find("target market size " + str(case_entry.target)) >= 0, "China " + str(case_entry.seat_count) + "P refill logs pruned plants and target size")
	var two_player_minimum_state = _create_match("china", "original", "base_game", 2)
	two_player_minimum_state.phase = 5
	two_player_minimum_state.step = 1
	two_player_minimum_state.actual_market = [10, 12]
	two_player_minimum_state.futures_market = []
	two_player_minimum_state.draw_pile = [20, 21, 22, 0]
	two_player_minimum_state.structured_history = []
	two_player_minimum_state.history = []
	two_player_minimum_state.action_seq = 0
	BureaucracyRules._restock_resources_and_cycle_market(two_player_minimum_state, GameEngine)
	runner.assert_true(two_player_minimum_state.actual_market == [12, 20], "China 2P refill draws 1 mandatory plant and prunes lowest to 2 plants")
	var underfilled_state = _create_match("china", "original", "base_game", 4)
	underfilled_state.phase = 5
	underfilled_state.step = 1
	underfilled_state.actual_market = []
	underfilled_state.futures_market = []
	underfilled_state.draw_pile = [20, 21, 22, 0]
	underfilled_state.structured_history = []
	underfilled_state.history = []
	underfilled_state.action_seq = 0
	BureaucracyRules._restock_resources_and_cycle_market(underfilled_state, GameEngine)
	runner.assert_true(underfilled_state.actual_market == [20, 21, 22], "China 4P refill continues drawing beyond min_draw until reaching target size 3")
	var refill_log = _latest_structured_history_entry(underfilled_state, "market_cycle")
	runner.assert_true(str(refill_log.get("summary", "")).find("drew 3 plant(s) and pruned [] to target market size 3") >= 0, "China refill log reports extra draws to target size with empty prune list")

func _test_china_step_three_activation(runner):
	var state = _create_match("china", "original", "base_game", 3)
	state.phase = 5
	state.step = 1
	state.actual_market = [10, 12, 14, 16]
	state.futures_market = []
	state.draw_pile = [0, 31, 32, 34, 35, 36]
	state.structured_history = []
	state.history = []
	state.action_seq = 0
	PlantMarket.draw_replacement(state, 0, GameEngine)
	runner.assert_true(int(state.step) == 3 and not bool(state.get("step_three_pending", false)), "China Step 3 card activates in Phase 5")
	runner.assert_true(state.actual_market == [12, 14, 16, 31], "China Phase 5 Step 3 activation removes smallest plant and draws up to four plants")
	runner.assert_true(state.draw_pile == [32, 34, 35, 36], "China Step 3 activation draws only enough plants to reach four")
	runner.assert_true(_structured_history_contains(state, "step_three", "[China] Step 3 activated in Phase 5 (4-plant market active; mid-auction refill enabled)"), "China logs exact Step 3 Phase 5 activation message")
	var phase_two_state = _create_match("china", "original", "base_game", 3)
	phase_two_state.phase = 2
	phase_two_state.step = 3
	phase_two_state.round_number = 2
	phase_two_state.turn_order = [0, 1, 2]
	phase_two_state.active_turn_position = 0
	phase_two_state.actual_market = [12, 14, 16, 31]
	phase_two_state.futures_market = []
	phase_two_state.draw_pile = [32, 34, 35, 36]
	phase_two_state.auction.active = false
	phase_two_state.auction.bought_this_round = []
	phase_two_state.auction.round_passed_seats = []
	phase_two_state.auction.any_plant_sold_this_round = false
	phase_two_state.structured_history = []
	phase_two_state.history = []
	phase_two_state.action_seq = 0
	for player_entry in phase_two_state.players:
		player_entry.elektro = 100
	GameEngine.apply_action(phase_two_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 12, bid = 12 })
	GameEngine.apply_action(phase_two_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(phase_two_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(phase_two_state.actual_market == [14, 16, 31, 32], "China Step 3 resumes immediate mid-Phase-2 replacement draws keeping four plants")
	runner.assert_true(phase_two_state.draw_pile == [34, 35, 36], "China Step 3 mid-auction replacement consumes one plant from the supply")
	var step_three_cycle_state = _create_match("china", "original", "base_game", 3)
	step_three_cycle_state.phase = 5
	step_three_cycle_state.step = 3
	step_three_cycle_state.actual_market = [12, 14, 16, 31]
	step_three_cycle_state.futures_market = []
	step_three_cycle_state.draw_pile = [32, 34, 35, 36]
	step_three_cycle_state.structured_history = []
	step_three_cycle_state.history = []
	step_three_cycle_state.action_seq = 0
	BureaucracyRules._restock_resources_and_cycle_market(step_three_cycle_state, GameEngine)
	runner.assert_true(step_three_cycle_state.actual_market == [14, 16, 31, 32], "China Step 3 Phase 5 removes smallest plant and replaces with one new plant")
	runner.assert_true(_structured_history_contains(step_three_cycle_state, "market_cycle", "[China] Step 3 Phase 5 replaced lowest Plant #12 with Plant #32"), "China Step 3 Phase 5 logs lowest-plant replacement")

func _test_china_trust_claim(runner):
	var pass_state = _create_match("china", "recharged", "base_game", 2)
	runner.assert_true(pass_state.actual_market == [5, 6, 7] and pass_state.futures_market.is_empty(), "China Recharged 2P Round 1 deals three plants with the Trust and no Future Market")
	pass_state.phase = 2
	pass_state.step = 1
	pass_state.round_number = 2
	pass_state.actual_market = [10, 12]
	pass_state.futures_market = []
	pass_state.draw_pile = [14, 15, 0]
	pass_state.trust.plants = []
	pass_state.trust.phase_two_triggered_round = 0
	pass_state.auction.active = false
	pass_state.auction.bought_this_round = []
	pass_state.auction.round_passed_seats = []
	pass_state.structured_history = []
	pass_state.history = []
	pass_state.action_seq = 0
	AuctionRules.pass_nomination(pass_state, 0, GameEngine)
	runner.assert_true(pass_state.trust.plants == [12], "China Trust claims the second (higher-numbered) planned plant after first human passes")
	runner.assert_true(pass_state.actual_market == [10], "China Trust claim removes the higher plant from the two-plant market")
	runner.assert_true(pass_state.draw_pile == [14, 15, 0], "China Trust claim does not draw a replacement")
	runner.assert_true(_structured_history_contains(pass_state, "trust_claim", "[China - Trust] Claimed second planned plant #12"), "China Trust logs exact second planned plant claim")
	var purchase_state = _create_match("china", "recharged", "base_game", 2)
	purchase_state.phase = 2
	purchase_state.step = 1
	purchase_state.round_number = 2
	purchase_state.turn_order = [0, 1]
	purchase_state.active_turn_position = 0
	purchase_state.actual_market = [10, 12]
	purchase_state.futures_market = []
	purchase_state.draw_pile = [14, 15, 0]
	purchase_state.trust.plants = []
	purchase_state.trust.phase_two_triggered_round = 0
	purchase_state.auction.active = false
	purchase_state.auction.bought_this_round = []
	purchase_state.auction.round_passed_seats = []
	purchase_state.auction.any_plant_sold_this_round = false
	purchase_state.structured_history = []
	purchase_state.history = []
	purchase_state.action_seq = 0
	for player_entry in purchase_state.players:
		player_entry.elektro = 100
	GameEngine.apply_action(purchase_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 10, bid = 10 })
	GameEngine.apply_action(purchase_state, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(purchase_state.trust.plants == [12], "China Trust claims the higher planned plant after first human purchase")
	runner.assert_true(purchase_state.draw_pile == [14, 15, 0], "China Trust claim after purchase leaves the planned draw pile unchanged")
	runner.assert_true(_structured_history_contains(purchase_state, "trust_claim", "[China - Trust] Claimed second planned plant #12"), "China Trust logs claim after human purchase")
	runner.assert_true(_structured_history_contains(purchase_state, "market_depleted", "[China] Market depleted for this round; remaining seats advance to Phase 3"), "China 2P market depletion after Trust claim logs and advances to Phase 3")


func _create_japan_match(ruleset_id, seat_count, active_regions = []):
	var japan_regions = active_regions
	if japan_regions.is_empty():
		japan_regions = ["region_1", "region_2", "region_3", "region_4", "region_5"]
	return GameEngine.create_match({
		map_id = "japan",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = japan_regions.duplicate(),
		seats = _build_seats(seat_count)
	})

func _prepare_japan_build_state(ruleset_id, seat_count, step, round_number):
	var state = _create_japan_match(ruleset_id, seat_count)
	state.phase = 4
	state.step = step
	state.round_number = round_number
	state.turn_order = []
	for seat_index in range(seat_count):
		state.turn_order.append(seat_index)
		state.players[seat_index].elektro = 100
		state.players[seat_index].built_cities = []
		state.players[seat_index].network_starts = []
		state.players[seat_index].city_score = 0
	state.active_turn_position = 0
	state.city_occupancy = {}
	return state

func _test_japan_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("japan")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Japan map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Japan map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("japan"), "Japan is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("japan"), "Japan is selectable under Recharged ruleset")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [2, 4, 6, 12], "Japan Original start_resources are Coal 2, Oil 4, Garbage 6, Uranium 12")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [2, 4, 6, 12], "Japan Recharged start_resources are Coal 2, Oil 4, Garbage 6, Uranium 12")
	runner.assert_true(bool(map_definition.rule_overrides.get("restricted_starting_cities", false)), "Japan enables restricted starting cities")
	runner.assert_true(int(map_definition.rule_overrides.get("max_separate_networks", 0)) == 2, "Japan allows 2 separate networks")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_japan_match(ruleset_id, 3)
		runner.assert_true(str(state.map_id) == "japan", ruleset_id.capitalize() + " Japan match records map_id japan")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 21 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 2, ruleset_id.capitalize() + " Japan Coal starts at 2..8 with 21 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 15 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 4, ruleset_id.capitalize() + " Japan Oil starts at 4..8 with 15 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 9 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 6, ruleset_id.capitalize() + " Japan Garbage starts at 6..8 with 9 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 3 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 12, ruleset_id.capitalize() + " Japan Uranium starts at 12..16 with 3 tokens")
		runner.assert_true(_market_matches_fill(state.resource_market, "coal", 2, 8), ruleset_id.capitalize() + " Japan Coal bins fill 2..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "oil", 4, 8), ruleset_id.capitalize() + " Japan Oil bins fill 4..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 6, 8), ruleset_id.capitalize() + " Japan Garbage bins fill 6..8")
		runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 12, 16), ruleset_id.capitalize() + " Japan Uranium bins fill 12..16")
	var expected_refills = {
		"2": [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]],
		"3": [[4, 2, 1, 1], [5, 3, 2, 1], [3, 4, 3, 1]],
		"4": [[5, 3, 2, 1], [6, 4, 3, 2], [4, 5, 4, 2]],
		"5": [[5, 4, 3, 2], [7, 5, 3, 3], [5, 6, 5, 2]],
		"6": [[7, 5, 3, 2], [9, 6, 5, 3], [6, 7, 6, 3]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Japan " + str(seat_key) + "P refill table matches official Japan resource table")
		var recharged_info = GameEngine._player_count_info(map_definition, int(seat_key), "recharged")
		runner.assert_true(recharged_info.get("refill", []) == expected_refills[seat_key], "Japan Recharged " + str(seat_key) + "P refill table matches official Japan resource table")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("two separate networks") >= 0 and summary_original.find("starting cities") >= 0 and summary_original.find("small") >= 0, "Japan Original rules note explains dual networks, starting cities, and small cities")
	runner.assert_true(summary_recharged.find("trust") >= 0 and summary_recharged.find("default starting cities") >= 0 and summary_recharged.find("15") >= 0, "Japan Recharged rules note explains Trust addendum, disabled Default Starting Cities, and small city costs")
	var rules_state = _create_japan_match("original", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Dual Networks & Restricted Starting Cities") >= 0 and rules_text.find("Fukuoka, Kobe, Osaka, Sapporo, Tokyo, Yokohama") >= 0, "Japan Rules Reference explains dual networks and the 6 starting cities")
	runner.assert_true(rules_text.find("Custom City Slots") >= 0 and rules_text.find("10/10/20") >= 0 and rules_text.find("15/20") >= 0, "Japan Rules Reference explains custom city slot costs")
	runner.assert_true(rules_text.find("Default Starting Cities variant: disabled") >= 0, "Japan Rules Reference explains disabled Default Starting Cities variant")
	rules_view.free()

func _test_japan_slot_metadata_and_helpers(runner):
	var map_definition = VW.Database.get_map("japan")
	var starting_city_ids = ["fukuoka", "kobe", "osaka", "sapporo", "tokyo", "yokohama"]
	for city_id in starting_city_ids:
		var city_definition = map_definition.cities[city_id]
		runner.assert_true(bool(city_definition.get("is_starting_city", false)), "Japan marks " + city_id + " as a starting city")
		runner.assert_true(city_definition.get("slot_costs", []) == [10, 10, 20], "Japan gives " + city_id + " slot costs [10, 10, 20]")
		runner.assert_true(city_definition.get("slot_min_steps", []) == [1, 1, 3], "Japan gives " + city_id + " slot min steps [1, 1, 3]")
	var early_small_ids = ["koriyama", "hamamatsu", "kochi", "oita"]
	for city_id in early_small_ids:
		var city_definition = map_definition.cities[city_id]
		runner.assert_true(not bool(city_definition.get("is_starting_city", true)), "Japan early small city " + city_id + " is not a starting city")
		runner.assert_true(city_definition.get("slot_costs", []) == [10, 15], "Japan early small city " + city_id + " has slot costs [10, 15]")
		runner.assert_true(city_definition.get("slot_min_steps", []) == [1, 2], "Japan early small city " + city_id + " has slot min steps [1, 2]")
	var step_two_small_ids = ["morioka", "saitama", "toyama", "matsue", "miyazaki"]
	for city_id in step_two_small_ids:
		var city_definition = map_definition.cities[city_id]
		runner.assert_true(not bool(city_definition.get("is_starting_city", true)), "Japan Step 2 small city " + city_id + " is not a starting city")
		runner.assert_true(city_definition.get("slot_costs", []) == [15, 20], "Japan Step 2 small city " + city_id + " has slot costs [15, 20]")
		runner.assert_true(city_definition.get("slot_min_steps", []) == [2, 3], "Japan Step 2 small city " + city_id + " has slot min steps [2, 3]")
	var standard_city = map_definition.cities["nagoya"]
	runner.assert_true(not bool(standard_city.get("is_starting_city", true)) and standard_city.get("slot_costs", []) == [10, 15, 20] and standard_city.get("slot_min_steps", []) == [1, 2, 3], "Japan standard city defaults to slots [10, 15, 20] at steps [1, 2, 3]")
	runner.assert_true(MapGraph.get_city_slot_costs(map_definition, "tokyo") == [10, 10, 20], "MapGraph.get_city_slot_costs returns custom Tokyo slots")
	runner.assert_true(MapGraph.get_city_slot_min_steps(map_definition, "saitama") == [2, 3], "MapGraph.get_city_slot_min_steps returns custom Saitama steps")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "tokyo", 0, 1) == 10, "Tokyo first slot costs 10 in Step 1")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "tokyo", 1, 1) == 10, "Tokyo second slot costs 10 in Step 1")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "tokyo", 2, 1) == -1, "Tokyo third slot is locked in Step 1")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "tokyo", 2, 2) == -1, "Tokyo third slot is locked in Step 2")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "tokyo", 2, 3) == 20, "Tokyo third slot costs 20 in Step 3")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "tokyo", 3, 3) == -1, "Tokyo rejects a fourth house")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "koriyama", 0, 1) == 10, "Early small city first slot costs 10 in Step 1")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "koriyama", 1, 1) == -1, "Early small city second slot is locked in Step 1")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "koriyama", 1, 2) == 15, "Early small city second slot costs 15 in Step 2")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "koriyama", 2, 3) == -1, "Early small city rejects a third house")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "saitama", 0, 1) == -1, "Step 2 small city is locked in Step 1")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "saitama", 0, 2) == 15, "Step 2 small city first slot costs 15 in Step 2")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "saitama", 1, 2) == -1, "Step 2 small city second slot is locked in Step 2")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "saitama", 1, 3) == 20, "Step 2 small city second slot costs 20 in Step 3")
	runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, "saitama", 2, 3) == -1, "Step 2 small city rejects a third house")

func _test_japan_round_one_dual_networks(runner):
	var map_definition = VW.Database.get_map("japan")
	var state = _prepare_japan_build_state("original", 3, 1, 1)
	var rejected_non_starting = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "asahikawa" })
	runner.assert_true(not bool(rejected_non_starting.get("accepted", true)) and state.players[0].built_cities.is_empty() and int(state.players[0].elektro) == 100, "Japan Round 1 rejects building in a non-starting city")
	var dual_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_ids = ["tokyo", "osaka"] })
	runner.assert_true(bool(dual_result.get("accepted", false)) and state.players[0].built_cities == ["tokyo", "osaka"], "Japan Round 1 builds in two different starting cities in one turn")
	runner.assert_true(int(state.players[0].elektro) == 80 and state.players[0].network_starts == ["tokyo", "osaka"], "Japan Round 1 dual network start costs 10 + 10 Elektro and tracks both network starts")
	runner.assert_true(_structured_history_contains(state, "network_start", "[Japan] Started Network #1 in Tokyo (10E starting slot)"), "Japan logs starting Network #1 in Tokyo")
	runner.assert_true(_structured_history_contains(state, "network_start", "[Japan] Started Network #2 in Osaka (10E starting slot)"), "Japan logs starting Network #2 in Osaka")
	var shared_state = _prepare_japan_build_state("original", 3, 1, 1)
	var first_house_result = GameEngine.apply_action(shared_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "fukuoka" })
	runner.assert_true(bool(first_house_result.get("accepted", false)) and int(shared_state.players[0].elektro) == 90 and shared_state.city_occupancy.get("fukuoka", []) == [0], "Japan first player occupies one 10 Elektro slot in Fukuoka")
	var same_player_repeat = GameEngine.apply_action(shared_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "fukuoka" })
	runner.assert_true(not bool(same_player_repeat.get("accepted", true)) and shared_state.players[0].built_cities == ["fukuoka"], "Japan forbids a single player from owning two houses in the same city")
	shared_state.active_turn_position = 1
	var second_house_result = GameEngine.apply_action(shared_state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "fukuoka" })
	runner.assert_true(bool(second_house_result.get("accepted", false)) and int(shared_state.players[1].elektro) == 90 and shared_state.city_occupancy.get("fukuoka", []) == [0, 1], "Japan lets two different players occupy both 10 Elektro slots of Fukuoka in Step 1")
	var cart_state = _prepare_japan_build_state("original", 3, 1, 1)
	var invalid_round_one_cart = MapGraph.calculate_staged_cart(map_definition, cart_state, 0, [], ["asahikawa"])
	runner.assert_true(not bool(invalid_round_one_cart.valid), "Japan Round 1 staged cart rejects non-starting cities")
	var valid_round_one_cart = MapGraph.calculate_staged_cart(map_definition, cart_state, 0, [], ["tokyo", "osaka"])
	runner.assert_true(bool(valid_round_one_cart.valid) and int(valid_round_one_cart.total_cost) == 20 and valid_round_one_cart.ordered_cities == ["tokyo", "osaka"], "Japan Round 1 staged cart accepts two starting cities at 10 Elektro each")
	runner.assert_true(valid_round_one_cart.items.size() == 2 and bool(valid_round_one_cart.items[0].is_network_start) and bool(valid_round_one_cart.items[1].is_network_start), "Japan Round 1 staged cart marks both starting cities as network starts")
	var too_many_round_one_cart = MapGraph.calculate_staged_cart(map_definition, cart_state, 0, [], ["tokyo", "osaka", "kobe"])
	runner.assert_true(not bool(too_many_round_one_cart.valid), "Japan Round 1 staged cart rejects starting more than two networks")

func _test_japan_round_two_expansion_and_network_starts(runner):
	var map_definition = VW.Database.get_map("japan")
	var expand_state = _prepare_japan_build_state("original", 3, 1, 2)
	expand_state.players[0].built_cities = ["tokyo"]
	expand_state.players[0].network_starts = ["tokyo"]
	expand_state.players[0].city_score = 1
	expand_state.city_occupancy["tokyo"] = [0]
	var expand_result = GameEngine.apply_action(expand_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "chiba" })
	runner.assert_true(bool(expand_result.get("accepted", false)) and int(expand_state.players[0].elektro) == 86, "Japan Round 2 expands from Tokyo to Chiba paying 4 connection + 10 slot")
	runner.assert_true(str(expand_result.get("detail", "")).find("Connection 4 elektro + Slot 10 elektro = 14 elektro") >= 0 and expand_state.players[0].network_starts == ["tokyo"], "Japan Round 2 expansion keeps the original network start list")
	var second_network_state = _prepare_japan_build_state("original", 3, 1, 2)
	second_network_state.players[0].built_cities = ["tokyo"]
	second_network_state.players[0].network_starts = ["tokyo"]
	second_network_state.players[0].city_score = 1
	second_network_state.city_occupancy["tokyo"] = [0]
	var second_network_result = GameEngine.apply_action(second_network_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "osaka" })
	runner.assert_true(bool(second_network_result.get("accepted", false)) and int(second_network_state.players[0].elektro) == 90, "Japan Round 2 starts a second network in Osaka for 0 connection + 10 slot")
	runner.assert_true(second_network_state.players[0].network_starts == ["tokyo", "osaka"], "Japan Round 2 records the second network start in Osaka")
	runner.assert_true(_structured_history_contains(second_network_state, "network_start", "[Japan] Started Network #2 in Osaka (10E starting slot)"), "Japan logs starting Network #2 in Osaka during Round 2")
	var full_state = _prepare_japan_build_state("original", 3, 1, 2)
	full_state.players[0].built_cities = ["chiba"]
	full_state.players[0].network_starts = ["chiba"]
	for starting_city_id in ["fukuoka", "kobe", "osaka", "sapporo", "tokyo", "yokohama"]:
		full_state.city_occupancy[starting_city_id] = [1, 2]
	var all_full_starting = true
	for starting_city_id in ["fukuoka", "kobe", "osaka", "sapporo", "tokyo", "yokohama"]:
		if MapGraph.city_build_cost(map_definition, full_state, 0, starting_city_id) >= 0:
			all_full_starting = false
	runner.assert_true(all_full_starting, "Japan returns -1 for every starting city once all starting city slots are full")
	var full_result = GameEngine.apply_action(full_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "osaka" })
	runner.assert_true(not bool(full_result.get("accepted", true)) and full_state.players[0].network_starts == ["chiba"], "Japan rejects starting a second network when every starting city slot is occupied")
	var connected_starting_state = _prepare_japan_build_state("original", 3, 1, 2)
	connected_starting_state.players[0].built_cities = ["tokyo", "osaka"]
	connected_starting_state.players[0].network_starts = ["tokyo", "osaka"]
	connected_starting_state.players[0].city_score = 2
	connected_starting_state.city_occupancy["tokyo"] = [0]
	connected_starting_state.city_occupancy["osaka"] = [0]
	var connected_starting_result = GameEngine.apply_action(connected_starting_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "yokohama" })
	runner.assert_true(bool(connected_starting_result.get("accepted", false)) and int(connected_starting_state.players[0].elektro) == 90, "Japan with two networks expands into an open starting city via its 0-cost connection")
	runner.assert_true(connected_starting_state.players[0].network_starts == ["tokyo", "osaka"], "Japan connecting into a starting city after two networks does not add a network start")
	var cart_state = _prepare_japan_build_state("original", 3, 1, 2)
	cart_state.players[0].built_cities = ["tokyo"]
	cart_state.players[0].network_starts = ["tokyo"]
	cart_state.city_occupancy["tokyo"] = [0]
	var mixed_cart = MapGraph.calculate_staged_cart(map_definition, cart_state, 0, ["tokyo"], ["osaka", "chiba"])
	runner.assert_true(bool(mixed_cart.valid) and int(mixed_cart.total_cost) == 24, "Japan mixed Round 2 staged cart totals 10 for Network #2 plus 14 for Chiba")
	runner.assert_true(mixed_cart.ordered_cities == ["osaka", "chiba"], "Japan mixed staged cart orders the free network start before the connected expansion")
	runner.assert_true(bool(mixed_cart.items[0].is_network_start) and int(mixed_cart.items[0].connection_cost) == 0 and int(mixed_cart.items[0].slot_cost) == 10, "Japan mixed staged cart first item is the 0 connection second network start")
	runner.assert_true(not bool(mixed_cart.items[1].is_network_start) and int(mixed_cart.items[1].connection_cost) == 4 and int(mixed_cart.items[1].slot_cost) == 10, "Japan mixed staged cart second item is the connected expansion")

func _test_japan_small_city_slots(runner):
	var map_definition = VW.Database.get_map("japan")
	var early_step_one_state = _prepare_japan_build_state("original", 3, 1, 2)
	early_step_one_state.players[0].built_cities = ["sendai"]
	early_step_one_state.players[0].network_starts = ["sendai"]
	early_step_one_state.city_occupancy["sendai"] = [0]
	var early_step_one_result = GameEngine.apply_action(early_step_one_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "koriyama" })
	runner.assert_true(bool(early_step_one_result.get("accepted", false)) and int(early_step_one_state.players[0].elektro) == 83, "Japan early small city Koriyama costs 7 connection + 10 slot in Step 1")
	runner.assert_true(str(early_step_one_result.get("detail", "")).find("Connection 7 elektro + Slot 10 elektro = 17 elektro") >= 0, "Japan early small city Step 1 detail reports the 10 Elektro slot")
	var early_step_one_locked_state = _prepare_japan_build_state("original", 3, 1, 2)
	early_step_one_locked_state.players[0].built_cities = ["sendai"]
	early_step_one_locked_state.players[0].network_starts = ["sendai"]
	early_step_one_locked_state.city_occupancy["sendai"] = [0]
	early_step_one_locked_state.city_occupancy["koriyama"] = [1]
	var early_step_one_locked_result = GameEngine.apply_action(early_step_one_locked_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "koriyama" })
	runner.assert_true(not bool(early_step_one_locked_result.get("accepted", true)), "Japan early small city rejects a second house in Step 1")
	var early_step_two_state = _prepare_japan_build_state("original", 3, 2, 2)
	early_step_two_state.players[0].built_cities = ["sendai"]
	early_step_two_state.players[0].network_starts = ["sendai"]
	early_step_two_state.city_occupancy["sendai"] = [0]
	early_step_two_state.city_occupancy["koriyama"] = [1]
	var early_step_two_result = GameEngine.apply_action(early_step_two_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "koriyama" })
	runner.assert_true(bool(early_step_two_result.get("accepted", false)) and int(early_step_two_state.players[0].elektro) == 78, "Japan early small city Koriyama second house costs 7 connection + 15 slot in Step 2")
	runner.assert_true(str(early_step_two_result.get("detail", "")).find("Connection 7 elektro + Slot 15 elektro = 22 elektro") >= 0, "Japan early small city Step 2 detail reports the 15 Elektro slot")
	var early_full_state = _prepare_japan_build_state("original", 3, 3, 2)
	early_full_state.players[0].built_cities = ["sendai"]
	early_full_state.players[0].network_starts = ["sendai"]
	early_full_state.city_occupancy["sendai"] = [0]
	early_full_state.city_occupancy["koriyama"] = [1, 2]
	runner.assert_true(MapGraph.city_build_cost(map_definition, early_full_state, 0, "koriyama") == -1, "Japan early small city rejects a third house in Step 3")
	var early_full_result = GameEngine.apply_action(early_full_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "koriyama" })
	runner.assert_true(not bool(early_full_result.get("accepted", true)), "Japan early small city action rejects a third house in Step 3")
	var step_two_locked_state = _prepare_japan_build_state("original", 3, 1, 2)
	step_two_locked_state.players[0].built_cities = ["tokyo"]
	step_two_locked_state.players[0].network_starts = ["tokyo"]
	step_two_locked_state.city_occupancy["tokyo"] = [0]
	runner.assert_true(MapGraph.city_build_cost(map_definition, step_two_locked_state, 0, "saitama") == -1, "Japan Step 2 small city Saitama is unbuildable in Step 1")
	var step_two_locked_result = GameEngine.apply_action(step_two_locked_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "saitama" })
	runner.assert_true(not bool(step_two_locked_result.get("accepted", true)), "Japan Step 2 small city action rejects building in Step 1")
	var step_two_step_two_state = _prepare_japan_build_state("original", 3, 2, 2)
	step_two_step_two_state.players[0].built_cities = ["tokyo"]
	step_two_step_two_state.players[0].network_starts = ["tokyo"]
	step_two_step_two_state.city_occupancy["tokyo"] = [0]
	var step_two_step_two_result = GameEngine.apply_action(step_two_step_two_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "saitama" })
	runner.assert_true(bool(step_two_step_two_result.get("accepted", false)) and int(step_two_step_two_state.players[0].elektro) == 85, "Japan Step 2 small city Saitama costs 0 connection + 15 slot in Step 2")
	runner.assert_true(str(step_two_step_two_result.get("detail", "")).find("Connection 0 elektro + Slot 15 elektro = 15 elektro") >= 0, "Japan Step 2 small city Step 2 detail reports the 15 Elektro slot")
	var step_two_step_three_state = _prepare_japan_build_state("original", 3, 3, 2)
	step_two_step_three_state.players[0].built_cities = ["tokyo"]
	step_two_step_three_state.players[0].network_starts = ["tokyo"]
	step_two_step_three_state.city_occupancy["tokyo"] = [0]
	step_two_step_three_state.city_occupancy["saitama"] = [1]
	var step_two_step_three_result = GameEngine.apply_action(step_two_step_three_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "saitama" })
	runner.assert_true(bool(step_two_step_three_result.get("accepted", false)) and int(step_two_step_three_state.players[0].elektro) == 80, "Japan Step 2 small city Saitama second house costs 0 connection + 20 slot in Step 3")
	runner.assert_true(str(step_two_step_three_result.get("detail", "")).find("Connection 0 elektro + Slot 20 elektro = 20 elektro") >= 0, "Japan Step 2 small city Step 3 detail reports the 20 Elektro slot")
	var step_two_full_state = _prepare_japan_build_state("original", 3, 3, 2)
	step_two_full_state.players[0].built_cities = ["tokyo"]
	step_two_full_state.players[0].network_starts = ["tokyo"]
	step_two_full_state.city_occupancy["tokyo"] = [0]
	step_two_full_state.city_occupancy["saitama"] = [1, 2]
	runner.assert_true(MapGraph.city_build_cost(map_definition, step_two_full_state, 0, "saitama") == -1, "Japan Step 2 small city rejects a third house in Step 3")
	var step_two_full_result = GameEngine.apply_action(step_two_full_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "saitama" })
	runner.assert_true(not bool(step_two_full_result.get("accepted", true)), "Japan Step 2 small city action rejects a third house in Step 3")

func _test_japan_trust_addendum(runner):
	var map_definition = VW.Database.get_map("japan")
	var trust_state = _create_japan_match("recharged", 2)
	runner.assert_true(RechargedTrust.has_trust(trust_state), "Japan Recharged 2P creates the Trust opponent")
	runner.assert_true(trust_state.trust.built_cities.size() == 6, "Japan Trust places 6 setup houses")
	var trust_house_count = 0
	var starting_trust_house_count = 0
	for city_id in trust_state.city_occupancy.keys():
		var occupants = trust_state.city_occupancy[city_id]
		if occupants.has(RechargedTrust.TRUST_OCCUPANT):
			trust_house_count += 1
			if MapGraph.is_starting_city(map_definition, city_id):
				starting_trust_house_count += 1
	runner.assert_true(trust_house_count == 6, "Japan Trust setup occupies 6 cities")
	runner.assert_true(starting_trust_house_count >= 1 and starting_trust_house_count <= 2, "Japan Trust setup places at most 2 houses in starting cities")
	runner.assert_true(int(trust_state.trust.supply_houses) == 10, "Japan Trust keeps 10 houses in supply after setup")
	var human_state = _create_japan_match("recharged", 2)
	human_state.phase = 4
	human_state.step = 1
	human_state.round_number = 1
	human_state.turn_order = [0, 1]
	human_state.active_turn_position = 0
	human_state.players[0].elektro = 100
	var unoccupied_starting_city = ""
	for city_id in map_definition.cities.keys():
		if MapGraph.is_starting_city(map_definition, city_id) and not human_state.city_occupancy.get(city_id, []).has(RechargedTrust.TRUST_OCCUPANT):
			unoccupied_starting_city = str(city_id)
			break
	runner.assert_true(unoccupied_starting_city != "", "Japan Trust leaves at least one starting city without a setup house")
	var trust_supply_before = int(human_state.trust.supply_houses)
	var human_build_result = GameEngine.apply_action(human_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = unoccupied_starting_city })
	runner.assert_true(bool(human_build_result.get("accepted", false)) and int(human_state.players[0].elektro) == 90, "Japan human starts their first house in a starting city")
	var human_starting_occupants = human_state.city_occupancy.get(unoccupied_starting_city, [])
	runner.assert_true(human_starting_occupants == [0], "Japan Trust does not place a 15 Elektro house in a starting city where a human built their first house")
	runner.assert_true(int(human_state.trust.supply_houses) == trust_supply_before and not human_state.trust.built_cities.has(unoccupied_starting_city), "Japan Trust keeps its supply houses and built city list unchanged for starting city builds")
	var non_starting_state = _create_japan_match("recharged", 2)
	var non_starting_blocked = RechargedTrust.on_human_built_empty_city(non_starting_state, "asahikawa", map_definition, GameEngine)
	runner.assert_true(non_starting_blocked and non_starting_state.city_occupancy.get("asahikawa", []).has(RechargedTrust.TRUST_OCCUPANT), "Japan Trust still blocks empty non-starting cities built by humans")

func _test_japan_city_slot_rendering(runner):
	const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
	const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")
	var map_definition = VW.Database.get_map("japan")
	var state = _prepare_japan_build_state("original", 3, 1, 1)
	var map_view = MapBoardView.new()
	runner.add_child(map_view)
	map_view.set_state(map_definition, state)
	var tokyo_plaque = map_view._city_plaques.get("tokyo", null)
	runner.assert_true(tokyo_plaque != null and tokyo_plaque.get_meta("slot_costs", []) == [10, 10], "Japan Step 1 Tokyo plaque displays both 10 Elektro starting slots")
	runner.assert_true(bool(tokyo_plaque.get_meta("is_starting_city", false)) and tokyo_plaque.find_child("StartingCityBadge", true, false) != null, "Japan Tokyo plaque shows the starting city highlight badge")
	runner.assert_true(tokyo_plaque.get_meta("locked_slot_count", 0) == 1 and tokyo_plaque.find_child("LockedSlotLabel_2", true, false) is Label, "Japan Tokyo plaque shows a locked indicator for its Step 3 slot in Step 1")
	var koriyama_plaque = map_view._city_plaques.get("koriyama", null)
	runner.assert_true(koriyama_plaque != null and koriyama_plaque.get_meta("slot_costs", []) == [10] and koriyama_plaque.get_meta("locked_slot_count", 0) == 1, "Japan Step 1 Koriyama plaque displays 10 Elektro and locks its Step 2 15 Elektro slot")
	var koriyama_locked_label = koriyama_plaque.find_child("LockedSlotLabel_1", true, false)
	runner.assert_true(koriyama_locked_label is Label and koriyama_locked_label.text == "X", "Japan Koriyama locked slot shows the X indicator")
	var saitama_plaque = map_view._city_plaques.get("saitama", null)
	runner.assert_true(saitama_plaque != null and saitama_plaque.get_meta("slot_costs", []) == [] and saitama_plaque.get_meta("locked_slot_count", 0) == 2, "Japan Step 1 Saitama plaque locks both Step 2 small city slots")
	var nagoya_plaque = map_view._city_plaques.get("nagoya", null)
	runner.assert_true(nagoya_plaque != null and nagoya_plaque.get_meta("slot_costs", []) == [10] and not bool(nagoya_plaque.get_meta("is_starting_city", true)), "Japan standard city keeps progressive Step 1 slot display")
	state.step = 3
	map_view.set_state(map_definition, state)
	tokyo_plaque = map_view._city_plaques.get("tokyo", null)
	runner.assert_true(tokyo_plaque.get_meta("slot_costs", []) == [10, 10, 20] and tokyo_plaque.get_meta("locked_slot_count", 0) == 0, "Japan Step 3 Tokyo plaque displays 10/10/20 slots")
	koriyama_plaque = map_view._city_plaques.get("koriyama", null)
	runner.assert_true(koriyama_plaque.get_meta("slot_costs", []) == [10, 15] and koriyama_plaque.get_meta("locked_slot_count", 0) == 0, "Japan Step 3 Koriyama plaque displays 10/15 slots")
	saitama_plaque = map_view._city_plaques.get("saitama", null)
	runner.assert_true(saitama_plaque.get_meta("slot_costs", []) == [15, 20] and saitama_plaque.get_meta("locked_slot_count", 0) == 0, "Japan Step 3 Saitama plaque displays 15/20 slots")
	map_view.queue_free()
	state.step = 1
	var client_map = ClientMapView.new()
	runner.add_child(client_map)
	var public_state = {
		map_id = "japan",
		phase = 4,
		step = 1,
		active_seat = 0,
		active_regions = state.active_regions.duplicate(),
		city_occupancy = state.city_occupancy.duplicate(true),
		players = state.players.duplicate(true)
	}
	var private_state = {
		seat_index = 0,
		elektro = 100,
		built_cities = []
	}
	client_map.update_state(public_state, private_state)
	client_map._selected_city_id = "saitama"
	client_map._refresh_selected_city_ui()
	runner.assert_true(str(client_map._inspect_label.text).find("Locked until Step 2") >= 0 and str(client_map._inspect_label.text).find("0/2") >= 0, "ClientMapView inspect label reports locked Step 2 small city slots")
	client_map._selected_city_id = "tokyo"
	client_map._refresh_selected_city_ui()
	runner.assert_true(str(client_map._inspect_label.text).find("Starting City") >= 0 and str(client_map._inspect_label.text).find("10 Elektro") >= 0, "ClientMapView inspect label reports starting city status and next slot cost")
	client_map.queue_free()

func _bremen_build_state(seat_count, ruleset_id = "original", active_region_ids = []):
	var state = _create_match("bremen", ruleset_id, "base_game", seat_count)
	if active_region_ids.is_empty():
		active_region_ids = ["region_1", "region_2", "region_3", "region_4", "region_5"]
	state["active_regions"] = active_region_ids
	state.phase = 4
	state.step = 1
	state.turn_order = []
	for seat_index in range(seat_count):
		state.turn_order.append(seat_index)
	state.active_turn_position = 0
	for player in state.players:
		player.elektro = 100
	return state

func _bremen_cards_in_play(state):
	var card_numbers = []
	for plant_number in state.actual_market:
		if int(plant_number) > 0:
			card_numbers.append(int(plant_number))
	for plant_number in state.futures_market:
		if int(plant_number) > 0:
			card_numbers.append(int(plant_number))
	for plant_number in state.draw_pile:
		if int(plant_number) > 0 and not card_numbers.has(int(plant_number)):
			card_numbers.append(int(plant_number))
	return card_numbers

func _test_bremen_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("bremen")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Bremen map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Bremen map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("bremen"), "Bremen is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("bremen"), "Bremen is selectable under Recharged ruleset")
	runner.assert_true(map_definition.regions.size() == 5 and map_definition.cities.size() == 25, "Bremen has 5 regions and 25 districts")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [1, 3, 3, 0], "Bremen Original starting resources are [1, 3, 3, 0]")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("recharged") == [1, 3, 3, 0], "Bremen Recharged starting resources are [1, 3, 3, 0]")
	runner.assert_true(MapGraph.get_city_district_cost(map_definition, "hafen") == 9, "Bremen Hafen district cost is 9")
	runner.assert_true(MapGraph.get_city_district_cost(map_definition, "seehausen") == 14, "Bremen Seehausen district cost is 14")
	runner.assert_true(MapGraph.get_city_district_cost(map_definition, "gröpelingen") == 8, "Bremen Gröpelingen district cost is 8")
	runner.assert_true(MapGraph.get_city_slot_costs(map_definition, "findorff") == [8, 14], "Bremen Findorff is a 2-slot small district with 8/14 Elektro slots")
	runner.assert_true(MapGraph.get_city_slot_min_steps(map_definition, "findorff") == [1, 2], "Bremen Findorff slot minimum steps are [1, 2]")
	runner.assert_true(MapGraph.uses_district_cost(map_definition), "Bremen enables district_cost connection mode")
	var removed_by_count = map_definition.rule_overrides.get("remove_plants_by_player_count", {})
	runner.assert_true(removed_by_count.get("2", []) == [31, 50] and removed_by_count.get("5", []) == [] and removed_by_count.get("6", []) == [], "Bremen removes Plants #31 and #50 only for 2-4 players")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("2024 recharged release") >= 0 and summary_original.find("adapted to original") >= 0, "Bremen Original rules note explains the 2024 Recharged release is adaptable to Original rules")
	runner.assert_true(summary_recharged.find("2024 recharged release") >= 0 and summary_recharged.find("findorff") >= 0 and summary_recharged.find("22") >= 0, "Bremen Recharged rules note explains Findorff and reduced pools")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("bremen", ruleset_id, "base_game", 3)
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 22, ruleset_id.capitalize() + " Bremen Coal starts with 22 tokens total")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, ruleset_id.capitalize() + " Bremen Oil starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 18 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 3, ruleset_id.capitalize() + " Bremen Garbage starts at 3..8 with 18 tokens")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 0 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == -1, ruleset_id.capitalize() + " Bremen Uranium starts empty")
		runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " Bremen Coal starts at 1 Elektro")
		var coal_bins = state.resource_market.coal
		runner.assert_true(int(coal_bins[7].amount) == 1 and int(coal_bins[6].amount) == 3, ruleset_id.capitalize() + " Bremen Coal spaces 1..7 fill fully and space 8 holds the remaining 1 token (22-token cap)")
		runner.assert_true(ResourceMarket.max_supply_for(map_definition.rule_overrides, "coal") == 22 and ResourceMarket.max_supply_for(map_definition.rule_overrides, "uranium") == 0, ruleset_id.capitalize() + " Bremen resource pool limits expose 22 and 0")

func _test_bremen_fixed_plant_removals_and_resource_pools(runner):
	var map_definition = VW.Database.get_map("bremen")
	var base_removed = [11, 17, 23, 28, 34, 36, 38, 39, 46]
	var extra_removed = [31, 50]
	var all_defined_numbers = []
	for deck_card in VW.Database.get_deck("base_game").cards:
		if not bool(deck_card.is_step_three):
			all_defined_numbers.append(int(deck_card.number))
	for ruleset_id in ["original", "recharged"]:
		for seat_count in [2, 3, 4, 5, 6]:
			var state = _create_match("bremen", ruleset_id, "base_game", seat_count)
			var cards_in_play = _bremen_cards_in_play(state)
			var expected_removed = base_removed.duplicate()
			if seat_count <= 4:
				expected_removed.append_array(extra_removed)
			for removed_number in expected_removed:
				runner.assert_true(not cards_in_play.has(removed_number), ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P removes Plant #" + str(removed_number))
			var expected_in_play = []
			for plant_number in all_defined_numbers:
				if not expected_removed.has(plant_number):
					expected_in_play.append(plant_number)
			runner.assert_true(cards_in_play.size() == expected_in_play.size(), ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P has zero additional random removals")
			for expected_number in expected_in_play:
				runner.assert_true(cards_in_play.has(expected_number), ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P keeps Plant #" + str(expected_number))
		var five_player_state = _create_match("bremen", ruleset_id, "base_game", 5)
		runner.assert_true(_structured_history_contains(five_player_state, "map_setup", "[Bremen] Removed 9 power plants (no Nuclear) and 2 tokens each of Coal/Oil/Garbage + all Uranium"), ruleset_id.capitalize() + " Bremen 5P logs 9 fixed plant removals and resource token removals")
		var two_player_state = _create_match("bremen", ruleset_id, "base_game", 2)
		runner.assert_true(_structured_history_contains(two_player_state, "map_setup", "[Bremen] Removed 11 power plants (no Nuclear) and 2 tokens each of Coal/Oil/Garbage + all Uranium"), ruleset_id.capitalize() + " Bremen 2P logs 11 fixed plant removals and resource token removals")
	var pool_state = _create_match("bremen", "recharged", "base_game", 6)
	pool_state.step = 3
	pool_state.draw_pile = [20, 21, 22, 0]
	for _coal_index in range(3):
		ResourceMarket.buy_one(pool_state.resource_market, "coal")
	for _oil_index in range(2):
		ResourceMarket.buy_one(pool_state.resource_market, "oil")
	pool_state.players[0].stored_resources.coal = 3
	pool_state.players[1].stored_resources.oil = 2
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		var max_limit = ResourceMarket.max_supply_for(map_definition.rule_overrides, resource_type)
		var held_total = 0
		for player in pool_state.players:
			held_total += int(player.stored_resources.get(resource_type, 0))
		ResourceMarket.restock(pool_state.resource_market, resource_type, 9, held_total, max_limit)
		var market_stock = ResourceMarket.total_stock(pool_state.resource_market, resource_type)
		runner.assert_true(market_stock + held_total <= max_limit, "Bremen " + resource_type + " restock never exceeds global pool limit " + str(max_limit))
	var phase_state = _create_match("bremen", "recharged", "base_game", 6)
	phase_state.step = 3
	phase_state.draw_pile = [20, 21, 22, 0]
	for bin_entry in phase_state.resource_market.coal:
		bin_entry.amount = 0
	for bin_entry in phase_state.resource_market.uranium:
		bin_entry.amount = 0
	phase_state.players[0].stored_resources.coal = 10
	BureaucracyRules._restock_resources_and_cycle_market(phase_state, GameEngine)
	var coal_after_phase_five = ResourceMarket.total_stock(phase_state.resource_market, "coal") + int(phase_state.players[0].stored_resources.coal)
	var uranium_after_phase_five = ResourceMarket.total_stock(phase_state.resource_market, "uranium")
	runner.assert_true(coal_after_phase_five <= 22, "Bremen Phase 5 Coal restock stays within the 22-token global cap")
	runner.assert_true(uranium_after_phase_five == 0, "Bremen Phase 5 never adds Uranium tokens")

func _test_bremen_flat_district_cost_pathfinding(runner):
	var map_definition = VW.Database.get_map("bremen")
	var path_result = MapGraph.shortest_connection_path(map_definition, ["seehausen"], "gröpelingen", [])
	runner.assert_true(int(path_result.cost) == 17, "Bremen shortest district path Seehausen -> Gröpelingen costs 9 + 8 = 17 Elektro")
	var path_city_ids = []
	for path_city_id in path_result.path:
		path_city_ids.append(str(path_city_id))
	runner.assert_true(path_city_ids.has("hafen") and path_city_ids[0] == "seehausen" and path_city_ids[path_city_ids.size() - 1] == "gröpelingen", "Bremen shortest district path traverses Hafen")
	var crossing_cost = int(MapGraph.shortest_connection_path(map_definition, ["seehausen"], "hafen", []).cost)
	runner.assert_true(crossing_cost == 9, "Bremen river crossing into Hafen costs only Hafen's 9 Elektro district cost")
	var river_edges_have_zero_cost = true
	for edge in map_definition.connections:
		if int(edge.get("cost", -1)) != 0:
			river_edges_have_zero_cost = false
			break
	runner.assert_true(river_edges_have_zero_cost, "Bremen district adjacencies including river crossings carry zero classic edge costs")
	var state = _bremen_build_state(3, "original", ["region_1", "region_2"])
	state.players[0].built_cities = ["seehausen"]
	state.city_occupancy["seehausen"] = [0]
	var build_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "gröpelingen" })
	runner.assert_true(bool(build_result.get("accepted", false)), "Bremen allows connecting Seehausen to Gröpelingen via Hafen")
	runner.assert_true(int(state.players[0].elektro) == 75, "Bremen worked example charges 25 Elektro (17 district costs + 8 slot)")
	var build_detail = str(build_result.get("detail", ""))
	runner.assert_true(build_detail.find("[Bremen] District costs 17E (Hafen 9E + Gröpelingen 8E) + 8E slot = 25E") >= 0, "Bremen worked example action log reports district costs 17E + 8E slot = 25E")
	var staged_state = _bremen_build_state(3, "original", ["region_1", "region_2"])
	staged_state.players[0].built_cities = ["seehausen"]
	staged_state.city_occupancy["seehausen"] = [0]
	var staged_cart = MapGraph.calculate_staged_cart(map_definition, staged_state, 0, ["seehausen"], ["gröpelingen"])
	runner.assert_true(bool(staged_cart.valid) and int(staged_cart.total_cost) == 25, "Bremen staged cart costs 25 Elektro for the Seehausen -> Hafen -> Gröpelingen route")

func _test_bremen_small_district_and_thresholds(runner):
	var map_definition = VW.Database.get_map("bremen")
	var state = _bremen_build_state(3, "original", ["region_3"])
	state.players[0].elektro = 100
	var first_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "findorff" })
	runner.assert_true(bool(first_result.get("accepted", false)) and int(state.players[0].elektro) == 92, "Bremen Findorff first house costs 8 Elektro")
	state.step = 2
	state.active_turn_position = 1
	var second_result = GameEngine.apply_action(state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "findorff" })
	runner.assert_true(bool(second_result.get("accepted", false)) and int(state.players[1].elektro) == 86, "Bremen Findorff second house costs 14 Elektro in Step 2")
	state.step = 3
	state.active_turn_position = 2
	runner.assert_true(MapGraph.city_build_cost(map_definition, state, 2, "findorff") == -1, "Bremen Findorff rejects a third house even in Step 3")
	var third_result = GameEngine.apply_action(state, 2, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "findorff" })
	runner.assert_true(not bool(third_result.get("accepted", true)), "Bremen Findorff third house action is rejected in Step 3")
	for ruleset_id in ["original", "recharged"]:
		for seat_count in [2, 3, 4, 5, 6]:
			var threshold_state = _create_match("bremen", ruleset_id, "base_game", seat_count)
			threshold_state.step = 1
			threshold_state.phase = 4
			threshold_state.end_game_triggered = false
			var expected_step_two = 4 if seat_count == 6 else 5
			var expected_end_game = 13 if seat_count <= 4 else (12 if seat_count == 5 else 11)
			var below_step_two = []
			for built_index in range(expected_step_two - 1):
				below_step_two.append("district_" + str(built_index))
			threshold_state.players[0].built_cities = below_step_two.duplicate()
			BureaucracyRules._finalize_phase_four(threshold_state, GameEngine)
			runner.assert_true(int(threshold_state.step) == 1, ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P stays in Step 1 below " + str(expected_step_two) + " districts")
			var at_step_two = []
			for built_index in range(expected_step_two):
				at_step_two.append("district_" + str(built_index))
			threshold_state = _create_match("bremen", ruleset_id, "base_game", seat_count)
			threshold_state.step = 1
			threshold_state.phase = 4
			threshold_state.end_game_triggered = false
			threshold_state.players[0].built_cities = at_step_two
			BureaucracyRules._finalize_phase_four(threshold_state, GameEngine)
			runner.assert_true(int(threshold_state.step) == 2, ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P triggers Step 2 at " + str(expected_step_two) + " districts")
			var below_end_game = []
			for built_index in range(expected_end_game - 1):
				below_end_game.append("district_" + str(built_index))
			var end_state = _create_match("bremen", ruleset_id, "base_game", seat_count)
			end_state.phase = 4
			end_state.step = 2
			end_state.end_game_triggered = false
			end_state.players[0].built_cities = below_end_game
			BureaucracyRules._finalize_phase_four(end_state, GameEngine)
			runner.assert_true(not bool(end_state.end_game_triggered), ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P does not end below " + str(expected_end_game) + " districts")
			var at_end_game = []
			for built_index in range(expected_end_game):
				at_end_game.append("district_" + str(built_index))
			end_state = _create_match("bremen", ruleset_id, "base_game", seat_count)
			end_state.phase = 4
			end_state.step = 2
			end_state.end_game_triggered = false
			end_state.players[0].built_cities = at_end_game
			BureaucracyRules._finalize_phase_four(end_state, GameEngine)
			runner.assert_true(bool(end_state.end_game_triggered), ruleset_id.capitalize() + " Bremen " + str(seat_count) + "P triggers end game at " + str(expected_end_game) + " districts")

func _test_bremen_trust_addendum(runner):
	var map_definition = VW.Database.get_map("bremen")
	var trust_state = _create_match("bremen", "recharged", "base_game", 2)
	runner.assert_true(RechargedTrust.has_trust(trust_state), "Bremen Recharged 2P creates the Trust opponent")
	runner.assert_true(int(trust_state.trust.houses_total) == 12 and int(trust_state.trust.order_house) == 1, "Bremen Trust starts with 12 houses plus 1 order house")
	runner.assert_true(trust_state.trust.built_cities.size() == 4, "Bremen Trust places 4 setup houses")
	runner.assert_true(int(trust_state.trust.supply_houses) == 8, "Bremen Trust keeps 8 houses in supply after setup")
	var setup_trust_cities = []
	for city_id in trust_state.trust.built_cities:
		setup_trust_cities.append(str(city_id))
		var occupants = trust_state.city_occupancy.get(city_id, [])
		runner.assert_true(occupants.size() == 1 and int(occupants[0]) == RechargedTrust.TRUST_OCCUPANT, "Bremen Trust setup house sits on the 8 Elektro first slot of " + str(city_id))
	runner.assert_true(setup_trust_cities.size() == 4, "Bremen Trust setup built city list has 4 districts")
	var connected_setup = {}
	connected_setup[setup_trust_cities[0]] = true
	var queue = [setup_trust_cities[0]]
	while not queue.is_empty():
		var current_city = str(queue.pop_front())
		for edge in map_definition.adjacency.get(current_city, []):
			var neighbor_id = str(edge.target)
			if connected_setup.has(neighbor_id) or not setup_trust_cities.has(neighbor_id):
				continue
			connected_setup[neighbor_id] = true
			queue.append(neighbor_id)
	runner.assert_true(connected_setup.size() == 4, "Bremen Trust setup houses occupy 4 adjacent districts")
	var human_state = _create_match("bremen", "recharged", "base_game", 2)
	human_state["active_regions"] = ["region_1", "region_2", "region_3", "region_4", "region_5"]
	human_state.phase = 4
	human_state.step = 1
	human_state.turn_order = [0, 1]
	human_state.active_turn_position = 0
	human_state.players[0].elektro = 100
	var empty_small_district = ""
	for city_id in map_definition.cities.keys():
		if MapGraph.is_small_district(map_definition, str(city_id)) and human_state.city_occupancy.get(str(city_id), []).is_empty():
			empty_small_district = str(city_id)
			break
	if empty_small_district == "":
		empty_small_district = "findorff"
		human_state.city_occupancy.erase(empty_small_district)
		var trust_cities_without_findorff = []
		for trust_city_id in human_state.trust.built_cities:
			if str(trust_city_id) != empty_small_district:
				trust_cities_without_findorff.append(trust_city_id)
		human_state.trust.built_cities = trust_cities_without_findorff
		human_state.trust.supply_houses = 9
	var supply_before = int(human_state.trust.supply_houses)
	var small_result = GameEngine.apply_action(human_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = empty_small_district })
	runner.assert_true(bool(small_result.get("accepted", false)), "Bremen human can build in an empty small district")
	var small_occupants = human_state.city_occupancy.get(empty_small_district, [])
	runner.assert_true(small_occupants == [0, RechargedTrust.TRUST_OCCUPANT], "Bremen Trust immediately blocks the second slot of the small district")
	runner.assert_true(int(human_state.trust.supply_houses) == supply_before - 1, "Bremen Trust spends 1 supply house to block the small district")
	var small_district_name = str(map_definition.cities[empty_small_district].name)
	runner.assert_true(_structured_history_contains(human_state, "trust_block", "[Bremen - Trust] Blocked small district " + small_district_name), "Bremen Trust logs blocked small district message")

func _test_bremen_textures_and_ui(runner):
	const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
	const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")
	var map_definition = VW.Database.get_map("bremen")
	runner.assert_true(VW.Assets.get_map_base_texture("bremen") != null, "Bremen base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("bremen") != null, "Bremen preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("bremen") != null, "Bremen overlay map texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("bremen") != null, "Bremen region mask texture loads")
	var state = _bremen_build_state(3, "original")
	var map_board_view = MapBoardView.new()
	runner.add_child(map_board_view)
	map_board_view.set_state(map_definition, state)
	var hafen_plaque = map_board_view._city_plaques.get("hafen", null)
	runner.assert_true(hafen_plaque != null and int(hafen_plaque.get_meta("district_cost", -1)) == 9, "Bremen map plaque exposes Hafen district_cost 9")
	var district_badge = hafen_plaque.find_child("DistrictCostBadge", true, false)
	var district_label = hafen_plaque.find_child("DistrictCostLabel", true, false)
	runner.assert_true(district_badge != null and district_label != null and str(district_label.text) == "9", "Bremen map plaque renders the 9 Elektro district cost badge")
	runner.assert_true(map_board_view.uses_district_cost_badges(), "Bremen map view reports district cost badges active")
	map_board_view.queue_free()
	var client_map = ClientMapView.new()
	runner.add_child(client_map)
	var public_state = {
		map_id = "bremen",
		phase = 4,
		step = 1,
		active_seat = 0,
		active_regions = state.active_regions.duplicate(),
		city_occupancy = state.city_occupancy.duplicate(true),
		players = state.players.duplicate(true)
	}
	var private_state = { seat_index = 0, elektro = 100, built_cities = [] }
	client_map.update_state(public_state, private_state)
	client_map._selected_city_id = "hafen"
	client_map._refresh_selected_city_ui()
	runner.assert_true(str(client_map._inspect_label.text).find("District Cost: 9 Elektro") >= 0, "ClientMapView inspect label reports Hafen district cost")
	client_map.queue_free()
	var rules_state = _create_match("bremen", "recharged", "base_game", 3)
	var rules_view = RulesReferenceModal.create_embedded_panel(rules_state, -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Flat District Costs") >= 0 and rules_text.find("Reduced Resource Pool") >= 0, "Bremen RulesReferenceModal explains flat district costs and reduced resource pools")
	rules_view.free()
	await runner.get_tree().process_frame

func _korea_populated_uranium_prices(market):
	var populated_prices = []
	for bin_entry in market.get("uranium", []):
		if int(bin_entry.amount) > 0:
			populated_prices.append(int(bin_entry.price))
	return populated_prices

func _test_korea_selectable_and_starting_markets(runner):
	var map_definition = VW.Database.get_map("korea")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Korea map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Korea map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("korea"), "Korea is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("korea"), "Korea is selectable under Recharged ruleset")
	runner.assert_true(bool(map_definition.rule_overrides.get("dual_resource_markets", false)), "Korea configures dual_resource_markets")
	runner.assert_true(KoreaRules.dual_market_enabled_overrides(map_definition.rule_overrides), "Korea dual market helper detects configured map override")
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("korea", ruleset_id, "base_game", 3)
		runner.assert_true(KoreaRules.is_dual_market_state(state), ruleset_id.capitalize() + " Korea initializes state.resource_markets")
		runner.assert_true(not state.resource_market.is_empty(), ruleset_id.capitalize() + " Korea keeps state.resource_market intact for compatibility")
		var north_market = state.resource_markets.get(KoreaRules.MARKET_NORTH, {})
		var south_market = state.resource_markets.get(KoreaRules.MARKET_SOUTH, {})
		runner.assert_true(ResourceMarket.total_stock(north_market, "coal") == 8 and ResourceMarket.next_unit_price(north_market, "coal") == 1, ruleset_id.capitalize() + " Korea North Coal starts at 1..8 with 8 tokens")
		runner.assert_true(ResourceMarket.total_stock(north_market, "oil") == 6 and ResourceMarket.next_unit_price(north_market, "oil") == 3, ruleset_id.capitalize() + " Korea North Oil starts at 3..8 with 6 tokens")
		runner.assert_true(ResourceMarket.total_stock(north_market, "garbage") == 2 and ResourceMarket.next_unit_price(north_market, "garbage") == 7, ruleset_id.capitalize() + " Korea North Garbage starts at 7..8 with 2 tokens")
		runner.assert_true(ResourceMarket.total_stock(north_market, "uranium") == 0 and ResourceMarket.next_unit_price(north_market, "uranium") == -1, ruleset_id.capitalize() + " Korea North has no Uranium stock")
		runner.assert_true(ResourceMarket.total_stock(south_market, "coal") == 8 and ResourceMarket.next_unit_price(south_market, "coal") == 1, ruleset_id.capitalize() + " Korea South Coal starts at 1..8 with 8 tokens")
		runner.assert_true(ResourceMarket.total_stock(south_market, "oil") == 6 and ResourceMarket.next_unit_price(south_market, "oil") == 3, ruleset_id.capitalize() + " Korea South Oil starts at 3..8 with 6 tokens")
		runner.assert_true(ResourceMarket.total_stock(south_market, "garbage") == 2 and ResourceMarket.next_unit_price(south_market, "garbage") == 7, ruleset_id.capitalize() + " Korea South Garbage starts at 7..8 with 2 tokens")
		runner.assert_true(ResourceMarket.total_stock(south_market, "uranium") == 2 and ResourceMarket.next_unit_price(south_market, "uranium") == 14, ruleset_id.capitalize() + " Korea South Uranium starts at 14..16 with 2 tokens")
		runner.assert_true(_korea_populated_uranium_prices(south_market) == [14, 16], ruleset_id.capitalize() + " Korea South Uranium occupies spaces 14 and 16")
		var capacity_one = true
		for market_id in [KoreaRules.MARKET_NORTH, KoreaRules.MARKET_SOUTH]:
			var market_definition = state.resource_markets.get(market_id, {})
			for resource_type in ["coal", "oil", "garbage", "uranium"]:
				for bin_entry in market_definition.get(resource_type, []):
					if int(bin_entry.capacity) != 1:
						capacity_one = false
		runner.assert_true(capacity_one, ruleset_id.capitalize() + " Korea dual markets use one-token price spaces")
		for resource_type in ["coal", "oil", "garbage", "uranium"]:
			var combined_stock = ResourceMarket.total_stock(north_market, resource_type) + ResourceMarket.total_stock(south_market, resource_type)
			var global_limit = ResourceMarket.max_supply_for(map_definition.rule_overrides, resource_type)
			runner.assert_true(combined_stock <= global_limit, ruleset_id.capitalize() + " Korea " + resource_type + " total market stock stays within global supply cap")
		var count_info = GameEngine._player_count_info(map_definition, 3, ruleset_id)
		runner.assert_true(KoreaRules.refill_rates_for_step(count_info, KoreaRules.MARKET_NORTH, 1) == [2, 1, 0, 0], ruleset_id.capitalize() + " Korea 3P North Step 1 refill rates match official table")
		runner.assert_true(KoreaRules.refill_rates_for_step(count_info, KoreaRules.MARKET_SOUTH, 1) == [2, 1, 1, 1], ruleset_id.capitalize() + " Korea 3P South Step 1 refill rates match official table")
		runner.assert_true(KoreaRules.refill_rates_for_step(count_info, KoreaRules.MARKET_NORTH, 3) == [1, 1, 1, 0], ruleset_id.capitalize() + " Korea 3P North Step 3 refill rates match official table")
		runner.assert_true(KoreaRules.refill_rates_for_step(count_info, KoreaRules.MARKET_SOUTH, 3) == [2, 3, 2, 1], ruleset_id.capitalize() + " Korea 3P South Step 3 refill rates match official table")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("north") >= 0 and summary_original.find("south") >= 0 and summary_original.find("only one market") >= 0, "Korea Original rules note explains divided markets and single-market lock")
	runner.assert_true(summary_recharged.find("trust") >= 0 and summary_recharged.find("south korea") >= 0, "Korea Recharged rules note explains Trust tiebreaker")
	var rules_view = RulesReferenceModal.create_embedded_panel(_create_match("korea", "recharged", "base_game", 3), -1)
	var rules_text = str(rules_view._rules_label.text)
	runner.assert_true(rules_text.find("Divided Resource Markets") >= 0 and rules_text.find("North:") >= 0 and rules_text.find("South:") >= 0, "Korea RulesReferenceModal explains divided markets and both refill rows")
	rules_view.free()

func _test_korea_phase_three_lock(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("korea", ruleset_id, "base_game", 3)
		state.phase = 3
		state.turn_order = [0, 1, 2]
		state.active_turn_position = 0
		state.players[0].elektro = 100
		state.players[0].plants = [4, 11]
		var north_coal_before = ResourceMarket.total_stock(state.resource_markets.north, "coal")
		var south_coal_before = ResourceMarket.total_stock(state.resource_markets.south, "coal")
		var north_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, {
			resource = "coal",
			amount = 1,
			plant_number = 4,
			market_id = "north"
		})
		runner.assert_true(bool(north_result.get("accepted", false)), ruleset_id.capitalize() + " Korea player buys Coal from North market")
		runner.assert_true(str(state.players[0].round_resource_market) == "north", ruleset_id.capitalize() + " Korea North purchase locks round_resource_market to north")
		runner.assert_true(ResourceMarket.total_stock(state.resource_markets.north, "coal") == north_coal_before - 1, ruleset_id.capitalize() + " Korea North purchase removes Coal from North market")
		runner.assert_true(ResourceMarket.total_stock(state.resource_markets.south, "coal") == south_coal_before, ruleset_id.capitalize() + " Korea North purchase leaves South market unchanged")
		runner.assert_true(_structured_history_contains(state, NetworkProtocol.ACTION_BUY_RESOURCE, "[Korea] Bought from North market (locked for this round)"), ruleset_id.capitalize() + " Korea purchase logs market lock message")
		var south_uranium_before = ResourceMarket.total_stock(state.resource_markets.south, "uranium")
		var south_uranium_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, {
			resource = "uranium",
			amount = 1,
			plant_number = 11,
			market_id = "south"
		})
		runner.assert_true(not bool(south_uranium_result.get("accepted", true)), ruleset_id.capitalize() + " Korea rejects South Uranium purchase after North lock")
		runner.assert_true(str(south_uranium_result.get("message", "")).find("North market") >= 0, ruleset_id.capitalize() + " Korea lock rejection explains the North lock")
		runner.assert_true(ResourceMarket.total_stock(state.resource_markets.south, "uranium") == south_uranium_before, ruleset_id.capitalize() + " Korea rejected South purchase leaves South Uranium unchanged")
		var north_uranium_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, {
			resource = "uranium",
			amount = 1,
			plant_number = 11,
			market_id = "north"
		})
		runner.assert_true(not bool(north_uranium_result.get("accepted", true)), ruleset_id.capitalize() + " Korea North market has no Uranium to buy")
		for bin_entry in state.resource_markets.north.coal:
			bin_entry.amount = 0
		var south_coal_when_north_empty = ResourceMarket.total_stock(state.resource_markets.south, "coal")
		var empty_north_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, {
			resource = "coal",
			amount = 1,
			plant_number = 4,
			market_id = "south"
		})
		runner.assert_true(not bool(empty_north_result.get("accepted", true)), ruleset_id.capitalize() + " Korea rejects South Coal even when locked North market is out of Coal")
		runner.assert_true(ResourceMarket.total_stock(state.resource_markets.south, "coal") == south_coal_when_north_empty, ruleset_id.capitalize() + " Korea South Coal remains untouched when North lock blocks purchase")
		state.phase = 2
		state.round_number = 2
		state.auction.bought_this_round = [0, 1, 2]
		state.auction.round_passed_seats = [0, 1, 2]
		state.auction.any_plant_sold_this_round = true
		state.auction.active = false
		state.draw_pile = [20, 21, 22, 0]
		AuctionRules._advance_phase_two_turn(state, GameEngine)
		runner.assert_true(int(state.phase) == 3, ruleset_id.capitalize() + " Korea advances to next round Phase 3")
		var all_locks_cleared = true
		for player_entry in state.players:
			if str(player_entry.get("round_resource_market", "")) != "":
				all_locks_cleared = false
		runner.assert_true(all_locks_cleared, ruleset_id.capitalize() + " Korea clears round_resource_market locks at start of next Phase 3")
		state.turn_order = [0, 1, 2]
		state.active_turn_position = 0
		state.players[0].elektro = 100
		state.players[0].plants = [11]
		var south_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, {
			resource = "uranium",
			amount = 1,
			plant_number = 11,
			market_id = "south"
		})
		runner.assert_true(bool(south_result.get("accepted", false)), ruleset_id.capitalize() + " Korea allows choosing South market after lock reset")
		runner.assert_true(str(state.players[0].round_resource_market) == "south", ruleset_id.capitalize() + " Korea South purchase locks round_resource_market to south")
		runner.assert_true(_structured_history_contains(state, NetworkProtocol.ACTION_BUY_RESOURCE, "[Korea] Bought from South market (locked for this round)"), ruleset_id.capitalize() + " Korea South purchase logs market lock message")

func _test_korea_phase_five_restock(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("korea", ruleset_id, "base_game", 3)
		state.step = 1
		state.draw_pile = [20, 21, 22, 0]
		for market_id in [KoreaRules.MARKET_NORTH, KoreaRules.MARKET_SOUTH]:
			var market = state.resource_markets.get(market_id, {})
			for bin_entry in market.coal:
				bin_entry.amount = 0
			for bin_index in range(6):
				market.coal[bin_index].amount = 1
		state.players[0].stored_resources.coal = 10
		var north_before = ResourceMarket.total_stock(state.resource_markets.north, "coal")
		var south_before = ResourceMarket.total_stock(state.resource_markets.south, "coal")
		BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
		var north_after = ResourceMarket.total_stock(state.resource_markets.north, "coal")
		var south_after = ResourceMarket.total_stock(state.resource_markets.south, "coal")
		runner.assert_true(north_after - north_before == 2 and south_after - south_before == 0, ruleset_id.capitalize() + " Korea scarce Coal restock gives North priority and South gets 0")
		var refill_entry = _latest_structured_history_entry(state, "resource_refill")
		var refill_summary = str(refill_entry.get("summary", ""))
		runner.assert_true(refill_summary.find("[Korea] Refilled North market first") >= 0, ruleset_id.capitalize() + " Korea Phase 5 log names North-first restock")
		runner.assert_true(refill_summary.find("then South market") >= 0, ruleset_id.capitalize() + " Korea Phase 5 log names South second")
		runner.assert_true(refill_summary.find("coal +2") >= 0, ruleset_id.capitalize() + " Korea Phase 5 log reports North coal additions")
		runner.assert_true(refill_summary.find("South market (coal +0") >= 0, ruleset_id.capitalize() + " Korea Phase 5 log reports South coal additions second")
		for resource_type in ["coal", "oil", "garbage", "uranium"]:
			var held_total = 0
			for player_entry in state.players:
				held_total += int(player_entry.stored_resources.get(resource_type, 0))
			var combined_stock = ResourceMarket.total_stock(state.resource_markets.north, resource_type) + ResourceMarket.total_stock(state.resource_markets.south, resource_type)
			var global_limit = ResourceMarket.max_supply_for(VW.Database.get_map("korea").rule_overrides, resource_type)
			runner.assert_true(combined_stock + held_total <= global_limit, ruleset_id.capitalize() + " Korea Phase 5 restock stays within global " + resource_type + " cap")

func _test_korea_automa_single_market(runner):
	var robot_state = _create_match("korea", "original", "base_game", 3)
	var robot_player = robot_state.players[0]
	robot_player["robot_profile"] = RobotsExpansion.create_default_profile(0)
	robot_player["plants"] = [4, 8]
	robot_player["elektro"] = 100
	robot_player["plant_resources"] = {}
	robot_player["stored_resources"] = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	robot_state.phase = 3
	var robot_north_before = ResourceMarket.total_stock(robot_state.resource_markets.north, "coal")
	var robot_south_before = ResourceMarket.total_stock(robot_state.resource_markets.south, "coal")
	var report = RobotsExpansion.execute_phase_three_with_report(robot_state, robot_player)
	var chosen_market_id = str(report.get("market_id", ""))
	runner.assert_true(chosen_market_id == "north" or chosen_market_id == "south", "Korea Robots choose a single market")
	runner.assert_true(str(robot_player.round_resource_market) == chosen_market_id, "Korea Robots lock the selected market")
	var robot_north_after = ResourceMarket.total_stock(robot_state.resource_markets.north, "coal")
	var robot_south_after = ResourceMarket.total_stock(robot_state.resource_markets.south, "coal")
	if chosen_market_id == "north":
		runner.assert_true(robot_north_after < robot_north_before and robot_south_after == robot_south_before, "Korea Robots buy only from North market without splitting")
	else:
		runner.assert_true(robot_south_after < robot_south_before and robot_north_after == robot_north_before, "Korea Robots buy only from South market without splitting")
	runner.assert_true(chosen_market_id == "south", "Korea Robots prefer South market on a tie")
	var trust_state = _create_match("korea", "recharged", "base_game", 2)
	runner.assert_true(RechargedTrust.has_trust(trust_state), "Korea Recharged 2P creates the Trust opponent")
	trust_state.phase = 3
	trust_state.trust.plants = [4, 8]
	var trust_north_before = ResourceMarket.total_stock(trust_state.resource_markets.north, "coal")
	var trust_south_before = ResourceMarket.total_stock(trust_state.resource_markets.south, "coal")
	var consumed = RechargedTrust.consume_phase_three_resources(trust_state, GameEngine)
	runner.assert_true(consumed, "Korea Trust consumes Phase 3 resources")
	runner.assert_true(str(trust_state.trust.get("round_resource_market", "")) == "south", "Korea Trust prefers South market on a tie")
	runner.assert_true(ResourceMarket.total_stock(trust_state.resource_markets.north, "coal") == trust_north_before, "Korea Trust takes nothing from North market when South chosen")
	runner.assert_true(ResourceMarket.total_stock(trust_state.resource_markets.south, "coal") == trust_south_before - 5, "Korea Trust takes all 5 Coal from South market")
	runner.assert_true(_structured_history_contains(trust_state, "trust_resources", "[Korea - Trust] Consumed 5 coal from South market (locked for this round)"), "Korea Trust logs single-market selection")

func _test_korea_ui_market_support(runner):
	var map_definition = VW.Database.get_map("korea")
	var state = _create_match("korea", "original", "base_game", 3)
	state.phase = 3
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].elektro = 100
	state.players[0].plants = [4]
	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(map_definition, state)
	runner.assert_true(resource_panel._market_switcher_row.visible, "Korea ResourceMarketPanel shows market switcher")
	runner.assert_true(str(resource_panel._north_market_button.text).find("North") >= 0 and str(resource_panel._south_market_button.text).find("South") >= 0, "Korea ResourceMarketPanel labels North and South market buttons")
	runner.assert_true(str(resource_panel._market_lock_label.text).find("Choose North or South") >= 0, "Korea ResourceMarketPanel explains first-purchase lock")
	var captured_orders = []
	resource_panel.purchase_requested.connect(func(order): captured_orders.append(order))
	resource_panel._on_resource_row_activated("coal")
	runner.assert_true(resource_panel._pending_placements.size() == 1, "Korea ResourceMarketPanel stages a Coal purchase")
	resource_panel._on_purchase_pressed()
	runner.assert_true(captured_orders.size() == 1 and str(captured_orders[0].get("market_id", "")) == "north", "Korea ResourceMarketPanel sends market_id in purchase request")
	resource_panel._on_market_selected("south")
	runner.assert_true(str(resource_panel._selected_market_id) == "south", "Korea ResourceMarketPanel switches to South market view")
	state.players[0].round_resource_market = "north"
	state.action_seq = int(state.action_seq) + 1
	resource_panel.set_state(map_definition, state)
	runner.assert_true(str(resource_panel._selected_market_id) == "north", "Korea ResourceMarketPanel focuses locked North market")
	runner.assert_true(str(resource_panel._market_lock_label.text).find("Locked to North") >= 0, "Korea ResourceMarketPanel indicates active player North lock")
	resource_panel._on_market_selected("south")
	runner.assert_true(not resource_panel._can_add_resource("coal"), "Korea ResourceMarketPanel blocks purchases from non-locked market")
	resource_panel.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "korea",
		ruleset = "original",
		phase = 3,
		step = 1,
		deck_id = "base_game",
		active_seat = 0,
		turn_order = [0, 1, 2],
		active_turn_position = 0,
		actual_market = [],
		futures_market = [],
		resource_market = state.resource_market.duplicate(true),
		resource_markets = state.resource_markets.duplicate(true),
		players = state.players.duplicate(true),
		action_seq = 0
	}
	var private_state = {
		seat_index = 0,
		elektro = 100,
		plants = [4],
		plant_resources = {},
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		built_cities = [],
		round_resource_market = "north"
	}
	var dashboard_actions = []
	dashboard.action_requested.connect(func(action_name, parameters): dashboard_actions.append({ action_name = action_name, parameters = parameters }))
	dashboard.update_state(public_state, private_state)
	runner.assert_true(str(dashboard._phase_hint_label.text).find("Korea divided markets") >= 0 and str(dashboard._phase_hint_label.text).find("locked to North") >= 0, "Korea ClientDashboardView indicates locked market")
	var north_coal_button = null
	var south_coal_button = null
	for action_child in dashboard._phase_actions_box.get_children():
		if action_child is Button:
			if str(action_child.text).find("North Coal") >= 0:
				north_coal_button = action_child
			if str(action_child.text).find("South Coal") >= 0:
				south_coal_button = action_child
	runner.assert_true(north_coal_button != null and south_coal_button != null, "Korea ClientDashboardView displays North and South market buy buttons")
	runner.assert_true(south_coal_button != null and south_coal_button.disabled, "Korea ClientDashboardView disables non-locked South market button")
	if north_coal_button != null:
		north_coal_button.pressed.emit()
	runner.assert_true(dashboard_actions.size() == 1 and str(dashboard_actions[0].parameters.get("market_id", "")) == "north", "Korea ClientDashboardView sends market_id in buy_resource action")
	dashboard.queue_free()

func _ecological_plant_numbers(deck_id):
	var deck = VW.Database.get_deck(deck_id)
	var ecological_numbers = []
	for deck_card in deck.cards:
		if deck_card.is_step_three:
			continue
		if bool(deck_card.is_ecological):
			ecological_numbers.append(int(deck_card.number))
	return ecological_numbers

func _assert_quebec_starting_market(runner, ruleset_id):
	var state = _create_match("quebec", ruleset_id, "base_game", 3)
	runner.assert_true(str(state.map_id) == "quebec", ruleset_id.capitalize() + " Quebec match records map_id quebec")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 21 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 2, ruleset_id.capitalize() + " Quebec Coal starts at 2..8 with 21 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 21 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 2, ruleset_id.capitalize() + " Quebec Oil starts at 2..8 with 21 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 6 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 7, ruleset_id.capitalize() + " Quebec Garbage starts at 7..8 with 6 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 2 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 14, ruleset_id.capitalize() + " Quebec Uranium starts at 14..16 with 2 tokens")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 2, 8), ruleset_id.capitalize() + " Quebec Coal bins fill 2..8 only")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 2, 8), ruleset_id.capitalize() + " Quebec Oil bins fill 2..8 only")
	runner.assert_true(_market_matches_fill(state.resource_market, "garbage", 7, 8), ruleset_id.capitalize() + " Quebec Garbage bins fill 7..8 only")
	runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 14, 16), ruleset_id.capitalize() + " Quebec Uranium bins fill 14..16 only")

func _test_quebec_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("quebec")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Quebec map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Quebec map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("quebec"), "Quebec is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("quebec"), "Quebec is selectable under Recharged ruleset")
	runner.assert_true(int(map_definition.star_rating) == 2, "Quebec declares 2-star rating")
	runner.assert_true(map_definition.regions.size() == 6, "Quebec graph has 6 regions")
	for region_id in ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6"]:
		var configured_name = str(map_definition.regions.get(region_id, {}).get("display_name", "")).strip_edges()
		runner.assert_true(configured_name != "" and configured_name != "Region " + region_id.substr(7), "Quebec labels " + region_id + " with a geographic display_name")
	var cities = map_definition.cities
	var zero_cost_hubs = {
		"montréal": ["longueuil", "pointe-claire"],
		"québec": ["charlesbourg", "beauport"]
	}
	for hub_city in zero_cost_hubs.keys():
		var hub_neighbors = map_definition.adjacency.get(hub_city, [])
		for neighbor_city in zero_cost_hubs[hub_city]:
			var found_zero_cost = false
			for neighbor_entry in hub_neighbors:
				if str(neighbor_entry.target) == str(neighbor_city) and int(neighbor_entry.cost) == 0:
					found_zero_cost = true
			runner.assert_true(found_zero_cost, "Quebec preserves 0-cost hub connection " + str(hub_city) + " to " + str(neighbor_city))
	runner.assert_true(VW.Assets.get_map_base_texture("quebec") != null, "Quebec base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("quebec") != null, "Quebec preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("quebec") != null, "Quebec overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("quebec") != null, "Quebec region mask texture loads")
	_assert_quebec_starting_market(runner, "original")
	_assert_quebec_starting_market(runner, "recharged")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	runner.assert_true(summary_original.find("ecological") >= 0 and summary_original.find("#13") >= 0 and summary_original.find("supply table") >= 0, "Quebec Original rules note explains ecological protection, top cards, and supply table")
	runner.assert_true(summary_recharged.find("ecological") >= 0 and summary_recharged.find("#13") >= 0 and summary_recharged.find("supply table") >= 0, "Quebec Recharged rules note explains ecological protection, top cards, and supply table")
	runner.assert_true(summary_original.find("trust") < 0 and summary_recharged.find("trust") < 0, "Quebec rules summary omits Trust mode notes")
	for ruleset_id in ["original", "recharged"]:
		var sections = MapRulesSummaryBuilder.build_sections(map_definition, ruleset_id)
		var plant_section_items = []
		for section_entry in sections:
			if str(section_entry.title) == "POWER PLANTS & AUCTIONS":
				plant_section_items = section_entry.items
		var plant_section_text = " ".join(plant_section_items)
		runner.assert_true(plant_section_text.find("Ecological") >= 0 and plant_section_text.find("protected from random removal") >= 0, ruleset_id.capitalize() + " Quebec canonical summary explains ecological removal protection")
		runner.assert_true(plant_section_text.find("Plants #13, #18, and #22 start on top of the draw deck") >= 0, ruleset_id.capitalize() + " Quebec canonical summary explains top cards")
		runner.assert_true(plant_section_text.find("never tuck an Ecological plant") >= 0, ruleset_id.capitalize() + " Quebec canonical summary explains ecological tuck skipping")
	var original_modal_state = _create_match("quebec", "original", "base_game", 3)
	var original_modal = RulesReferenceModal.create_embedded_panel(original_modal_state, -1)
	var original_modal_text = str(original_modal._rules_label.text)
	runner.assert_true(original_modal_text.find("Plant Removal Protection") >= 0 and original_modal_text.find("Top of Draw Deck") >= 0 and original_modal_text.find("Ecological Tuck Protection") >= 0, "Quebec Original RulesReferenceModal renders map-specific ecological and top-deck notes")
	runner.assert_true(original_modal_text.find("Trust") < 0, "Quebec Original RulesReferenceModal omits Trust mode notes")
	original_modal.free()
	var recharged_modal_state = _create_match("quebec", "recharged", "base_game", 3)
	var recharged_modal = RulesReferenceModal.create_embedded_panel(recharged_modal_state, -1)
	var recharged_modal_text = str(recharged_modal._rules_label.text)
	runner.assert_true(recharged_modal_text.find("Plant Removal Protection") >= 0 and recharged_modal_text.find("Top of Draw Deck") >= 0 and recharged_modal_text.find("Ecological Tuck Protection") >= 0, "Quebec Recharged RulesReferenceModal renders map-specific ecological and top-deck notes")
	runner.assert_true(recharged_modal_text.find("starting Garbage at 7 Elektro") >= 0 and recharged_modal_text.find("starting Garbage at 6 Elektro") < 0, "Quebec Recharged RulesReferenceModal reports Garbage at 7 Elektro")
	runner.assert_true(recharged_modal_text.find("Trust") < 0, "Quebec Recharged RulesReferenceModal omits Trust mode notes")
	recharged_modal.free()
	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("quebec", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders Quebec card preview under Original")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("quebec", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders Quebec card preview under Recharged")
	map_step.queue_free()

func _test_quebec_ecological_protection_and_top_cards(runner):
	var ecological_numbers = _ecological_plant_numbers("base_game")
	runner.assert_true(ecological_numbers.size() == 8, "Base game deck lists eight Ecological plants for Quebec protection checks")
	for ruleset_id in ["original", "recharged"]:
		for seat_count in [2, 3, 4]:
			for _repeat_index in range(3):
				var state = _create_match("quebec", ruleset_id, "base_game", seat_count)
				runner.assert_true(int(state.draw_pile[0]) == 13 and int(state.draw_pile[1]) == 18 and int(state.draw_pile[2]) == 22, ruleset_id.capitalize() + " Quebec " + str(seat_count) + "P stacks Plants #13, #18, #22 on top of draw_pile in order")
				var present_cards = state.actual_market + state.futures_market + state.draw_pile
				for ecological_number in ecological_numbers:
					var occurrence_count = 0
					for present_card in present_cards:
						if int(present_card) == int(ecological_number):
							occurrence_count += 1
					runner.assert_true(occurrence_count == 1, ruleset_id.capitalize() + " Quebec " + str(seat_count) + "P keeps Ecological Plant #" + str(ecological_number) + " exactly once during setup")
				var expected_setup_summary = "[Quebec] Stacked Plants #13, #18, #22 on top of draw deck; ecological plants protected from random removal"
				runner.assert_true(_structured_history_contains(state, "map_setup", expected_setup_summary), ruleset_id.capitalize() + " Quebec " + str(seat_count) + "P logs exact setup summary")
				runner.assert_true(int(state.draw_pile[state.draw_pile.size() - 1]) == 0, ruleset_id.capitalize() + " Quebec " + str(seat_count) + "P keeps Step 3 card at the bottom of draw_pile")

func _test_quebec_phase_five_market_cycle(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_match("quebec", ruleset_id, "base_game", 3)
		state.step = 2
		state.actual_market = [3, 4, 5, 6]
		state.futures_market = [7, 8, 9, 44]
		state.draw_pile = [20, 21, 22, 0]
		state.structured_history = []
		state.history = []
		state.action_seq = 0
		state.discount_token = { active = false, plant_number = 0 }
		PlantMarket.cycle_bureaucracy_market(state, GameEngine)
		var combined_market = state.actual_market + state.futures_market
		runner.assert_true(not combined_market.has(9), ruleset_id.capitalize() + " Quebec skips Ecological Plant #44 and tucks Plant #9 instead of keeping #9 in market")
		runner.assert_true(combined_market.has(44), ruleset_id.capitalize() + " Quebec leaves Ecological Plant #44 in market")
		runner.assert_true(state.draw_pile == [21, 22, 0, 9], ruleset_id.capitalize() + " Quebec tucks Plant #9 beneath draw deck and draws Plant #20")
		runner.assert_true(combined_market.has(20), ruleset_id.capitalize() + " Quebec draws replacement Plant #20 into market")
		runner.assert_true(_structured_history_contains(state, "market_cycle", "[Quebec] Skipped ecological Plant #44 when tucking highest plant; tucked Plant #9 under draw deck"), ruleset_id.capitalize() + " Quebec logs exact skipped ecological tuck summary")
	var all_ecological_state = _create_match("quebec", "original", "base_game", 3)
	all_ecological_state.step = 2
	all_ecological_state.actual_market = [13, 18, 22, 44]
	all_ecological_state.futures_market = [50]
	all_ecological_state.draw_pile = [20, 21, 22, 0]
	PlantMarket.cycle_bureaucracy_market(all_ecological_state, GameEngine)
	runner.assert_true(all_ecological_state.actual_market == [13, 18, 22, 44] and all_ecological_state.futures_market == [50], "Quebec skips ecological tucking cleanly when every market plant is Ecological")
	runner.assert_true(all_ecological_state.draw_pile == [20, 21, 22, 0], "Quebec leaves draw pile unchanged when every market plant is Ecological")

func _test_quebec_phase_five_refill(runner):
	var map_definition = VW.Database.get_map("quebec")
	var expected_refills = {
		"2": [[3, 2, 1, 1], [3, 2, 2, 1], [3, 3, 3, 1]],
		"3": [[4, 2, 1, 1], [4, 3, 2, 1], [3, 3, 3, 1]],
		"4": [[5, 3, 2, 1], [4, 4, 3, 2], [4, 4, 4, 2]],
		"5": [[5, 4, 3, 2], [5, 5, 3, 3], [5, 4, 5, 2]],
		"6": [[7, 5, 3, 2], [6, 6, 5, 3], [6, 5, 6, 3]]
	}
	for seat_key in expected_refills.keys():
		var count_info = GameEngine._player_count_info(map_definition, int(seat_key), "original")
		runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], "Quebec " + str(seat_key) + "P refill table matches Quebec Resource Supply Table")
	var state = _create_match("quebec", "original", "base_game", 4)
	state.step = 2
	state.draw_pile = [20, 21, 22, 0]
	for _drain_index in range(5):
		ResourceMarket.buy_one(state.resource_market, "coal")
		ResourceMarket.buy_one(state.resource_market, "oil")
		ResourceMarket.buy_one(state.resource_market, "garbage")
	ResourceMarket.buy_one(state.resource_market, "uranium")
	var coal_before = ResourceMarket.total_stock(state.resource_market, "coal")
	var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
	var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
	var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var coal_after = ResourceMarket.total_stock(state.resource_market, "coal")
	var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
	var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
	var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
	runner.assert_true(coal_after - coal_before == 4, "Quebec 4P Step 2 replenishes 4 Coal tokens")
	runner.assert_true(oil_after - oil_before == 4, "Quebec 4P Step 2 replenishes 4 Oil tokens")
	runner.assert_true(garbage_after - garbage_before == 3, "Quebec 4P Step 2 replenishes 3 Garbage tokens")
	runner.assert_true(uranium_after - uranium_before == 2, "Quebec 4P Step 2 replenishes 2 Uranium tokens")
	var refill_entry = _latest_structured_history_entry(state, "resource_refill")
	var refill_detail = str(refill_entry.get("detail", ""))
	runner.assert_true(refill_detail.find("coal +4") >= 0 and refill_detail.find("oil +4") >= 0 and refill_detail.find("garbage +3") >= 0 and refill_detail.find("uranium +2") >= 0, "Quebec 4P Step 2 refill log reports Quebec supply table rates")

func _create_baden_wurttemberg_match(ruleset_id, seat_count = 3, active_regions = []):
	var resolved_regions = active_regions.duplicate()
	if resolved_regions.is_empty():
		resolved_regions = ["region_1", "region_2", "region_3", "region_4", "region_5"]
	return GameEngine.create_match({
		map_id = "baden_wurttemberg",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = resolved_regions,
		seats = _build_seats(seat_count)
	})

func _assert_baden_wurttemberg_starting_market(runner, ruleset_id):
	var state = _create_baden_wurttemberg_match(ruleset_id, 3)
	var expected_garbage_price = 6 if ruleset_id == "recharged" else 7
	var expected_garbage_total = 9 if ruleset_id == "recharged" else 6
	runner.assert_true(str(state.map_id) == "baden_wurttemberg", ruleset_id.capitalize() + " Baden-Württemberg match records map_id baden_wurttemberg")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 24 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 1, ruleset_id.capitalize() + " Baden-Württemberg Coal starts at 1..8 with 24 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 18 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 3, ruleset_id.capitalize() + " Baden-Württemberg Oil starts at 3..8 with 18 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == expected_garbage_total and ResourceMarket.next_unit_price(state.resource_market, "garbage") == expected_garbage_price, ruleset_id.capitalize() + " Baden-Württemberg Garbage fills from its edition start price")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 2 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 14, ruleset_id.capitalize() + " Baden-Württemberg Uranium starts at 14..16 with 2 tokens")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 1, 8), ruleset_id.capitalize() + " Baden-Württemberg Coal bins fill 1..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 3, 8), ruleset_id.capitalize() + " Baden-Württemberg Oil bins fill 3..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "garbage", expected_garbage_price, 8), ruleset_id.capitalize() + " Baden-Württemberg Garbage bins fill from its edition start price")
	runner.assert_true(_market_matches_fill(state.resource_market, "uranium", 14, 16), ruleset_id.capitalize() + " Baden-Württemberg Uranium bins fill 14..16")

func _test_baden_wurttemberg_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("baden_wurttemberg")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Baden-Württemberg map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Baden-Württemberg map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("baden_wurttemberg"), "Baden-Württemberg is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("baden_wurttemberg"), "Baden-Württemberg is selectable under Recharged ruleset")
	runner.assert_true(int(map_definition.star_rating) == 4, "Baden-Württemberg declares 4-star rating")
	runner.assert_true(map_definition.regions.size() == 5, "Baden-Württemberg graph has 5 regions")
	for region_id in ["region_1", "region_2", "region_3", "region_4", "region_5"]:
		var configured_name = str(map_definition.regions.get(region_id, {}).get("display_name", "")).strip_edges()
		runner.assert_true(configured_name != "" and configured_name != "Region " + region_id.substr(7), "Baden-Württemberg labels " + region_id + " with a geographic display_name")
	runner.assert_true(VW.Assets.get_map_base_texture("baden_wurttemberg") != null, "Baden-Württemberg base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("baden_wurttemberg") != null, "Baden-Württemberg preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("baden_wurttemberg") != null, "Baden-Württemberg overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("baden_wurttemberg") != null, "Baden-Württemberg region mask texture loads")
	_assert_baden_wurttemberg_starting_market(runner, "original")
	_assert_baden_wurttemberg_starting_market(runner, "recharged")
	var overrides = map_definition.rule_overrides
	runner.assert_true(bool(overrides.get("swap_turn_order_and_auction_phases", false)), "Baden-Württemberg enables swapped Phase 1/2")
	runner.assert_true(int(overrides.get("no_buy_remove_count", 0)) == 2, "Baden-Württemberg removes 2 lowest plants when no plant is sold")
	runner.assert_true(bool(overrides.get("disable_city_count_removal", false)), "Baden-Württemberg disables city-count plant obsolescence")
	runner.assert_true(bool(overrides.get("custom_thresholds", false)), "Baden-Württemberg enables custom Step 2 thresholds")
	var transregional_ids = ["ludwigshafen", "nürnberg", "augsburg", "strasbourg", "basel"]
	for city_id in transregional_ids:
		var city_definition = map_definition.cities.get(city_id, {})
		runner.assert_true(city_definition.get("slot_costs", []) == [15, 20] and city_definition.get("slot_min_steps", []) == [2, 3], "Baden-Württemberg transregional city " + city_id + " uses 15/20 slots locked until Steps 2 and 3")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	for summary_text in [summary_original, summary_recharged]:
		runner.assert_true(summary_text.find("phase 1 and phase 2") >= 0 and summary_text.find("transregional") >= 0 and summary_text.find("9 cities") >= 0 and summary_text.find("supply table") >= 0, "Baden-Württemberg rules summary explains swapped phases, transregional cities, thresholds, and supply table")
		runner.assert_true(summary_text.find("trust") < 0, "Baden-Württemberg rules summary omits Trust mode notes")
	runner.assert_true(summary_original.find("two lowest") >= 0 and summary_original.find("obsolescence is disabled") >= 0, "Baden-Württemberg Original rules note explains 2-plant removal and disabled obsolescence")
	for ruleset_id in ["original", "recharged"]:
		var sections = MapRulesSummaryBuilder.build_sections(map_definition, ruleset_id)
		var ordered_text = ""
		for section_entry in sections:
			for item_text in section_entry.items:
				ordered_text += str(item_text) + "\n"
		var swapped_index = ordered_text.find("Phase 1/2 swapped")
		var no_buy_index = ordered_text.find("No-purchase removal")
		var city_count_index = ordered_text.find("City-count plant obsolescence")
		var transregional_index = ordered_text.find("5 transregional cities")
		var threshold_index = ordered_text.find("Step 2 begins at 9/6/5")
		runner.assert_true(swapped_index >= 0 and transregional_index >= 0 and threshold_index >= 0, ruleset_id.capitalize() + " Baden-Württemberg canonical summary includes swapped phases, transregional cities, and custom thresholds")
		runner.assert_true(swapped_index < transregional_index and transregional_index < threshold_index, ruleset_id.capitalize() + " Baden-Württemberg canonical summary keeps map rules in canonical order")
		if ruleset_id == "original":
			runner.assert_true(no_buy_index >= 0 and city_count_index >= 0, "Original Baden-Württemberg canonical summary includes 2-plant removal and disabled obsolescence")
			runner.assert_true(swapped_index < no_buy_index and no_buy_index < city_count_index and city_count_index < transregional_index, "Original Baden-Württemberg canonical summary orders swapped phases, no-purchase removal, obsolescence, and transregional cities")
		else:
			runner.assert_true(no_buy_index < 0 and city_count_index < 0, "Recharged Baden-Württemberg canonical summary omits Original-only removal rules")
		var ordered_lower = ordered_text.to_lower()
		runner.assert_true(ordered_lower.find("trust") < 0 and ordered_lower.find("original") < 0 and ordered_lower.find("recharged") < 0, ruleset_id.capitalize() + " Baden-Württemberg canonical summary omits Trust and ruleset cross-talk")
	var original_state = _create_baden_wurttemberg_match("original", 3)
	var original_modal = RulesReferenceModal.create_embedded_panel(original_state, -1)
	var original_modal_text = str(original_modal._rules_label.text)
	var modal_swapped_index = original_modal_text.find("Swapped Phase 1/2")
	var modal_no_buy_index = original_modal_text.find("No-Purchase Removal")
	var modal_city_count_index = original_modal_text.find("City-Count Plant Obsolescence")
	var modal_transregional_index = original_modal_text.find("5 Transregional Cities")
	var modal_threshold_index = original_modal_text.find("Custom Step 2 Thresholds")
	runner.assert_true(modal_swapped_index >= 0 and modal_no_buy_index >= 0 and modal_city_count_index >= 0 and modal_transregional_index >= 0 and modal_threshold_index >= 0, "Baden-Württemberg Original RulesReferenceModal renders map-specific rules")
	runner.assert_true(modal_swapped_index < modal_no_buy_index and modal_no_buy_index < modal_city_count_index and modal_city_count_index < modal_transregional_index and modal_transregional_index < modal_threshold_index, "Baden-Württemberg Original RulesReferenceModal keeps map-specific rules in canonical order")
	runner.assert_true(original_modal_text.find("9 cities (2 players)") >= 0 and original_modal_text.find("6 cities (3-5 players)") >= 0 and original_modal_text.find("5 cities (6 players)") >= 0 and original_modal_text.find("Baden-Württemberg Resource Supply Table") >= 0, "Baden-Württemberg Original RulesReferenceModal explains thresholds and supply table")
	runner.assert_true(original_modal_text.find("Recharged Rules") < 0 and original_modal_text.find("Trust") < 0, "Baden-Württemberg Original RulesReferenceModal omits Recharged and Trust cross-talk")
	original_modal.free()
	var recharged_state = _create_baden_wurttemberg_match("recharged", 3)
	var recharged_modal = RulesReferenceModal.create_embedded_panel(recharged_state, -1)
	var recharged_modal_text = str(recharged_modal._rules_label.text)
	runner.assert_true(recharged_modal_text.find("Swapped Phase 1/2") >= 0 and recharged_modal_text.find("5 Transregional Cities") >= 0 and recharged_modal_text.find("Custom Step 2 Thresholds") >= 0, "Baden-Württemberg Recharged RulesReferenceModal renders swapped phases, transregional cities, and thresholds")
	runner.assert_true(recharged_modal_text.find("No-Purchase Removal") < 0 and recharged_modal_text.find("Trust") < 0, "Baden-Württemberg Recharged RulesReferenceModal omits Original no-purchase removal and Trust notes")
	recharged_modal.free()
	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("baden_wurttemberg", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders Baden-Württemberg card preview under Original")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("baden_wurttemberg", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders Baden-Württemberg card preview under Recharged")
	map_step.queue_free()

func _drive_baden_wurttemberg_plant_purchase(state, plant_number, bid_amount):
	var nominating_seat = GameEngine.active_seat(state)
	var nomination_result = GameEngine.apply_action(state, nominating_seat, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
		plant_number = plant_number,
		bid = bid_amount
	})
	if not bool(nomination_result.get("accepted", false)):
		return nomination_result
	var guard_count = 0
	while bool(state.auction.get("active", false)) and guard_count < 12:
		guard_count += 1
		var bidding_seat = GameEngine.active_seat(state)
		GameEngine.apply_action(state, bidding_seat, NetworkProtocol.ACTION_PASS_AUCTION, {})
	return nomination_result

func _test_baden_wurttemberg_swapped_phase_order(runner):
	for ruleset_id in ["original", "recharged"]:
		var state = _create_baden_wurttemberg_match(ruleset_id, 3)
		runner.assert_true(int(state.round_number) == 1 and int(state.phase) == 2 and state.turn_order == [0, 1, 2] and GameEngine.active_seat(state) == 0, ruleset_id.capitalize() + " Baden-Württemberg Round 1 starts directly in Auction using initial order")
		state.actual_market = [3, 4, 5, 6]
		state.futures_market = [7, 8, 9, 10]
		state.draw_pile = [20, 21, 22, 23, 0]
		for plant_number in [3, 4, 5]:
			_drive_baden_wurttemberg_plant_purchase(state, plant_number, plant_number)
		runner.assert_true(int(state.phase) == 3 and state.turn_order == [2, 1, 0], ruleset_id.capitalize() + " Baden-Württemberg Round 1 rearranges player order after auctions by bought plants")
		runner.assert_true(int(state.active_turn_position) == 2 and GameEngine.active_seat(state) == 0, ruleset_id.capitalize() + " Baden-Württemberg Round 1 Phase 3 starts at last position and runs reverse of new order")
		runner.assert_true(_structured_history_contains(state, "turn_order", "[Baden-Württemberg] Swapped Phase 1/2: rearranged player order after power plant auctions"), ruleset_id.capitalize() + " Baden-Württemberg logs exact swapped Phase 1/2 order message")
		state.players[0].built_cities = ["mannheim", "heidelberg"]
		state.players[0].city_score = 2
		state.players[1].built_cities = ["ulm"]
		state.players[1].city_score = 1
		state.players[2].built_cities = ["karlsruhe", "freiburg"]
		state.players[2].city_score = 2
		state.phase = 5
		state.draw_pile = [20, 21, 22, 23, 0]
		GameEngine._complete_phase_five_round(state)
		runner.assert_true(int(state.round_number) == 2 and int(state.phase) == 2 and state.turn_order == [2, 1, 0] and GameEngine.active_seat(state) == 2, ruleset_id.capitalize() + " Baden-Württemberg Round 2 auction runs in Round 1 order before rearranging")
		state.actual_market = [8, 9, 10, 11]
		state.futures_market = [12, 13, 14, 15]
		state.draw_pile = [20, 21, 22, 23, 0]
		state.market_min_costs = GameEngine.market_minimum_costs(state)
		RechargedRules.begin_phase_two(state, GameEngine)
		var second_round_passes = 0
		while GameEngine.active_seat(state) != 0 and second_round_passes < 4:
			second_round_passes += 1
			var passing_seat = GameEngine.active_seat(state)
			var pass_result = GameEngine.apply_action(state, passing_seat, NetworkProtocol.ACTION_PASS_PHASE, {})
			runner.assert_true(bool(pass_result.get("accepted", false)), ruleset_id.capitalize() + " Baden-Württemberg Round 2 early seat passes cleanly")
		var round_two_nomination = _drive_baden_wurttemberg_plant_purchase(state, 8, 8)
		runner.assert_true(bool(round_two_nomination.get("accepted", false)), ruleset_id.capitalize() + " Baden-Württemberg Round 2 seat 0 buys Plant #8 after the Round 1 order passes")
		runner.assert_true(int(state.phase) == 3 and state.turn_order == [0, 2, 1], ruleset_id.capitalize() + " Baden-Württemberg Round 2 rearranges order after auctions using cities then highest plant")
		runner.assert_true(int(state.active_turn_position) == 2 and GameEngine.active_seat(state) == 1, ruleset_id.capitalize() + " Baden-Württemberg Round 2 Phase 3 starts at last position in new order")
		var automa_state = GameEngine.create_match({
			map_id = "baden_wurttemberg",
			ruleset = ruleset_id,
			deck_id = "base_game",
			preserve_initial_order = true,
			seats = [
				{ player_name = "Alice", color = "red", control_mode = "local" },
				{ player_name = "Robo", color = "blue", control_mode = "automa_robots" },
				{ player_name = "Frida", color = "green", control_mode = "automa_frida" }
			]
		})
		var automa_round_completed = _drive_single_round_smoke(automa_state)
		runner.assert_true(automa_round_completed and int(automa_state.round_number) >= 2, ruleset_id.capitalize() + " Baden-Württemberg completes a full swapped-phase round with Frida and Robots")
		runner.assert_true(_structured_history_contains(automa_state, "turn_order", "Swapped Phase 1/2"), ruleset_id.capitalize() + " Baden-Württemberg automa round records swapped turn-order update")
	var hud_state = _create_baden_wurttemberg_match("original", 3)
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var hud_public_state = {
		map_id = "baden_wurttemberg",
		ruleset = "original",
		deck_id = "base_game",
		phase = 2,
		round_number = 1,
		step = 1,
		active_seat = 0,
		turn_order = [0, 1, 2],
		active_turn_position = 0,
		actual_market = hud_state.actual_market.duplicate(),
		futures_market = hud_state.futures_market.duplicate(),
		resource_market = hud_state.resource_market.duplicate(true),
		auction = hud_state.auction.duplicate(true),
		players = hud_state.players.duplicate(true),
		action_seq = 0
	}
	var hud_private_state = {
		seat_index = 0,
		player_name = "Player 1",
		color = "red",
		elektro = 50,
		plants = [],
		plant_resources = {},
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		built_cities = []
	}
	dashboard.update_state(hud_public_state, hud_private_state)
	runner.assert_true(str(dashboard._status_label.text).find("Swapped Phase 1/2") >= 0, "Baden-Württemberg Client HUD label shows Swapped Phase 1/2")
	dashboard.queue_free()

func _test_baden_wurttemberg_no_buy_removal(runner):
	var state = _create_baden_wurttemberg_match("original", 3)
	state.phase = 2
	state.round_number = 2
	state.actual_market = [3, 4, 5, 6]
	state.futures_market = [7, 8, 9, 10]
	state.draw_pile = [20, 21, 22, 0]
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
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
	for pass_index in range(3):
		var passing_seat = GameEngine.active_seat(state)
		var pass_result = GameEngine.apply_action(state, passing_seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		runner.assert_true(bool(pass_result.get("accepted", false)), "Baden-Württemberg no-buy pass " + str(pass_index + 1) + " is accepted")
	var combined_market = state.actual_market + state.futures_market
	runner.assert_true(not combined_market.has(3) and not combined_market.has(4), "Baden-Württemberg all-pass auction removes the two lowest plants #3 and #4")
	runner.assert_true(combined_market.has(20) and combined_market.has(21) and state.draw_pile == [22, 0], "Baden-Württemberg all-pass auction draws two replacements from the deck")
	runner.assert_true(_structured_history_contains(state, "market_removal", "[Baden-Württemberg] No plants sold: removed 2 lowest plants (#3, #4) and drew 2 replacements"), "Baden-Württemberg logs exact two-plant removal message")
	runner.assert_true(int(state.phase) == 3, "Baden-Württemberg all-pass auction still advances to Phase 3")

func _test_baden_wurttemberg_disabled_city_count_removal(runner):
	var map_definition = VW.Database.get_map("baden_wurttemberg")
	var built_city_ids = ["mannheim", "heidelberg", "sinsheim", "heilbronn", "karlsruhe", "pforzheim", "rastatt", "baden-baden"]
	for ruleset_id in ["original", "recharged"]:
		var state = _create_baden_wurttemberg_match(ruleset_id, 3)
		state.phase = 4
		state.step = 1
		state.turn_order = [0, 1, 2]
		state.active_turn_position = 0
		state.actual_market = [3, 4, 5, 6]
		state.futures_market = [7, 8, 9, 10]
		state.draw_pile = [20, 21, 22, 0]
		state.players[0].elektro = 500
		state.players[0].built_cities = built_city_ids.duplicate()
		state.players[0].city_score = built_city_ids.size()
		for built_city_id in built_city_ids:
			state.city_occupancy[built_city_id] = [0]
		var build_result = GameEngine.apply_action(state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = "stuttgart" })
		runner.assert_true(bool(build_result.get("accepted", false)), ruleset_id.capitalize() + " Baden-Württemberg builds the 9th city cleanly")
		runner.assert_true(MapGraph.city_build_cost(map_definition, state, 0, "stuttgart") < 0 or state.players[0].built_cities.has("stuttgart"), ruleset_id.capitalize() + " Baden-Württemberg build updates connected cities")
		runner.assert_true(state.actual_market == [3, 4, 5, 6] and state.futures_market == [7, 8, 9, 10], ruleset_id.capitalize() + " Baden-Württemberg building 9 cities never removes lower-numbered plants from the market")
		runner.assert_true(state.draw_pile == [20, 21, 22, 0], ruleset_id.capitalize() + " Baden-Württemberg city-count removal draws no replacement plants")

func _test_baden_wurttemberg_transregional_cities(runner):
	var map_definition = VW.Database.get_map("baden_wurttemberg")
	var transregional_ids = ["ludwigshafen", "nürnberg", "augsburg", "strasbourg", "basel"]
	for ruleset_id in ["original", "recharged"]:
		for city_id in transregional_ids:
			var neighbor_entries = map_definition.adjacency.get(city_id, [])
			runner.assert_true(neighbor_entries.size() >= 1, "Baden-Württemberg transregional city " + city_id + " has a neighbor connection")
			var neighbor_id = str(neighbor_entries[0].target)
			var edge_cost = int(neighbor_entries[0].cost)
			runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, city_id, 0, 1) == -1, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " is locked in Step 1")
			var locked_state = _create_baden_wurttemberg_match(ruleset_id, 3)
			locked_state.phase = 4
			locked_state.step = 1
			locked_state.turn_order = [0, 1, 2]
			locked_state.active_turn_position = 0
			locked_state.players[0].elektro = 500
			locked_state.players[0].built_cities = [neighbor_id]
			locked_state.players[0].city_score = 1
			locked_state.city_occupancy[neighbor_id] = [0]
			runner.assert_true(MapGraph.city_build_cost(map_definition, locked_state, 0, city_id) == -1, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " rejects building in Step 1")
			var locked_result = GameEngine.apply_action(locked_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = city_id })
			runner.assert_true(not bool(locked_result.get("accepted", true)), ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " action rejected in Step 1")
			var step_two_state = _create_baden_wurttemberg_match(ruleset_id, 3)
			step_two_state.phase = 4
			step_two_state.step = 2
			step_two_state.turn_order = [0, 1, 2]
			step_two_state.active_turn_position = 0
			step_two_state.players[0].elektro = 500
			step_two_state.players[0].built_cities = [neighbor_id]
			step_two_state.players[0].city_score = 1
			step_two_state.city_occupancy[neighbor_id] = [0]
			runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, city_id, 0, 2) == 15, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " opens at 15 Elektro in Step 2")
			runner.assert_true(MapGraph.city_build_cost(map_definition, step_two_state, 0, city_id) == edge_cost + 15, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " Step 2 cost is connection plus 15 Elektro")
			var step_two_result = GameEngine.apply_action(step_two_state, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = city_id })
			runner.assert_true(bool(step_two_result.get("accepted", false)) and int(step_two_state.players[0].elektro) == 500 - edge_cost - 15, ruleset_id.capitalize() + " Baden-Württemberg builds the first house in " + city_id + " during Step 2")
			var step_three_state = _create_baden_wurttemberg_match(ruleset_id, 3)
			step_three_state.phase = 4
			step_three_state.step = 3
			step_three_state.turn_order = [1, 0, 2]
			step_three_state.active_turn_position = 0
			step_three_state.players[1].elektro = 500
			step_three_state.players[1].built_cities = [neighbor_id]
			step_three_state.players[1].city_score = 1
			step_three_state.city_occupancy[neighbor_id] = [0]
			step_three_state.city_occupancy[city_id] = [0]
			runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, city_id, 1, 3) == 20, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " second house costs 20 Elektro in Step 3")
			var second_house_result = GameEngine.apply_action(step_three_state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = city_id })
			runner.assert_true(bool(second_house_result.get("accepted", false)) and int(step_three_state.players[1].elektro) == 500 - edge_cost - 20, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " accepts a second house at 20 Elektro in Step 3")
			runner.assert_true(step_three_state.city_occupancy.get(city_id, []) == [0, 1], ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " holds two houses after Step 3")
			step_three_state.turn_order = [2, 1, 0]
			step_three_state.active_turn_position = 0
			step_three_state.players[2].elektro = 500
			step_three_state.players[2].built_cities = [neighbor_id]
			step_three_state.players[2].city_score = 1
			runner.assert_true(MapGraph.get_next_open_slot_cost(map_definition, city_id, 2, 3) == -1 and MapGraph.city_build_cost(map_definition, step_three_state, 2, city_id) == -1, ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " rejects a third house")
			var third_house_result = GameEngine.apply_action(step_three_state, 2, NetworkProtocol.ACTION_BUILD_CITY, { city_id = city_id })
			runner.assert_true(not bool(third_house_result.get("accepted", true)), ruleset_id.capitalize() + " Baden-Württemberg " + city_id + " action rejected for third house")

func _test_baden_wurttemberg_thresholds_and_replenishment(runner):
	var map_definition = VW.Database.get_map("baden_wurttemberg")
	var expected_step_two = {
		"2": 9,
		"3": 6,
		"4": 6,
		"5": 6,
		"6": 5
	}
	var expected_refills = {
		"2": [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]],
		"3": [[4, 2, 1, 1], [5, 3, 2, 1], [3, 4, 3, 1]],
		"4": [[5, 3, 2, 1], [6, 4, 3, 2], [4, 5, 4, 2]],
		"5": [[5, 4, 3, 2], [7, 5, 3, 3], [5, 6, 5, 2]],
		"6": [[7, 5, 3, 2], [9, 6, 5, 3], [6, 7, 6, 3]]
	}
	var map_city_ids = map_definition.cities.keys()
	for ruleset_id in ["original", "recharged"]:
		for seat_key in expected_step_two.keys():
			var count_info = GameEngine._player_count_info(map_definition, int(seat_key), ruleset_id)
			runner.assert_true(int(count_info.get("step_two_cities", 0)) == int(expected_step_two[seat_key]), ruleset_id.capitalize() + " Baden-Württemberg " + seat_key + "P Step 2 threshold is " + str(expected_step_two[seat_key]))
			runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], ruleset_id.capitalize() + " Baden-Württemberg " + seat_key + "P refill table matches the Baden-Württemberg Resource Supply Table")
			var seat_count = int(seat_key)
			var threshold_value = int(expected_step_two[seat_key])
			var below_state = _create_baden_wurttemberg_match(ruleset_id, seat_count)
			below_state.phase = 4
			below_state.step = 1
			below_state.end_game_triggered = false
			below_state.actual_market = [3, 4, 5, 6]
			below_state.futures_market = [7, 8, 9, 10]
			below_state.draw_pile = [20, 21, 22, 0]
			below_state.players[0].built_cities = map_city_ids.slice(0, threshold_value - 1)
			below_state.players[0].city_score = threshold_value - 1
			BureaucracyRules._finalize_phase_four(below_state, GameEngine)
			runner.assert_true(int(below_state.step) == 1, ruleset_id.capitalize() + " Baden-Württemberg " + seat_key + "P stays in Step 1 below " + str(threshold_value) + " cities")
			var trigger_state = _create_baden_wurttemberg_match(ruleset_id, seat_count)
			trigger_state.phase = 4
			trigger_state.step = 1
			trigger_state.end_game_triggered = false
			trigger_state.actual_market = [3, 4, 5, 6]
			trigger_state.futures_market = [7, 8, 9, 10]
			trigger_state.draw_pile = [20, 21, 22, 0]
			trigger_state.players[0].built_cities = map_city_ids.slice(0, threshold_value)
			trigger_state.players[0].city_score = threshold_value
			BureaucracyRules._finalize_phase_four(trigger_state, GameEngine)
			runner.assert_true(int(trigger_state.step) == 2, ruleset_id.capitalize() + " Baden-Württemberg " + seat_key + "P triggers Step 2 at " + str(threshold_value) + " cities")
	var state = _create_baden_wurttemberg_match("original", 4)
	state.step = 2
	state.draw_pile = [20, 21, 22, 0]
	for _drain_index in range(8):
		ResourceMarket.buy_one(state.resource_market, "coal")
		ResourceMarket.buy_one(state.resource_market, "oil")
	for _drain_index in range(5):
		ResourceMarket.buy_one(state.resource_market, "garbage")
	for _drain_index in range(2):
		ResourceMarket.buy_one(state.resource_market, "uranium")
	var coal_before = ResourceMarket.total_stock(state.resource_market, "coal")
	var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
	var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
	var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	var coal_after = ResourceMarket.total_stock(state.resource_market, "coal")
	var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
	var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
	var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
	runner.assert_true(coal_after - coal_before == 6, "Baden-Württemberg 4P Step 2 replenishes 6 Coal tokens")
	runner.assert_true(oil_after - oil_before == 4, "Baden-Württemberg 4P Step 2 replenishes 4 Oil tokens")
	runner.assert_true(garbage_after - garbage_before == 3, "Baden-Württemberg 4P Step 2 replenishes 3 Garbage tokens")
	runner.assert_true(uranium_after - uranium_before == 2, "Baden-Württemberg 4P Step 2 replenishes 2 Uranium tokens")
	var refill_entry = _latest_structured_history_entry(state, "resource_refill")
	var refill_detail = str(refill_entry.get("detail", ""))
	runner.assert_true(refill_detail.find("coal +6") >= 0 and refill_detail.find("oil +4") >= 0 and refill_detail.find("garbage +3") >= 0 and refill_detail.find("uranium +2") >= 0, "Baden-Württemberg 4P Step 2 refill log reports Baden-Württemberg supply table rates")

func _create_north_america_match(ruleset_id, seat_count = 3, active_regions = []):
	var resolved_regions = active_regions.duplicate()
	if resolved_regions.is_empty():
		resolved_regions = ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6", "region_7"]
	return GameEngine.create_match({
		map_id = "north_america",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = resolved_regions,
		seats = _build_seats(seat_count)
	})

func _market_bins_field(market, resource_type, field_name):
	var values = []
	for bin_entry in market.get(resource_type, []):
		values.append(int(bin_entry.get(field_name, 0)))
	return values

func _market_bin_at_price(market, resource_type, price_value):
	for bin_entry in market.get(resource_type, []):
		if int(bin_entry.get("price", 0)) == int(price_value):
			return bin_entry
	return {}

func _map_edge_cost(map_definition, source_city, target_city):
	for neighbor_entry in map_definition.adjacency.get(str(source_city), []):
		if str(neighbor_entry.target) == str(target_city):
			return int(neighbor_entry.cost)
	return -1

func _assert_north_america_starting_market(runner, ruleset_id):
	var state = _create_north_america_match(ruleset_id, 3)
	runner.assert_true(str(state.map_id) == "north_america", ruleset_id.capitalize() + " North America match records map_id north_america")
	var expected_prices = [1, 2, 3, 4, 5, 6, 7, 8, 9]
	var expected_capacities = {
		coal = [4, 4, 4, 2, 2, 2, 2, 2, 2],
		oil = [2, 2, 2, 2, 2, 2, 2, 2, 4],
		garbage = [3, 3, 3, 3, 3, 3, 3, 3, 0],
		uranium = [1, 1, 1, 1, 1, 1, 2, 2, 2]
	}
	var expected_amounts = {
		coal = [0, 4, 4, 2, 2, 2, 2, 2, 2],
		oil = [0, 0, 0, 2, 2, 2, 2, 2, 4],
		garbage = [0, 0, 3, 3, 3, 3, 3, 3, 0],
		uranium = [0, 0, 0, 0, 0, 0, 0, 0, 2]
	}
	var expected_totals = { coal = 20, oil = 14, garbage = 18, uranium = 2 }
	var expected_prices_start = { coal = 2, oil = 4, garbage = 3, uranium = 9 }
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		var market_bins = state.resource_market.get(resource_type, [])
		runner.assert_true(market_bins.size() == 9 and _market_bins_field(state.resource_market, resource_type, "price") == expected_prices, ruleset_id.capitalize() + " North America " + resource_type + " track has exactly 9 price spaces 1..9")
		runner.assert_true(_market_bins_field(state.resource_market, resource_type, "capacity") == expected_capacities[resource_type], ruleset_id.capitalize() + " North America " + resource_type + " per-space capacities match the Expansion 13 board")
		runner.assert_true(_market_bins_field(state.resource_market, resource_type, "amount") == expected_amounts[resource_type], ruleset_id.capitalize() + " North America " + resource_type + " starting amounts match the Expansion 13 board")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, resource_type) == int(expected_totals[resource_type]), ruleset_id.capitalize() + " North America " + resource_type + " starts with " + str(expected_totals[resource_type]) + " tokens")
		runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, resource_type) == int(expected_prices_start[resource_type]), ruleset_id.capitalize() + " North America " + resource_type + " cheapest price starts at " + str(expected_prices_start[resource_type]))
	runner.assert_true(_structured_history_contains(state, "map_setup", "[North America] 9-space resource track initialized: Coal 2..9, Oil 4..9, Garbage 3..8, Uranium 9"), ruleset_id.capitalize() + " North America setup logs the 9-space starting market")

func _test_north_america_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("north_america")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "North America map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "North America map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("north_america"), "North America is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("north_america"), "North America is selectable under Recharged ruleset")
	runner.assert_true(int(map_definition.star_rating) == 2, "North America declares 2-star rating")
	runner.assert_true(map_definition.regions.size() == 7 and map_definition.cities.size() == 49, "North America graph has 7 regions and 49 cities")
	for region_id in ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6", "region_7"]:
		var configured_name = str(map_definition.regions.get(region_id, {}).get("display_name", "")).strip_edges()
		runner.assert_true(configured_name != "" and configured_name != "Region " + region_id.substr(7), "North America labels " + region_id + " with a geographic display_name")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [2, 4, 3, 9] and map_definition.get_start_resources_for_ruleset("recharged") == [2, 4, 3, 9], "North America starts Coal 2..9, Oil 4..9, Garbage 3..8, and Uranium 9 in both rulesets")
	runner.assert_true(ResourceMarket.uses_nine_space_track(map_definition.rule_overrides) and str(map_definition.rule_overrides.get("resource_track_mode", "")) == "nine_space", "North America configures resource_track_mode nine_space")
	runner.assert_true(VW.Assets.get_map_base_texture("north_america") != null, "North America base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("north_america") != null, "North America preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("north_america") != null, "North America overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("north_america") != null, "North America region mask texture loads")
	var checked_edges = {
		"toronto|detroit": 8,
		"toronto|pittsburgh": 11,
		"toronto|new york a": 14,
		"detroit|columbus": 7,
		"columbus|pittsburgh": 6,
		"columbus|washington": 12,
		"pittsburgh|new york b": 11,
		"pittsburgh|philadelphia": 9,
		"pittsburgh|washington": 7,
		"new york b|philadelphia": 3,
		"philadelphia|washington": 5,
		"washington|charlotte": 12
	}
	for edge_key in checked_edges.keys():
		var edge_parts = str(edge_key).split("|")
		runner.assert_true(_map_edge_cost(map_definition, edge_parts[0], edge_parts[1]) == int(checked_edges[edge_key]), "North America edge " + str(edge_parts[0]) + " -> " + str(edge_parts[1]) + " costs " + str(checked_edges[edge_key]))
	var twin_pairs = [["new york a", "new york b"], ["mexico city a", "mexico city b"]]
	for pair in twin_pairs:
		runner.assert_true(_map_edge_cost(map_definition, pair[0], pair[1]) == 0 and _map_edge_cost(map_definition, pair[1], pair[0]) == 0, "North America twin metropolis " + str(pair[0]) + " and " + str(pair[1]) + " link at 0 Elektro")
	_assert_north_america_starting_market(runner, "original")
	_assert_north_america_starting_market(runner, "recharged")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	for summary_text in [summary_original, summary_recharged]:
		runner.assert_true(summary_text.find("7 regions") >= 0 and summary_text.find("9-space") >= 0 and summary_text.find("coal 2..9") >= 0 and summary_text.find("oil 4..9") >= 0 and summary_text.find("garbage 3..8") >= 0 and summary_text.find("uranium 9") >= 0 and summary_text.find("new york") >= 0 and summary_text.find("mexico city") >= 0, "North America rules summary explains the 7-region board, 9-space starting market, and twin metropolises")
		runner.assert_true(summary_text.find("trust") < 0, "North America rules summary omits Trust mode notes")
	for ruleset_id in ["original", "recharged"]:
		var sections = MapRulesSummaryBuilder.build_sections(map_definition, ruleset_id)
		var ordered_text = ""
		for section_entry in sections:
			for item_text in section_entry.items:
				ordered_text += str(item_text) + "\n"
		var region_index = ordered_text.find("7 regions across 49 cities")
		var track_index = ordered_text.find("9-space resource track")
		var starting_index = ordered_text.find("Starting market: Coal 2..9, Oil 4..9, Garbage 3..8, Uranium 9")
		var metropolis_index = ordered_text.find("New York and Mexico City are 0 Elektro twin metropolises")
		runner.assert_true(region_index >= 0 and track_index >= 0 and starting_index >= 0 and metropolis_index >= 0, ruleset_id.capitalize() + " North America canonical summary includes regions, 9-space track, starting market, and twin metropolises")
		runner.assert_true(region_index < track_index and track_index < starting_index and starting_index < metropolis_index, ruleset_id.capitalize() + " North America canonical summary keeps rules in canonical order")
		var ordered_lower = ordered_text.to_lower()
		runner.assert_true(ordered_lower.find("trust") < 0 and ordered_lower.find("original") < 0 and ordered_lower.find("recharged") < 0, ruleset_id.capitalize() + " North America canonical summary omits Trust and ruleset cross-talk")
	var original_state = _create_north_america_match("original", 3)
	var original_modal = RulesReferenceModal.create_embedded_panel(original_state, -1)
	var original_modal_text = str(original_modal._rules_label.text)
	runner.assert_true(original_modal_text.find("7 regions") >= 0 and original_modal_text.find("9-space resource track") >= 0 and original_modal_text.find("Starting market: Coal 2..9, Oil 4..9, Garbage 3..8, Uranium 9") >= 0 and original_modal_text.find("New York and Mexico City") >= 0 and original_modal_text.find("0 Elektro") >= 0, "North America Original RulesReferenceModal renders map-specific rules")
	runner.assert_true(original_modal_text.find("Trust") < 0 and original_modal_text.find("USA") < 0, "North America Original RulesReferenceModal omits USA and Trust cross-talk")
	original_modal.free()
	var recharged_state = _create_north_america_match("recharged", 3)
	var recharged_modal = RulesReferenceModal.create_embedded_panel(recharged_state, -1)
	var recharged_modal_text = str(recharged_modal._rules_label.text)
	runner.assert_true(recharged_modal_text.find("7 regions") >= 0 and recharged_modal_text.find("9-space resource track") >= 0 and recharged_modal_text.find("Starting market: Coal 2..9, Oil 4..9, Garbage 3..8, Uranium 9") >= 0 and recharged_modal_text.find("New York and Mexico City") >= 0 and recharged_modal_text.find("0 Elektro") >= 0, "North America Recharged RulesReferenceModal renders map-specific rules")
	runner.assert_true(recharged_modal_text.find("Trust") < 0, "North America Recharged RulesReferenceModal omits Trust cross-talk")
	recharged_modal.free()
	var regions_step = SetupRegionsStep.new()
	runner.add_child(regions_step)
	var expected_region_counts = { 2: 3, 3: 3, 4: 4, 5: 5, 6: 5 }
	for seat_count in [2, 3, 4, 5, 6]:
		regions_step.configure(map_definition, seat_count, false, "original")
		runner.assert_true(regions_step.required_region_count == int(expected_region_counts[seat_count]) and regions_step.region_buttons.size() == 7, "SetupRegionsStep configures " + str(seat_count) + "P North America with 7 regions")
		regions_step.auto_select_regions()
		runner.assert_true(regions_step.get_chosen_regions().size() == int(expected_region_counts[seat_count]) and MatchSetupRules.are_regions_connected(map_definition, regions_step.get_chosen_regions()) and regions_step.is_selection_valid(), "SetupRegionsStep auto-selects " + str(expected_region_counts[seat_count]) + " contiguous North America regions for " + str(seat_count) + "P")
	regions_step.queue_free()
	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("north_america", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders North America card preview under Original")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("north_america", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders North America card preview under Recharged")
	map_step.queue_free()

func _test_north_america_nine_space_market_mechanics(runner):
	var buy_state = _create_north_america_match("original", 3)
	buy_state.phase = 3
	buy_state.turn_order = [0, 1, 2]
	buy_state.active_turn_position = 0
	buy_state.players[0].elektro = 100
	buy_state.players[0].plants = [11]
	buy_state.players[0].plant_resources = { "11": [] }
	buy_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var first_uranium_buy = GameEngine.apply_action(buy_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1, plant_number = 11 })
	runner.assert_true(bool(first_uranium_buy.get("accepted", false)) and int(buy_state.players[0].elektro) == 91 and int(_market_bin_at_price(buy_state.resource_market, "uranium", 9).get("amount", -1)) == 1, "North America buys Uranium from space 9 for 9 Elektro")
	runner.assert_true(ResourceMarket.next_unit_price(buy_state.resource_market, "uranium") == 9, "North America Uranium stays priced at 9 while space 9 has a second token")
	var second_uranium_buy = GameEngine.apply_action(buy_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1, plant_number = 11 })
	runner.assert_true(bool(second_uranium_buy.get("accepted", false)) and int(buy_state.players[0].elektro) == 82 and ResourceMarket.next_unit_price(buy_state.resource_market, "uranium") == -1, "North America second Uranium purchase empties space 9 and costs 9 Elektro")
	var restock_state = _create_north_america_match("original", 3)
	for bin_entry in restock_state.resource_market.uranium:
		bin_entry.amount = 0
	ResourceMarket.restock(restock_state.resource_market, "uranium", 12, 0, 12)
	runner.assert_true(_market_bins_field(restock_state.resource_market, "uranium", "amount") == [1, 1, 1, 1, 1, 1, 2, 2, 2] and ResourceMarket.total_stock(restock_state.resource_market, "uranium") == 12, "North America Uranium restock fills spaces 9, 8, 7 with 2 tokens each then spaces 6..1 with 1 token each")
	var coal_market = ResourceMarket.create_market([2, 4, 3, 9], { resource_track_mode = "nine_space" })
	var coal_prices = []
	for _coal_purchase in range(5):
		coal_prices.append(ResourceMarket.buy_one(coal_market, "coal"))
	runner.assert_true(coal_prices == [2, 2, 2, 2, 3], "North America Coal space capacity 4 is fully consumed before advancing from space 2 to space 3")
	var oil_market = ResourceMarket.create_market([2, 4, 3, 9], { resource_track_mode = "nine_space" })
	var oil_prices = []
	for _oil_purchase in range(11):
		oil_prices.append(ResourceMarket.buy_one(oil_market, "oil"))
	runner.assert_true(oil_prices == [4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9], "North America Oil advances through 2-token spaces before reaching 4-token space 9")
	var oil_refill_market = ResourceMarket.create_market([2, 4, 3, 9], { resource_track_mode = "nine_space" })
	for bin_entry in oil_refill_market.oil:
		bin_entry.amount = 0
	ResourceMarket.restock(oil_refill_market, "oil", 24, 0, 24)
	runner.assert_true(ResourceMarket.total_stock(oil_refill_market, "oil") == 20 and _market_bins_field(oil_refill_market, "oil", "amount") == [2, 2, 2, 2, 2, 2, 2, 2, 4], "North America Oil Phase 5 refill caps at track capacity 20 with 4 tokens on space 9")
	ResourceMarket.restock(oil_refill_market, "oil", 24, 0, 24)
	runner.assert_true(ResourceMarket.total_stock(oil_refill_market, "oil") == 20, "North America Oil refill never overflows track capacity")
	var save_state = _create_north_america_match("original", 3)
	save_state.phase = 3
	save_state.turn_order = [0, 1, 2]
	save_state.active_turn_position = 0
	save_state.players[0].elektro = 100
	save_state.players[0].plants = [11]
	save_state.players[0].plant_resources = { "11": [] }
	save_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	GameEngine.apply_action(save_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1, plant_number = 11 })
	ResourceMarket.buy_one(save_state.resource_market, "coal")
	ResourceMarket.buy_one(save_state.resource_market, "oil")
	var serialized = JSON.stringify(save_state)
	var restored = NetworkProtocol.normalize_json_numbers(JSON.parse_string(serialized))
	var restored_market = restored.get("resource_market", {})
	var slots_preserved = true
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		if _market_bins_field(save_state.resource_market, resource_type, "price") != _market_bins_field(restored_market, resource_type, "price"):
			slots_preserved = false
		if _market_bins_field(save_state.resource_market, resource_type, "capacity") != _market_bins_field(restored_market, resource_type, "capacity"):
			slots_preserved = false
		if _market_bins_field(save_state.resource_market, resource_type, "amount") != _market_bins_field(restored_market, resource_type, "amount"):
			slots_preserved = false
	runner.assert_true(slots_preserved, "North America 9-space market state round-trips through JSON save/load without corrupting slot arrays")

func _test_north_america_ui_and_track_rendering(runner):
	var map_definition = VW.Database.get_map("north_america")
	var state = _create_north_america_match("original", 3)
	state.phase = 3
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.players[0].elektro = 100
	state.players[0].plants = [11]
	state.players[0].plant_resources = { "11": [] }
	state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var grid = GridContainer.new()
	runner.add_child(grid)
	var bin_cells = ResourceTrackGrid.rebuild_market_grid(map_definition, grid, state, {}, func(_resource_type): pass)
	runner.assert_true(grid.columns == 10 and bin_cells.size() == 36, "North America ResourceTrackGrid renders 9 price spaces for all 4 resources")
	runner.assert_true(not bin_cells.has("coal:10") and not bin_cells.has("uranium:10") and not bin_cells.has("uranium:16") and bin_cells.has("uranium:9"), "North America ResourceTrackGrid uses spaces 1..9 and never renders 10/12/14/16 Uranium spaces")
	runner.assert_true(int(bin_cells["coal:2"].get_meta("capacity", -1)) == 4 and int(bin_cells["coal:2"].get_meta("amount", -1)) == 4, "North America ResourceTrackGrid shows Coal space 2 capacity 4 and amount 4")
	runner.assert_true(int(bin_cells["oil:9"].get_meta("capacity", -1)) == 4 and int(bin_cells["oil:9"].get_meta("amount", -1)) == 4, "North America ResourceTrackGrid shows Oil space 9 capacity 4 and amount 4")
	runner.assert_true(int(bin_cells["garbage:9"].get_meta("capacity", -1)) == 0 and int(bin_cells["garbage:9"].get_meta("amount", -1)) == 0, "North America ResourceTrackGrid shows Garbage space 9 capacity 0 and amount 0")
	runner.assert_true(int(bin_cells["uranium:9"].get_meta("capacity", -1)) == 2 and int(bin_cells["uranium:9"].get_meta("amount", -1)) == 2, "North America ResourceTrackGrid shows Uranium space 9 capacity 2 and amount 2")
	grid.queue_free()
	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(map_definition, state)
	runner.assert_true(resource_panel._bin_cells.size() == 36 and resource_panel._track_grid.columns == 10, "North America ResourceMarketPanel renders the 9-space resource track")
	resource_panel._on_resource_row_activated("uranium")
	runner.assert_true(int(resource_panel._pending_cart.get("uranium", 0)) == 1 and resource_panel._cart_total_cost() == 9, "North America ResourceMarketPanel stages Uranium from space 9 at 9 Elektro")
	resource_panel.queue_free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "north_america",
		ruleset = "original",
		deck_id = "base_game",
		phase = 3,
		round_number = 1,
		step = 1,
		active_seat = 0,
		turn_order = [0, 1, 2],
		active_turn_position = 0,
		actual_market = [],
		futures_market = [],
		resource_market = state.resource_market.duplicate(true),
		resource_markets = {},
		players = [
			{ seat_index = 0, player_name = "Player 1", color = "red", control_mode = "local", elektro = 100, built_cities = [] },
			{ seat_index = 1, player_name = "Player 2", color = "blue", control_mode = "local", elektro = 100, built_cities = [] },
			{ seat_index = 2, player_name = "Player 3", color = "green", control_mode = "local", elektro = 100, built_cities = [] }
		],
		action_seq = 0
	}
	var private_state = {
		seat_index = 0,
		elektro = 100,
		plants = [11],
		plant_resources = { "11": [] },
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		built_cities = []
	}
	var dashboard_actions = []
	dashboard.action_requested.connect(func(action_name, parameters): dashboard_actions.append({ action_name = action_name, parameters = parameters }))
	dashboard.update_state(public_state, private_state)
	var client_track = dashboard.find_child("client_nine_space_resource_track", true, false)
	runner.assert_true(client_track != null and bool(client_track.get_meta("nine_space_track", false)), "North America ClientDashboardView renders the compact 9-space track")
	var price_header_nine = dashboard.find_child("client_track_price_9", true, false)
	runner.assert_true(price_header_nine != null and str(price_header_nine.text) == "9", "North America ClientDashboardView displays price header 9")
	var uranium_space_nine = dashboard.find_child("client_track_uranium_9", true, false)
	var garbage_space_nine = dashboard.find_child("client_track_garbage_9", true, false)
	var coal_space_two = dashboard.find_child("client_track_coal_2", true, false)
	runner.assert_true(uranium_space_nine != null and str(uranium_space_nine.text) == "2/2" and int(uranium_space_nine.get_meta("capacity", -1)) == 2, "North America ClientDashboardView shows Uranium space 9 as 2/2")
	runner.assert_true(garbage_space_nine != null and str(garbage_space_nine.text) == "-" and int(garbage_space_nine.get_meta("capacity", -1)) == 0, "North America ClientDashboardView shows Garbage space 9 as having no slots")
	runner.assert_true(coal_space_two != null and str(coal_space_two.text) == "4/4" and int(coal_space_two.get_meta("capacity", -1)) == 4, "North America ClientDashboardView shows Coal space 2 as 4/4")
	var buy_labels = ["Buy Coal (2E)", "Buy Oil (4E)", "Buy Garbage (3E)", "Buy Uranium (9E)"]
	var uranium_button = null
	for buy_label in buy_labels:
		var matched_button = null
		for action_child in dashboard._phase_actions_box.get_children():
			if action_child is Button and str(action_child.text) == str(buy_label):
				matched_button = action_child
				break
		runner.assert_true(matched_button != null, "North America ClientDashboardView displays " + str(buy_label) + " buy button")
		if str(buy_label) == "Buy Uranium (9E)":
			uranium_button = matched_button
	if uranium_button != null:
		uranium_button.pressed.emit()
	runner.assert_true(dashboard_actions.size() == 1 and str(dashboard_actions[0].get("action_name", "")) == "buy_resource" and str(dashboard_actions[0].get("parameters", {}).get("resource", "")) == "uranium", "North America ClientDashboardView sends uranium buy_resource action at 9 Elektro")
	dashboard.queue_free()

func _test_north_america_replenishment(runner):
	var map_definition = VW.Database.get_map("north_america")
	var expected_refills = {
		"2": [[2, 3, 2, 2], [5, 1, 2, 1], [2, 3, 4, 2]],
		"3": [[2, 3, 2, 2], [5, 1, 2, 1], [2, 3, 4, 2]],
		"4": [[3, 3, 3, 2], [6, 2, 3, 1], [3, 4, 5, 2]],
		"5": [[4, 4, 3, 3], [7, 2, 3, 2], [4, 5, 6, 3]],
		"6": [[5, 5, 4, 3], [8, 3, 4, 2], [5, 6, 7, 4]]
	}
	for ruleset_id in ["original", "recharged"]:
		for seat_key in expected_refills.keys():
			var count_info = GameEngine._player_count_info(map_definition, int(seat_key), ruleset_id)
			runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], ruleset_id.capitalize() + " North America " + str(seat_key) + "P refill table matches the North America Resource Supply Table")
	for seat_key in expected_refills.keys():
		var state = _create_north_america_match("original", int(seat_key))
		state.step = 2
		state.draw_pile = [20, 21, 22, 0]
		for _coal_drain in range(10):
			ResourceMarket.buy_one(state.resource_market, "coal")
		for _oil_drain in range(4):
			ResourceMarket.buy_one(state.resource_market, "oil")
		for _garbage_drain in range(5):
			ResourceMarket.buy_one(state.resource_market, "garbage")
		for _uranium_drain in range(2):
			ResourceMarket.buy_one(state.resource_market, "uranium")
		var coal_before = ResourceMarket.total_stock(state.resource_market, "coal")
		var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
		var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
		var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
		BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
		var expected_rates = expected_refills[seat_key][1]
		var coal_after = ResourceMarket.total_stock(state.resource_market, "coal")
		var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
		var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
		var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
		runner.assert_true(coal_after - coal_before == int(expected_rates[0]), "North America " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[0]) + " Coal tokens")
		runner.assert_true(oil_after - oil_before == int(expected_rates[1]), "North America " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[1]) + " Oil tokens")
		runner.assert_true(garbage_after - garbage_before == int(expected_rates[2]), "North America " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[2]) + " Garbage tokens")
		runner.assert_true(uranium_after - uranium_before == int(expected_rates[3]), "North America " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[3]) + " Uranium tokens")
		var refill_entry = _latest_structured_history_entry(state, "resource_refill")
		var refill_detail = str(refill_entry.get("detail", ""))
		runner.assert_true(refill_detail.find("coal +" + str(int(expected_rates[0]))) >= 0 and refill_detail.find("oil +" + str(int(expected_rates[1]))) >= 0 and refill_detail.find("garbage +" + str(int(expected_rates[2]))) >= 0 and refill_detail.find("uranium +" + str(int(expected_rates[3]))) >= 0, "North America " + str(seat_key) + "P Step 2 refill log reports North America supply table rates")

func _test_north_america_state_sync(runner):
	var previous_active_game = VW.GameLibrary.active_game
	var host_state = _create_north_america_match("original", 3)
	host_state.phase = 3
	host_state.turn_order = [0, 1, 2]
	host_state.active_turn_position = 0
	host_state.players[0].elektro = 100
	host_state.players[0].plants = [11]
	host_state.players[0].plant_resources = { "11": [] }
	host_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	GameEngine.apply_action(host_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "uranium", amount = 1, plant_number = 11 })
	ResourceMarket.buy_one(host_state.resource_market, "coal")
	ResourceMarket.buy_one(host_state.resource_market, "oil")
	VW.GameLibrary.active_game = host_state
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
	runner.add_child(board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var state_payload = board._provide_network_state(0)
	var synced_market = state_payload.get("public_state", {}).get("resource_market", {})
	var synced_slots_match = true
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		if _market_bins_field(host_state.resource_market, resource_type, "capacity") != _market_bins_field(synced_market, resource_type, "capacity"):
			synced_slots_match = false
		if _market_bins_field(host_state.resource_market, resource_type, "amount") != _market_bins_field(synced_market, resource_type, "amount"):
			synced_slots_match = false
	runner.assert_true(synced_slots_match, "North America Host state_sync preserves 9-space resource market slot arrays")
	var encoded_sync = NetworkProtocol.build_state_sync(state_payload.get("public_state", {}), state_payload.get("private_state", {}))
	var restored_sync = NetworkProtocol.normalize_json_numbers(JSON.parse_string(JSON.stringify(encoded_sync)))
	var restored_sync_market = restored_sync.get("public_state", {}).get("resource_market", {})
	var sync_round_trip = true
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		if _market_bins_field(synced_market, resource_type, "capacity") != _market_bins_field(restored_sync_market, resource_type, "capacity"):
			sync_round_trip = false
		if _market_bins_field(synced_market, resource_type, "amount") != _market_bins_field(restored_sync_market, resource_type, "amount"):
			sync_round_trip = false
	runner.assert_true(sync_round_trip, "North America client state_sync payload round-trips 9-space market slots cleanly")
	runner.remove_child(board)
	board.free()
	VW.GameLibrary.active_game = previous_active_game
	await runner.get_tree().process_frame

func _create_europe_match(ruleset_id, seat_count = 3, active_regions = []):
	var resolved_regions = active_regions.duplicate()
	if resolved_regions.is_empty():
		resolved_regions = ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6", "region_7"]
	return GameEngine.create_match({
		map_id = "europe",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = resolved_regions,
		seats = _build_seats(seat_count)
	})

func _assert_europe_starting_market(runner, ruleset_id):
	var state = _create_europe_match(ruleset_id, 3)
	runner.assert_true(str(state.map_id) == "europe", ruleset_id.capitalize() + " Europe match records map_id europe")
	var expected_prices = [1, 2, 3, 4, 5, 6, 7, 8, 9]
	var expected_capacities = {
		coal = [4, 4, 4, 2, 2, 2, 2, 2, 2],
		oil = [2, 2, 2, 2, 2, 2, 2, 2, 4],
		garbage = [3, 3, 3, 3, 3, 3, 3, 3, 0],
		uranium = [1, 1, 1, 1, 1, 1, 2, 2, 2]
	}
	var expected_amounts = {
		coal = [0, 4, 4, 2, 2, 2, 2, 2, 2],
		oil = [0, 0, 2, 2, 2, 2, 2, 2, 4],
		garbage = [0, 0, 3, 3, 3, 3, 3, 3, 0],
		uranium = [0, 0, 0, 0, 0, 0, 0, 2, 2]
	}
	var expected_totals = { coal = 20, oil = 16, garbage = 18, uranium = 4 }
	var expected_prices_start = { coal = 2, oil = 3, garbage = 3, uranium = 8 }
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		var market_bins = state.resource_market.get(resource_type, [])
		runner.assert_true(market_bins.size() == 9 and _market_bins_field(state.resource_market, resource_type, "price") == expected_prices, ruleset_id.capitalize() + " Europe " + resource_type + " track has exactly 9 price spaces 1..9")
		runner.assert_true(_market_bins_field(state.resource_market, resource_type, "capacity") == expected_capacities[resource_type], ruleset_id.capitalize() + " Europe " + resource_type + " per-space capacities match the Expansion 13 board")
		runner.assert_true(_market_bins_field(state.resource_market, resource_type, "amount") == expected_amounts[resource_type], ruleset_id.capitalize() + " Europe " + resource_type + " starting amounts match the Expansion 13 board")
		runner.assert_true(ResourceMarket.total_stock(state.resource_market, resource_type) == int(expected_totals[resource_type]), ruleset_id.capitalize() + " Europe " + resource_type + " starts with " + str(expected_totals[resource_type]) + " tokens")
		runner.assert_true(ResourceMarket.next_unit_price(state.resource_market, resource_type) == int(expected_prices_start[resource_type]), ruleset_id.capitalize() + " Europe " + resource_type + " cheapest price starts at " + str(expected_prices_start[resource_type]))
	runner.assert_true(_structured_history_contains(state, "map_setup", "[Europe] 9-space resource track initialized: Coal 2..9, Oil 3..9, Garbage 3..8, Uranium 8..9"), ruleset_id.capitalize() + " Europe setup logs the 9-space starting market")

func _test_europe_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("europe")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Europe map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Europe map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("europe"), "Europe is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("europe"), "Europe is selectable under Recharged ruleset")
	runner.assert_true(int(map_definition.star_rating) == 3, "Europe declares 3-star rating")
	runner.assert_true(map_definition.regions.size() == 7 and map_definition.cities.size() == 49, "Europe graph has 7 regions and 49 cities")
	for region_id in ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6", "region_7"]:
		var configured_name = str(map_definition.regions.get(region_id, {}).get("display_name", "")).strip_edges()
		runner.assert_true(configured_name != "" and configured_name != "Region " + region_id.substr(7), "Europe labels " + region_id + " with a geographic display_name")
	runner.assert_true(map_definition.get_start_resources_for_ruleset("original") == [2, 3, 3, 8] and map_definition.get_start_resources_for_ruleset("recharged") == [2, 3, 3, 8], "Europe starts Coal 2..9, Oil 3..9, Garbage 3..8, and Uranium 8..9 in both rulesets")
	var overrides = map_definition.rule_overrides
	runner.assert_true(ResourceMarket.uses_nine_space_track(overrides) and str(overrides.get("resource_track_mode", "")) == "nine_space", "Europe configures resource_track_mode nine_space")
	runner.assert_true(int(overrides.get("futures_market_size", 0)) == 5, "Europe configures 5 opening Future Market slots")
	runner.assert_true(int(overrides.get("step_two_futures_market_size", 0)) == 4, "Europe configures 4 Step 2 Future Market slots")
	runner.assert_true(bool(overrides.get("no_plug_card_on_draw_stack", false)), "Europe configures no plug card on the draw stack")
	runner.assert_true(bool(overrides.get("step_two_remove_lowest_without_replacement", false)), "Europe configures Step 2 lowest plant removal without replacement")
	runner.assert_true(VW.Assets.get_map_base_texture("europe") != null, "Europe base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("europe") != null, "Europe preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("europe") != null, "Europe overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("europe") != null, "Europe region mask texture loads")
	var checked_edges = {
		"birmingham|london": 4,
		"london|paris": 16,
		"paris|lyon": 11,
		"paris|stuttgart": 14,
		"stuttgart|münchen": 4,
		"stuttgart|zürich": 5,
		"zürich|münchen": 8,
		"budapest|beograd": 10,
		"budapest|bucurești": 16,
		"budapest|odessa": 25,
		"beograd|bucurești": 12,
		"beograd|sofia": 11,
		"bucurești|odessa": 10,
		"bucurești|sofia": 9
	}
	for edge_key in checked_edges.keys():
		var edge_parts = str(edge_key).split("|")
		runner.assert_true(_map_edge_cost(map_definition, edge_parts[0], edge_parts[1]) == int(checked_edges[edge_key]), "Europe edge " + str(edge_parts[0]) + " -> " + str(edge_parts[1]) + " costs " + str(checked_edges[edge_key]))
	_assert_europe_starting_market(runner, "original")
	_assert_europe_starting_market(runner, "recharged")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	for summary_text in [summary_original, summary_recharged]:
		runner.assert_true(summary_text.find("7 regions") >= 0 and summary_text.find("49 cities") >= 0 and summary_text.find("9-space") >= 0 and summary_text.find("coal 2..9") >= 0 and summary_text.find("oil 3..9") >= 0 and summary_text.find("garbage 3..8") >= 0 and summary_text.find("uranium 8..9") >= 0 and summary_text.find("4 current and 5 future") >= 0 and summary_text.find("4 current and 4 future") >= 0, "Europe rules summary explains the 7-region board, 4+5 opening market, Step 2 shrink, 9-space track, and starting market")
		runner.assert_true(summary_text.find("trust") < 0, "Europe rules summary omits Trust mode notes")
	for ruleset_id in ["original", "recharged"]:
		var sections = MapRulesSummaryBuilder.build_sections(map_definition, ruleset_id)
		var ordered_text = ""
		for section_entry in sections:
			for item_text in section_entry.items:
				ordered_text += str(item_text) + "\n"
		var ordered_lower = ordered_text.to_lower()
		var region_index = ordered_lower.find("7 regions across 49 cities")
		var market_index = ordered_lower.find("4 current and 5 future plants")
		var shrink_index = ordered_lower.find("4 current and 4 future plants")
		var track_index = ordered_lower.find("9-space resource track")
		var starting_index = ordered_lower.find("starting market: coal 2..9, oil 3..9, garbage 3..8, uranium 8..9")
		runner.assert_true(region_index >= 0 and market_index >= 0 and shrink_index >= 0 and track_index >= 0 and starting_index >= 0, ruleset_id.capitalize() + " Europe canonical summary includes regions, 4+5 opening market, Step 2 shrink, 9-space track, and starting market")
		runner.assert_true(region_index < market_index and market_index < shrink_index and shrink_index < track_index and track_index < starting_index, ruleset_id.capitalize() + " Europe canonical summary keeps rules in canonical order")
		runner.assert_true(ordered_lower.find("trust") < 0 and ordered_lower.find("original") < 0 and ordered_lower.find("recharged") < 0, ruleset_id.capitalize() + " Europe canonical summary omits Trust and ruleset cross-talk")
	var original_state = _create_europe_match("original", 3)
	var original_modal = RulesReferenceModal.create_embedded_panel(original_state, -1)
	var original_modal_text = str(original_modal._rules_label.text)
	runner.assert_true(original_modal_text.find("7 regions") >= 0 and original_modal_text.find("9-space resource track") >= 0 and original_modal_text.find("Starting market: Coal 2..9, Oil 3..9, Garbage 3..8, Uranium 8..9") >= 0 and original_modal_text.find("4 Current and 5 Future") >= 0 and original_modal_text.find("4 Current and 4 Future") >= 0, "Europe Original RulesReferenceModal renders map-specific rules")
	runner.assert_true(original_modal_text.find("Trust") < 0 and original_modal_text.find("No Plug Card") < 0, "Europe Original RulesReferenceModal omits Trust and Recharged plug notes")
	original_modal.free()
	var recharged_state = _create_europe_match("recharged", 3)
	var recharged_modal = RulesReferenceModal.create_embedded_panel(recharged_state, -1)
	var recharged_modal_text = str(recharged_modal._rules_label.text)
	runner.assert_true(recharged_modal_text.find("7 regions") >= 0 and recharged_modal_text.find("9-space resource track") >= 0 and recharged_modal_text.find("Starting market: Coal 2..9, Oil 3..9, Garbage 3..8, Uranium 8..9") >= 0 and recharged_modal_text.find("4 Current and 5 Future") >= 0 and recharged_modal_text.find("4 Current and 4 Future") >= 0 and recharged_modal_text.find("No Plug Card on Draw Stack") >= 0, "Europe Recharged RulesReferenceModal renders map-specific rules")
	runner.assert_true(recharged_modal_text.find("Trust") < 0, "Europe Recharged RulesReferenceModal omits Trust cross-talk")
	recharged_modal.free()
	var regions_step = SetupRegionsStep.new()
	runner.add_child(regions_step)
	var expected_region_counts = { 2: 3, 3: 3, 4: 4, 5: 5, 6: 5 }
	for seat_count in [2, 3, 4, 5, 6]:
		regions_step.configure(map_definition, seat_count, false, "original")
		runner.assert_true(regions_step.required_region_count == int(expected_region_counts[seat_count]) and regions_step.region_buttons.size() == 7, "SetupRegionsStep configures " + str(seat_count) + "P Europe with 7 regions")
		regions_step.auto_select_regions()
		runner.assert_true(regions_step.get_chosen_regions().size() == int(expected_region_counts[seat_count]) and MatchSetupRules.are_regions_connected(map_definition, regions_step.get_chosen_regions()) and regions_step.is_selection_valid(), "SetupRegionsStep auto-selects " + str(expected_region_counts[seat_count]) + " contiguous Europe regions for " + str(seat_count) + "P")
	regions_step.queue_free()
	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("europe", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders Europe card preview under Original")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("europe", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders Europe card preview under Recharged")
	map_step.queue_free()

func _test_europe_opening_market_and_step_two_shrink(runner):
	var map_definition = VW.Database.get_map("europe")
	for ruleset_id in ["original", "recharged"]:
		for seat_count in [2, 3, 4, 5, 6]:
			var state = _create_europe_match(ruleset_id, seat_count)
			runner.assert_true(state.actual_market.size() == 4 and state.futures_market.size() == 5, ruleset_id.capitalize() + " Europe " + str(seat_count) + "P opens with 4 Current and 5 Future plants")
			var opening_market = state.actual_market + state.futures_market
			var sorted_opening = opening_market.duplicate()
			sorted_opening.sort()
			runner.assert_true(opening_market.size() == 9 and opening_market == sorted_opening and state.actual_market == sorted_opening.slice(0, 4) and state.futures_market == sorted_opening.slice(4, 9), ruleset_id.capitalize() + " Europe " + str(seat_count) + "P deals 9 opening plants ascending into 4 Current + 5 Future")
			var count_info = GameEngine._player_count_info(map_definition, seat_count, ruleset_id)
			var visible_cards = state.actual_market + state.futures_market + state.draw_pile
			runner.assert_true(visible_cards.size() == 43 - int(count_info.get("removed_plants", 0)), ruleset_id.capitalize() + " Europe " + str(seat_count) + "P preserves all undealt cards without loss or duplication")
			var unique_cards = {}
			var step_three_count = 0
			for raw_card in visible_cards:
				var card_number = int(raw_card)
				if card_number == 0:
					step_three_count += 1
					continue
				unique_cards[card_number] = int(unique_cards.get(card_number, 0)) + 1
			var all_unique = step_three_count == 1 and int(state.draw_pile[state.draw_pile.size() - 1]) == 0
			for card_number in unique_cards.keys():
				if int(unique_cards[card_number]) != 1:
					all_unique = false
			runner.assert_true(all_unique, ruleset_id.capitalize() + " Europe " + str(seat_count) + "P keeps every plant card unique and one Step 3 card at the bottom of the draw stack")
			if ruleset_id == "original":
				runner.assert_true(state.actual_market == [3, 4, 5, 6] and state.futures_market == [7, 8, 9, 10, 11], "Original Europe " + str(seat_count) + "P deals Plants #03-#11 cleanly")
			else:
				var opening_are_plugs = true
				for market_plant in opening_market:
					if int(market_plant) < 3 or int(market_plant) > 15:
						opening_are_plugs = false
				runner.assert_true(opening_are_plugs, "Recharged Europe " + str(seat_count) + "P draws 9 plug-back plants into the opening market")
				runner.assert_true(int(state.draw_pile[0]) >= 16, "Recharged Europe " + str(seat_count) + "P does not stack a plug card atop the draw deck")
				var plug_cards_present = 0
				for card_number in unique_cards.keys():
					if int(card_number) >= 3 and int(card_number) <= 15:
						plug_cards_present += 1
				runner.assert_true(plug_cards_present == 13 - int(count_info.get("removed_plug", 0)), "Recharged Europe " + str(seat_count) + "P keeps every remaining plug-back plant")
		var refill_state = _create_europe_match(ruleset_id, 3)
		refill_state.draw_pile = [20, 21, 22, 0]
		refill_state.actual_market.erase(int(refill_state.actual_market[0]))
		PlantMarket.draw_replacement(refill_state, 0, GameEngine)
		runner.assert_true(refill_state.actual_market.size() == 4 and refill_state.futures_market.size() == 5, ruleset_id.capitalize() + " Europe Step 1 replacement refills back to 4 Current + 5 Future")
		var shrink_state = _create_europe_match(ruleset_id, 3)
		shrink_state.draw_pile = [20, 21, 22, 0]
		shrink_state.phase = 4
		var built_cities = []
		for city_id in map_definition.cities.keys():
			if built_cities.size() >= 7:
				break
			built_cities.append(str(city_id))
		shrink_state.players[0].built_cities = built_cities
		var before_draw_pile = shrink_state.draw_pile.duplicate()
		var before_actual = shrink_state.actual_market.duplicate()
		var before_futures = shrink_state.futures_market.duplicate()
		var expected_removed = int(before_actual[0])
		var expected_remaining = before_actual.slice(1)
		expected_remaining.append_array(before_futures)
		expected_remaining.sort()
		BureaucracyRules._finalize_phase_four(shrink_state, GameEngine)
		runner.assert_true(int(shrink_state.step) == 2, ruleset_id.capitalize() + " Europe triggers Step 2 at 7 cities for 3 players")
		runner.assert_true(shrink_state.actual_market == expected_remaining.slice(0, 4) and shrink_state.futures_market == expected_remaining.slice(4, 8), ruleset_id.capitalize() + " Europe removes lowest Plant #" + str(expected_removed) + " without drawing a replacement and re-sorts to 4 Current + 4 Future")
		runner.assert_true(shrink_state.actual_market.size() == 4 and shrink_state.futures_market.size() == 4 and shrink_state.actual_market.size() + shrink_state.futures_market.size() == 8, ruleset_id.capitalize() + " Europe Step 2 market has 8 total plants")
		runner.assert_true(shrink_state.draw_pile == before_draw_pile, ruleset_id.capitalize() + " Europe Step 2 shrink leaves the draw pile untouched")
		runner.assert_true(not before_actual.is_empty() and not shrink_state.actual_market.has(expected_removed) and not shrink_state.futures_market.has(expected_removed), ruleset_id.capitalize() + " Europe Step 2 shrink removes the lowest Current Market plant")
		var expected_shrink_summary = "[Europe] Step 2 began: removed lowest Plant #" + str(expected_removed) + " without replacement (market reduced to 4 Current + 4 Future)"
		runner.assert_true(_structured_history_contains(shrink_state, "step_two", expected_shrink_summary), ruleset_id.capitalize() + " Europe logs the exact Step 2 shrink message")
		var latest_step_two = _latest_structured_history_entry(shrink_state, "step_two")
		runner.assert_true(str(latest_step_two.get("summary", "")) == expected_shrink_summary, ruleset_id.capitalize() + " Europe latest Step 2 entry is the shrink log")
		var market_after_shrink = shrink_state.actual_market.duplicate()
		var futures_after_shrink = shrink_state.futures_market.duplicate()
		BureaucracyRules._finalize_phase_four(shrink_state, GameEngine)
		runner.assert_true(shrink_state.actual_market == market_after_shrink and shrink_state.futures_market == futures_after_shrink and shrink_state.draw_pile == before_draw_pile, ruleset_id.capitalize() + " Europe Step 2 shrink runs only once")
		shrink_state.actual_market.erase(int(shrink_state.actual_market[0]))
		PlantMarket.draw_replacement(shrink_state, 0, GameEngine)
		runner.assert_true(shrink_state.actual_market.size() == 4 and shrink_state.futures_market.size() == 4, ruleset_id.capitalize() + " Europe Step 2 replacements refill back to 4 Current + 4 Future")
		var step_three_state = _create_europe_match(ruleset_id, 3)
		step_three_state.step = 2
		step_three_state.phase = 5
		step_three_state.actual_market = [4, 5, 6, 7]
		step_three_state.futures_market = [8, 9, 10, 11]
		step_three_state.draw_pile = [0]
		PlantMarket.draw_replacement(step_three_state, 0, GameEngine)
		runner.assert_true(int(step_three_state.step) == 3 and step_three_state.actual_market.size() == 6 and step_three_state.futures_market.is_empty(), ruleset_id.capitalize() + " Europe Step 3 still switches to a 6-plant Current Market")

func _test_europe_ui_rendering(runner):
	var state = _create_europe_match("original", 3)
	state.phase = 2
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	var panel = PlantMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(state)
	runner.assert_true(panel._actual_row.get_child_count() == 4 and panel._futures_row.get_child_count() == 5, "PlantMarketPanel renders 4 Current and 5 Future Market cards for Europe in Step 1")
	runner.assert_true(panel._market_card_size.x > 0 and panel._market_card_size.x <= 142 and panel._market_card_size.y > 0, "PlantMarketPanel applies responsive card sizing for Europe's 5-card Future Market")
	runner.assert_true(str(panel._step_label.text).find("4 Current + 5 Future market") >= 0, "PlantMarketPanel labels Europe's 4 Current + 5 Future market")
	panel.queue_free()
	var shrunk_state = state.duplicate(true)
	shrunk_state.step = 2
	shrunk_state.actual_market = [4, 5, 6, 7]
	shrunk_state.futures_market = [8, 9, 10, 11]
	var shrunk_panel = PlantMarketPanel.new()
	runner.add_child(shrunk_panel)
	shrunk_panel.set_state(shrunk_state)
	runner.assert_true(shrunk_panel._actual_row.get_child_count() == 4 and shrunk_panel._futures_row.get_child_count() == 4, "PlantMarketPanel renders 4 Current and 4 Future Market cards for Europe in Step 2")
	shrunk_panel.free()
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_state = {
		map_id = "europe",
		ruleset = "original",
		deck_id = "base_game",
		phase = 2,
		round_number = 1,
		step = 1,
		active_seat = 0,
		turn_order = [0, 1, 2],
		active_turn_position = 0,
		actual_market = state.actual_market.duplicate(),
		futures_market = state.futures_market.duplicate(),
		auction = { active = false },
		players = [
			{ seat_index = 0, player_name = "Player 1", color = "red", control_mode = "local", elektro = 100, built_cities = [] },
			{ seat_index = 1, player_name = "Player 2", color = "blue", control_mode = "local", elektro = 100, built_cities = [] },
			{ seat_index = 2, player_name = "Player 3", color = "green", control_mode = "local", elektro = 100, built_cities = [] }
		],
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
	var future_section = dashboard.find_child("client_future_market_section", true, false)
	var future_row = dashboard.find_child("client_future_market_row", true, false)
	runner.assert_true(future_section != null and int(future_section.get_meta("future_market_count", -1)) == 5, "ClientDashboardView renders Europe's 5 Future Market cards during Step 1")
	runner.assert_true(future_row != null and future_row.get_child_count() == 5, "ClientDashboardView Future Market row contains all 5 cards")
	var all_cards_valid = true
	var total_future_width = 0.0
	for future_index in range(future_row.get_child_count()):
		var future_card = future_row.get_child(future_index)
		if not bool(future_card.get_meta("future_market_card", false)) or int(future_card.get_meta("plant_number", 0)) != int(state.futures_market[future_index]):
			all_cards_valid = false
		if future_card is Control:
			total_future_width += float(future_card.custom_minimum_size.x)
	runner.assert_true(all_cards_valid, "ClientDashboardView names and orders Europe's 5 Future Market cards")
	runner.assert_true(total_future_width + 6.0 * 4.0 <= 1280.0 * 0.44, "ClientDashboardView keeps 5 Future Market cards within the actions panel width without overflow")
	runner.assert_true(_count_nominate_buttons(dashboard._phase_actions_box) == 4, "ClientDashboardView still renders only the 4 Current Market nomination cards")
	var shrunk_public_state = public_state.duplicate(true)
	shrunk_public_state.step = 2
	shrunk_public_state.actual_market = [4, 5, 6, 7]
	shrunk_public_state.futures_market = [8, 9, 10, 11]
	dashboard.update_state(shrunk_public_state, private_state)
	var shrunk_future_row = dashboard.find_child("client_future_market_row", true, false)
	runner.assert_true(shrunk_future_row != null and shrunk_future_row.get_child_count() == 4, "ClientDashboardView renders 4 Future Market cards for Europe in Step 2")
	dashboard.queue_free()

func _test_europe_replenishment(runner):
	var map_definition = VW.Database.get_map("europe")
	var expected_refills = {
		"2": [[2, 2, 2, 1], [6, 2, 3, 1], [2, 3, 5, 2]],
		"3": [[2, 2, 2, 1], [6, 2, 3, 1], [2, 3, 5, 2]],
		"4": [[3, 3, 3, 1], [7, 3, 4, 2], [4, 4, 5, 2]],
		"5": [[3, 4, 3, 2], [8, 3, 5, 3], [4, 5, 7, 3]],
		"6": [[5, 4, 4, 2], [10, 5, 6, 3], [5, 6, 8, 4]]
	}
	for ruleset_id in ["original", "recharged"]:
		for seat_key in expected_refills.keys():
			var count_info = GameEngine._player_count_info(map_definition, int(seat_key), ruleset_id)
			runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], ruleset_id.capitalize() + " Europe " + str(seat_key) + "P refill table matches the Europe Resource Supply Table")
	for seat_key in expected_refills.keys():
		var state = _create_europe_match("original", int(seat_key))
		state.step = 2
		state.draw_pile = [20, 21, 22, 0]
		for _coal_drain in range(12):
			ResourceMarket.buy_one(state.resource_market, "coal")
		for _oil_drain in range(8):
			ResourceMarket.buy_one(state.resource_market, "oil")
		for _garbage_drain in range(8):
			ResourceMarket.buy_one(state.resource_market, "garbage")
		for _uranium_drain in range(4):
			ResourceMarket.buy_one(state.resource_market, "uranium")
		var coal_before = ResourceMarket.total_stock(state.resource_market, "coal")
		var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
		var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
		var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
		BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
		var expected_rates = expected_refills[seat_key][1]
		var coal_after = ResourceMarket.total_stock(state.resource_market, "coal")
		var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
		var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
		var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
		runner.assert_true(coal_after - coal_before == int(expected_rates[0]), "Europe " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[0]) + " Coal tokens")
		runner.assert_true(oil_after - oil_before == int(expected_rates[1]), "Europe " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[1]) + " Oil tokens")
		runner.assert_true(garbage_after - garbage_before == int(expected_rates[2]), "Europe " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[2]) + " Garbage tokens")
		runner.assert_true(uranium_after - uranium_before == int(expected_rates[3]), "Europe " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[3]) + " Uranium tokens")
		var refill_entry = _latest_structured_history_entry(state, "resource_refill")
		var refill_detail = str(refill_entry.get("detail", ""))
		runner.assert_true(refill_detail.find("coal +" + str(int(expected_rates[0]))) >= 0 and refill_detail.find("oil +" + str(int(expected_rates[1]))) >= 0 and refill_detail.find("garbage +" + str(int(expected_rates[2]))) >= 0 and refill_detail.find("uranium +" + str(int(expected_rates[3]))) >= 0, "Europe " + str(seat_key) + "P Step 2 refill log reports Europe supply table rates")

func _create_middle_east_match(ruleset_id, seat_count = 3, active_regions = []):
	var resolved_regions = active_regions.duplicate()
	if resolved_regions.is_empty():
		resolved_regions = ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6"]
	return GameEngine.create_match({
		map_id = "middle_east",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		active_regions = resolved_regions,
		seats = _build_seats(seat_count)
	})

func _middle_east_oil_space_one_count(state):
	return int(_market_bin_at_price(state.resource_market, "oil", 1).get("amount", 0))

func _assert_middle_east_starting_market(runner, ruleset_id):
	var state = _create_middle_east_match(ruleset_id, 3)
	runner.assert_true(str(state.map_id) == "middle_east", ruleset_id.capitalize() + " Middle East match records map_id middle_east")
	var map_definition = VW.Database.get_map("middle_east")
	runner.assert_true(ResourceMarket.max_supply_for(map_definition.rule_overrides, "coal") == 24 and ResourceMarket.max_supply_for(map_definition.rule_overrides, "oil") == 24, ruleset_id.capitalize() + " Middle East pool limits cap Natural Gas at 24 and Oil at 24")
	runner.assert_true(ResourceMarket.max_supply_for(map_definition.rule_overrides, "garbage") == 21 and ResourceMarket.max_supply_for(map_definition.rule_overrides, "uranium") == 11, ruleset_id.capitalize() + " Middle East pool limits cap Garbage at 21 and Uranium at 11")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "coal") == 21 and ResourceMarket.next_unit_price(state.resource_market, "coal") == 2, ruleset_id.capitalize() + " Middle East Natural Gas starts at spaces 2..8 with 21 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 21 and ResourceMarket.next_unit_price(state.resource_market, "oil") == 2, ruleset_id.capitalize() + " Middle East Oil starts at spaces 2..8 with 21 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "garbage") == 3 and ResourceMarket.next_unit_price(state.resource_market, "garbage") == 8, ruleset_id.capitalize() + " Middle East Garbage starts at space 8 with 3 tokens")
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "uranium") == 3 and ResourceMarket.next_unit_price(state.resource_market, "uranium") == 12, ruleset_id.capitalize() + " Middle East Uranium starts at spaces 12..16 with 3 tokens")
	var garbage_space_one = _market_bin_at_price(state.resource_market, "garbage", 1)
	var uranium_space_one = _market_bin_at_price(state.resource_market, "uranium", 1)
	runner.assert_true(int(garbage_space_one.get("capacity", -1)) == 0 and int(garbage_space_one.get("amount", -1)) == 0, ruleset_id.capitalize() + " Middle East Garbage space 1 has capacity 0")
	runner.assert_true(int(uranium_space_one.get("capacity", -1)) == 0 and int(uranium_space_one.get("amount", -1)) == 0, ruleset_id.capitalize() + " Middle East Uranium space 1 has capacity 0")
	runner.assert_true(ResourceMarket.resource_min_price_for(map_definition.rule_overrides, "garbage") == 2 and ResourceMarket.resource_min_price_for(map_definition.rule_overrides, "uranium") == 2, ruleset_id.capitalize() + " Middle East Garbage and Uranium minimum price is 2 Elektro")
	runner.assert_true(_market_matches_fill(state.resource_market, "coal", 2, 8), ruleset_id.capitalize() + " Middle East Natural Gas bins fill 2..8")
	runner.assert_true(_market_matches_fill(state.resource_market, "oil", 2, 8), ruleset_id.capitalize() + " Middle East Oil bins fill 2..8")
	runner.assert_true(_structured_history_contains(state, "map_setup", "[Middle East] Setup:"), ruleset_id.capitalize() + " Middle East setup logs the canonical starting market")

func _test_middle_east_selectable_and_starting_market(runner):
	var map_definition = VW.Database.get_map("middle_east")
	runner.assert_true(map_definition != null and bool(map_definition.enabled), "Middle East map is enabled")
	runner.assert_true(map_definition.supports_ruleset("original") and map_definition.supports_ruleset("recharged"), "Middle East map declares Original and Recharged editions")
	runner.assert_true(VW.Database.list_maps(false, false, "original").has("middle_east"), "Middle East is selectable under Original ruleset")
	runner.assert_true(VW.Database.list_maps(false, false, "recharged").has("middle_east"), "Middle East is selectable under Recharged ruleset")
	runner.assert_true(int(map_definition.star_rating) == 5, "Middle East declares 5-star rating")
	runner.assert_true(map_definition.regions.size() == 6 and map_definition.cities.size() == 42, "Middle East graph has 6 regions and 42 cities")
	for region_id in ["region_1", "region_2", "region_3", "region_4", "region_5", "region_6"]:
		var configured_name = str(map_definition.regions.get(region_id, {}).get("display_name", "")).strip_edges()
		runner.assert_true(configured_name != "" and configured_name != "Region " + region_id.substr(7), "Middle East labels " + region_id + " with a geographic display_name")
	var overrides = map_definition.rule_overrides
	runner.assert_true(overrides.get("resource_labels", {}).get("coal", "") == "Natural Gas", "Middle East labels Coal as Natural Gas")
	var configured_pool_limits = overrides.get("resource_pool_limits", {})
	runner.assert_true(int(configured_pool_limits.get("coal", 0)) == 24 and int(configured_pool_limits.get("oil", 0)) == 24 and int(configured_pool_limits.get("garbage", 0)) == 21 and int(configured_pool_limits.get("uranium", 0)) == 11, "Middle East configures Natural Gas 24, Oil 24, Garbage 21, and Uranium 11 pool limits")
	var configured_min_prices = overrides.get("resource_min_price", {})
	runner.assert_true(int(configured_min_prices.get("garbage", 0)) == 2 and int(configured_min_prices.get("uranium", 0)) == 2, "Middle East configures Garbage and Uranium minimum price 2")
	runner.assert_true(overrides.get("unlimited_space_one_resources", []) == ["oil"], "Middle East configures unlimited Space 1 Oil")
	runner.assert_true(bool(overrides.get("oil_relocate_to_space_one_on_shortage", false)), "Middle East configures Oil relocation on shortage")
	runner.assert_true(overrides.get("step_one_ban_current_market_fuels", []) == ["garbage", "uranium"], "Middle East configures Step 1 Garbage and Nuclear Current Market filter")
	runner.assert_true(bool(overrides.get("step_two_on_first_step_three_draw", false)), "Middle East configures Step 2 on 1st Step 3 card draw")
	runner.assert_true(bool(overrides.get("step_two_tuck_two_largest", false)), "Middle East configures Step 2 two-largest Future Market tuck")
	runner.assert_true(VW.Assets.get_map_base_texture("middle_east") != null, "Middle East base map texture loads")
	runner.assert_true(VW.Assets.get_map_preview_texture("middle_east") != null, "Middle East preview map texture loads")
	runner.assert_true(VW.Assets.get_map_overlay_texture("middle_east") != null, "Middle East overlay texture loads")
	runner.assert_true(VW.Assets.get_map_region_mask_texture("middle_east") != null, "Middle East region mask texture loads")
	_assert_middle_east_starting_market(runner, "original")
	_assert_middle_east_starting_market(runner, "recharged")
	var summary_original = map_definition.get_rules_summary_for_ruleset("original").to_lower()
	var summary_recharged = map_definition.get_rules_summary_for_ruleset("recharged").to_lower()
	for summary_text in [summary_original, summary_recharged]:
		runner.assert_true(summary_text.find("natural gas") >= 0 and summary_text.find("21 garbage") >= 0 and summary_text.find("11 uranium") >= 0 and summary_text.find("2 elektro") >= 0 and summary_text.find("unlimited") >= 0 and summary_text.find("step 1") >= 0 and summary_text.find("step 2") >= 0 and summary_text.find("step 3") >= 0 and summary_text.find("supply table") >= 0, "Middle East rules summary explains Natural Gas, capped pools, minimum prices, unlimited Oil, Step 1 filter, Step 2/Step 3 triggers, and supply table")
		runner.assert_true(summary_text.find("trust") < 0, "Middle East rules summary omits Trust mode notes")
	for ruleset_id in ["original", "recharged"]:
		var sections = MapRulesSummaryBuilder.build_sections(map_definition, ruleset_id)
		var ordered_text = ""
		for section_entry in sections:
			for item_text in section_entry.items:
				ordered_text += str(item_text) + "\n"
		var region_index = ordered_text.find("6 regions across 42 cities")
		var filter_index = ordered_text.find("During setup and Step 1, Garbage and Nuclear")
		var starting_index = ordered_text.find("Starting market: Natural Gas 2..8, Oil 2..8, Garbage 8, Uranium 12..16")
		var minimum_index = ordered_text.find("Resource minimum prices")
		var relocation_index = ordered_text.find("Phase 5 Oil shortage relocation")
		var step_two_index = ordered_text.find("Step 2 is not triggered by connected cities")
		runner.assert_true(region_index >= 0 and filter_index >= 0 and starting_index >= 0 and minimum_index >= 0 and relocation_index >= 0 and step_two_index >= 0, ruleset_id.capitalize() + " Middle East canonical summary includes regions, Step 1 filter, starting market, minimum prices, Oil relocation, and Step 2 trigger")
		runner.assert_true(region_index < filter_index and filter_index < starting_index and starting_index < minimum_index and minimum_index < relocation_index and relocation_index < step_two_index, ruleset_id.capitalize() + " Middle East canonical summary keeps rules in canonical order")
		var ordered_lower = ordered_text.to_lower()
		runner.assert_true(ordered_lower.find("trust") < 0 and ordered_lower.find("original") < 0 and ordered_lower.find("recharged") < 0, ruleset_id.capitalize() + " Middle East canonical summary omits Trust and ruleset cross-talk")
	var modal_state = _create_middle_east_match("original", 3)
	modal_state["resource_market"]["oil"][0]["amount"] = 5
	var modal = RulesReferenceModal.create_embedded_panel(modal_state, -1)
	runner.add_child(modal)
	var modal_text = str(modal._rules_label.text)
	runner.assert_true(modal_text.find("Natural Gas") >= 0 and modal_text.find("Step 1 Garbage & Nuclear filter") >= 0 and modal_text.find("Step 2 trigger") >= 0 and modal_text.find("Step 3 Card Draws: 0 / 2") >= 0 and modal_text.find("Oil Space 1: 5 Oil token(s) (unlimited)") >= 0, "Middle East RulesReferenceModal renders map-specific rules, live Step 3 draw counter, and Oil Space 1 count")
	runner.assert_true(modal_text.find("Trust") < 0, "Middle East RulesReferenceModal omits Trust cross-talk")
	modal_state["step_three_card_draws"] = 1
	modal.set_state(modal_state, -1)
	runner.assert_true(str(modal._rules_label.text).find("Step 3 Card Draws: 1 / 2") >= 0, "Middle East RulesReferenceModal updates live Step 3 card draw counter")
	modal.queue_free()
	var map_step = SetupMapStep.new()
	runner.add_child(map_step)
	map_step.configure_for_ruleset("original")
	var original_card = map_step.map_cards.get("middle_east", null)
	runner.assert_true(original_card != null and original_card.preview_rect.texture != null, "SetupMapStep renders Middle East card preview under Original")
	map_step.configure_for_ruleset("recharged")
	var recharged_card = map_step.map_cards.get("middle_east", null)
	runner.assert_true(recharged_card != null and recharged_card.preview_rect.texture != null, "SetupMapStep renders Middle East card preview under Recharged")
	map_step.queue_free()

func _test_middle_east_step_one_filter(runner):
	for ruleset_id in ["original", "recharged"]:
		var setup_state = _create_middle_east_match(ruleset_id, 3)
		var setup_current_clean = true
		for actual_plant in setup_state.actual_market:
			if MiddleEastRules.is_banned_fuel_plant(setup_state, int(actual_plant)):
				setup_current_clean = false
		runner.assert_true(setup_current_clean, ruleset_id.capitalize() + " Middle East setup leaves no Garbage or Nuclear plants in the Current Market")
		if ruleset_id == "original":
			runner.assert_true(not setup_state.actual_market.has(6) and _structured_history_contains(setup_state, "map_setup", "[Middle East] Step 1 filter removed Garbage Plant #6 (out of game)"), "Middle East Original setup removes plug-back Plant #06 from the game and logs it")
	var filter_state = _create_middle_east_match("original", 3)
	filter_state.step = 1
	filter_state.phase = 2
	filter_state.actual_market = [3, 4, 6, 7]
	filter_state.futures_market = [8, 9, 10, 11]
	filter_state.draw_pile = [20, 21, 22, 0]
	filter_state.structured_history = []
	filter_state.history = []
	filter_state.action_seq = 0
	MiddleEastRules.filter_step_one_current_market(filter_state, GameEngine)
	runner.assert_true(not filter_state.actual_market.has(6) and not filter_state.futures_market.has(6) and not filter_state.draw_pile.has(6), "Middle East Step 1 filter removes plug-back Garbage Plant #06 from the game")
	runner.assert_true(filter_state.futures_market.has(11), "Middle East Step 1 filter leaves Future Market Nuclear Plant #11 untouched")
	runner.assert_true(filter_state.actual_market.size() == 4 and filter_state.futures_market.size() == 4, "Middle East Step 1 filter draws a replacement for removed Plant #06")
	runner.assert_true(_structured_history_contains(filter_state, "market_filter", "[Middle East] Step 1 filter removed Garbage Plant #6 (out of game)"), "Middle East Step 1 filter logs plug-back removal")
	var uranium_filter_state = _create_middle_east_match("original", 3)
	uranium_filter_state.step = 1
	uranium_filter_state.actual_market = [3, 4, 11, 16]
	uranium_filter_state.futures_market = [8, 9, 10, 12]
	uranium_filter_state.draw_pile = [20, 21, 22, 0]
	uranium_filter_state.structured_history = []
	uranium_filter_state.history = []
	uranium_filter_state.action_seq = 0
	MiddleEastRules.filter_step_one_current_market(uranium_filter_state, GameEngine)
	runner.assert_true(not uranium_filter_state.actual_market.has(11) and not uranium_filter_state.futures_market.has(11) and not uranium_filter_state.draw_pile.has(11), "Middle East Step 1 filter removes plug-back Nuclear Plant #11 from the game")
	runner.assert_true(_structured_history_contains(uranium_filter_state, "market_filter", "[Middle East] Step 1 filter removed Uranium Plant #11 (out of game)"), "Middle East Step 1 filter logs Nuclear Plant #11 removal")
	var tucked_state = _create_middle_east_match("original", 3)
	tucked_state.step = 1
	tucked_state.actual_market = [3, 4, 16, 19]
	tucked_state.futures_market = [20, 21, 22, 23]
	tucked_state.draw_pile = [25, 26, 0]
	tucked_state.structured_history = []
	tucked_state.history = []
	tucked_state.action_seq = 0
	MiddleEastRules.filter_step_one_current_market(tucked_state, GameEngine)
	runner.assert_true(not tucked_state.actual_market.has(19) and not tucked_state.futures_market.has(19), "Middle East Step 1 filter removes larger Garbage Plant #19 from the Current Market")
	runner.assert_true(tucked_state.draw_pile.has(19) and int(tucked_state.draw_pile[tucked_state.draw_pile.size() - 1]) == 19, "Middle East Step 1 filter places larger Plant #19 face down beneath the draw stack")
	runner.assert_true(tucked_state.actual_market.size() == 4 and tucked_state.futures_market.size() == 4, "Middle East Step 1 filter draws a replacement after tucking Plant #19")
	runner.assert_true(_structured_history_contains(tucked_state, "market_filter", "[Middle East] Step 1 filter removed Garbage Plant #19 (under draw stack)"), "Middle East Step 1 filter logs larger plant tuck")
	var hybrid_state = _create_middle_east_match("original", 3)
	hybrid_state.deck_id = "new_plants_2"
	runner.assert_true(MiddleEastRules.is_banned_fuel_plant(hybrid_state, 8) and MiddleEastRules.is_banned_fuel_plant(hybrid_state, 22), "Middle East Step 1 filter treats Hybrid Oil/Garbage plants as banned fuel plants")

func _test_middle_east_oil_relocation_and_unlimited_space_one(runner):
	var state = _create_middle_east_match("original", 3)
	state.step = 1
	state.phase = 5
	for oil_bin in state.resource_market.oil:
		oil_bin["amount"] = int(oil_bin.get("capacity", 0))
	state.futures_market = [18, 20, 22, 24]
	state.draw_pile = [25, 26, 27, 0]
	state.structured_history = []
	state.history = []
	state.action_seq = 0
	BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
	runner.assert_true(ResourceMarket.total_stock(state.resource_market, "oil") == 24, "Middle East Oil relocation preserves the 24-token Oil pool")
	runner.assert_true(_middle_east_oil_space_one_count(state) == 8, "Middle East Phase 5 relocates 5 Oil tokens from expensive spaces onto Space 1 (3 -> 8 tokens)")
	runner.assert_true(int(_market_bin_at_price(state.resource_market, "oil", 8).get("amount", -1)) == 0 and int(_market_bin_at_price(state.resource_market, "oil", 7).get("amount", -1)) == 1, "Middle East Oil relocation drains the most expensive occupied spaces first (8 then 7)")
	runner.assert_true(_structured_history_contains(state, "oil_relocation", "[Middle East] Relocated 5 Oil token(s) to 1E space"), "Middle East Oil relocation logs exact relocated count")
	var no_creation_state = _create_middle_east_match("original", 3)
	no_creation_state.step = 1
	no_creation_state.phase = 5
	for oil_bin in no_creation_state.resource_market.oil:
		oil_bin["amount"] = 0
	_market_bin_at_price(no_creation_state.resource_market, "oil", 1)["amount"] = 24
	no_creation_state.futures_market = [18, 20, 22, 24]
	no_creation_state.draw_pile = [25, 26, 27, 0]
	no_creation_state.structured_history = []
	no_creation_state.history = []
	no_creation_state.action_seq = 0
	BureaucracyRules._restock_resources_and_cycle_market(no_creation_state, GameEngine)
	runner.assert_true(_middle_east_oil_space_one_count(no_creation_state) == 24, "Middle East Oil relocation stops when all Oil tokens are already on Space 1 and never creates tokens")
	runner.assert_true(not _structured_history_contains(no_creation_state, "oil_relocation", "[Middle East] Relocated"), "Middle East Oil relocation does not log a relocation when no movable Oil remains")
	var extra_state = _create_middle_east_match("original", 3)
	_market_bin_at_price(extra_state.resource_market, "oil", 1)["amount"] = 5
	runner.assert_true(ResourceMarket.buy_one(extra_state.resource_market, "oil") == 1, "Middle East Oil Space 1 sells a token at 1 Elektro with more than 3 tokens on the space")
	runner.assert_true(_middle_east_oil_space_one_count(extra_state) == 4, "Middle East Oil Space 1 accepts more than 3 tokens and decrements cleanly")
	var grid = GridContainer.new()
	runner.add_child(grid)
	var bin_cells = ResourceTrackGrid.rebuild_market_grid(VW.Database.get_map("middle_east"), grid, extra_state, {}, func(_resource_type): pass)
	var oil_space_one_cell = bin_cells.get("oil:1", null)
	var unlimited_label = oil_space_one_cell.find_child("unlimited_count_label_oil_1", true, false) if oil_space_one_cell != null else null
	runner.assert_true(int(_market_bin_at_price(extra_state.resource_market, "garbage", 1).get("capacity", -1)) == 0 and int(bin_cells["garbage:1"].get_meta("capacity", -1)) == 0, "Middle East ResourceTrackGrid renders Garbage space 1 with capacity 0")
	runner.assert_true(int(bin_cells["uranium:1"].get_meta("capacity", -1)) == 0, "Middle East ResourceTrackGrid renders Uranium space 1 with capacity 0")
	runner.assert_true(oil_space_one_cell != null and bool(oil_space_one_cell.get_meta("unlimited", false)) and int(oil_space_one_cell.get_meta("amount", -1)) == 4, "Middle East ResourceTrackGrid marks Oil space 1 unlimited with actual token count")
	runner.assert_true(unlimited_label != null and str(unlimited_label.text).find("4") >= 0, "Middle East ResourceTrackGrid shows an unlimited count badge for Oil space 1 above 3 tokens")
	grid.queue_free()
	var panel = ResourceMarketPanel.new()
	runner.add_child(panel)
	panel.set_state(VW.Database.get_map("middle_east"), extra_state)
	runner.assert_true(panel._bin_cells["oil:1"] != null and int(panel._bin_cells["oil:1"].get_meta("amount", -1)) == 4, "Middle East ResourceMarketPanel renders unlimited Oil Space 1 count")
	panel.queue_free()

func _test_middle_east_step_triggers_and_cycle(runner):
	var city_state = _create_middle_east_match("original", 3)
	city_state.step = 1
	city_state.phase = 4
	city_state.round_number = 2
	city_state.players[0].built_cities = ["tabriz", "gorgan", "mosul", "aleppo", "tehran", "kermanshah", "baghdad", "beirut"]
	city_state.players[0]["city_score"] = 8
	city_state.structured_history = []
	city_state.history = []
	city_state.action_seq = 0
	BureaucracyRules._finalize_phase_four(city_state, GameEngine)
	runner.assert_true(int(city_state.step) == 1, "Middle East connecting 8 cities does not trigger Step 2")
	runner.assert_true(not _structured_history_contains(city_state, "step_two", "Step 2"), "Middle East city count never logs a Step 2 trigger")
	var first_draw_state = _create_middle_east_match("original", 3)
	first_draw_state.step = 1
	first_draw_state.phase = 2
	first_draw_state.actual_market = [4, 8, 12, 16]
	first_draw_state.futures_market = [18, 20, 22]
	first_draw_state.draw_pile = [0, 25, 31, 32, 35]
	first_draw_state.step_three_card_draws = 0
	first_draw_state.step_two_pending = false
	first_draw_state.step_three_pending = false
	first_draw_state.structured_history = []
	first_draw_state.history = []
	first_draw_state.action_seq = 0
	PlantMarket.draw_replacement(first_draw_state, 0, GameEngine)
	runner.assert_true(int(first_draw_state.step_three_card_draws) == 1 and bool(first_draw_state.get("step_two_pending", false)), "Middle East 1st Step 3 draw increments counter and queues Step 2")
	runner.assert_true(int(first_draw_state.step) == 1 and int(first_draw_state.draw_pile[first_draw_state.draw_pile.size() - 1]) == 0 and first_draw_state.draw_pile.count(0) == 1, "Middle East 1st Step 3 draw shuffles remaining draw stack and places Step 3 card underneath")
	runner.assert_true(first_draw_state.actual_market.size() + first_draw_state.futures_market.size() == 8, "Middle East 1st Step 3 draw continues the current phase with a replacement plant")
	first_draw_state.phase = 3
	MiddleEastRules.apply_pending_phase_transitions(first_draw_state, GameEngine)
	runner.assert_true(int(first_draw_state.step) == 2 and not bool(first_draw_state.get("step_two_pending", false)), "Middle East Step 2 begins at the start of the next phase after the 1st Step 3 draw")
	runner.assert_true(not first_draw_state.actual_market.has(4) and not first_draw_state.actual_market.has(8), "Middle East Step 2 removes the 2 lowest Current Market plants one after another")
	runner.assert_true(first_draw_state.actual_market.size() == 4 and first_draw_state.futures_market.size() == 4, "Middle East Step 2 draws a replacement between the two lowest-plant removals")
	runner.assert_true(_structured_history_contains(first_draw_state, "step_two", "[Middle East] 1st Step 3 draw triggered Step 2: reshuffled Step 3 under deck and removed 2 lowest plants (#4, #8)"), "Middle East logs exact Step 2 trigger message with removed plant numbers")
	var second_draw_state = _create_middle_east_match("original", 3)
	second_draw_state.step = 2
	second_draw_state.phase = 2
	second_draw_state.actual_market = [10, 12, 14, 16]
	second_draw_state.futures_market = [18, 20, 22, 24]
	second_draw_state.draw_pile = [0, 30, 31, 32]
	second_draw_state.step_three_card_draws = 1
	second_draw_state.step_two_pending = false
	second_draw_state.step_three_pending = false
	second_draw_state.structured_history = []
	second_draw_state.history = []
	second_draw_state.action_seq = 0
	PlantMarket.draw_replacement(second_draw_state, 0, GameEngine)
	runner.assert_true(int(second_draw_state.step_three_card_draws) == 2 and bool(second_draw_state.get("step_three_pending", false)) and int(second_draw_state.step) == 2, "Middle East 2nd Step 3 draw queues Step 3 without changing step immediately")
	second_draw_state.phase = 3
	MiddleEastRules.apply_pending_phase_transitions(second_draw_state, GameEngine)
	runner.assert_true(int(second_draw_state.step) == 3 and not bool(second_draw_state.get("step_three_pending", false)), "Middle East Step 3 begins at the start of the next phase after the 2nd Step 3 draw")
	runner.assert_true(second_draw_state.actual_market.size() == 6 and second_draw_state.futures_market.is_empty(), "Middle East Step 3 switches to a 6-plant Current Market")
	runner.assert_true(_structured_history_contains(second_draw_state, "step_three", "[Middle East] 2nd Step 3 draw triggered Step 3"), "Middle East logs exact Step 3 trigger message")
	var tuck_state = _create_middle_east_match("original", 3)
	tuck_state.step = 2
	tuck_state.phase = 5
	tuck_state.actual_market = [3, 4, 5, 6]
	tuck_state.futures_market = [28, 30, 32, 34]
	tuck_state.draw_pile = [20, 21, 0]
	tuck_state.structured_history = []
	tuck_state.history = []
	tuck_state.action_seq = 0
	PlantMarket.cycle_bureaucracy_market(tuck_state, GameEngine)
	runner.assert_true(_structured_history_contains(tuck_state, "market_cycle", "[Middle East] Step 2 Phase 5 tucked 2 largest plants (#34, #32) under draw stack"), "Middle East Step 2 Phase 5 logs the 2 sequentially tucked largest Future Market plants")
	runner.assert_true(tuck_state.draw_pile == [0, 34, 32], "Middle East Step 2 Phase 5 tucks 2 largest Future Market plants beneath the draw stack with a draw between them")
	runner.assert_true(not tuck_state.actual_market.has(34) and not tuck_state.actual_market.has(32) and tuck_state.actual_market == [3, 4, 5, 6], "Middle East Step 2 Phase 5 keeps the Current Market sorted after both replacements")
	runner.assert_true(tuck_state.futures_market == [20, 21, 28, 30], "Middle East Step 2 Phase 5 draws two replacement plants into the Future Market")

func _test_middle_east_replenishment(runner):
	var map_definition = VW.Database.get_map("middle_east")
	var expected_refills = {
		"2": [[2, 5, 1, 0], [1, 3, 3, 2], [1, 2, 4, 2]],
		"3": [[2, 5, 1, 0], [1, 3, 3, 2], [1, 2, 4, 2]],
		"4": [[3, 6, 1, 0], [2, 3, 4, 3], [2, 2, 6, 3]],
		"5": [[4, 8, 1, 0], [3, 4, 4, 3], [2, 3, 8, 4]],
		"6": [[5, 9, 1, 0], [4, 5, 6, 4], [3, 4, 9, 5]]
	}
	for ruleset_id in ["original", "recharged"]:
		for seat_key in expected_refills.keys():
			var count_info = GameEngine._player_count_info(map_definition, int(seat_key), ruleset_id)
			runner.assert_true(count_info.get("refill", []) == expected_refills[seat_key], ruleset_id.capitalize() + " Middle East " + str(seat_key) + "P refill table matches the Middle East Resource Supply Table")
	for seat_key in expected_refills.keys():
		var state = _create_middle_east_match("original", int(seat_key))
		state.step = 2
		state.phase = 5
		state.draw_pile = [35, 36, 40, 0]
		for _coal_drain in range(12):
			ResourceMarket.buy_one(state.resource_market, "coal")
		for _oil_drain in range(8):
			ResourceMarket.buy_one(state.resource_market, "oil")
		for _garbage_drain in range(8):
			ResourceMarket.buy_one(state.resource_market, "garbage")
		for _uranium_drain in range(4):
			ResourceMarket.buy_one(state.resource_market, "uranium")
		var coal_before = ResourceMarket.total_stock(state.resource_market, "coal")
		var oil_before = ResourceMarket.total_stock(state.resource_market, "oil")
		var garbage_before = ResourceMarket.total_stock(state.resource_market, "garbage")
		var uranium_before = ResourceMarket.total_stock(state.resource_market, "uranium")
		BureaucracyRules._restock_resources_and_cycle_market(state, GameEngine)
		var expected_rates = expected_refills[seat_key][1]
		var coal_after = ResourceMarket.total_stock(state.resource_market, "coal")
		var oil_after = ResourceMarket.total_stock(state.resource_market, "oil")
		var garbage_after = ResourceMarket.total_stock(state.resource_market, "garbage")
		var uranium_after = ResourceMarket.total_stock(state.resource_market, "uranium")
		runner.assert_true(coal_after - coal_before == int(expected_rates[0]), "Middle East " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[0]) + " Natural Gas tokens")
		runner.assert_true(oil_after - oil_before == int(expected_rates[1]), "Middle East " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[1]) + " Oil tokens")
		runner.assert_true(garbage_after - garbage_before == int(expected_rates[2]), "Middle East " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[2]) + " Garbage tokens")
		runner.assert_true(uranium_after - uranium_before == int(expected_rates[3]), "Middle East " + str(seat_key) + "P Step 2 replenishes " + str(expected_rates[3]) + " Uranium tokens")
		var refill_entry = _latest_structured_history_entry(state, "resource_refill")
		var refill_detail = str(refill_entry.get("detail", ""))
		runner.assert_true(refill_detail.find("Natural Gas +" + str(int(expected_rates[0]))) >= 0 and refill_detail.find("oil +" + str(int(expected_rates[1]))) >= 0 and refill_detail.find("garbage +" + str(int(expected_rates[2]))) >= 0 and refill_detail.find("uranium +" + str(int(expected_rates[3]))) >= 0, "Middle East " + str(seat_key) + "P Step 2 refill log reports Middle East supply table rates")

func _test_middle_east_state_persistence(runner):
	var state = _create_middle_east_match("original", 3)
	state.phase = 3
	state.turn_order = [0, 1, 2]
	state.active_turn_position = 0
	state.step_three_card_draws = 1
	state.step_two_pending = true
	_market_bin_at_price(state.resource_market, "oil", 1)["amount"] = 5
	var serialized = JSON.stringify(state)
	var restored = NetworkProtocol.normalize_json_numbers(JSON.parse_string(serialized))
	runner.assert_true(int(restored.get("step_three_card_draws", -1)) == 1 and bool(restored.get("step_two_pending", false)), "Middle East step_three_card_draws and step_two_pending round-trip through JSON save/load")
	runner.assert_true(int(_market_bin_at_price(restored.get("resource_market", {}), "oil", 1).get("amount", -1)) == 5, "Middle East unlimited Space 1 Oil count round-trips through JSON save/load")
	UndoManager.capture_snapshot(state, 0, "middle_east_persistence", "middle east persistence")
	state.step_three_card_draws = 2
	_market_bin_at_price(state.resource_market, "oil", 1)["amount"] = 9
	var undo_result = UndoManager.undo_last_action(state, 0)
	runner.assert_true(bool(undo_result.get("accepted", false)) and int(state.get("step_three_card_draws", -1)) == 1 and int(_market_bin_at_price(state.resource_market, "oil", 1).get("amount", -1)) == 5, "Middle East step_three_card_draws and Space 1 Oil count restore through UndoManager")
	var previous_active_game = VW.GameLibrary.active_game
	var host_state = _create_middle_east_match("original", 3)
	host_state.phase = 3
	host_state.turn_order = [0, 1, 2]
	host_state.active_turn_position = 0
	host_state.step_three_card_draws = 1
	_market_bin_at_price(host_state.resource_market, "oil", 1)["amount"] = 5
	VW.GameLibrary.active_game = host_state
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
	runner.add_child(board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var state_payload = board._provide_network_state(0)
	var public_state = state_payload.get("public_state", {})
	runner.assert_true(int(public_state.get("step_three_card_draws", -1)) == 1, "Middle East Host state_sync publishes step_three_card_draws")
	runner.assert_true(int(_market_bin_at_price(public_state.get("resource_market", {}), "oil", 1).get("amount", -1)) == 5, "Middle East Host state_sync preserves unlimited Space 1 Oil count")
	var encoded_sync = NetworkProtocol.build_state_sync(public_state, state_payload.get("private_state", {}))
	var restored_sync = NetworkProtocol.normalize_json_numbers(JSON.parse_string(JSON.stringify(encoded_sync)))
	var synced_public = restored_sync.get("public_state", {})
	runner.assert_true(int(synced_public.get("step_three_card_draws", -1)) == 1 and int(_market_bin_at_price(synced_public.get("resource_market", {}), "oil", 1).get("amount", -1)) == 5, "Middle East client state_sync payload round-trips step_three_card_draws and Space 1 Oil count")
	runner.remove_child(board)
	board.free()
	VW.GameLibrary.active_game = previous_active_game
	await runner.get_tree().process_frame

func _test_round_eight_persistence_and_sync_audit(runner):
	var previous_active_game = VW.GameLibrary.active_game
	var HostBoard = load("res://script/scene/game/host_board.gd")

	var europe_state = _create_europe_match("original", 3)
	europe_state.phase = 3
	europe_state.turn_order = [0, 1, 2]
	europe_state.active_turn_position = 0
	ResourceMarket.buy_one(europe_state.resource_market, "coal")
	VW.GameLibrary.active_game = europe_state
	runner.assert_true(VW.GameLibrary.save_active_game(true), "GameLibrary saves Europe 9-space resource track match")
	var resumed_europe = VW.GameLibrary.resume_game(europe_state.game_id)
	runner.assert_true(resumed_europe != null and resumed_europe.resource_market.coal.size() == 9 and resumed_europe.resource_market.oil.size() == 9 and resumed_europe.resource_market.garbage.size() == 9 and resumed_europe.resource_market.uranium.size() == 9, "GameLibrary resume preserves Europe 9-space resource track bins")
	UndoManager.capture_snapshot(resumed_europe, 0, "europe_track_check", "europe track check")
	ResourceMarket.buy_one(resumed_europe.resource_market, "coal")
	var europe_undo = UndoManager.undo_last_action(resumed_europe, 0)
	runner.assert_true(bool(europe_undo.get("accepted", false)) and ResourceMarket.total_stock(resumed_europe.resource_market, "coal") == ResourceMarket.total_stock(europe_state.resource_market, "coal"), "UndoManager restores Europe 9-space resource track stock")
	VW.GameLibrary.delete_saved_game(europe_state.game_id)

	var south_africa_state = _create_south_africa_match("original", 3)
	south_africa_state.phase = 3
	south_africa_state.turn_order = [0, 1, 2]
	south_africa_state.active_turn_position = 0
	south_africa_state.usa_coal_storage = 4
	VW.GameLibrary.active_game = south_africa_state
	runner.assert_true(VW.GameLibrary.save_active_game(true), "GameLibrary saves South Africa Coal Storage match")
	var resumed_south_africa = VW.GameLibrary.resume_game(south_africa_state.game_id)
	runner.assert_true(resumed_south_africa != null and int(resumed_south_africa.get("usa_coal_storage", -1)) == 4, "GameLibrary resume preserves South Africa Coal Storage count")
	UndoManager.capture_snapshot(resumed_south_africa, 0, "south_africa_storage_check", "south africa storage check")
	resumed_south_africa["usa_coal_storage"] = 1
	var south_africa_undo = UndoManager.undo_last_action(resumed_south_africa, 0)
	runner.assert_true(bool(south_africa_undo.get("accepted", false)) and int(resumed_south_africa.get("usa_coal_storage", -1)) == 4, "UndoManager restores South Africa Coal Storage count")
	var south_africa_board = HostBoard.new()
	south_africa_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	south_africa_board.size = Vector2(1280, 720)
	runner.add_child(south_africa_board)
	await runner.get_tree().process_frame
	var south_africa_sync = south_africa_board._provide_network_state(0)
	runner.assert_true(int(south_africa_sync.get("public_state", {}).get("usa_coal_storage", -1)) == 4, "Host state_sync publishes South Africa Coal Storage count")
	runner.remove_child(south_africa_board)
	south_africa_board.free()
	VW.GameLibrary.delete_saved_game(south_africa_state.game_id)

	var baden_state = _create_baden_wurttemberg_match("original", 3)
	baden_state.round_number = 2
	baden_state.phase = 2
	baden_state.turn_order = [2, 1, 0]
	baden_state.active_turn_position = 0
	VW.GameLibrary.active_game = baden_state
	runner.assert_true(VW.GameLibrary.save_active_game(true), "GameLibrary saves Baden-Wurttemberg swapped Phase 1/2 match")
	var resumed_baden = VW.GameLibrary.resume_game(baden_state.game_id)
	runner.assert_true(resumed_baden != null and int(resumed_baden.get("phase", 0)) == 2 and resumed_baden.get("turn_order", []) == [2, 1, 0], "GameLibrary resume preserves Baden-Wurttemberg swapped Phase 1/2 state")
	UndoManager.capture_snapshot(resumed_baden, 2, "baden_phase_check", "baden phase check")
	resumed_baden["turn_order"] = [0, 1, 2]
	resumed_baden["phase"] = 3
	var baden_undo = UndoManager.undo_last_action(resumed_baden, 2)
	runner.assert_true(bool(baden_undo.get("accepted", false)) and int(resumed_baden.get("phase", 0)) == 2 and resumed_baden.get("turn_order", []) == [2, 1, 0], "UndoManager restores Baden-Wurttemberg swapped Phase 1/2 state")
	var baden_board = HostBoard.new()
	baden_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	baden_board.size = Vector2(1280, 720)
	runner.add_child(baden_board)
	await runner.get_tree().process_frame
	var baden_sync = baden_board._provide_network_state(0)
	var baden_public = baden_sync.get("public_state", {})
	runner.assert_true(str(baden_public.get("map_id", "")) == "baden_wurttemberg" and int(baden_public.get("phase", 0)) == 2 and baden_public.get("turn_order", []) == [2, 1, 0], "Host state_sync publishes Baden-Wurttemberg swapped Phase 1/2 state")
	runner.remove_child(baden_board)
	baden_board.free()
	VW.GameLibrary.delete_saved_game(baden_state.game_id)

	var middle_east_state = _create_middle_east_match("original", 3)
	middle_east_state.phase = 3
	middle_east_state.turn_order = [0, 1, 2]
	middle_east_state.active_turn_position = 0
	middle_east_state.step_three_card_draws = 1
	middle_east_state.step_two_pending = true
	_market_bin_at_price(middle_east_state.resource_market, "oil", 1)["amount"] = 6
	VW.GameLibrary.active_game = middle_east_state
	runner.assert_true(VW.GameLibrary.save_active_game(true), "GameLibrary saves Middle East match")
	var resumed_middle_east = VW.GameLibrary.resume_game(middle_east_state.game_id)
	runner.assert_true(resumed_middle_east != null and int(resumed_middle_east.get("step_three_card_draws", -1)) == 1 and bool(resumed_middle_east.get("step_two_pending", false)) and int(_market_bin_at_price(resumed_middle_east.resource_market, "oil", 1).get("amount", -1)) == 6, "GameLibrary resume preserves Middle East Step 3 draws and Space 1 Oil count")
	VW.GameLibrary.delete_saved_game(middle_east_state.game_id)

	VW.GameLibrary.active_game = previous_active_game
	await runner.get_tree().process_frame

func _test_setup_and_live_rules_reference_audit(runner):
	var expected_all_maps = [
		"australia", "baden_wurttemberg", "benelux", "brazil", "bremen",
		"central_europe", "china", "europe", "france", "germany", "india",
		"italy", "japan", "korea", "manhattan", "middle_east", "north_america",
		"northern_europe", "quebec", "russia", "south_africa", "spain_portugal",
		"uk_ireland", "united_states"
	]
	var round_eight_maps = [
		"baden_wurttemberg", "europe", "middle_east",
		"north_america", "quebec", "south_africa"
	]
	var original_maps = VW.Database.list_maps(false, false, "original")
	var recharged_maps = VW.Database.list_maps(false, false, "recharged")
	runner.assert_true(original_maps.size() == 23 and not original_maps.has("manhattan"), "Original ruleset lists 23 maps excluding Manhattan")
	runner.assert_true(recharged_maps.size() == 24 and recharged_maps.has("manhattan"), "Recharged ruleset lists all 24 maps including Manhattan")
	for expected_map_id in expected_all_maps:
		runner.assert_true(recharged_maps.has(expected_map_id), "Expected map " + expected_map_id + " is enabled")
		var map_definition = VW.Database.get_map(expected_map_id)
		runner.assert_true(map_definition != null and bool(map_definition.enabled), "Enabled map " + expected_map_id + " is loaded")
		runner.assert_true(int(map_definition.star_rating) >= 1 and int(map_definition.star_rating) <= 5, "Enabled map " + expected_map_id + " has valid star_rating in 1..5")
		runner.assert_true(str(map_definition.rules_summary).strip_edges() != "", "Enabled map " + expected_map_id + " has non-empty rules_summary")
		runner.assert_true(VW.Assets.get_map_base_texture(expected_map_id) != null, "Enabled map " + expected_map_id + " has base texture")
		runner.assert_true(VW.Assets.get_map_preview_texture(expected_map_id) != null, "Enabled map " + expected_map_id + " has preview texture")
		runner.assert_true(VW.Assets.get_map_overlay_texture(expected_map_id) != null, "Enabled map " + expected_map_id + " has overlay texture")
		runner.assert_true(VW.Assets.get_map_region_mask_texture(expected_map_id) != null, "Enabled map " + expected_map_id + " has region mask texture")
		for region_id in map_definition.regions.keys():
			var resolved_region_name = SetupRegionsStep.region_display_name(map_definition, region_id)
			runner.assert_true(str(resolved_region_name).strip_edges() != "", "Enabled map " + expected_map_id + " region " + str(region_id) + " has non-empty display label")
			if round_eight_maps.has(expected_map_id):
				var explicit_display_name = str(map_definition.regions[region_id].get("display_name", "")).strip_edges()
				runner.assert_true(explicit_display_name != "", "Round 8 map " + expected_map_id + " region " + str(region_id) + " declares explicit display_name")

	var setup_step = SetupMapStep.new()
	runner.add_child(setup_step)
	setup_step.configure_for_ruleset("original")
	runner.assert_true(setup_step.map_cards.size() == 23 and not setup_step.map_cards.has("manhattan"), "SetupMapStep shows 23 cards under Original ruleset")
	for original_index in range(1, setup_step.ordered_map_ids.size()):
		var previous_original_name = str(VW.Database.get_map(setup_step.ordered_map_ids[original_index - 1]).display_name).to_lower()
		var current_original_name = str(VW.Database.get_map(setup_step.ordered_map_ids[original_index]).display_name).to_lower()
		runner.assert_true(previous_original_name <= current_original_name, "SetupMapStep Original cards stay sorted alphabetically")
	setup_step.configure_for_ruleset("recharged")
	runner.assert_true(setup_step.map_cards.size() == 24 and setup_step.map_cards.has("manhattan"), "SetupMapStep shows 24 cards under Recharged ruleset")
	for recharged_index in range(1, setup_step.ordered_map_ids.size()):
		var previous_recharged_name = str(VW.Database.get_map(setup_step.ordered_map_ids[recharged_index - 1]).display_name).to_lower()
		var current_recharged_name = str(VW.Database.get_map(setup_step.ordered_map_ids[recharged_index]).display_name).to_lower()
		runner.assert_true(previous_recharged_name <= current_recharged_name, "SetupMapStep Recharged cards stay sorted alphabetically")
	runner.assert_true(int(setup_step.map_grid.columns) == 6, "SetupMapStep uses 6 columns on desktop viewports so all 24 maps fit in 6x4")
	setup_step.queue_free()

	var log_container = VBoxContainer.new()
	runner.add_child(log_container)
	for round_eight_map_id in round_eight_maps:
		var round_eight_state = _create_match(round_eight_map_id, "original", "base_game", 3)
		ActionLogModal.render_log_entries(log_container, round_eight_state, 0, "all")
		runner.assert_true(log_container.get_child_count() > 0, "ActionLogModal renders entries for Round 8 map " + round_eight_map_id)
	log_container.queue_free()

	var spain_state = _create_match("spain_portugal", "original", "base_game", 3)
	var spain_modal = RulesReferenceModal.create_embedded_panel(spain_state, 0, Callable(), false)
	runner.add_child(spain_modal)
	runner.assert_true(str(spain_modal._rules_label.text).find("Wind Power Reserve Status:") >= 0 and str(spain_modal._rules_label.text).find("remaining until Step 2") >= 0, "RulesReferenceModal displays live Spain wind reserve remaining")
	spain_state["step_two_reserve_plants"] = []
	spain_modal.set_state(spain_state, 0)
	runner.assert_true(str(spain_modal._rules_label.text).find("injected into draw deck") >= 0, "RulesReferenceModal updates Spain wind reserve after Step 2 injection")
	spain_modal.queue_free()

	var northern_state = _create_match("northern_europe", "original", "base_game", 3)
	var northern_modal = RulesReferenceModal.create_embedded_panel(northern_state, 0, Callable(), false)
	runner.add_child(northern_modal)
	runner.assert_true(str(northern_modal._rules_label.text).find("Active Substituted Plants:") >= 0, "RulesReferenceModal displays Northern Europe live substituted plants")
	northern_modal.queue_free()

	var india_state = _create_match("india", "original", "base_game", 3)
	india_state["round_new_cities_built"] = 4
	var india_modal = RulesReferenceModal.create_embedded_panel(india_state, 0, Callable(), false)
	runner.add_child(india_modal)
	runner.assert_true(str(india_modal._rules_label.text).find("Grid Power Outage Status: normal") >= 0 and str(india_modal._rules_label.text).find("4 / 6") >= 0, "RulesReferenceModal displays India live Phase 4 build counter")
	india_state["grid_outage_active"] = true
	india_state["round_new_cities_built"] = 7
	india_modal.set_state(india_state, 0)
	runner.assert_true(str(india_modal._rules_label.text).find("ACTIVE") >= 0 and str(india_modal._rules_label.text).find("7 / 6") >= 0, "RulesReferenceModal updates India active grid outage status")
	india_modal.queue_free()

	var australia_state = _create_match("australia", "original", "base_game", 3)
	var australia_modal = RulesReferenceModal.create_embedded_panel(australia_state, 0, Callable(), false)
	runner.add_child(australia_modal)
	runner.assert_true(str(australia_modal._rules_label.text).find("Uranium Export Status:") >= 0, "RulesReferenceModal displays Australia live Uranium Export status")
	australia_modal.queue_free()

	var manhattan_state = _create_match("manhattan", "recharged", "base_game", 3)
	var manhattan_modal = RulesReferenceModal.create_embedded_panel(manhattan_state, 0, Callable(), false)
	runner.add_child(manhattan_modal)
	runner.assert_true(str(manhattan_modal._rules_label.text).find("Manhattan Deck Stage:") >= 0, "RulesReferenceModal displays Manhattan live deck depletion stage")
	manhattan_modal.queue_free()

func _drive_single_round_smoke(state):
	var max_steps = 120
	var step_count = 0
	while int(state.get("round_number", 1)) < 2 and not bool(state.get("finished", false)) and step_count < max_steps:
		step_count += 1
		var active_seat = GameEngine.active_seat(state)
		if active_seat < 0 or active_seat >= state.players.size():
			break
		var active_player = state.players[active_seat]
		var control_mode = str(active_player.get("control_mode", "local"))
		if control_mode == "automa_robots" or control_mode == "automa_frida":
			var automa_result = AutomaController.take_turn_if_automa(state)
			if typeof(automa_result) == TYPE_DICTIONARY and bool(automa_result.get("acted", false)):
				continue
			if not bool(automa_result):
				break
			continue
		var phase = int(state.get("phase", 1))
		if phase == 2:
			var pending_replacement = state.get("pending_plant_replacement", {})
			if typeof(pending_replacement) == TYPE_DICTIONARY and bool(pending_replacement.get("active", false)):
				var replace_target = int(active_player.plants[0]) if not active_player.plants.is_empty() else 0
				GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_REPLACE_PLANT, { replace_plant = replace_target })
				continue
			if bool(state.auction.get("active", false)):
				GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_PASS_AUCTION, {})
				continue
			var chosen_plant = -1
			var chosen_bid = 0
			var minimum_costs = GameEngine.market_minimum_costs(state)
			var candidate_market = state.get("actual_market", [])
			for raw_plant in candidate_market:
				var plant_number = int(raw_plant)
				if plant_number <= 0:
					continue
				var eligibility = AuctionRules.can_player_buy_plant(state, active_seat, plant_number)
				if not bool(eligibility.get("allowed", false)):
					continue
				var minimum_bid = int(minimum_costs.get(str(plant_number), plant_number))
				if minimum_bid <= int(active_player.elektro):
					chosen_plant = plant_number
					chosen_bid = minimum_bid
					break
			if chosen_plant > 0:
				var nomination_result = GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
					plant_number = chosen_plant,
					bid = chosen_bid
				})
				if bool(nomination_result.get("accepted", false)):
					continue
			var pass_two = GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_PASS_PHASE, {})
			if not bool(pass_two.get("accepted", false)):
				break
		elif phase == 3 or phase == 4:
			var pass_result = GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_PASS_PHASE, {})
			if not bool(pass_result.get("accepted", false)):
				break
		elif phase == 5:
			if bool(state.get("uranium_sales_active", false)):
				var sale_result = GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_SELL_URANIUM, { sell = false })
				if not bool(sale_result.get("accepted", false)):
					break
			else:
				var power_result = GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
				if not bool(power_result.get("accepted", false)):
					var pass_five = GameEngine.apply_action(state, active_seat, NetworkProtocol.ACTION_PASS_PHASE, {})
					if not bool(pass_five.get("accepted", false)):
						break
		else:
			break
	return int(state.get("round_number", 1)) >= 2

func _test_cross_map_e2e_smoke(runner):
	var enabled_maps = VW.Database.list_maps(false, false, "")
	runner.assert_true(enabled_maps.size() == 24, "Cross-map E2E smoke covers all 24 enabled maps")
	var total_combinations = 0
	for map_id in enabled_maps:
		var map_definition = VW.Database.get_map(map_id)
		for edition_id in map_definition.editions:
			total_combinations += 1
			var smoke_seats = [
				{ player_name = "Alice", color = "red", control_mode = "local" },
				{ player_name = "Bob", color = "blue", control_mode = "local" },
				{ player_name = "Robo", color = "green", control_mode = "automa_robots" }
			]
			var state = GameEngine.create_match({
				map_id = map_id,
				ruleset = edition_id,
				deck_id = "base_game",
				preserve_initial_order = true,
				seats = smoke_seats
			})
			var label_prefix = map_id + " [" + edition_id + "]"
			var completed_round = _drive_single_round_smoke(state)
			runner.assert_true(completed_round, label_prefix + " completes a full Phase 2/3/4/5 cycle with Automa seat")

			var serialized = JSON.stringify(state)
			var restored = NetworkProtocol.normalize_json_numbers(JSON.parse_string(serialized))
			runner.assert_true(typeof(restored) == TYPE_DICTIONARY and str(restored.get("map_id", "")) == map_id and str(restored.get("ruleset", "")) == edition_id and int(restored.get("round_number", 0)) == int(state.get("round_number", 0)), label_prefix + " round-trips cleanly through JSON save/load")

			UndoManager.capture_snapshot(restored, 0, "smoke_check", "smoke snapshot")
			restored["round_new_cities_built"] = 99
			restored["grid_outage_active"] = true
			var undo_result = UndoManager.undo_last_action(restored, 0)
			runner.assert_true(bool(undo_result.get("accepted", false)) and int(restored.get("round_new_cities_built", -1)) == int(state.get("round_new_cities_built", 0)), label_prefix + " undo snapshot restores expansion state cleanly")

			var rules_modal = RulesReferenceModal.create_embedded_panel(restored, 0, Callable(), false)
			runner.add_child(rules_modal)
			var rendered_rules = str(rules_modal._rules_label.text).strip_edges()
			var expected_ruleset_label = "Recharged" if edition_id == "recharged" else "Original"
			runner.assert_true(rendered_rules != "" and rendered_rules.find(expected_ruleset_label) >= 0 and rendered_rules.find(str(map_definition.display_name)) >= 0, label_prefix + " RulesReferenceModal renders non-empty ruleset and map notes")
			rules_modal.queue_free()

			var structured = restored.get("structured_history", [])
			var all_readable = typeof(structured) == TYPE_ARRAY and not structured.is_empty()
			if all_readable:
				for entry in structured:
					if typeof(entry) != TYPE_DICTIONARY or str(entry.get("summary", "")).strip_edges() == "":
						all_readable = false
						break
			runner.assert_true(all_readable, label_prefix + " structured_history contains non-empty readable entries")
	runner.assert_true(total_combinations == 47, "Cross-map E2E smoke verified all 47 map-edition combinations")
