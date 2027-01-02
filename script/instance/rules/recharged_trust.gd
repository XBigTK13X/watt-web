extends RefCounted

const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")

const TRUST_OCCUPANT = -2

static func is_recharged(state):
	return RechargedRules.is_recharged(state)

static func has_trust(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var trust = state.get("trust", {})
	return typeof(trust) == TYPE_DICTIONARY and trust.has("houses_total")

static func is_bremen_map(map_definition):
	return map_definition != null and str(map_definition.id).strip_edges().to_lower() == "bremen"

static func is_manhattan_map(map_definition):
	return map_definition != null and str(map_definition.id).strip_edges().to_lower() == "manhattan"

static func setup_trust(state, map_definition, trust_blocked_spaces = null):
	var bremen_map = is_bremen_map(map_definition)
	var manhattan_map = is_manhattan_map(map_definition)
	var total_houses = 12 if bremen_map else 16
	var trust_state = {
		houses_total = total_houses,
		supply_houses = total_houses,
		order_house = 1 if (bremen_map or manhattan_map) else 0,
		plants = [],
		built_cities = [],
		blocked_cities = [],
		blocked_second_slots = [],
		order_position = 1,
		turn_order_position = 1,
		taken_fuel = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
		phase_two_triggered_round = 0,
		phase_three_resolved_round = 0,
		phase_five_returned_round = 0
	}
	state["trust"] = trust_state
	if manhattan_map:
		ManhattanRules.apply_trust_setup_blocks(state, map_definition, trust_blocked_spaces)
		return state.trust
	var setup_cities = []
	if bremen_map:
		setup_cities = _pick_adjacent_cities(map_definition, state.get("active_regions", []), 4)
	elif MapGraph.restricted_starting_cities(map_definition):
		setup_cities = _pick_japan_trust_cities(map_definition, state.get("active_regions", []), 6)
	else:
		setup_cities = _pick_adjacent_cities(map_definition, state.get("active_regions", []), 6)
	var occupancy = state.get("city_occupancy", {})
	for city_id in setup_cities:
		var occupants = occupancy.get(city_id, [])
		occupants.append(TRUST_OCCUPANT)
		occupancy[city_id] = occupants
		state.trust.built_cities.append(city_id)
	state["city_occupancy"] = occupancy
	state.trust.supply_houses = total_houses - setup_cities.size()
	return state.trust

static func _pick_adjacent_cities(map_definition, active_regions, target_count):
	if map_definition == null or int(target_count) <= 0:
		return []
	var active_lookup = {}
	for region_id in active_regions:
		active_lookup[str(region_id)] = true
	var candidate_ids = []
	for city_id in map_definition.cities.keys():
		var city = map_definition.cities[city_id]
		if active_regions.is_empty() or active_lookup.has(str(city.region_id)):
			candidate_ids.append(str(city_id))
	candidate_ids.sort()
	for start_city in candidate_ids:
		var selected = []
		var visited = {}
		var queue = [start_city]
		visited[start_city] = true
		while not queue.is_empty() and selected.size() < int(target_count):
			var current_city = str(queue.pop_front())
			selected.append(current_city)
			var neighbors = []
			for edge in map_definition.adjacency.get(current_city, []):
				var neighbor_id = str(edge.target)
				if visited.has(neighbor_id) or not candidate_ids.has(neighbor_id):
					continue
				neighbors.append(neighbor_id)
			neighbors.sort()
			for neighbor_id in neighbors:
				if visited.has(neighbor_id):
					continue
				visited[neighbor_id] = true
				queue.append(neighbor_id)
		if selected.size() >= int(target_count):
			return selected.slice(0, int(target_count))
	return candidate_ids.slice(0, min(int(target_count), candidate_ids.size()))

static func _pick_japan_trust_cities(map_definition, active_regions, target_count):
	if map_definition == null or int(target_count) <= 0:
		return []
	var active_lookup = {}
	for region_id in active_regions:
		active_lookup[str(region_id)] = true
	var eligible_city_ids = []
	for city_id in map_definition.cities.keys():
		var city = map_definition.cities[city_id]
		if not active_regions.is_empty() and not active_lookup.has(str(city.region_id)):
			continue
		var slot_costs = MapGraph.get_city_slot_costs(map_definition, city_id)
		var slot_min_steps = MapGraph.get_city_slot_min_steps(map_definition, city_id)
		if slot_costs.is_empty() or int(slot_costs[0]) != 10:
			continue
		if not slot_min_steps.is_empty() and int(slot_min_steps[0]) > 1:
			continue
		eligible_city_ids.append(str(city_id))
	eligible_city_ids.sort()
	var starting_candidate_ids = []
	for candidate_id in eligible_city_ids:
		if MapGraph.is_starting_city(map_definition, candidate_id):
			starting_candidate_ids.append(candidate_id)
	if starting_candidate_ids.is_empty():
		return _pick_adjacent_cities(map_definition, active_regions, target_count)
	var seed_ids = starting_candidate_ids.slice(0, min(2, starting_candidate_ids.size()))
	seed_ids = seed_ids.slice(0, min(seed_ids.size(), int(target_count)))
	var growth_candidate_ids = []
	for candidate_id in eligible_city_ids:
		if not MapGraph.is_starting_city(map_definition, candidate_id):
			growth_candidate_ids.append(candidate_id)
	var selected_city_ids = []
	var selected_lookup = {}
	var group_queues = []
	for seed_id in seed_ids:
		selected_city_ids.append(seed_id)
		selected_lookup[seed_id] = true
		group_queues.append([seed_id])
	var made_progress = true
	while selected_city_ids.size() < int(target_count) and made_progress:
		made_progress = false
		for group_index in range(group_queues.size()):
			if selected_city_ids.size() >= int(target_count):
				break
			var group_queue = group_queues[group_index]
			var added_city = false
			while not group_queue.is_empty() and not added_city:
				var current_city = str(group_queue[0])
				var neighbor_ids = []
				for edge in map_definition.adjacency.get(current_city, []):
					var neighbor_id = str(edge.target)
					if selected_lookup.has(neighbor_id) or not growth_candidate_ids.has(neighbor_id):
						continue
					neighbor_ids.append(neighbor_id)
				neighbor_ids.sort()
				if neighbor_ids.is_empty():
					group_queue.pop_front()
					continue
				var chosen_neighbor_id = neighbor_ids[0]
				selected_city_ids.append(chosen_neighbor_id)
				selected_lookup[chosen_neighbor_id] = true
				group_queue.append(chosen_neighbor_id)
				added_city = true
				made_progress = true
			group_queues[group_index] = group_queue
	if selected_city_ids.size() < int(target_count):
		for candidate_id in growth_candidate_ids:
			if selected_city_ids.size() >= int(target_count):
				break
			if not selected_lookup.has(candidate_id):
				selected_city_ids.append(candidate_id)
				selected_lookup[candidate_id] = true
	return selected_city_ids

static func on_trust_phase_one(state):
	if not has_trust(state):
		return
	state.trust["order_position"] = 1
	state.trust["turn_order_position"] = 1

static func after_human_purchase(state, engine):
	return _trigger_phase_two_claim(state, engine)

static func after_human_pass(state, engine):
	return _trigger_phase_two_claim(state, engine)

static func _trigger_phase_two_claim(state, engine):
	if not has_trust(state) or not RechargedRules.is_recharged(state):
		return false
	var current_round = int(state.get("round_number", 1))
	var trust_state = state.trust
	if int(trust_state.get("phase_two_triggered_round", 0)) == current_round:
		return false
	trust_state["phase_two_triggered_round"] = current_round
	return claim_phase_two_plant(state, engine)

static func _trust_can_take_nuclear(state, plant_number):
	var overrides = RechargedRules.map_rule_overrides(state)
	var raw_allowed_regions = overrides.get("nuclear_allowed_regions", [])
	if not (raw_allowed_regions is Array) or raw_allowed_regions.is_empty():
		return true
	var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
	if plant_definition == null or str(plant_definition.fuel_type).strip_edges().to_lower() != "uranium":
		return true
	var map_definition = RechargedRules.map_definition(state)
	if map_definition == null:
		return true
	var allowed_region_lookup = {}
	for raw_region_id in raw_allowed_regions:
		var region_id = str(raw_region_id).strip_edges()
		if region_id != "":
			allowed_region_lookup[region_id] = true
	var trust_state = state.get("trust", {})
	for raw_city_id in trust_state.get("built_cities", []):
		var city_definition = map_definition.cities.get(str(raw_city_id), null)
		if city_definition == null:
			continue
		if allowed_region_lookup.has(str(city_definition.region_id)):
			return true
	return false

static func claim_phase_two_plant(state, engine):
	if not has_trust(state) or not RechargedRules.is_recharged(state):
		return false
	var actual_market = state.get("actual_market", [])
	if actual_market.is_empty():
		return false
	var china_planned_claim = ChinaRules.is_planned(state) and int(state.get("step", 1)) <= 2
	var candidate_plant = 0
	for market_plant in actual_market:
		var numeric_plant = int(market_plant)
		if numeric_plant > candidate_plant:
			candidate_plant = numeric_plant
	if candidate_plant <= 0:
		return false
	if not _trust_can_take_nuclear(state, candidate_plant):
		var map_definition = RechargedRules.map_definition(state)
		var map_name = str(map_definition.display_name) if map_definition != null else str(state.get("map_id", "")).replace("_", " ").capitalize()
		var skip_message = "[" + map_name + " - Trust] Skipped Nuclear Plant #" + str(candidate_plant) + " (no city in allowed region)"
		var overrides = RechargedRules.map_rule_overrides(state)
		var skip_detail = str(overrides.get("nuclear_ban_reason", "Trust has no city in an allowed Nuclear region"))
		RechargedRules.record_system_history(
			state,
			engine,
			skip_message,
			skip_detail,
			"trust_skip",
			{ plant_number = candidate_plant }
		)
		return false
	var trust_state = state.trust
	var trust_plants = trust_state.get("plants", [])
	trust_plants.sort()
	if trust_plants.size() >= 3:
		var smallest_plant = int(trust_plants[0])
		if candidate_plant <= smallest_plant:
			return false
		trust_plants.remove_at(0)
	trust_plants.append(candidate_plant)
	trust_plants.sort()
	trust_state["plants"] = trust_plants
	actual_market.erase(candidate_plant)
	state["actual_market"] = actual_market
	var futures_market = state.get("futures_market", [])
	if futures_market.has(candidate_plant):
		futures_market.erase(candidate_plant)
		state["futures_market"] = futures_market
	if china_planned_claim:
		var china_message = "[China - Trust] Claimed second planned plant #" + str(candidate_plant)
		RechargedRules.record_system_history(
			state,
			engine,
			china_message,
			"Trust takes the higher-numbered planned plant for free without drawing a replacement",
			"trust_claim",
			{ plant_number = candidate_plant }
		)
		RechargedRules.on_plant_acquired(state, candidate_plant, engine, false)
		return true
	var message = "[Recharged - Trust] Claimed Plant #" + str(candidate_plant) + " from Current Market"
	RechargedRules.record_system_history(
		state,
		engine,
		message,
		"Trust takes the biggest Current Market plant for free",
		"trust_claim",
		{ plant_number = candidate_plant }
	)
	RechargedRules.on_plant_acquired(state, candidate_plant, engine, false)
	var max_cities = 0
	if engine != null:
		max_cities = int(engine._max_connected_cities(state))
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	plant_market.draw_replacement(state, max_cities, engine)
	return true

static func _take_one_resource(state, resource_type, market_override = null):
	var active_market = market_override if typeof(market_override) == TYPE_DICTIONARY else state.resource_market
	var india_rules = load("res://script/instance/rules/india_rules.gd")
	var step_max_price = india_rules.step_max_resource_price(state)
	var price_value = ResourceMarket.buy_one(active_market, resource_type, step_max_price)
	if price_value < 0:
		return false
	return true

static func consume_phase_three_resources(state, engine):
	if not has_trust(state) or not RechargedRules.is_recharged(state):
		return false
	var current_round = int(state.get("round_number", 1))
	var trust_state = state.trust
	if int(trust_state.get("phase_three_resolved_round", 0)) == current_round:
		return false
	trust_state["phase_three_resolved_round"] = current_round
	var chosen_market_id = KoreaRules.pick_best_market_for_trust(state, trust_state)
	var chosen_market = state.resource_market
	if chosen_market_id != "":
		chosen_market = KoreaRules.market_for_id(state, chosen_market_id)
		trust_state["round_resource_market"] = chosen_market_id
	var taken_counts = {}
	var plant_notes = []
	var trust_plants = trust_state.get("plants", []).duplicate()
	trust_plants.sort()
	for plant_number in trust_plants:
		var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
		if plant_definition == null or bool(plant_definition.is_ecological):
			continue
		var needed_fuel = load("res://script/instance/rules/india_rules.gd").required_fuel_cost(plant_definition, state)
		var taken_for_plant = 0
		if bool(plant_definition.is_hybrid):
			var next_hybrid_uses_coal = true
			for _fuel_index in range(needed_fuel):
				var preferred_fuel = "coal" if next_hybrid_uses_coal else "oil"
				var fallback_fuel = "oil" if next_hybrid_uses_coal else "coal"
				var taken_any = false
				if _take_one_resource(state, preferred_fuel, chosen_market):
					taken_counts[preferred_fuel] = int(taken_counts.get(preferred_fuel, 0)) + 1
					taken_any = true
				elif _take_one_resource(state, fallback_fuel, chosen_market):
					taken_counts[fallback_fuel] = int(taken_counts.get(fallback_fuel, 0)) + 1
					taken_any = true
				if not taken_any:
					break
				next_hybrid_uses_coal = not next_hybrid_uses_coal
				taken_for_plant += 1
		else:
			var fuel_type = str(plant_definition.fuel_type)
			for _fuel_index in range(needed_fuel):
				if not _take_one_resource(state, fuel_type, chosen_market):
					break
				taken_counts[fuel_type] = int(taken_counts.get(fuel_type, 0)) + 1
				taken_for_plant += 1
		plant_notes.append("#" + str(int(plant_number)) + " took " + str(taken_for_plant) + "/" + str(needed_fuel))
	var taken_fuel = trust_state.get("taken_fuel", {})
	if typeof(taken_fuel) != TYPE_DICTIONARY:
		taken_fuel = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		taken_fuel[resource_key] = int(taken_fuel.get(resource_key, 0)) + int(taken_counts.get(resource_key, 0))
	trust_state["taken_fuel"] = taken_fuel
	var parts = []
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		var amount = int(taken_counts.get(resource_key, 0))
		if amount > 0:
			parts.append(str(amount) + " " + resource_key)
	var consumed_text = ", ".join(parts) if not parts.is_empty() else "nothing"
	var message = "[Recharged - Trust] Consumed " + consumed_text + " from resource market"
	var detail_text = "; ".join(plant_notes) if not plant_notes.is_empty() else "Trust owns no fuel-consuming plants"
	if chosen_market_id != "":
		var market_label = KoreaRules.market_label(chosen_market_id)
		message = "[Korea - Trust] Consumed " + consumed_text + " from " + market_label + " market (locked for this round)"
		detail_text = "Chose " + market_label + " market as the cheapest source for the most plants (South on ties); " + detail_text
	RechargedRules.record_system_history(
		state,
		engine,
		message,
		detail_text,
		"trust_resources",
		{ resources_delta = _negative_resource_delta(taken_counts) }
	)
	return true

static func _negative_resource_delta(counts_map):
	var delta = {}
	for resource_key in counts_map.keys():
		var amount = int(counts_map[resource_key])
		if amount > 0:
			delta[resource_key] = -amount
	return delta

static func on_human_built_empty_city(state, city_id, map_definition, engine):
	if not has_trust(state) or not RechargedRules.is_recharged(state):
		return false
	if MapGraph.restricted_starting_cities(map_definition) and MapGraph.is_starting_city(map_definition, city_id):
		return false
	var trust_state = state.trust
	if int(trust_state.get("supply_houses", 0)) <= 0:
		return false
	if is_manhattan_map(map_definition):
		return ManhattanRules.on_trust_built_response(state, city_id, map_definition, engine)
	var bremen_small_district = is_bremen_map(map_definition) and MapGraph.is_small_district(map_definition, city_id)
	var occupancy = state.get("city_occupancy", {})
	var occupants = occupancy.get(city_id, [])
	occupants.append(TRUST_OCCUPANT)
	occupancy[city_id] = occupants
	state["city_occupancy"] = occupancy
	trust_state["supply_houses"] = int(trust_state.get("supply_houses", 0)) - 1
	var blocked_slots = trust_state.get("blocked_second_slots", [])
	if not blocked_slots.has(str(city_id)):
		blocked_slots.append(str(city_id))
	trust_state["blocked_second_slots"] = blocked_slots
	var city_display = str(city_id).capitalize()
	if map_definition != null and map_definition.cities.has(city_id):
		city_display = str(map_definition.cities[city_id].name)
	if bremen_small_district:
		var trust_built_cities = trust_state.get("built_cities", [])
		if not trust_built_cities.has(str(city_id)):
			trust_built_cities.append(str(city_id))
		trust_state["built_cities"] = trust_built_cities
		var bremen_message = "[Bremen - Trust] Blocked small district " + city_display
		var small_slot_cost = 14
		var slot_costs = MapGraph.get_city_slot_costs(map_definition, city_id)
		if slot_costs.size() > 1:
			small_slot_cost = int(slot_costs[1])
		RechargedRules.record_system_history(
			state,
			engine,
			bremen_message,
			"Trust placed a house on the small district's second slot (" + str(small_slot_cost) + " Elektro)",
			"trust_block",
			{ city_id = str(city_id) }
		)
		return true
	var message = "[Recharged - Trust] Blocked 15E slot in " + city_display
	RechargedRules.record_system_history(
		state,
		engine,
		message,
		"Trust placed a house on the city's 15 Elektro slot",
		"trust_block",
		{ city_id = str(city_id) }
	)
	return true

static func return_phase_five_resources(state, engine):
	if not has_trust(state) or not RechargedRules.is_recharged(state):
		return false
	var current_round = int(state.get("round_number", 1))
	var trust_state = state.trust
	if int(trust_state.get("phase_five_returned_round", 0)) == current_round:
		return false
	trust_state["phase_five_returned_round"] = current_round
	var taken_fuel = trust_state.get("taken_fuel", {})
	if typeof(taken_fuel) != TYPE_DICTIONARY:
		taken_fuel = {}
	var parts = []
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		var amount = int(taken_fuel.get(resource_key, 0))
		if amount > 0:
			parts.append(str(amount) + " " + resource_key)
	var coal_amount = int(taken_fuel.get("coal", 0))
	var destination_text = "general supply"
	if coal_amount > 0 and RechargedRules.usa_coal_storage_active(state):
		RechargedRules.add_coal_to_storage(state, coal_amount)
		destination_text = "general supply and Coal Storage Space"
	trust_state["taken_fuel"] = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	if parts.is_empty():
		return false
	var message = "[Recharged - Trust] Returned " + ", ".join(parts) + " to " + destination_text
	RechargedRules.record_system_history(
		state,
		engine,
		message,
		"Trust returns all fuel taken during Phase 3",
		"trust_return",
		{ resources_delta = {} }
	)
	return true
