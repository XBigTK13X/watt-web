extends RefCounted

const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")

const DEFAULT_RULES_SUMMARY = "Standard base game rules."
const ORIGINAL_BASE_START_RESOURCES = [1, 3, 7, 14]
const RECHARGED_BASE_START_RESOURCES = [1, 3, 6, 14]
const CANONICAL_SECTION_ORDER = [
	"SETUP & REGIONS",
	"POWER PLANTS & AUCTIONS",
	"RESOURCES",
	"CITY BUILDING",
	"BUREAUCRACY & STEPS"
]

static func build_sections(map_definition, active_ruleset):
	if map_definition == null:
		return []
	var normalized_ruleset = str(active_ruleset).strip_edges().to_lower()
	var overrides = map_definition.rule_overrides if typeof(map_definition.rule_overrides) == TYPE_DICTIONARY else {}
	var resource_labels = ResourceLabels.resolve(map_definition, {})

	var candidates = [
		{ title = "SETUP & REGIONS", items = _collect_setup_items(map_definition, overrides) },
		{ title = "POWER PLANTS & AUCTIONS", items = _collect_plant_items(map_definition, overrides, normalized_ruleset, resource_labels) },
		{ title = "RESOURCES", items = _collect_resource_items(map_definition, overrides, normalized_ruleset, resource_labels) },
		{ title = "CITY BUILDING", items = _collect_building_items(map_definition, overrides) },
		{ title = "BUREAUCRACY & STEPS", items = _collect_bureaucracy_items(map_definition, overrides) }
	]

	var sections = []
	for candidate in candidates:
		if not candidate.items.is_empty():
			sections.append(candidate)

	if sections.is_empty():
		sections.append({ title = "MAP RULES", items = [DEFAULT_RULES_SUMMARY] })
	return sections

static func _format_plant_list(plant_numbers):
	var labels = []
	for raw_number in plant_numbers:
		labels.append("#" + str(int(raw_number)).pad_zeros(2))
	if labels.is_empty():
		return ""
	if labels.size() == 1:
		return labels[0]
	if labels.size() == 2:
		return labels[0] + " and " + labels[1]
	return ", ".join(labels.slice(0, labels.size() - 1)) + ", and " + labels[labels.size() - 1]

static func _max_start_resource_space(resource_key, overrides):
	if ResourceMarket.uses_nine_space_track(overrides):
		if str(resource_key) == "garbage":
			return 8
		return 9
	if str(resource_key) == "uranium":
		return 16
	return 8

static func _format_start_resource_range(start_value, maximum_space):
	var numeric_value = int(start_value)
	if numeric_value <= 0:
		return "empty"
	var resolved_maximum = int(maximum_space)
	if numeric_value == resolved_maximum:
		return str(numeric_value)
	return str(numeric_value) + ".." + str(resolved_maximum)

static func _collect_setup_items(map_definition, overrides):
	var items = []
	var region_count = map_definition.regions.size()
	if region_count == 1:
		items.append("Single-region board with " + str(map_definition.cities.size()) + " single-house building spaces.")
	elif bool(overrides.get("allow_non_adjacent_regions", false)):
		items.append("5 regions (2/3/4/5/5 active for 2-6 players); chosen regions do not need to be adjacent.")
	elif region_count == 7:
		var active_region_counts = []
		for seat_key in ["2", "3", "4", "5", "6"]:
			var seat_info = map_definition.player_count_info.get(seat_key, {})
			active_region_counts.append(str(int(seat_info.get("regions", 0))))
		items.append("7 regions across " + str(map_definition.cities.size()) + " cities (" + "/".join(active_region_counts) + " active for 2-6 players).")
	elif region_count == 6 and str(map_definition.id) == "middle_east":
		var active_region_counts = []
		for seat_key in ["2", "3", "4", "5", "6"]:
			var seat_info = map_definition.player_count_info.get(seat_key, {})
			active_region_counts.append(str(int(seat_info.get("regions", 0))))
		items.append("6 regions across " + str(map_definition.cities.size()) + " cities (" + "/".join(active_region_counts) + " active for 2-6 players).")
	elif region_count == 5:
		if map_definition.id == "benelux":
			items.append("5 regions (South Belgium and Luxembourg share one region).")
		elif map_definition.id == "bremen":
			items.append("5 regions (3/3/4/5/5 active for 2-6 players) with 25 city districts.")
		else:
			items.append("5 regions across " + str(map_definition.cities.size()) + " cities.")
	if bool(overrides.get("contiguous_per_island", false)):
		items.append("Regions may be chosen on both islands as long as each island's chosen regions stay connected.")
	if bool(overrides.get("manhattan_preblock_spaces", false)):
		items.append("For 2-4 players, neutral houses block 28 spaces (2-3P) or 14 spaces (4P) using fixed cost quotas.")
	if map_definition.id == "france":
		items.append("Paris has 3 city nodes linked by 0 Elektro internal connections.")
	if map_definition.id == "quebec":
		items.append("6 regions across 42 cities; Montreal and Quebec City are 0-cost connection hubs.")
	return items

