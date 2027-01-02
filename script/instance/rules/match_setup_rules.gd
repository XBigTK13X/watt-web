extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const RechargedTrust = preload("res://script/instance/rules/recharged_trust.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const MiddleEastRules = preload("res://script/instance/rules/middle_east_rules.gd")

static func create_match(config):
	VW.Database.ensure_loaded()
	var map_id = str(config.get("map_id", "germany"))
	var ruleset_id = str(config.get("ruleset", "original")).strip_edges().to_lower()
	if ruleset_id != "original" and ruleset_id != "recharged":
		ruleset_id = "original"
	var deck_id = str(config.get("deck_id", "base_game"))
	var map_definition = VW.Database.get_map(map_id)
	var seat_configs = config.get("seats", [])
	var seat_count = seat_configs.size()

	var robot_seats = []
	for index in range(seat_count):
		if str(seat_configs[index].get("control_mode", "local")) == "automa_robots":
			robot_seats.append(index)
	var random_profiles = RobotsExpansion.create_random_profiles(robot_seats.size()) if not robot_seats.is_empty() else []
	var robot_cursor = 0
	var frida_cursor = 0

	var count_info = _player_count_info(map_definition, seat_count, ruleset_id)
	var players = []
	var human_order = []
	var frida_seats = []
	var turn_order = []
	for index in range(seat_count):
		var seat = seat_configs[index]
		var mode = str(seat.get("control_mode", "local"))
		var start_elektro = 50
		var robot_profile = {}
		var frida_side = -1
		if mode == "automa_robots":
			if seat.has("robot_profile"):
				robot_profile = seat.get("robot_profile").duplicate(true)
			else:
				robot_profile = random_profiles[robot_cursor]
			robot_cursor += 1
			if str(robot_profile.get("ability", "")) == RobotsExpansion.ABILITY_START_100_ELEKTRO:
				start_elektro = 100
		elif mode == "automa_frida":
			start_elektro = 0
			frida_side = frida_cursor % 2
			frida_cursor += 1
			frida_seats.append(index)
		if mode != "automa_frida":
			human_order.append(index)
		players.append({
			seat_index = index,
			player_name = str(seat.get("player_name", "Player " + str(index + 1))),
			color = str(seat.get("color", "red")),
			control_mode = mode,
			elektro = start_elektro,
			plants = [],
			plant_resources = {},
			stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
			built_cities = [],
			network_starts = [],
			city_score = 0,
			built_this_round = 0,
			round_resource_market = "",
			uranium_mines = [],
			frida_side = frida_side,
			robot_profile = robot_profile
		})
		turn_order.append(index)

	if not bool(config.get("preserve_initial_order", false)):
		if not frida_seats.is_empty():
			human_order.shuffle()
			turn_order = []
			if frida_seats.size() >= 1:
				turn_order.append(frida_seats[0])
			turn_order.append_array(human_order)
			for frida_idx in range(1, frida_seats.size()):
				turn_order.append(frida_seats[frida_idx])
		else:
			turn_order.shuffle()

	var active_regions = config.get("active_regions", [])
	if active_regions.is_empty():
		active_regions = _select_active_regions(map_definition, int(count_info.get("regions", 6)))
	var rule_overrides = map_definition.rule_overrides if map_definition != null else {}
	var plant_overrides = collect_region_plant_overrides(map_definition, active_regions)
	var deck_setup = PlantMarket.setup_deck_and_market(
		deck_id,
		int(count_info.get("removed_plants", 0)),
		ruleset_id,
		seat_count,
		int(count_info.get("removed_plug", -1)),
		int(count_info.get("removed_socket", -1)),
		rule_overrides
	)
	var start_resources = map_definition.get_start_resources_for_ruleset(ruleset_id) if map_definition != null else [1, 3, 7, 14]
	var explicit_trust_value = config.get("trust_enabled", null)
	if explicit_trust_value == null and config.has("against_the_trust"):
		explicit_trust_value = config.get("against_the_trust")
	var trust_enabled = ruleset_id == "recharged" and seat_count == 2
	if explicit_trust_value != null:
		trust_enabled = trust_enabled and bool(explicit_trust_value)
	else:
		trust_enabled = trust_enabled and frida_seats.is_empty()

	var created_timestamp = int(Time.get_unix_time_from_system())
	var game_id = "match_" + str(created_timestamp) + "_" + str(randi() % 1000)
	var created_state = {
		game_id = game_id,
		title = str(config.get("title", map_id.capitalize() + " (" + str(seat_count) + "P)")),
		map_id = map_id,
		ruleset = ruleset_id,
		match_start_summary = "Map: " + map_id.capitalize() + " | Ruleset: " + ("Recharged" if ruleset_id == "recharged" else "Original"),
		deck_id = deck_id,
		created_at = created_timestamp,
		last_action_at = created_timestamp,
		updated_at = created_timestamp,
		step = 1,
		step_three_pending = false,
		phase = 2,
		round_number = 1,
		active_regions = active_regions,
		turn_order = turn_order,
		active_turn_position = 0,
		players = players,
		actual_market = deck_setup.actual,
		futures_market = deck_setup.futures,
		draw_pile = deck_setup.draw_pile,
		plant_overrides = plant_overrides,
		step_two_reserve_plants = deck_setup.get("reserve_plants", []).duplicate(),
		city_occupancy = {},
		blocked_cities = {},
		plant_discard_pile = [],
		deck_depletion_count = 0,
		all_market_buyable_next_round = false,
		all_market_buyable = false,
		resource_market = ResourceMarket.create_market(start_resources, rule_overrides),
		resource_markets = ResourceMarket.create_dual_markets(start_resources, rule_overrides) if KoreaRules.dual_market_enabled_overrides(rule_overrides) else {},
		discount_token = {
			active = false,
			plant_number = 0
		},
		usa_coal_storage = 0,
		uranium_restock_disabled = false,
		auction = {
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
		},
		pending_plant_replacement = {
			active = false
		},
		phase_done_seats = [],
		phase_three_passed_seats = [],
		round_new_cities_built = 0,
		grid_outage_active = false,
		final_round_cash_bureaucracy = false,
		history = [],
		structured_history = [],
		action_seq = 0,
		last_action_event = {},
		recent_action_events = [],
		end_game_triggered = false,
		finished = false,
		standings = [],
		undo_stack = []
	}
	if map_definition != null and ManhattanRules.preblock_enabled(map_definition):
		ManhattanRules.apply_preblock_spaces(created_state, map_definition, seat_count, config.get("blocked_spaces", null))
	if trust_enabled:
		RechargedTrust.setup_trust(created_state, map_definition, config.get("trust_blocked_spaces", null))
	if map_definition != null:
		AustraliaRules.initialize_match_state(created_state)
		MiddleEastRules.initialize_match_state(created_state)
		_record_map_deck_setup_log(created_state, map_definition, ruleset_id)
		_record_region_plant_substitution_log(created_state, map_definition, active_regions, plant_overrides)
		_record_dual_market_setup_log(created_state, map_definition)
		_record_nine_space_market_setup_log(created_state, map_definition, ruleset_id)
		if bool(map_definition.rule_overrides.get("promote_lowest_future_ecological", false)):
			PlantMarket.sort_market(created_state)
	return created_state

static func _record_dual_market_setup_log(state, map_definition):
	if not KoreaRules.is_dual_market_state(state):
		return
	var map_name = str(map_definition.display_name)
	var resource_markets = state.get("resource_markets", {})
	var north_market = resource_markets.get(KoreaRules.MARKET_NORTH, {})
	var south_market = resource_markets.get(KoreaRules.MARKET_SOUTH, {})
	var north_summary = (
		"Coal " + str(ResourceMarket.total_stock(north_market, "coal")) +
		", Oil " + str(ResourceMarket.total_stock(north_market, "oil")) +
		", Garbage " + str(ResourceMarket.total_stock(north_market, "garbage")) +
		", Uranium " + str(ResourceMarket.total_stock(north_market, "uranium"))
	)
	var south_summary = (
		"Coal " + str(ResourceMarket.total_stock(south_market, "coal")) +
		", Oil " + str(ResourceMarket.total_stock(south_market, "oil")) +
		", Garbage " + str(ResourceMarket.total_stock(south_market, "garbage")) +
		", Uranium " + str(ResourceMarket.total_stock(south_market, "uranium"))
	)
	var summary_text = "[" + map_name + "] Divided resource markets initialized: North (" + north_summary + "), South (" + south_summary + ")"
	var detail_text = map_name + " uses separate North and South markets; each player may buy from only one market per round, the Trust prefers South on ties, and Phase 5 refills North first then South from the shared supply"
	RechargedRules.record_system_history(state, null, summary_text, detail_text, "map_setup")

static func _format_nine_space_start_range(start_value, maximum_space):
	var numeric_start = int(start_value)
	var numeric_maximum = int(maximum_space)
	if numeric_start <= 0:
		return "empty"
	if numeric_start == numeric_maximum:
		return str(numeric_start)
	return str(numeric_start) + ".." + str(numeric_maximum)

static func _record_nine_space_market_setup_log(state, map_definition, ruleset_id):
	if map_definition == null:
		return
	var overrides = map_definition.rule_overrides
	if not ResourceMarket.uses_nine_space_track(overrides):
		return
	var map_name = str(map_definition.display_name)
	var start_resources = map_definition.get_start_resources_for_ruleset(ruleset_id)
	var coal_start = int(start_resources[0]) if start_resources.size() > 0 else 1
	var oil_start = int(start_resources[1]) if start_resources.size() > 1 else 1
	var garbage_start = int(start_resources[2]) if start_resources.size() > 2 else 1
	var uranium_start = int(start_resources[3]) if start_resources.size() > 3 else 1
	var coal_range = _format_nine_space_start_range(coal_start, 9)
	var oil_range = _format_nine_space_start_range(oil_start, 9)
	var garbage_range = _format_nine_space_start_range(garbage_start, 8)
	var uranium_range = _format_nine_space_start_range(uranium_start, 9)
	var market = state.get("resource_market", {})
	var summary_text = "[" + map_name + "] 9-space resource track initialized: Coal " + coal_range + ", Oil " + oil_range + ", Garbage " + garbage_range + ", Uranium " + uranium_range
	var detail_text = (
		map_name + " 9-space resource track starting market: Coal " + coal_range + " (" + str(ResourceMarket.total_stock(market, "coal")) + " tokens), " +
		"Oil " + oil_range + " (" + str(ResourceMarket.total_stock(market, "oil")) + " tokens), " +
		"Garbage " + garbage_range + " (" + str(ResourceMarket.total_stock(market, "garbage")) + " tokens), " +
		"Uranium " + uranium_range + " (" + str(ResourceMarket.total_stock(market, "uranium")) + " tokens); " +
		"Phase 5 refills from space 9 downward (Garbage from space 8) using the " + map_name + " Resource Supply Table"
	)
	RechargedRules.record_system_history(state, null, summary_text, detail_text, "map_setup")

static func collect_region_plant_overrides(map_definition, active_regions):
	var plant_overrides = {}
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return plant_overrides
	var substitutions = map_definition.rule_overrides.get("region_plant_substitutions", {})
	if typeof(substitutions) != TYPE_DICTIONARY:
		return plant_overrides
	var active_lookup = {}
	for raw_region_id in active_regions:
		active_lookup[str(raw_region_id)] = true
	for raw_region_id in substitutions.keys():
		if not active_lookup.has(str(raw_region_id)):
			continue
		var regional_cards = substitutions.get(raw_region_id, [])
		if typeof(regional_cards) != TYPE_ARRAY:
			continue
		for raw_card in regional_cards:
			if typeof(raw_card) != TYPE_DICTIONARY:
				continue
			var plant_number = int(raw_card.get("number", 0))
			if plant_number <= 0:
				continue
			plant_overrides[str(plant_number)] = raw_card.duplicate(true)
	return plant_overrides

static func _region_substitution_label(map_definition, region_id):
	if map_definition != null and map_definition.regions.has(region_id):
		var region_info = map_definition.regions[region_id]
		if typeof(region_info) == TYPE_DICTIONARY:
			var display_name = str(region_info.get("display_name", "")).strip_edges()
			if display_name != "":
				return display_name
			var region_name = str(region_info.get("name", "")).strip_edges()
			if region_name != "":
				return region_name
	return str(region_id)

static func _record_region_plant_substitution_log(state, map_definition, active_regions, plant_overrides):
	if map_definition == null or plant_overrides.is_empty():
		return
	var substitutions = map_definition.rule_overrides.get("region_plant_substitutions", {})
	if typeof(substitutions) != TYPE_DICTIONARY:
		return
	var active_lookup = {}
	for raw_region_id in active_regions:
		active_lookup[str(raw_region_id)] = true
	var region_parts = []
	var detail_parts = []
	for raw_region_id in map_definition.regions.keys():
		var region_id = str(raw_region_id)
		if not active_lookup.has(region_id) or not substitutions.has(region_id):
			continue
		var regional_cards = substitutions.get(region_id, [])
		if typeof(regional_cards) != TYPE_ARRAY:
			continue
		var plant_labels = []
		var detail_labels = []
		for raw_card in regional_cards:
			if typeof(raw_card) != TYPE_DICTIONARY:
				continue
			var plant_number = int(raw_card.get("number", 0))
			if plant_number <= 0 or not plant_overrides.has(str(plant_number)):
				continue
			plant_labels.append("#" + str(plant_number).pad_zeros(2))
			var fuel_type = str(raw_card.get("fuel_type", "ecological"))
			var fuel_label = "Ecological" if bool(raw_card.get("is_ecological", false)) else fuel_type.capitalize()
			detail_labels.append(
				_format_plant_label(plant_number) + " (" + fuel_label + " " + str(int(raw_card.get("fuel_cost", 0))) +
				" -> " + str(int(raw_card.get("cities_powered", 0))) + " cities)"
			)
		if plant_labels.is_empty():
			continue
		var region_label = _region_substitution_label(map_definition, region_id)
		region_parts.append(region_label + " (" + ", ".join(plant_labels) + ")")
		detail_parts.append(region_label + ": " + ", ".join(detail_labels))
	if region_parts.is_empty():
		return
	var map_name = map_definition.display_name
	var summary_text = "[" + map_name + "] Substituted regional power plants for active regions: " + "; ".join(region_parts)
	var detail_text = map_name + " active regions use regional replacement power plants: " + "; ".join(detail_parts)
	RechargedRules.record_system_history(state, null, summary_text, detail_text, "map_setup")

static func _format_plant_label(plant_number):
	return "Plant #" + str(int(plant_number)).pad_zeros(2)

static func _record_map_deck_setup_log(state, map_definition, ruleset_id):
	var overrides = map_definition.rule_overrides
	if typeof(overrides) != TYPE_DICTIONARY or overrides.is_empty():
		return
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	var resource_labels = ResourceLabels.from_rule_overrides(overrides)
	var seat_count = state.get("players", []).size()
	var removed_plants = PlantMarket.get_removed_plants(overrides, normalized_ruleset, seat_count)
	var configured_deck_mode = str(overrides.get("deck_mode", "")).strip_edges().to_lower()
	if configured_deck_mode == "manhattan_recharged":
		var manhattan_removed = []
		if int(seat_count) <= 3:
			manhattan_removed = [20, 22, 37]
		var manhattan_removed_text = ""
		if not manhattan_removed.is_empty():
			var removed_labels = []
			for removed_plant in manhattan_removed:
				removed_labels.append(_format_plant_label(removed_plant))
			manhattan_removed_text = " and " + ", ".join(removed_labels) + " for 2-3 players"
		var manhattan_summary = "[Manhattan] Deck setup: removed Step 3 card" + manhattan_removed_text + ", removed 4 of 13 plug cards, stacked 9 plug cards atop socket cards, and dealt 8 ascending plants"
		var manhattan_detail = "Manhattan Recharged deck preparation: socket-back Plants #16..#50 form the base stack; 9 remaining plug-back Plants #03..#15 sit on top; the top 8 plants are dealt sorted ascending into 4 Actual and 4 Future market slots with no Step 3 card"
		RechargedRules.record_system_history(state, null, manhattan_summary, manhattan_detail, "map_setup")
		return
	var china_planned = configured_deck_mode == "china_planned"
	if china_planned:
		removed_plants = ChinaRules.removed_plants_for_seat_count(seat_count)
	if PlantMarket.random_plant_removals_disabled(overrides):
		var map_name = str(map_definition.display_name)
		var removed_labels = []
		for removed_plant in removed_plants:
			removed_labels.append(_format_plant_label(removed_plant))
		var pool_limits = overrides.get("resource_pool_limits", {})
		var pool_text = ""
		if typeof(pool_limits) == TYPE_DICTIONARY and not pool_limits.is_empty():
			pool_text = "; pool limits Coal " + str(int(pool_limits.get("coal", 24))) + ", Oil " + str(int(pool_limits.get("oil", 24))) + ", Garbage " + str(int(pool_limits.get("garbage", 24))) + ", Uranium " + str(int(pool_limits.get("uranium", 12)))
		else:
			pool_text = "; 2 tokens each of Coal, Oil, and Garbage removed plus all Uranium"
		var fixed_summary = "[" + map_name + "] Removed " + str(removed_plants.size()) + " power plants (no Nuclear) and 2 tokens each of Coal/Oil/Garbage + all Uranium"
		var fixed_detail = map_name + " fixed plant removals (zero random removals): " + ", ".join(removed_labels) + pool_text
		RechargedRules.record_system_history(state, null, fixed_summary, fixed_detail, "map_setup")
	var initial_market_plants = PlantMarket.get_initial_market_plants(overrides)
	var protected_fuel_types = PlantMarket.get_protected_fuel_types(overrides)
	var reserve_plants = PlantMarket.get_step_two_reserve_plants(overrides)
	var step_three_cards_underneath = PlantMarket.get_step_three_cards_underneath(overrides)
	var has_top_cards = (overrides.has("top_cards") or overrides.has("top_card_number")) and (normalized_ruleset != "recharged" or initial_market_plants.is_empty())
	var top_cards = PlantMarket.get_top_cards(overrides, false) if has_top_cards else []
	var map_name = map_definition.display_name
	if protected_fuel_types.has("ecological") and has_top_cards and not top_cards.is_empty():
		var stacked_labels = []
		for top_card_number in top_cards:
			stacked_labels.append("#" + str(int(top_card_number)).pad_zeros(2))
		var stacked_summary = "[" + map_name + "] Stacked Plants " + ", ".join(stacked_labels) + " on top of draw deck; ecological plants protected from random removal"
		var stacked_detail = map_name + " places Plants " + ", ".join(stacked_labels) + " on top of the draw deck in that order and holds all ecological power plants out of random face-down removal"
		RechargedRules.record_system_history(state, null, stacked_summary, stacked_detail, "map_setup")
		return
	if step_three_cards_underneath > 0:
		var early_step_three_summary = "[" + map_name + "] Early Step 3 card placed with " + str(step_three_cards_underneath) + " plants underneath"
		var early_step_three_detail = map_name + " deck setup inserts the Step 3 card " + str(step_three_cards_underneath) + " positions above the bottom of the draw pile; those plants are shuffled with cycled high plants when Step 3 is drawn"
		RechargedRules.record_system_history(state, null, early_step_three_summary, early_step_three_detail, "map_setup")
	var market_configuration = PlantMarket.get_market_configuration(overrides)
	var has_custom_market_configuration = int(market_configuration.actual) != 4 or int(market_configuration.futures) != 4 or int(market_configuration.step_three) != 6
	var has_no_top_plug_override = normalized_ruleset == "recharged" and PlantMarket.no_plug_card_on_draw_stack(overrides)
	if removed_plants.is_empty() and initial_market_plants.is_empty() and not has_top_cards and protected_fuel_types.is_empty() and reserve_plants.is_empty() and not china_planned and not has_custom_market_configuration and not has_no_top_plug_override:
		return
	var summary_parts = []
	var detail_parts = []
	if not reserve_plants.is_empty():
		var reserve_labels = []
		for reserve_plant in reserve_plants:
			reserve_labels.append(_format_plant_label(reserve_plant))
		var reserve_label_text = ", ".join(reserve_labels)
		summary_parts.append(reserve_label_text + " reserved for Step 2")
		detail_parts.append(map_name + " map rules hold " + reserve_label_text + " out of the deck and inject them on top of the draw pile in ascending order when Step 2 begins")
	if not removed_plants.is_empty():
		var removed_labels = []
		for removed_plant in removed_plants:
			removed_labels.append(_format_plant_label(removed_plant))
		var removed_label_text = ", ".join(removed_labels)
		summary_parts.append(removed_label_text + " removed from the game")
		detail_parts.append(map_name + " map rules require " + removed_label_text + " to be removed before market and deck construction")
	var configured_market_summary = ""
	var step_two_remove_lowest = PlantMarket.step_two_remove_lowest_without_replacement(overrides)
	if step_two_remove_lowest:
		var step_two_configuration = PlantMarket.get_market_configuration(overrides, 2)
		configured_market_summary = (
			str(int(market_configuration.actual)) + " Current / " + str(int(market_configuration.futures)) + " Future opening market (" +
			str(int(market_configuration.actual) + int(market_configuration.futures)) + " plants); at the start of Step 2 remove the lowest Current Market plant without replacement, leaving " +
			str(int(step_two_configuration.actual)) + " Current / " + str(int(step_two_configuration.futures)) + " Future (" +
			str(int(step_two_configuration.actual) + int(step_two_configuration.futures)) + " plants) for the rest of the game"
		)
		summary_parts.append(configured_market_summary)
		detail_parts.append(
			map_name + " map rules deal " + str(int(market_configuration.actual) + int(market_configuration.futures)) + " opening plants ascending into " +
			str(int(market_configuration.actual)) + " Current and " + str(int(market_configuration.futures)) + " Future slots; at the start of Step 2 the lowest Current Market plant is removed without drawing a replacement, leaving " +
			str(int(step_two_configuration.actual)) + " Current and " + str(int(step_two_configuration.futures)) + " Future plants"
		)
	elif has_custom_market_configuration:
		configured_market_summary = str(int(market_configuration.actual)) + " Actual / " + str(int(market_configuration.futures)) + " Futures market in Steps 1-2 and " + str(int(market_configuration.step_three)) + " plants in Step 3"
		summary_parts.append(configured_market_summary)
		detail_parts.append(map_name + " map rules restrict the Power Plant market to " + configured_market_summary)
	if has_no_top_plug_override:
		summary_parts.append("no plug-back card placed on top of the draw stack")
		detail_parts.append(
			map_name + " Recharged setup draws " + str(int(market_configuration.actual) + int(market_configuration.futures)) +
			" plug-back cards directly into the opening market and starts the draw stack with no plug-back card on top, placing the Step 3 card at the bottom"
		)
	if configured_deck_mode == "plug_socket":
		summary_parts.append("plug/socket deck setup")
		if normalized_ruleset == "recharged":
			detail_parts.append(map_name + " Recharged setup keeps the 11 remaining plug-back plants above the shuffled socket-back stack, removes 6/8/4/0/0 socket plants for 2/3/4/5/6 players, and places Step 3 at the bottom")
		else:
			detail_parts.append(map_name + " Original setup removes 8/8/4/0/0 plants for 2/3/4/5/6 players, deals the top 6 plants into the restricted market, and places Step 3 at the bottom")
	if configured_deck_mode == "china_planned":
		summary_parts.append("planned-economy deck setup")
		detail_parts.append(map_name + " planned-economy setup sorts remaining Plants #05..#30 in ascending order on top, shuffles Plants #31..#35 with the Step 3 card in the middle, shuffles Plants #36..#50 at the bottom, and deals Round 1 with one plant per participant and no Future Market")
	if not protected_fuel_types.is_empty():
		var protected_text = ResourceLabels.protected_fuel_summary(protected_fuel_types, resource_labels)
		summary_parts.append("all " + protected_text + " plants were protected from random removal")
		detail_parts.append(map_name + " map rules hold all " + protected_text + " power plants out of random face-down removal and shuffle them back into the draw pile afterward")
	if normalized_ruleset == "recharged":
		if not initial_market_plants.is_empty():
			var initial_labels = []
			for initial_plant in initial_market_plants:
				initial_labels.append(_format_plant_label(initial_plant))
			var initial_label_text = ", ".join(initial_labels)
			summary_parts.append(initial_label_text + " placed in the opening market")
			detail_parts.append(map_name + " map rules require " + initial_label_text + " to be included in the initial 8-card market alongside shuffled plug-back cards")
	elif has_top_cards and not top_cards.is_empty():
		var top_labels = []
		for top_card_number in top_cards:
			top_labels.append(_format_plant_label(top_card_number))
		var top_label_text = ", ".join(top_labels)
		summary_parts.append(top_label_text + " placed on top of the draw pile")
		if top_cards.size() == 1:
			detail_parts.append(map_name + " map rules hold " + top_label_text + " out of random removal and place it on top of the draw pile")
		else:
			detail_parts.append(map_name + " map rules hold " + top_label_text + " out of random removal and place them in order on top of the draw pile")
	if summary_parts.is_empty():
		return
	var edition_label = " - Recharged" if normalized_ruleset == "recharged" else ""
	var summary_text = "[" + map_name + edition_label + "] Deck setup: " + "; ".join(summary_parts)
	var detail_text = map_name + " setup: " + "; ".join(detail_parts)
	RechargedRules.record_system_history(state, null, summary_text, detail_text, "map_setup")

static func _player_count_info(map_definition, seat_count, ruleset_id = "original"):
	var base_info = {}
	if map_definition != null and map_definition.player_count_info.has(str(seat_count)):
		base_info = map_definition.player_count_info[str(seat_count)]
	else:
		base_info = {
			regions = 3,
			removed_plants = 8,
			max_plants = 4 if seat_count <= 2 else 3,
			step_two_cities = 10 if seat_count <= 2 else 7,
			end_game_cities = 21 if seat_count <= 2 else 17,
			refill = [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]
		}
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	if normalized_ruleset != "recharged":
		return base_info
	var rule_overrides = map_definition.rule_overrides if map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY else {}
	var disable_random_removals = PlantMarket.random_plant_removals_disabled(rule_overrides)
	var custom_thresholds = bool(rule_overrides.get("custom_thresholds", false))
	var recharged_info = base_info.duplicate(true)
	var removed_plug = 0
	var removed_socket = 0
	if not disable_random_removals:
		if int(seat_count) == 2:
			removed_plug = 1
			removed_socket = 5
		elif int(seat_count) == 3:
			removed_plug = 2
			removed_socket = 6
		elif int(seat_count) == 4:
			removed_plug = 1
			removed_socket = 3
		recharged_info["removed_plants"] = removed_plug + removed_socket
	recharged_info["removed_plug"] = removed_plug
	recharged_info["removed_socket"] = removed_socket
	recharged_info["max_plants"] = 3
	if int(seat_count) == 2 and not custom_thresholds:
		recharged_info["step_two_cities"] = 7
		recharged_info["end_game_cities"] = 18
	return recharged_info

static func preblock_enabled_for_map(map_definition, seat_count, ruleset_id = "recharged"):
	if map_definition == null:
		return false
	if str(ruleset_id).strip_edges().to_lower() != "recharged":
		return false
	if not ManhattanRules.preblock_enabled(map_definition):
		return false
	return ManhattanRules.neutral_color_count(seat_count) > 0

static func contiguous_per_island_enabled(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(map_definition.rule_overrides.get("contiguous_per_island", false))

static func region_island_id(map_definition, region_id):
	if map_definition == null:
		return ""
	return str(map_definition.region_island_id(region_id))

static func is_region_adjacent_to_any(map_definition, candidate_region_id, active_region_ids):
	if map_definition == null or active_region_ids.is_empty():
		return false
	var candidate = str(candidate_region_id)
	if AustraliaRules.allow_non_adjacent_regions_for_map(map_definition):
		return map_definition.regions.has(candidate)
	var active_lookup = {}
	for active_id in active_region_ids:
		active_lookup[str(active_id)] = true
	var contiguous_per_island = contiguous_per_island_enabled(map_definition)
	if contiguous_per_island:
		var candidate_island = region_island_id(map_definition, candidate)
		var island_has_active_region = false
		for active_id in active_region_ids:
			if region_island_id(map_definition, active_id) == candidate_island:
				island_has_active_region = true
				break
		if not island_has_active_region:
			return true
	for pair in map_definition.region_connections:
		if pair.size() >= 2:
			var reg_a = str(pair[0])
			var reg_b = str(pair[1])
			var neighbor = ""
			if reg_a == candidate:
				neighbor = reg_b
			elif reg_b == candidate:
				neighbor = reg_a
			if neighbor == "" or not active_lookup.has(neighbor):
				continue
			if contiguous_per_island and region_island_id(map_definition, candidate) != region_island_id(map_definition, neighbor):
				continue
			return true
	return false

static func _connected_region_group(map_definition, region_ids, keep_same_island):
	var target_set = {}
	for region_id in region_ids:
		target_set[str(region_id)] = true
	var visited = {}
	var queue = [str(region_ids[0])]
	while not queue.is_empty():
		var current = str(queue.pop_front())
		if visited.has(current):
			continue
		visited[current] = true
		for pair in map_definition.region_connections:
			if pair.size() < 2:
				continue
			var reg_a = str(pair[0])
			var reg_b = str(pair[1])
			var neighbor = ""
			if reg_a == current:
				neighbor = reg_b
			elif reg_b == current:
				neighbor = reg_a
			if neighbor == "" or not target_set.has(neighbor) or visited.has(neighbor):
				continue
			if keep_same_island and region_island_id(map_definition, current) != region_island_id(map_definition, neighbor):
				continue
			queue.append(neighbor)
	return visited.size() == target_set.size()

static func are_regions_connected(map_definition, region_ids):
	if map_definition == null or region_ids.is_empty():
		return false
	if AustraliaRules.allow_non_adjacent_regions_for_map(map_definition):
		for region_id in region_ids:
			if not map_definition.regions.has(str(region_id)):
				return false
		return true
	if not contiguous_per_island_enabled(map_definition):
		return _connected_region_group(map_definition, region_ids, false)
	var island_groups = {}
	for region_id in region_ids:
		var island_id = region_island_id(map_definition, region_id)
		if not island_groups.has(island_id):
			island_groups[island_id] = []
		island_groups[island_id].append(str(region_id))
	for island_id in island_groups.keys():
		if not _connected_region_group(map_definition, island_groups[island_id], true):
			return false
	return true

static func _select_active_regions(map_definition, target_count):
	if map_definition == null:
		return []
	var region_keys = map_definition.regions.keys()
	if region_keys.is_empty():
		return []
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var count = min(target_count, region_keys.size())
	if AustraliaRules.allow_non_adjacent_regions_for_map(map_definition):
		var all_region_ids = []
		for region_key in region_keys:
			all_region_ids.append(str(region_key))
		all_region_ids.shuffle()
		return all_region_ids.slice(0, count)
	var contiguous_per_island = contiguous_per_island_enabled(map_definition)
	var selected = [str(region_keys[rng.randi_range(0, region_keys.size() - 1)])]
	while selected.size() < count:
		var frontier = []
		for current_region in selected:
			for pair in map_definition.region_connections:
				if pair.size() < 2:
					continue
				var reg_a = str(pair[0])
				var reg_b = str(pair[1])
				var neighbor = ""
				if reg_a == current_region:
					neighbor = reg_b
				elif reg_b == current_region:
					neighbor = reg_a
				if neighbor == "" or selected.has(neighbor) or frontier.has(neighbor):
					continue
				if contiguous_per_island and region_island_id(map_definition, current_region) != region_island_id(map_definition, neighbor):
					continue
				frontier.append(neighbor)
		if not frontier.is_empty():
			selected.append(frontier[rng.randi_range(0, frontier.size() - 1)])
		else:
			var remaining = []
			for region_id in region_keys:
				var candidate_id = str(region_id)
				if selected.has(candidate_id):
					continue
				if contiguous_per_island:
					var candidate_island = region_island_id(map_definition, candidate_id)
					var island_has_selected = false
					for selected_id in selected:
						if region_island_id(map_definition, selected_id) == candidate_island:
							island_has_selected = true
							break
					if island_has_selected:
						continue
				remaining.append(candidate_id)
			if remaining.is_empty() and contiguous_per_island:
				for region_id in region_keys:
					var candidate_id = str(region_id)
					if not selected.has(candidate_id):
						remaining.append(candidate_id)
			if remaining.is_empty():
				break
			selected.append(remaining[rng.randi_range(0, remaining.size() - 1)])
	return selected

