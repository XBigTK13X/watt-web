extends RefCounted

const INFINITY_COST = 999999

static func shortest_connection_cost(map_definition, player_cities, target_city_id, active_regions, pass_through_filter = Callable()):
	var result = shortest_connection_path(map_definition, player_cities, target_city_id, active_regions, pass_through_filter)
	return int(result.cost)

static func shortest_connection_path(map_definition, player_cities, target_city_id, active_regions, pass_through_filter = Callable()):
	if map_definition == null or not map_definition.cities.has(target_city_id):
		return { cost = INFINITY_COST, path = [] }
	var target_city = map_definition.cities[target_city_id]
	if not active_regions.is_empty() and not active_regions.has(target_city.region_id):
		return { cost = INFINITY_COST, path = [] }
	if player_cities.is_empty():
		return { cost = 0, path = [target_city_id] }
	if player_cities.has(target_city_id):
		return { cost = INFINITY_COST, path = [] }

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
			return { cost = best_distance, path = _reconstruct_path(previous, target_city_id) }
		if pass_through_filter.is_valid() and not pass_through_filter.call(current_city):
			continue
		for edge in map_definition.adjacency.get(current_city, []):
			var neighbor_id = edge.target
			var neighbor_city = map_definition.cities.get(neighbor_id, null)
			if neighbor_city == null:
				continue
			if not active_regions.is_empty() and not active_regions.has(neighbor_city.region_id):
				continue
			var alternative = best_distance + int(edge.cost)
			if alternative < distances[neighbor_id]:
				distances[neighbor_id] = alternative
				previous[neighbor_id] = current_city
	var final_cost = distances.get(target_city_id, INFINITY_COST)
	if final_cost >= INFINITY_COST:
		return { cost = INFINITY_COST, path = [] }
	return { cost = final_cost, path = _reconstruct_path(previous, target_city_id) }

static func _reconstruct_path(previous, target_city_id):
	var path = []
	var cursor = target_city_id
	while cursor != "":
		path.push_front(cursor)
		cursor = str(previous.get(cursor, ""))
	return path

static func city_build_cost(map_definition, game_state, seat_index, target_city_id):
	var occupants = game_state.city_occupancy.get(target_city_id, [])
	var step = int(game_state.step)
	if occupants.has(seat_index) or occupants.size() >= step:
		return -1
	var player = game_state.players[seat_index]
	var connection_cost = shortest_connection_cost(map_definition, player.built_cities, target_city_id, game_state.active_regions)
	if connection_cost >= INFINITY_COST:
		return -1
	var slot_cost = 10 + occupants.size() * 5
	return connection_cost + slot_cost

static func next_staged_city_cost(map_definition, game_state, seat_index, existing_cities, staged_cities, target_city_id):
	if map_definition == null or game_state == null or seat_index < 0:
		return -1
	var occupants = game_state.get("city_occupancy", {}).get(target_city_id, [])
	var step = int(game_state.get("step", 1))
	if occupants.has(seat_index) or existing_cities.has(target_city_id) or staged_cities.has(target_city_id) or occupants.size() >= step:
		return -1
	if staged_cities.is_empty():
		var active_regions = game_state.get("active_regions", [])
		var connection_cost = shortest_connection_cost(map_definition, existing_cities, target_city_id, active_regions)
		if connection_cost >= INFINITY_COST:
			return -1
		var slot_cost = 10 + occupants.size() * 5
		return connection_cost + slot_cost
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
	var pending_cities = []
	for raw_city_id in staged_cities:
		var city_id = str(raw_city_id)
		var occupants = occupancy.get(city_id, [])
		if city_id == "" or not map_definition.cities.has(city_id) or occupants.has(seat_index) or combined_cities.has(city_id) or pending_cities.has(city_id) or occupants.size() >= step:
			valid = false
			break
		var target_city = map_definition.cities[city_id]
		if not active_regions.is_empty() and not active_regions.has(target_city.region_id):
			valid = false
			break
		pending_cities.append(city_id)

	if not valid:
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
		if combined_cities.is_empty():
			best_index = 0
			best_connection_cost = 0
			best_path = [pending_cities[0]]
		else:
			for candidate_index in range(pending_cities.size()):
				var candidate_city_id = pending_cities[candidate_index]
				var path_result = shortest_connection_path(map_definition, combined_cities, candidate_city_id, active_regions)
				var candidate_cost = int(path_result.cost)
				if candidate_cost < best_connection_cost:
					best_connection_cost = candidate_cost
					best_index = candidate_index
					best_path = path_result.path
		if best_index < 0 or best_connection_cost >= INFINITY_COST:
			valid = false
			break
		var chosen_city_id = pending_cities[best_index]
		pending_cities.remove_at(best_index)
		var occupants = occupancy.get(chosen_city_id, [])
		var slot_cost = 10 + occupants.size() * 5
		var step_cost = best_connection_cost + slot_cost
		total_cost += step_cost
		combined_cities.append(chosen_city_id)
		ordered_cities.append(chosen_city_id)
		items.append({
			city_id = chosen_city_id,
			cost = step_cost,
			connection_cost = best_connection_cost,
			slot_cost = slot_cost,
			connection_path = best_path
		})

	return {
		valid = valid,
		total_cost = total_cost,
		items = items,
		ordered_cities = ordered_cities
	}