static func _collect_plant_items(map_definition, overrides, active_ruleset, resource_labels):
	var items = []
	var deck_mode = str(overrides.get("deck_mode", "")).strip_edges().to_lower()
	var is_recharged = (active_ruleset == "recharged")

	if deck_mode == "china_planned":
		items.append("Planned-economy deck: #05-#30 appear in ascending order, #31-#35 shuffle with Step 3, and #36-#50 shuffle at the bottom.")
	elif deck_mode == "manhattan_recharged":
		items.append("Step 3 card is removed; #20, #22, and #37 are removed for 2-3 players; 9 plug cards stack atop the socket deck.")
	elif deck_mode == "plug_socket":
		var removed_text = _format_plant_list(overrides.get("remove_plants", []))
		if is_recharged:
			items.append("Plants " + removed_text + " are removed; 11 plug cards stack atop the socket deck with 6/8/4/0/0 socket removals (2-6P).")
		else:
			items.append("Plants " + removed_text + " are removed; the top 6 plants form the opening market.")
	else:
		var removed_plants = overrides.get("remove_plants", [])
		if bool(overrides.get("disable_random_plant_removals", false)):
			items.append("Fixed removals only (no random removals): all Nuclear plants are removed, plus #31 and #50 in 2-4 player games.")
		elif typeof(removed_plants) == TYPE_ARRAY and not removed_plants.is_empty():
			var prefix = "Removed plant: " if removed_plants.size() == 1 else "Removed plants: "
			items.append(prefix + _format_plant_list(removed_plants) + ".")

	if bool(overrides.get("step_two_on_first_step_three_draw", false)):
		items.append("During setup and Step 1, Garbage and Nuclear plants stay in the Future Market and are immediately removed from the Current Market with a replacement draw: plug-back plants #06, #11, and #14 go out of game and larger plants go face down beneath the draw stack.")
	if bool(overrides.get("step_two_tuck_two_largest", false)):
		items.append("During Step 2 Phase 5, tuck the 2 largest Future Market plants beneath the draw stack one after another, drawing a replacement between tucks.")

	var protected_fuels = overrides.get("protect_fuel_types_from_removal", [])
	if typeof(protected_fuels) == TYPE_ARRAY and not protected_fuels.is_empty():
		var fuel_names = []
		for raw_fuel in protected_fuels:
			fuel_names.append(ResourceLabels.display_name(str(raw_fuel), resource_labels))
		items.append("All " + ", ".join(fuel_names) + " plants are protected from random removal.")

	var initial_market_plants = overrides.get("initial_market_plants", [])
	if is_recharged:
		if typeof(initial_market_plants) == TYPE_ARRAY and not initial_market_plants.is_empty():
			var verb = " starts in the opening market." if initial_market_plants.size() == 1 else " start in the opening market."
			var noun = "Plant " if initial_market_plants.size() == 1 else "Plants "
			items.append(noun + _format_plant_list(initial_market_plants) + verb)
	var top_cards = overrides.get("top_cards", [])
	var top_card_number = int(overrides.get("top_card_number", 0))
	var suppress_top_cards = is_recharged and typeof(initial_market_plants) == TYPE_ARRAY and not initial_market_plants.is_empty()
	if not suppress_top_cards and typeof(top_cards) == TYPE_ARRAY and not top_cards.is_empty():
		items.append("Plants " + _format_plant_list(top_cards) + " start on top of the draw deck.")
	elif not is_recharged and top_card_number > 0:
		items.append("Plant #" + str(top_card_number).pad_zeros(2) + " starts on top of the draw deck.")

	var substitutions = overrides.get("region_plant_substitutions", {})
	if typeof(substitutions) == TYPE_DICTIONARY and not substitutions.is_empty():
		items.append("Each active region swaps in 2 regional replacement plants (including Nuclear #10 for Sweden South).")

	var reserve_plants = overrides.get("step_two_reserve_plants", [])
	if typeof(reserve_plants) == TYPE_ARRAY and not reserve_plants.is_empty():
		items.append("Step 2 Wind Power Reserve: Plants " + _format_plant_list(reserve_plants) + " are held out and placed on top of the draw deck in ascending order when Step 2 begins.")

	var step_three_underneath = max(0, int(overrides.get("step_three_cards_underneath", 0)))
	if step_three_underneath > 0:
		items.append("Early Step 3: the Step 3 card sits " + str(step_three_underneath) + " plants above the bottom of the draw deck.")

	var no_future_market = bool(overrides.get("no_future_market", false))
	if no_future_market:
		items.append("No Future Market: all market plants are immediately available for auction.")
	if bool(overrides.get("no_mid_phase_two_refill_before_step_three", false)):
		items.append("No replacement plants are drawn mid-auction in Steps 1-2; the market refills in Phase 5.")

	var actual_size = max(1, int(overrides.get("actual_market_size", 4)))
	var futures_size = max(1, int(overrides.get("futures_market_size", 4)))
	var step_two_futures_size = max(1, int(overrides.get("step_two_futures_market_size", futures_size)))
	var step_three_size = max(1, int(overrides.get("step_three_market_size", 6)))
	var remove_lowest_without_replacement = bool(overrides.get("step_two_remove_lowest_without_replacement", false))
	if not no_future_market and remove_lowest_without_replacement and step_two_futures_size != futures_size:
		items.append(
			"Opening market: " + str(actual_size) + " Current and " + str(futures_size) + " Future plants (" +
			str(actual_size + futures_size) + " total) in Step 1; at the start of Step 2 the lowest Current Market plant is removed without replacement, reducing the market to " +
			str(actual_size) + " Current and " + str(step_two_futures_size) + " Future plants (" + str(actual_size + step_two_futures_size) + " total)."
		)
	elif not no_future_market and (actual_size != 4 or futures_size != 4 or step_three_size != 6):
		items.append("Restricted market: " + str(actual_size) + " Actual and " + str(futures_size) + " Future plants in Steps 1-2, and " + str(step_three_size) + " plants in Step 3.")
	if is_recharged and bool(overrides.get("no_plug_card_on_draw_stack", false)):
		items.append("No plug-back card is placed on top of the draw stack; the shuffled draw stack starts directly above the Step 3 card at the bottom.")

	if bool(overrides.get("promote_lowest_future_ecological", false)):
		items.append("An Ecological plant in the lowest Future Market slot expands the Actual Market to 5 plants.")
	if bool(overrides.get("skip_ecological_on_highest_tuck", false)):
		items.append("During Phase 5 Steps 1-2, never tuck an Ecological plant beneath the draw deck; the highest non-ecological market plant is tucked instead, and tucking is skipped if every market plant is Ecological.")
	if bool(overrides.get("remove_lowest_in_all_steps", false)):
		items.append("The lowest-numbered plant is removed from the market at the end of every Step.")
	if is_recharged and bool(overrides.get("disable_discount_token", false)):
		items.append("The discount token is disabled on this map.")
	if bool(overrides.get("swap_turn_order_and_auction_phases", false)):
		items.append("Phase 1/2 swapped: auction power plants first, then determine player order by connected cities and highest power plant before Phases 3-4 (Round 1 starts from the random order and rearranges after its first auction).")
	if not is_recharged:
		var no_buy_remove_count = max(1, int(overrides.get("no_buy_remove_count", 1)))
		if bool(overrides.get("disable_no_buy_removal", false)):
			items.append("No-purchase removal: if all players pass without buying a plant, no plant is removed from the market.")
		elif no_buy_remove_count > 1:
			items.append("No-purchase removal: if no power plant is sold in an auction round, remove the " + str(no_buy_remove_count) + " lowest-numbered market plants and draw " + str(no_buy_remove_count) + " replacements.")
		if bool(overrides.get("disable_city_count_removal", false)):
			items.append("City-count plant obsolescence is disabled: building cities never removes low-numbered plants from the market.")
	if bool(overrides.get("remove_smallest_on_first_pass", false)):
		items.append("From Round 2 onward, the first pass instead of opening an auction removes the lowest market plant.")
	if is_recharged and bool(overrides.get("discounted_plant_grants_bonus_buy", false)):
		items.append("Buying the discounted plant allows 1 additional plant purchase during the same auction phase.")

	var nuclear_allowed = overrides.get("nuclear_allowed_regions", [])
	if typeof(nuclear_allowed) == TYPE_ARRAY and not nuclear_allowed.is_empty():
		var ban_reason = str(overrides.get("nuclear_ban_reason", "Nuclear plants require a city in an allowed region")).strip_edges()
		if not ban_reason.ends_with("."):
			ban_reason += "."
		items.append(ban_reason)

	if bool(overrides.get("nuclear_plants_are_uranium_mines", false)):
		items.append("Nuclear cards act as Uranium Mines: they power 0 cities, store 0 fuel, and do not count toward your plant limit.")

	return items

