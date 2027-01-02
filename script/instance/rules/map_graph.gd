extends RefCounted

const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")

const INFINITY_COST = 999999
const DEFAULT_SLOT_COSTS = [10, 15, 20]
const DEFAULT_SLOT_MIN_STEPS = [1, 2, 3]

static func global_connection_cost_cap(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return 0
	return max(0, int(map_definition.rule_overrides.get("global_connection_cost_cap", 0)))

static func second_network_crossing_cost(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return 0
	return max(0, int(map_definition.rule_overrides.get("second_network_crossing_cost", 0)))

static func connection_cost_mode(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return ""
	return str(map_definition.rule_overrides.get("connection_cost_mode", "")).strip_edges().to_lower()

static func uses_district_cost(map_definition):
	return connection_cost_mode(map_definition) == "district_cost"

static func uses_transit_cost(map_definition):
	return connection_cost_mode(map_definition) == "manhattan_transit"

static func transit_space_cost():
	return ManhattanRules.TRANSIT_SPACE_COST

static func get_city_district_cost(map_definition, city_id):
	if map_definition == null:
		return 0
	var city_definition = map_definition.cities.get(str(city_id), null)
	if typeof(city_definition) != TYPE_DICTIONARY:
		return 0
	return max(0, int(city_definition.get("district_cost", 0)))

static func is_small_district(map_definition, city_id):
	return get_city_slot_costs(map_definition, city_id).size() == 2

static func restricted_starting_cities(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(map_definition.rule_overrides.get("restricted_starting_cities", false))

static func max_separate_networks(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return 0
	return max(0, int(map_definition.rule_overrides.get("max_separate_networks", 0)))

static func get_city_slot_costs(map_definition, city_id):
	if map_definition == null:
		return DEFAULT_SLOT_COSTS.duplicate()
	var city_definition = map_definition.cities.get(str(city_id), null)
	if typeof(city_definition) != TYPE_DICTIONARY:
		return DEFAULT_SLOT_COSTS.duplicate()
	var configured_costs = city_definition.get("slot_costs", DEFAULT_SLOT_COSTS)
	if configured_costs is Array and not configured_costs.is_empty():
		var normalized_costs = []
		for configured_cost in configured_costs:
			normalized_costs.append(int(configured_cost))
		return normalized_costs
	return DEFAULT_SLOT_COSTS.duplicate()

static func get_city_slot_min_steps(map_definition, city_id):
	if map_definition == null:
		return DEFAULT_SLOT_MIN_STEPS.duplicate()
	var city_definition = map_definition.cities.get(str(city_id), null)
	if typeof(city_definition) != TYPE_DICTIONARY:
		return DEFAULT_SLOT_MIN_STEPS.duplicate()
	var configured_min_steps = city_definition.get("slot_min_steps", DEFAULT_SLOT_MIN_STEPS)
	if configured_min_steps is Array and not configured_min_steps.is_empty():
		var normalized_min_steps = []
		for configured_min_step in configured_min_steps:
			normalized_min_steps.append(int(configured_min_step))
		return normalized_min_steps
	return DEFAULT_SLOT_MIN_STEPS.duplicate()

static func is_starting_city(map_definition, city_id):
	if map_definition == null:
		return false
	var city_definition = map_definition.cities.get(str(city_id), null)
	if typeof(city_definition) != TYPE_DICTIONARY:
		return false
	return bool(city_definition.get("is_starting_city", false))

static func is_international_flag_city(map_definition, city_id):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return false
	var configured_flag_cities = map_definition.rule_overrides.get("international_flag_cities", [])
	if configured_flag_cities is Array:
		for raw_flag_city in configured_flag_cities:
			if str(raw_flag_city) == str(city_id):
				return true
	return false

static func get_next_open_slot_cost(map_definition, city_id, occupants_count, current_step):
	var normalized_occupants_count = int(occupants_count)
	if normalized_occupants_count < 0:
		return -1
	var slot_costs = get_city_slot_costs(map_definition, city_id)
	if normalized_occupants_count >= slot_costs.size():
		return -1
	var slot_min_steps = get_city_slot_min_steps(map_definition, city_id)
	var slot_min_step = 1
	if normalized_occupants_count < slot_min_steps.size():
		slot_min_step = int(slot_min_steps[normalized_occupants_count])
	elif normalized_occupants_count < DEFAULT_SLOT_MIN_STEPS.size():
		slot_min_step = int(DEFAULT_SLOT_MIN_STEPS[normalized_occupants_count])
	if slot_min_step > int(current_step):
		return -1
	return int(slot_costs[normalized_occupants_count])

static func network_starts_for_player(player):
	if typeof(player) != TYPE_DICTIONARY:
		return []
	var network_starts = player.get("network_starts", [])
	if network_starts is Array:
		return network_starts
	return []

static func _city_island_id(map_definition, city_id):
	if map_definition == null:
		return ""
	if map_definition.has_method("city_island_id"):
		return str(map_definition.city_island_id(str(city_id)))
	var city_definition = map_definition.cities.get(str(city_id), null)
	if typeof(city_definition) != TYPE_DICTIONARY:
		return ""
	var region_id = str(city_definition.get("region_id", ""))
	var region_definition = map_definition.regions.get(region_id, {})
	if typeof(region_definition) != TYPE_DICTIONARY:
		return ""
	return str(region_definition.get("island_id", "")).strip_edges().to_lower()

static func _owned_island_ids(map_definition, player_cities):
	var owned_island_ids = {}
	for owned_city_id in player_cities:
		var island_id = _city_island_id(map_definition, str(owned_city_id))
		if island_id != "":
			owned_island_ids[island_id] = true
	return owned_island_ids

static func shortest_connection_cost(map_definition, player_cities, target_city_id, active_regions, pass_through_filter = Callable(), apply_global_cap = true):
	var result = shortest_connection_path(map_definition, player_cities, target_city_id, active_regions, pass_through_filter, apply_global_cap)
	return int(result.cost)

static func shortest_connection_path(map_definition, player_cities, target_city_id, active_regions, pass_through_filter = Callable(), apply_global_cap = true):
	if map_definition == null or not map_definition.cities.has(target_city_id):
		return { cost = INFINITY_COST, path = [], sea_crossing = false, used_global_cap = false }
	var target_city = map_definition.cities[target_city_id]
	if not active_regions.is_empty() and not active_regions.has(target_city.region_id):
		return { cost = INFINITY_COST, path = [], sea_crossing = false, used_global_cap = false }
	if player_cities.is_empty():
		return { cost = 0, path = [target_city_id], sea_crossing = false, used_global_cap = false }
	if player_cities.has(target_city_id):
		return { cost = INFINITY_COST, path = [], sea_crossing = false, used_global_cap = false }
	var crossing_cost = second_network_crossing_cost(map_definition)
	if crossing_cost > 0:
		var target_island_id = _city_island_id(map_definition, target_city_id)
		if target_island_id != "":
			var owned_island_ids = _owned_island_ids(map_definition, player_cities)
			if not owned_island_ids.is_empty() and not owned_island_ids.has(target_island_id):
				return { cost = crossing_cost, path = [target_city_id], sea_crossing = true, used_global_cap = false }
	if uses_transit_cost(map_definition):
		var transit_result = ManhattanRules.unweighted_shortest_path(map_definition, player_cities, target_city_id, active_regions)
		if not bool(transit_result.valid):
			return { cost = INFINITY_COST, path = [], sea_crossing = false, used_global_cap = false }
		return {
			cost = int(transit_result.cost),
			path = transit_result.path,
			sea_crossing = false,
			used_global_cap = false,
			transit_spaces = int(transit_result.transit_spaces),
			hops = int(transit_result.hops)
		}

	var distances = {}
	var previous = {}
	var unvisited = []
	for city_id in map_definition.cities.keys():
		distances[city_id] = INFINITY_COST
		unvisited.append(city_id)
	for owned_city in player_cities:
		distances[owned_city] = 0

	while not unvisited.is_empty():
		var best_index = 0
		var best_distance = distances[unvisited[0]]
		for index in range(1, unvisited.size()):
			var candidate_distance = distances[unvisited[index]]
			if candidate_distance < best_distance:
				best_distance = candidate_distance
				best_index = index
		var current_city = unvisited[best_index]
		unvisited.remove_at(best_index)
		if best_distance >= INFINITY_COST:
			break
		if current_city == target_city_id:
			var resolved_path = _reconstruct_path(previous, target_city_id)
			var connection_cap = global_connection_cost_cap(map_definition)
			if apply_global_cap and connection_cap > 0 and best_distance > connection_cap:
				return { cost = connection_cap, path = [target_city_id], sea_crossing = false, used_global_cap = true }
			return { cost = best_distance, path = resolved_path, sea_crossing = false, used_global_cap = false }
		if pass_through_filter.is_valid() and not pass_through_filter.call(current_city):
			continue
		for edge in map_definition.adjacency.get(current_city, []):
			var neighbor_id = edge.target
			var neighbor_city = map_definition.cities.get(neighbor_id, null)
			if neighbor_city == null:
				continue
			if not active_regions.is_empty() and not active_regions.has(neighbor_city.region_id):
				continue
			var step_cost = int(edge.cost)
			if uses_district_cost(map_definition):
				step_cost = get_city_district_cost(map_definition, neighbor_id)
			var alternative = best_distance + step_cost
			if alternative < distances[neighbor_id]:
				distances[neighbor_id] = alternative
				previous[neighbor_id] = current_city
	var final_cost = distances.get(target_city_id, INFINITY_COST)
	var connection_cap = global_connection_cost_cap(map_definition)
	if apply_global_cap and connection_cap > 0 and final_cost > connection_cap:
		return { cost = connection_cap, path = [target_city_id], sea_crossing = false, used_global_cap = true }
	if final_cost >= INFINITY_COST:
		return { cost = INFINITY_COST, path = [], sea_crossing = false, used_global_cap = false }
	return { cost = final_cost, path = _reconstruct_path(previous, target_city_id), sea_crossing = false, used_global_cap = false }

static func _reconstruct_path(previous, target_city_id):
	var path = []
	var cursor = target_city_id
	while cursor != "":
		path.push_front(cursor)
		cursor = str(previous.get(cursor, ""))
	return path

static func _restricted_connection_cost(map_definition, game_state, target_city_id, existing_cities, network_starts, round_number):
	var active_regions = game_state.get("active_regions", [])
	var target_city = map_definition.cities.get(target_city_id, null)
	if typeof(target_city) != TYPE_DICTIONARY:
		return INFINITY_COST
	if not active_regions.is_empty() and not active_regions.has(target_city.region_id):
		return INFINITY_COST
	var max_networks = max_separate_networks(map_definition)
	var can_start_network = is_starting_city(map_definition, target_city_id) and network_starts.size() < max_networks and not network_starts.has(target_city_id)
	if int(round_number) <= 1:
		if not is_starting_city(map_definition, target_city_id) or not can_start_network:
			return INFINITY_COST
		return 0
	if can_start_network:
		return 0
	if existing_cities.is_empty():
		return INFINITY_COST
	var path_result = shortest_connection_path(map_definition, existing_cities, target_city_id, active_regions)
	return int(path_result.cost)

static func city_build_cost(map_definition, game_state, seat_index, target_city_id):
	if map_definition == null or game_state == null:
		return -1
	var occupants = game_state.city_occupancy.get(target_city_id, [])
	var step = int(game_state.step)
	if occupants.has(seat_index):
		return -1
	var blocked_cities = game_state.get("blocked_cities", {})
	if typeof(blocked_cities) == TYPE_DICTIONARY and blocked_cities.has(str(target_city_id)):
		return -1
	var slot_cost = get_next_open_slot_cost(map_definition, target_city_id, occupants.size(), step)
	if slot_cost < 0:
		return -1
	var player = game_state.players[seat_index]
	if is_international_flag_city(map_definition, target_city_id) and player.built_cities.is_empty():
		return -1
	var connection_cost = 0
	if restricted_starting_cities(map_definition):
		var network_starts = network_starts_for_player(player)
		connection_cost = _restricted_connection_cost(
			map_definition,
			game_state,
			target_city_id,
			player.built_cities,
			network_starts,
			int(game_state.get("round_number", 1))
		)
	else:
		var connection_result = shortest_connection_path(map_definition, player.built_cities, target_city_id, game_state.active_regions)
		connection_cost = int(connection_result.cost)
	if connection_cost >= INFINITY_COST:
		return -1
	return connection_cost + slot_cost

static func next_staged_city_cost(map_definition, game_state, seat_index, existing_cities, staged_cities, target_city_id):
	if map_definition == null or game_state == null or seat_index < 0:
		return -1
	var current_cart = calculate_staged_cart(map_definition, game_state, seat_index, existing_cities, staged_cities)
	if not bool(current_cart.valid):
		return -1
	var expanded_staged = staged_cities.duplicate()
	expanded_staged.append(target_city_id)
	var next_cart = calculate_staged_cart(map_definition, game_state, seat_index, existing_cities, expanded_staged)
	if not bool(next_cart.valid):
		return -1
	return max(0, int(next_cart.total_cost) - int(current_cart.total_cost))

static func calculate_staged_cart(map_definition, game_state, seat_index, existing_cities, staged_cities):
	if map_definition == null or game_state == null or seat_index < 0:
		return {
			valid = false,
			total_cost = 0,
			items = [],
			ordered_cities = []
		}
	var combined_cities = existing_cities.duplicate()
	var total_cost = 0
	var items = []
	var ordered_cities = []
	var valid = true
	var step = int(game_state.get("step", 1))
	var active_regions = game_state.get("active_regions", [])
	var occupancy = game_state.get("city_occupancy", {})
	var blocked_cities = game_state.get("blocked_cities", {})
	var pending_cities = []
	var slot_costs_by_city = {}
	for raw_city_id in staged_cities:
		var city_id = str(raw_city_id)
		var occupants = occupancy.get(city_id, [])
		if typeof(blocked_cities) == TYPE_DICTIONARY and blocked_cities.has(city_id):
			valid = false
			break
		if city_id == "" or not map_definition.cities.has(city_id) or occupants.has(seat_index) or combined_cities.has(city_id) or pending_cities.has(city_id):
			valid = false
			break
		var target_city = map_definition.cities[city_id]
		if not active_regions.is_empty() and not active_regions.has(target_city.region_id):
			valid = false
			break
		var slot_cost = get_next_open_slot_cost(map_definition, city_id, occupants.size(), step)
		if slot_cost < 0:
			valid = false
			break
		slot_costs_by_city[city_id] = slot_cost
		pending_cities.append(city_id)

	if not valid:
		return {
			valid = false,
			total_cost = 0,
			items = [],
			ordered_cities = []
		}

	var restricted = restricted_starting_cities(map_definition)
	var max_networks = max_separate_networks(map_definition)
	var round_number = int(game_state.get("round_number", 1))
	var players = game_state.get("players", [])
	var player = players[seat_index] if seat_index < players.size() else {}
	var network_starts = network_starts_for_player(player)
	var remaining_network_starts = max(0, max_networks - network_starts.size())
	var planned_network_starts = 0
	if restricted and round_number <= 1:
		if staged_cities.size() > remaining_network_starts:
			return {
				valid = false,
				total_cost = 0,
				items = [],
				ordered_cities = []
			}
		for pending_city_id in pending_cities:
			if not is_starting_city(map_definition, pending_city_id) or network_starts.has(pending_city_id):
				return {
					valid = false,
					total_cost = 0,
					items = [],
					ordered_cities = []
				}

	while not pending_cities.is_empty():
		var best_index = -1
		var best_connection_cost = INFINITY_COST
		var best_path = []
		var best_sea_crossing = false
		var best_is_network_start = false
		for candidate_index in range(pending_cities.size()):
			var candidate_city_id = pending_cities[candidate_index]
			var candidate_connection_cost = INFINITY_COST
			var candidate_path = []
			var candidate_sea_crossing = false
			var candidate_is_network_start = false
			if restricted:
				if round_number <= 1:
					candidate_connection_cost = 0
					candidate_path = [candidate_city_id]
					candidate_is_network_start = true
				else:
					var can_start_network = is_starting_city(map_definition, candidate_city_id) and remaining_network_starts > 0 and not network_starts.has(candidate_city_id)
					if can_start_network:
						candidate_connection_cost = 0
						candidate_path = [candidate_city_id]
						candidate_is_network_start = true
					elif combined_cities.is_empty():
						candidate_connection_cost = INFINITY_COST
					else:
						var path_result = shortest_connection_path(map_definition, combined_cities, candidate_city_id, active_regions)
						candidate_connection_cost = int(path_result.cost)
						candidate_path = path_result.path
						candidate_sea_crossing = bool(path_result.get("sea_crossing", false))
			elif combined_cities.is_empty():
				if not is_international_flag_city(map_definition, candidate_city_id):
					candidate_connection_cost = 0
					candidate_path = [candidate_city_id]
			else:
				var path_result = shortest_connection_path(map_definition, combined_cities, candidate_city_id, active_regions)
				candidate_connection_cost = int(path_result.cost)
				candidate_path = path_result.path
				candidate_sea_crossing = bool(path_result.get("sea_crossing", false))
			if candidate_connection_cost < best_connection_cost:
				best_connection_cost = candidate_connection_cost
				best_index = candidate_index
				best_path = candidate_path
				best_sea_crossing = candidate_sea_crossing
				best_is_network_start = candidate_is_network_start
		if best_index < 0 or best_connection_cost >= INFINITY_COST:
			valid = false
			break
		var chosen_city_id = pending_cities[best_index]
		pending_cities.remove_at(best_index)
		var slot_cost = int(slot_costs_by_city.get(chosen_city_id, -1))
		if slot_cost < 0:
			valid = false
			break
		var step_cost = best_connection_cost + slot_cost
		total_cost += step_cost
		combined_cities.append(chosen_city_id)
		ordered_cities.append(chosen_city_id)
		var network_number = 0
		if best_is_network_start:
			network_number = network_starts.size() + planned_network_starts + 1
			planned_network_starts += 1
			remaining_network_starts = max(0, remaining_network_starts - 1)
		items.append({
			city_id = chosen_city_id,
			cost = step_cost,
			connection_cost = best_connection_cost,
			slot_cost = slot_cost,
			connection_path = best_path,
			sea_crossing = best_sea_crossing,
			is_network_start = best_is_network_start,
			network_number = network_number
		})

	return {
		valid = valid,
		total_cost = total_cost,
		items = items,
		ordered_cities = ordered_cities
	}
