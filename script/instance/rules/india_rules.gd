extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")

static func rule_overrides(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return {}
	if VW == null or VW.Database == null:
		return {}
	var map_definition = VW.Database.get_map(str(state.get("map_id", "")))
	if map_definition == null:
		return {}
	return map_definition.rule_overrides

static func step_max_prices(rule_overrides = {}):
	var configured = rule_overrides.get("step_max_resource_price", [])
	var normalized_prices = []
	if typeof(configured) == TYPE_ARRAY:
		for raw_price in configured:
			normalized_prices.append(int(raw_price))
	return normalized_prices

static func step_max_resource_price_for_step(rule_overrides, step):
	var configured_prices = step_max_prices(rule_overrides)
	if configured_prices.is_empty():
		return -1
	var step_index = clamp(int(step) - 1, 0, configured_prices.size() - 1)
	return int(configured_prices[step_index])

static func step_max_resource_price(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return -1
	return step_max_resource_price_for_step(rule_overrides(state), int(state.get("step", 1)))

static func round_robin_single_token_buy_enabled(rule_overrides = {}):
	return bool(rule_overrides.get("round_robin_single_token_buy", false))

static func round_robin_single_token_buy(state):
	return round_robin_single_token_buy_enabled(rule_overrides(state))

static func garbage_extra_firing_cost_for_overrides(rule_overrides = {}):
	return max(0, int(rule_overrides.get("garbage_extra_firing_cost", 0)))

static func garbage_extra_firing_cost(state):
	return garbage_extra_firing_cost_for_overrides(rule_overrides(state))

static func grid_outage_enabled_for_overrides(rule_overrides = {}):
	return bool(rule_overrides.get("grid_outage_enabled", false))

static func grid_outage_enabled(state):
	return grid_outage_enabled_for_overrides(rule_overrides(state))

static func mandatory_max_powering_for_overrides(rule_overrides = {}):
	return bool(rule_overrides.get("mandatory_max_powering", false))

static func mandatory_max_powering(state):
	return mandatory_max_powering_for_overrides(rule_overrides(state))

static func outage_penalty_applies(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	return bool(state.get("grid_outage_active", false)) and grid_outage_enabled(state)

static func final_round_cash_bureaucracy(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if bool(state.get("final_round_cash_bureaucracy", false)):
		return true
	return bool(state.get("end_game_triggered", false)) and outage_penalty_applies(state)

static func cash_bureaucracy_active(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	return not bool(state.get("end_game_triggered", false)) or final_round_cash_bureaucracy(state)

static func required_fuel_cost(plant, state = null):
	if plant == null:
		return 0
	if state != null and AustraliaRules.is_uranium_mine(state, int(plant.number)):
		return 0
	var base_cost = int(plant.fuel_cost)
	if bool(plant.is_ecological):
		return base_cost
	var extra_cost = 0
	if state != null:
		extra_cost = garbage_extra_firing_cost(state)
	if not bool(plant.is_hybrid) and str(plant.fuel_type) == "garbage":
		return base_cost + extra_cost
	return base_cost

static func begin_phase_three(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	state["phase_three_passed_seats"] = []

static func reset_phase_four_tracking(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	state["round_new_cities_built"] = 0
	state["grid_outage_active"] = false
	state["final_round_cash_bureaucracy"] = false

static func register_new_city_built(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	state["round_new_cities_built"] = int(state.get("round_new_cities_built", 0)) + 1

static func passed_seats_for_phase_three(state):
	var passed_seats = []
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return passed_seats
	var raw_passed = state.get("phase_three_passed_seats", [])
	if typeof(raw_passed) == TYPE_ARRAY:
		for raw_seat in raw_passed:
			passed_seats.append(int(raw_seat))
	return passed_seats

static func seat_passed_phase_three(state, seat_index):
	return passed_seats_for_phase_three(state).has(int(seat_index))

static func mark_seat_passed_phase_three(state, seat_index):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	var passed_seats = passed_seats_for_phase_three(state)
	if not passed_seats.has(int(seat_index)):
		passed_seats.append(int(seat_index))
	state["phase_three_passed_seats"] = passed_seats

static func all_seats_passed_phase_three(state):
	var passed_seats = passed_seats_for_phase_three(state)
	var turn_order = state.get("turn_order", [])
	if typeof(turn_order) != TYPE_ARRAY or turn_order.is_empty():
		return false
	for raw_seat in turn_order:
		if not passed_seats.has(int(raw_seat)):
			return false
	return true

static func advance_round_robin_after_action(state, engine):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var trust_rules = load("res://script/instance/rules/recharged_trust.gd")
	if trust_rules != null:
		trust_rules.consume_phase_three_resources(state, engine)
	var turn_order = state.get("turn_order", [])
	if typeof(turn_order) != TYPE_ARRAY or turn_order.is_empty():
		return false
	var passed_seats = passed_seats_for_phase_three(state)
	var position = int(state.get("active_turn_position", turn_order.size() - 1))
	for _offset in range(turn_order.size()):
		position -= 1
		if position < 0:
			position = turn_order.size() - 1
		if not passed_seats.has(int(turn_order[position])):
			state.active_turn_position = position
			return false
	finish_round_robin_phase_three(state)
	return true

static func pass_round_robin_seat(state, seat_index, engine):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	mark_seat_passed_phase_three(state, seat_index)
	if all_seats_passed_phase_three(state):
		finish_round_robin_phase_three(state)
		return true
	return advance_round_robin_after_action(state, engine)

static func finish_round_robin_phase_three(state):
	for player in state.get("players", []):
		player["built_this_round"] = 0
	state.phase = 4
	reset_phase_four_tracking(state)
	state.active_turn_position = state.get("turn_order", []).size() - 1

static func outage_threshold(player_count):
	return 2 * int(player_count)

static func outage_penalty_for_player(player):
	if player == null:
		return 0
	var built_cities = player.get("built_cities", [])
	var built_count = built_cities.size() if typeof(built_cities) == TYPE_ARRAY else 0
	return 3 * built_count

static func _available_fuel_counts(player, state):
	var counts = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	if player == null or state == null:
		return counts
	var player_copy = player.duplicate(true)
	ResourceMarket.ensure_plant_resources(player_copy, str(state.get("deck_id", "base_game")), state)
	var plant_resources = player_copy.get("plant_resources", {})
	if typeof(plant_resources) != TYPE_DICTIONARY:
		return counts
	for plant_key in plant_resources.keys():
		var tokens = plant_resources.get(plant_key, [])
		if typeof(tokens) != TYPE_ARRAY:
			continue
		for raw_token in tokens:
			var resource_name = str(raw_token)
			if counts.has(resource_name):
				counts[resource_name] = int(counts[resource_name]) + 1
	return counts

static func _hybrid_category(plant):
	if plant == null or not bool(plant.is_hybrid):
		return ""
	var fuel_type = str(plant.fuel_type)
	if fuel_type == "hybrid_oil_coal":
		return "oil_coal"
	if fuel_type == "hybrid_oil_garbage":
		return "oil_garbage"
	var accepted_fuels = plant.get("accepted_fuels", [])
	if typeof(accepted_fuels) == TYPE_ARRAY:
		if accepted_fuels.has("oil") and accepted_fuels.has("coal"):
			return "oil_coal"
		if accepted_fuels.has("oil") and accepted_fuels.has("garbage"):
			return "oil_garbage"
	return ""

static func _evaluate_plant_subset(subset_plants, available_fuels, state):
	var pure_demand = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var oil_coal_hybrid_need = 0
	var oil_garbage_hybrid_need = 0
	var total_fuel = 0
	var cities = 0
	for plant in subset_plants:
		cities += int(plant.cities_powered)
		if bool(plant.is_ecological):
			continue
		var hybrid_category = _hybrid_category(plant)
		if hybrid_category == "oil_coal":
			oil_coal_hybrid_need += int(plant.fuel_cost)
			total_fuel += int(plant.fuel_cost)
			continue
		if hybrid_category == "oil_garbage":
			oil_garbage_hybrid_need += int(plant.fuel_cost)
			total_fuel += int(plant.fuel_cost)
			continue
		var fuel_type = str(plant.fuel_type)
		var needed_fuel = required_fuel_cost(plant, state)
		pure_demand[fuel_type] = int(pure_demand.get(fuel_type, 0)) + needed_fuel
		total_fuel += needed_fuel
	for fuel_key in pure_demand.keys():
		if int(pure_demand[fuel_key]) > int(available_fuels.get(fuel_key, 0)):
			return { feasible = false, cities = cities, fuel = total_fuel }
	var remaining_coal = int(available_fuels.get("coal", 0)) - int(pure_demand.get("coal", 0))
	var remaining_oil = int(available_fuels.get("oil", 0)) - int(pure_demand.get("oil", 0))
	var remaining_garbage = int(available_fuels.get("garbage", 0)) - int(pure_demand.get("garbage", 0))
	var oil_shortfall_coal = max(0, oil_coal_hybrid_need - remaining_coal)
	var oil_shortfall_garbage = max(0, oil_garbage_hybrid_need - remaining_garbage)
	if oil_shortfall_coal + oil_shortfall_garbage > remaining_oil:
		return { feasible = false, cities = cities, fuel = total_fuel }
	return { feasible = true, cities = cities, fuel = total_fuel }

static func max_powering_plan(player, state):
	var plan = { cities = 0, plants = [], fuel_cost = 0 }
	if player == null or state == null or typeof(state) != TYPE_DICTIONARY:
		return plan
	if VW == null or VW.Database == null:
		return plan
	var available_fuels = _available_fuel_counts(player, state)
	var ecological_plants = []
	var ecological_cities = 0
	var fuel_plants = []
	var owned_plants = player.get("plants", [])
	if typeof(owned_plants) != TYPE_ARRAY:
		return plan
	for raw_plant in owned_plants:
		if AustraliaRules.is_uranium_mine(state, int(raw_plant)):
			continue
		var plant = VW.Database.get_plant_for_state(state, int(raw_plant))
		if plant == null:
			continue
		if bool(plant.is_ecological):
			if int(plant.cities_powered) > 0:
				ecological_plants.append(int(plant.number))
				ecological_cities += int(plant.cities_powered)
		elif int(plant.cities_powered) > 0:
			fuel_plants.append(plant)
	fuel_plants.sort_custom(func(first_plant, second_plant):
		return int(first_plant.number) < int(second_plant.number)
	)
	plan["cities"] = ecological_cities
	plan["plants"] = ecological_plants.duplicate()
	plan["fuel_cost"] = 0
	var fuel_count = fuel_plants.size()
	if fuel_count > 16:
		fuel_count = 16
	var total_subsets = 1 << fuel_count
	for subset_mask in range(total_subsets):
		var subset_plants = []
		for plant_index in range(fuel_count):
			if (subset_mask & (1 << plant_index)) != 0:
				subset_plants.append(fuel_plants[plant_index])
		if subset_plants.is_empty():
			continue
		var evaluation = _evaluate_plant_subset(subset_plants, available_fuels, state)
		if not bool(evaluation.get("feasible", false)):
			continue
		var total_cities = ecological_cities + int(evaluation.get("cities", 0))
		var total_fuel = int(evaluation.get("fuel", 0))
		var best_cities = int(plan.get("cities", 0))
		var best_fuel = int(plan.get("fuel_cost", 0))
		var best_plants = plan.get("plants", [])
		var should_replace = false
		if total_cities > best_cities:
			should_replace = true
		elif total_cities == best_cities and total_cities > ecological_cities:
			if total_fuel < best_fuel:
				should_replace = true
			elif total_fuel == best_fuel and subset_plants.size() < best_plants.size():
				should_replace = true
		if not should_replace:
			continue
		var chosen_numbers = ecological_plants.duplicate()
		for chosen_plant in subset_plants:
			chosen_numbers.append(int(chosen_plant.number))
		chosen_numbers.sort()
		plan["cities"] = total_cities
		plan["plants"] = chosen_numbers
		plan["fuel_cost"] = total_fuel
	return plan

static func max_powerable_cities(player, state):
	return int(max_powering_plan(player, state).get("cities", 0))