static func _collect_resource_items(map_definition, overrides, active_ruleset, resource_labels):
	var items = []
	var is_recharged = (active_ruleset == "recharged")

	var custom_labels = overrides.get("resource_labels", {})
	if typeof(custom_labels) == TYPE_DICTIONARY and not custom_labels.is_empty():
		for resource_key in custom_labels.keys():
			var alias_name = str(custom_labels[resource_key]).strip_edges()
			if alias_name != "":
				items.append(str(resource_key).capitalize() + " is labeled " + alias_name + ".")

	if ResourceMarket.uses_nine_space_track(overrides):
		items.append(
			"9-space resource track: spaces 1..9 for Coal, Oil, Garbage, and Uranium " +
			"(Coal 4/4/4/2/2/2/2/2/2, Oil 2/2/2/2/2/2/2/2/4, Garbage 3/3/3/3/3/3/3/3/0, " +
			"Uranium 1/1/1/1/1/1/2/2/2; 24/24/24/12 supply pools)."
		)

	var start_resources = map_definition.get_start_resources_for_ruleset(active_ruleset)
	var baseline_resources = RECHARGED_BASE_START_RESOURCES if is_recharged else ORIGINAL_BASE_START_RESOURCES
	if start_resources.size() == 4 and start_resources != baseline_resources:
		var coal_name = ResourceLabels.display_name("coal", resource_labels)
		var oil_name = ResourceLabels.display_name("oil", resource_labels)
		var garbage_name = ResourceLabels.display_name("garbage", resource_labels)
		var uranium_name = ResourceLabels.display_name("uranium", resource_labels)
		items.append(
			"Starting market: " +
			coal_name + " " + _format_start_resource_range(start_resources[0], _max_start_resource_space("coal", overrides)) + ", " +
			oil_name + " " + _format_start_resource_range(start_resources[1], _max_start_resource_space("oil", overrides)) + ", " +
			garbage_name + " " + _format_start_resource_range(start_resources[2], _max_start_resource_space("garbage", overrides)) + ", " +
			uranium_name + " " + _format_start_resource_range(start_resources[3], _max_start_resource_space("uranium", overrides)) + "."
		)

	if bool(overrides.get("dual_resource_markets", false)):
		items.append("Divided North and South markets (Uranium only in South). Each player buys from only one market per round; Phase 5 restocks North before South.")

	var pool_limits = overrides.get("resource_pool_limits", {})
	if typeof(pool_limits) == TYPE_DICTIONARY and not pool_limits.is_empty():
		var limit_parts = []
		for resource_key in ["coal", "oil", "garbage", "uranium"]:
			if pool_limits.has(resource_key):
				limit_parts.append(str(int(pool_limits[resource_key])) + " " + ResourceLabels.display_name(resource_key, resource_labels))
		if not limit_parts.is_empty():
			items.append("Resource pool cap: " + ", ".join(limit_parts) + ".")

	var resource_min_prices = overrides.get("resource_min_price", {})
	if typeof(resource_min_prices) == TYPE_DICTIONARY and not resource_min_prices.is_empty():
		var minimum_price_parts = []
		for resource_key in ["coal", "oil", "garbage", "uranium"]:
			if resource_min_prices.has(resource_key):
				minimum_price_parts.append(ResourceLabels.display_name(resource_key, resource_labels) + " minimum " + str(int(resource_min_prices[resource_key])) + " Elektro")
		if not minimum_price_parts.is_empty():
			items.append("Resource minimum prices: " + ", ".join(minimum_price_parts) + " (Space 1 has capacity 0 for those resources).")
	var unlimited_space_one = overrides.get("unlimited_space_one_resources", [])
	if typeof(unlimited_space_one) == TYPE_ARRAY and not unlimited_space_one.is_empty():
		var unlimited_names = []
		for raw_resource in unlimited_space_one:
			unlimited_names.append(ResourceLabels.display_name(str(raw_resource), resource_labels))
		items.append("Space 1 unlimited capacity: " + ", ".join(unlimited_names) + " Space 1 can hold any number of tokens.")
	if bool(overrides.get("oil_relocate_to_space_one_on_shortage", false)):
		items.append("Phase 5 Oil shortage relocation: when Oil supply cannot fill the full refill amount, relocate Oil tokens one by one from the most expensive occupied spaces (8..2) directly onto Space 1 (1 Elektro), stopping if all Oil tokens are already on Space 1.")

	if bool(overrides.get("step_three_co2_tax", false)):
		items.append("10-space Coal/Oil/Garbage track (spaces 9-10 locked in Steps 1-2). At Step 3, spaces 1-2 lock and the 6 cheapest tokens shift to spaces 9-10.")

	var step_max_prices = overrides.get("step_max_resource_price", [])
	if typeof(step_max_prices) == TYPE_ARRAY and step_max_prices.size() >= 3:
		items.append("Step-gated prices: Step 1 unlocks spaces 1.." + str(int(step_max_prices[0])) + ", Step 2 unlocks 1.." + str(int(step_max_prices[1])) + ", and Step 3 unlocks all spaces.")

	if bool(overrides.get("round_robin_single_token_buy", false)):
		items.append("Round-robin buying: players buy at most 1 token per turn in reverse order; passing ends buying for the round.")

	var garbage_extra = int(overrides.get("garbage_extra_firing_cost", 0))
	if garbage_extra > 0:
		items.append("Pure Garbage plants require +" + str(garbage_extra) + " extra Garbage token to fire (storage stays 2x printed cost).")

	if bool(overrides.get("coal_storage_enabled", false)):
		items.append("Coal Storage Space: starts empty, receives burned Coal in Phase 5, supplies Phase 5 Coal resupply, and sells Coal for 8 Elektro whenever Coal spaces 1..8 are depleted.")

	var city_discounts = overrides.get("city_resource_discounts", {})
	if typeof(city_discounts) == TYPE_DICTIONARY and not city_discounts.is_empty():
		for city_key in city_discounts.keys():
			var discount_entry = city_discounts[city_key]
			if typeof(discount_entry) != TYPE_DICTIONARY:
				continue
			var discount_label = str(discount_entry.get("label", str(city_key).capitalize() + " discount")).strip_edges()
			var resource_name = ResourceLabels.display_name(str(discount_entry.get("resource", "")), resource_labels)
			var discount_amount = int(discount_entry.get("discount", 0))
			var minimum_price = int(discount_entry.get("min_price", 1))
			items.append(discount_label + ": -" + str(discount_amount) + " Elektro per " + resource_name + " token (minimum " + str(minimum_price) + " Elektro).")

	if bool(overrides.get("nuclear_plants_are_uranium_mines", false)):
		items.append("Standard Uranium market stays empty; a separate 12-space Uranium Export Market tracks foreign sales.")

	if map_definition.id == "spain_portugal":
		items.append("Phase 5 refills 0 Uranium in Step 1, followed by heavy Uranium refills in Steps 2-3.")

	if is_recharged:
		var phase_out_map = overrides.get("recharged_uranium_phase_out_plants", {})
		if typeof(phase_out_map) == TYPE_DICTIONARY and not phase_out_map.is_empty():
			var base_plant = int(phase_out_map.get("base_game", 0))
			var alt_plant = int(phase_out_map.get("new_plants_1", base_plant))
			if base_plant > 0:
				var plant_note = "Plant #" + str(base_plant)
				if alt_plant > 0 and alt_plant != base_plant:
					plant_note += " (or #" + str(alt_plant) + " with New Plants 1)"
				items.append("Nuclear Power Phase-Out: buying " + plant_note + " halts all further Uranium resupply for the rest of the game.")
		if map_definition.id == "united_states":
			items.append("Coal Storage Space: burned Coal moves into storage and may be bought for 8 Elektro whenever Coal spaces 1..8 are depleted.")

	return items

