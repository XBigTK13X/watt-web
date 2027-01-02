extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")

const MARKET_NORTH = "north"
const MARKET_SOUTH = "south"
const MARKET_IDS = [MARKET_NORTH, MARKET_SOUTH]
const RESOURCE_TYPES = ["coal", "oil", "garbage", "uranium"]
const DEFAULT_REFILL_TABLE = [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]

static func dual_market_enabled_overrides(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	var configured = rule_overrides.get("dual_resource_markets", false)
	if typeof(configured) == TYPE_DICTIONARY:
		return bool(configured.get("enabled", true))
	return bool(configured)

static func is_dual_market_state(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var resource_markets = state.get("resource_markets", {})
	if typeof(resource_markets) != TYPE_DICTIONARY:
		return false
	return resource_markets.has(MARKET_NORTH) and resource_markets.has(MARKET_SOUTH)

static func market_label(market_id):
	if str(market_id) == MARKET_NORTH:
		return "North"
	if str(market_id) == MARKET_SOUTH:
		return "South"
	return str(market_id).capitalize()

static func market_for_id(state, market_id):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return {}
	if is_dual_market_state(state):
		var resource_markets = state.get("resource_markets", {})
		return resource_markets.get(str(market_id), {})
	return state.get("resource_market", {})

static func player_locked_market(player):
	if player == null or typeof(player) != TYPE_DICTIONARY:
		return ""
	return str(player.get("round_resource_market", "")).strip_edges().to_lower()

static func reset_round_locks(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	for player in state.get("players", []):
		if typeof(player) == TYPE_DICTIONARY:
			player["round_resource_market"] = ""
	var trust_state = state.get("trust", {})
	if typeof(trust_state) == TYPE_DICTIONARY:
		trust_state["round_resource_market"] = ""

static func begin_phase_three(state):
	reset_round_locks(state)

static func resolve_purchase_market(state, player, parameters):
	if not is_dual_market_state(state):
		return {
			valid = true,
			market_id = "",
			market = state.get("resource_market", {}) if state != null and typeof(state) == TYPE_DICTIONARY else {},
			error_code = "",
			message = ""
		}
	var requested_market = str(parameters.get("market_id", "")).strip_edges().to_lower()
	if requested_market == "" and typeof(parameters.get("placements")) == TYPE_ARRAY:
		for placement in parameters.get("placements", []):
			if typeof(placement) != TYPE_DICTIONARY:
				continue
			var placement_market = str(placement.get("market_id", "")).strip_edges().to_lower()
			if placement_market == "":
				continue
			if requested_market == "":
				requested_market = placement_market
			elif requested_market != placement_market:
				return {
					valid = false,
					market_id = "",
					market = {},
					error_code = "ILLEGAL_ACTION",
					message = "Batch purchase cannot mix North and South markets"
				}
	var locked_market = player_locked_market(player)
	if requested_market == "":
		requested_market = locked_market
	if requested_market == "":
		return {
			valid = false,
			market_id = "",
			market = {},
			error_code = "ILLEGAL_ACTION",
			message = "Choose North or South resource market before buying"
		}
	if not MARKET_IDS.has(requested_market):
		return {
			valid = false,
			market_id = "",
			market = {},
			error_code = "ILLEGAL_ACTION",
			message = "Unknown resource market: " + requested_market
		}
	if locked_market != "" and requested_market != locked_market:
		return {
			valid = false,
			market_id = "",
			market = {},
			error_code = "ILLEGAL_ACTION",
			message = "[Korea] Already bought from " + market_label(locked_market) + " market this round; cannot buy from " + market_label(requested_market) + " market until next round"
		}
	return {
		valid = true,
		market_id = requested_market,
		market = market_for_id(state, requested_market),
		error_code = "",
		message = ""
	}

static func refill_table_for_market(count_info, market_id):
	if typeof(count_info) != TYPE_DICTIONARY:
		return DEFAULT_REFILL_TABLE
	var market_tables = count_info.get("refill_by_market", {})
	if typeof(market_tables) == TYPE_DICTIONARY and market_tables.has(market_id):
		var configured_market_table = market_tables.get(market_id, [])
		if typeof(configured_market_table) == TYPE_ARRAY and not configured_market_table.is_empty():
			return configured_market_table
	var configured_refill = count_info.get("refill", [])
	if typeof(configured_refill) == TYPE_DICTIONARY:
		if configured_refill.has(market_id):
			var nested_market_table = configured_refill.get(market_id, [])
			if typeof(nested_market_table) == TYPE_ARRAY and not nested_market_table.is_empty():
				return nested_market_table
		return DEFAULT_REFILL_TABLE
	if typeof(configured_refill) == TYPE_ARRAY and not configured_refill.is_empty():
		return configured_refill
	return DEFAULT_REFILL_TABLE

static func refill_rates_for_step(count_info, market_id, step):
	var refill_table = refill_table_for_market(count_info, market_id)
	if refill_table.is_empty():
		return [0, 0, 0, 0]
	var step_index = clamp(int(step) - 1, 0, refill_table.size() - 1)
	var step_rates = refill_table[step_index]
	var resolved_rates = [0, 0, 0, 0]
	for resource_index in range(4):
		if resource_index < step_rates.size():
			resolved_rates[resource_index] = int(step_rates[resource_index])
	return resolved_rates

static func _fuel_option_price(state, player, working_market, resource_type):
	var base_price = ResourceMarket.next_unit_price(working_market, resource_type)
	if base_price < 0:
		return -1
	return ResourceMarket.effective_unit_price(state, player, resource_type, base_price)

static func _missing_fuel_plan(player, plant, missing_only):
	if plant == null or bool(plant.is_ecological):
		return { needed = 0, fuels = [] }
	var needed = int(plant.fuel_cost)
	var plant_key = str(int(plant.number))
	if missing_only:
		var plant_resources = player.get("plant_resources", {}) if typeof(player) == TYPE_DICTIONARY else {}
		var tokens = plant_resources.get(plant_key, []) if typeof(plant_resources) == TYPE_DICTIONARY else []
		var existing_count = 0
		for token in tokens:
			if ResourceMarket.plant_accepts_resource(plant, str(token)):
				existing_count += 1
		needed = max(0, needed - existing_count)
	var accepted_fuels = []
	for accepted_fuel in plant.accepted_fuels:
		var fuel_name = str(accepted_fuel).strip_edges().to_lower()
		if fuel_name != "" and not accepted_fuels.has(fuel_name):
			accepted_fuels.append(fuel_name)
	var fuel_type = str(plant.fuel_type).strip_edges().to_lower()
	if accepted_fuels.is_empty() and fuel_type != "":
		accepted_fuels.append(fuel_type)
	return { needed = needed, fuels = accepted_fuels }

static func _consume_plant_plan(state, player, plant_plan, working_market, ignore_budget, budget_remaining):
	if int(plant_plan.needed) <= 0:
		return { success = true, cost = 0 }
	var total_cost = 0
	for _fuel_unit in range(int(plant_plan.needed)):
		var best_fuel = ""
		var best_price = -1
		for fuel_name in plant_plan.fuels:
			var price = _fuel_option_price(state, player, working_market, str(fuel_name))
			if price < 0:
				continue
			if best_price < 0 or price < best_price:
				best_price = price
				best_fuel = str(fuel_name)
		if best_fuel == "":
			return { success = false, cost = 0 }
		if not ignore_budget and total_cost + best_price > budget_remaining:
			return { success = false, cost = 0 }
		ResourceMarket.buy_one(working_market, best_fuel)
		total_cost += best_price
	return { success = true, cost = total_cost }

static func _evaluate_market_plan(state, player, market_id, ignore_budget, missing_only):
	var working_market = market_for_id(state, market_id).duplicate(true)
	var ecological_plants = 0
	var plant_plans = []
	for plant_number in player.get("plants", []):
		var plant = VW.Database.get_plant_for_state(state, int(plant_number))
		if plant == null:
			continue
		if bool(plant.is_ecological):
			ecological_plants += 1
			continue
		var plan = _missing_fuel_plan(player, plant, missing_only)
		plan["plant_number"] = int(plant.number)
		var estimate = _consume_plant_plan(state, player, plan, working_market.duplicate(true), true, 0)
		plan["estimated_cost"] = int(estimate.cost) if bool(estimate.success) else 999999
		plant_plans.append(plan)
	plant_plans.sort_custom(func(first_plan, second_plan):
		if int(first_plan.estimated_cost) != int(second_plan.estimated_cost):
			return int(first_plan.estimated_cost) < int(second_plan.estimated_cost)
		return int(first_plan.plant_number) < int(second_plan.plant_number)
	)
	var budget_remaining = int(player.get("elektro", 0)) if typeof(player) == TYPE_DICTIONARY else 0
	var powered_plants = ecological_plants
	var total_cost = 0
	for plant_plan in plant_plans:
		var trial_market = working_market.duplicate(true)
		var trial_result = _consume_plant_plan(state, player, plant_plan, trial_market, ignore_budget, budget_remaining)
		if not bool(trial_result.success):
			continue
		working_market = trial_market
		powered_plants += 1
		total_cost += int(trial_result.cost)
		if not ignore_budget:
			budget_remaining -= int(trial_result.cost)
	return {
		powered_plants = powered_plants,
		total_cost = total_cost,
		remaining_market = working_market
	}

static func pick_best_market(state, player, ignore_budget = false, missing_only = true):
	if not is_dual_market_state(state):
		return ""
	var best_market = ""
	var best_powered = -1
	var best_cost = 0
	for market_id in MARKET_IDS:
		var evaluation = _evaluate_market_plan(state, player, market_id, ignore_budget, missing_only)
		var powered_count = int(evaluation.powered_plants)
		var total_cost = int(evaluation.total_cost)
		var is_better = false
		if powered_count > best_powered:
			is_better = true
		elif powered_count == best_powered:
			if best_market == "":
				is_better = true
			elif total_cost < best_cost:
				is_better = true
			elif total_cost == best_cost and market_id == MARKET_SOUTH and best_market != MARKET_SOUTH:
				is_better = true
		if is_better:
			best_market = market_id
			best_powered = powered_count
			best_cost = total_cost
	return best_market

static func pick_best_market_for_trust(state, trust_state):
	if not is_dual_market_state(state):
		return ""
	var trust_player = {
		seat_index = -1,
		built_cities = trust_state.get("built_cities", []).duplicate(),
		plants = trust_state.get("plants", []).duplicate(),
		plant_resources = {},
		stored_resources = {},
		elektro = 0
	}
	return pick_best_market(state, trust_player, true, false)