static func _collect_building_items(map_definition, overrides):
	var items = []
	var connection_mode = str(overrides.get("connection_cost_mode", "")).strip_edges().to_lower()

	if map_definition.id == "south_africa":
		items.append("4 twin metropolises: Cape Town, Durban, Johannesburg, and Pretoria each have two city spaces joined by a 0 Elektro internal connection.")
		items.append("6 international flags: Zimbabwe, Mozambique, Botswana, Namibia, Eswatini, and Lesotho each cost a flat 30 Elektro including the single house (0 Elektro building cost + 30 Elektro connection), accept only one player, are available from Step 1, cannot be a first city, and update connected cities immediately.")
	if map_definition.id == "baden_wurttemberg":
		items.append("5 transregional cities: Strasbourg, Basel, Ludwigshafen, Nürnberg, and Augsburg are locked in Step 1, open in Step 2 at 15 Elektro, accept a second house at 20 Elektro in Step 3, and accept at most 2 houses total.")
	if map_definition.id == "north_america":
		items.append("New York and Mexico City are 0 Elektro twin metropolises: each has two city spaces joined by a 0 Elektro internal connection, with at most 1 house in each of the two spaces.")

	if connection_mode == "district_cost":
		items.append("Flat district costs replace edge costs: pay entered district costs plus the cheapest open slot (dotted river crossings are free).")
		items.append("Standard districts have 8/14/20 Elektro slots; small districts have only 2 slots (8/14 Elektro) even in Step 3.")
	elif connection_mode == "manhattan_transit":
		items.append("Spaces have printed build costs (10-40 Elektro); adjacent expansion pays 0 connection cost, while non-adjacent expansion pays 5 Elektro per transited space.")

	if bool(overrides.get("restricted_starting_cities", false)):
		var starting_names = []
		for city_id in map_definition.cities.keys():
			var city_info = map_definition.cities[city_id]
			if typeof(city_info) == TYPE_DICTIONARY and bool(city_info.get("is_starting_city", false)):
				starting_names.append(str(city_info.get("name", city_id)))
		starting_names.sort()
		var max_networks = max(1, int(overrides.get("max_separate_networks", 2)))
		items.append("Up to " + str(max_networks) + " separate networks per player; each network must start in " + ", ".join(starting_names) + ".")
		items.append("Round 1 allows 0-2 houses only in starting cities with no edge expansion; starting cities use 10/10/20 slots and small cities have 2 slots (10/15 or Step 2-locked 15/20).")

	var crossing_cost = max(0, int(overrides.get("second_network_crossing_cost", 0)))
	if crossing_cost > 0:
		items.append("Once per game, pay a " + str(crossing_cost) + " Elektro sea crossing (plus city slot) to start a second network on the other island.")

	var connection_cap = max(0, int(overrides.get("global_connection_cost_cap", 0)))
	if connection_cap > 0:
		items.append("Global connection cap: any active-region city can be reached for at most " + str(connection_cap) + " Elektro plus city slot cost.")

	if bool(overrides.get("grid_outage_enabled", false)):
		items.append("Grid Power Outage: building more than 2x player count cities in one round penalizes every player 3 Elektro per city in Phase 5.")

	return items

static func _collect_bureaucracy_items(map_definition, overrides):
	var items = []
	var permanent_step_one = bool(overrides.get("permanent_step_one", false))
	var deck_mode = str(overrides.get("deck_mode", "")).strip_edges().to_lower()
	var lifecycle_mode = str(overrides.get("deck_lifecycle_mode", "")).strip_edges().to_lower()

	if permanent_step_one:
		items.append("Permanent Step 1: Step 2 and Step 3 never occur, and resource refills stay constant all game.")
	if lifecycle_mode == "manhattan_three_stage":
		items.append("Three-stage deck cycle replaces Step 3: discard 2 largest Future plants, reshuffle and tuck 1 largest after 1st depletion, then open all market plants after 2nd depletion.")
	if deck_mode == "china_planned":
		items.append("Step 3 activates only in Phase 5, shifting to a 4-plant market and resuming mid-auction refills.")
	if bool(overrides.get("step_two_on_first_step_three_draw", false)):
		items.append("Step 2 is not triggered by connected cities: the 1st Step 3 card draw queues Step 2 for the start of the next phase, reshuffles the remaining draw stack and places the Step 3 card face down underneath it, then removes the 2 lowest Current Market plants one after another with a replacement draw between them.")
		items.append("Step 3 trigger: the 2nd Step 3 card draw triggers Step 3 at the start of the next phase.")
	if bool(overrides.get("custom_thresholds", false)):
		var end_values = []
		var step_two_values = []
		for seat_key in ["2", "3", "4", "5", "6"]:
			var seat_info = map_definition.player_count_info.get(seat_key, {})
			end_values.append(str(int(seat_info.get("end_game_cities", 0))))
			step_two_values.append(str(int(seat_info.get("step_two_cities", 0))))
		if permanent_step_one:
			items.append("End game triggers at " + "/".join(end_values) + " connected spaces (for 2-6 players).")
		elif map_definition.id == "baden_wurttemberg":
			items.append("Step 2 begins at 9/6/5 cities (" + "/".join(step_two_values) + " for 2-6 players); end game triggers at " + "/".join(end_values) + " cities (2-6 players).")
		else:
			items.append("Step 2 begins at " + "/".join(step_two_values) + " cities; end game triggers at " + "/".join(end_values) + " cities (2-6 players).")
	if bool(overrides.get("step_two_when_all_cities_occupied", false)):
		items.append("Step 2 also triggers if every city in the active regions has at least 1 house.")
	if bool(overrides.get("two_player_end_game_all_cities", false)):
		items.append("In 2-player games, the end-game threshold equals the total cities in the active regions.")
	if bool(overrides.get("mandatory_max_powering", false)):
		items.append("Mandatory maximum powering: you must power as many connected cities as your fuel allows.")
	if bool(overrides.get("nuclear_plants_are_uranium_mines", false)):
		items.append("Phase 5 Uranium Sales: in reverse turn order, sell Uranium Mine output at the highest open export price (plus a final tiebreaker sale at game end).")

	return items
