extends RefCounted

const NEUTRAL_OCCUPANT = -1
const TRUST_OCCUPANT = -2
const PREBLOCK_QUOTA = {
	10: 3,
	15: 3,
	20: 2,
	25: 2,
	30: 2,
	35: 2
}
const PREBLOCK_COSTS = [10, 15, 20, 25, 30, 35]
const TRUST_SETUP_COSTS = [10, 15, 20, 25, 30, 35]
const TRANSIT_SPACE_COST = 5

static func map_overrides(map_definition):
	if map_definition == null:
		return {}
	var overrides = map_definition.rule_overrides
	if typeof(overrides) == TYPE_DICTIONARY:
		return overrides
	return {}

static func map_definition_for_state(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return null
	if VW == null or VW.Database == null:
		return null
	return VW.Database.get_map(str(state.get("map_id", "")))

static func overrides_for_state(state):
	return map_overrides(map_definition_for_state(state))

static func is_manhattan_map(map_definition):
	if map_definition == null:
		return false
	return str(map_definition.id).strip_edges().to_lower() == "manhattan"

static func permanent_step_one_enabled(map_definition):
	return bool(map_overrides(map_definition).get("permanent_step_one", false))

static func permanent_step_one(state):
	return bool(overrides_for_state(state).get("permanent_step_one", false))

static func preblock_enabled(map_definition):
	return bool(map_overrides(map_definition).get("manhattan_preblock_spaces", false))

static func preblock_enabled_for_state(state):
	return bool(overrides_for_state(state).get("manhattan_preblock_spaces", false))

static func discounted_bonus_buy_enabled(map_definition):
	return bool(map_overrides(map_definition).get("discounted_plant_grants_bonus_buy", false))

static func discounted_bonus_buy_for_state(state):
	return bool(overrides_for_state(state).get("discounted_plant_grants_bonus_buy", false))

static func transit_mode_enabled(map_definition):
	return str(map_overrides(map_definition).get("connection_cost_mode", "")).strip_edges().to_lower() == "manhattan_transit"

static func three_stage_deck_enabled(map_definition):
	return str(map_overrides(map_definition).get("deck_lifecycle_mode", "")).strip_edges().to_lower() == "manhattan_three_stage"

static func three_stage_deck_for_state(state):
	return str(overrides_for_state(state).get("deck_lifecycle_mode", "")).strip_edges().to_lower() == "manhattan_three_stage"

static func deck_mode_enabled(map_definition):
	return str(map_overrides(map_definition).get("deck_mode", "")).strip_edges().to_lower() == "manhattan_recharged"

static func ensure_state_fields(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	if not state.has("blocked_cities") or typeof(state.get("blocked_cities")) != TYPE_DICTIONARY:
		state["blocked_cities"] = {}
	if not state.has("plant_discard_pile") or typeof(state.get("plant_discard_pile")) != TYPE_ARRAY:
		state["plant_discard_pile"] = []
	if not state.has("deck_depletion_count"):
		state["deck_depletion_count"] = 0
	if not state.has("all_market_buyable_next_round"):
		state["all_market_buyable_next_round"] = false
	if not state.has("all_market_buyable"):
		state["all_market_buyable"] = false

static func city_building_cost(map_definition, city_id):
	if map_definition == null:
		return 0
	var city_definition = map_definition.cities.get(str(city_id), null)
	if typeof(city_definition) != TYPE_DICTIONARY:
		return 0
	var slot_costs = city_definition.get("slot_costs", [])
	if slot_costs is Array and not slot_costs.is_empty():
		return int(slot_costs[0])
	var district_cost = int(city_definition.get("district_cost", 0))
	if district_cost > 0:
		return district_cost
	return 10

static func quota_remaining(cost_value):
	return int(PREBLOCK_QUOTA.get(int(cost_value), 0))

static func neutral_color_count(seat_count):
	var normalized_seats = int(seat_count)
	if normalized_seats >= 2 and normalized_seats <= 3:
		return 2
	if normalized_seats == 4:
		return 1
	return 0

static func expected_neutral_block_count(seat_count):
	return neutral_color_count(seat_count) * 14

static func neutral_color_keys(seat_count):
	var color_count = neutral_color_count(seat_count)
	var color_keys = []
	if color_count >= 1:
		color_keys.append("neutral_1")
	if color_count >= 2:
		color_keys.append("neutral_2")
	return color_keys

static func validate_color_group(map_definition, city_ids):
	if map_definition == null:
		return { valid = false, error = "Missing map definition", counts = {} }
	if typeof(city_ids) != TYPE_ARRAY:
		return { valid = false, error = "Blocked space group must be an array", counts = {} }
	var seen = {}
	var counts = {}
	for raw_city_id in city_ids:
		var city_id = str(raw_city_id)
		if city_id == "":
			return { valid = false, error = "Blocked space id is empty", counts = counts }
		if seen.has(city_id):
			return { valid = false, error = "Duplicate blocked space " + city_id, counts = counts }
		if not map_definition.cities.has(city_id):
			return { valid = false, error = "Unknown blocked space " + city_id, counts = counts }
		seen[city_id] = true
		var cost_value = city_building_cost(map_definition, city_id)
		if not PREBLOCK_QUOTA.has(cost_value):
			return { valid = false, error = "Cost " + str(cost_value) + " cannot be blocked", counts = counts }
		counts[cost_value] = int(counts.get(cost_value, 0)) + 1
	if city_ids.size() != 14:
		return { valid = false, error = "Each blocking color needs exactly 14 spaces (got " + str(city_ids.size()) + ")", counts = counts }
	for cost_key in PREBLOCK_COSTS:
		var expected_count = int(PREBLOCK_QUOTA[cost_key])
		var actual_count = int(counts.get(cost_key, 0))
		if actual_count != expected_count:
			return {
				valid = false,
				error = "Cost " + str(cost_key) + "E needs " + str(expected_count) + " blocked spaces (got " + str(actual_count) + ")",
				counts = counts
			}
	return { valid = true, error = "", counts = counts }

static func _partition_flat_blocked_list(map_definition, flat_city_ids, color_keys):
	var groups = {}
	if color_keys.size() == 1:
		groups[color_keys[0]] = flat_city_ids.duplicate()
		return { groups = groups, error = "" }
	var half_size = int(flat_city_ids.size() / 2)
	var first_half = flat_city_ids.slice(0, half_size)
	var second_half = flat_city_ids.slice(half_size, flat_city_ids.size())
	var first_validation = validate_color_group(map_definition, first_half)
	var second_validation = validate_color_group(map_definition, second_half)
	if bool(first_validation.valid) and bool(second_validation.valid):
		groups[color_keys[0]] = first_half
		groups[color_keys[1]] = second_half
		return { groups = groups, error = "" }
	var grouped_by_cost = {}
	for raw_city_id in flat_city_ids:
		var city_id = str(raw_city_id)
		var cost_value = city_building_cost(map_definition, city_id)
		if not grouped_by_cost.has(cost_value):
			grouped_by_cost[cost_value] = []
		grouped_by_cost[cost_value].append(city_id)
	var first_group = []
	var second_group = []
	for cost_key in PREBLOCK_COSTS:
		var cost_candidates = grouped_by_cost.get(cost_key, [])
		var expected_count = int(PREBLOCK_QUOTA[cost_key])
		if cost_candidates.size() != expected_count * 2:
			return { groups = {}, error = "Blocked spaces need " + str(expected_count * 2) + " spaces at " + str(cost_key) + "E (got " + str(cost_candidates.size()) + ")" }
		for candidate_index in range(cost_candidates.size()):
			if candidate_index % 2 == 0:
				first_group.append(cost_candidates[candidate_index])
			else:
				second_group.append(cost_candidates[candidate_index])
	groups[color_keys[0]] = first_group
	groups[color_keys[1]] = second_group
	return { groups = groups, error = "" }

static func _normalize_block_input(map_definition, seat_count, blocked_input, trust_blocks = false):
	var color_keys = neutral_color_keys(seat_count)
	if trust_blocks:
		color_keys = ["trust"]
	var normalized_groups = {}
	if blocked_input == null:
		return { valid = false, error = "No blocked spaces configured", groups = {} }
	if typeof(blocked_input) == TYPE_DICTIONARY:
		var provided_keys = blocked_input.keys()
		var values_are_arrays = true
		for raw_key in provided_keys:
			if typeof(blocked_input[raw_key]) != TYPE_ARRAY:
				values_are_arrays = false
				break
		if not values_are_arrays:
			for raw_key in provided_keys:
				var mapped_city_id = str(raw_key)
				var mapped_color = str(blocked_input[raw_key])
				if mapped_city_id == "":
					continue
				if mapped_color == "" and not color_keys.is_empty():
					mapped_color = str(color_keys[0])
				if not normalized_groups.has(mapped_color):
					normalized_groups[mapped_color] = []
				normalized_groups[mapped_color].append(mapped_city_id)
		else:
			if provided_keys.size() != color_keys.size():
				return { valid = false, error = "Expected " + str(color_keys.size()) + " blocking color group(s)", groups = {} }
			for raw_key in provided_keys:
				var city_ids = blocked_input[raw_key]
				var resolved_key = str(raw_key)
				if not color_keys.has(resolved_key):
					resolved_key = color_keys[normalized_groups.size()] if normalized_groups.size() < color_keys.size() else resolved_key
				if normalized_groups.has(resolved_key):
					return { valid = false, error = "Duplicate blocking color key", groups = {} }
				normalized_groups[resolved_key] = city_ids.duplicate()
	elif typeof(blocked_input) == TYPE_ARRAY:
		var flat_ids = []
		var array_groups = []
		var dictionary_entries = false
		for entry in blocked_input:
			if typeof(entry) == TYPE_ARRAY:
				array_groups.append(entry.duplicate())
			elif typeof(entry) == TYPE_DICTIONARY:
				dictionary_entries = true
				var entry_city = str(entry.get("city_id", entry.get("id", "")))
				var entry_color = str(entry.get("block_color", entry.get("color", "")))
				if entry_city != "":
					if not normalized_groups.has(entry_color):
						normalized_groups[entry_color] = []
					normalized_groups[entry_color].append(entry_city)
			else:
				var city_text = str(entry)
				if city_text != "":
					flat_ids.append(city_text)
		if dictionary_entries:
			if normalized_groups.size() != color_keys.size():
				return { valid = false, error = "Expected " + str(color_keys.size()) + " blocking color group(s)", groups = {} }
		elif not array_groups.is_empty():
			if array_groups.size() != color_keys.size():
				return { valid = false, error = "Expected " + str(color_keys.size()) + " blocking color group(s)", groups = {} }
			for group_index in range(color_keys.size()):
				normalized_groups[color_keys[group_index]] = array_groups[group_index]
		else:
			if trust_blocks:
				if flat_ids.size() != 6:
					return { valid = false, error = "Trust setup needs 6 blocked spaces (got " + str(flat_ids.size()) + ")", groups = {} }
				normalized_groups[color_keys[0]] = flat_ids
			else:
				if flat_ids.size() != expected_neutral_block_count(seat_count):
					return { valid = false, error = "Expected " + str(expected_neutral_block_count(seat_count)) + " blocked spaces (got " + str(flat_ids.size()) + ")", groups = {} }
				var partition = _partition_flat_blocked_list(map_definition, flat_ids, color_keys)
				if str(partition.error) != "":
					return { valid = false, error = str(partition.error), groups = {} }
				normalized_groups = partition.groups
	else:
		return { valid = false, error = "Unsupported blocked spaces format", groups = {} }
	if trust_blocks:
		return _validate_trust_setup_spaces(map_definition, normalized_groups.get("trust", []))
	for color_key in color_keys:
		if not normalized_groups.has(color_key):
			return { valid = false, error = "Missing blocking color " + str(color_key), groups = {} }
		var validation = validate_color_group(map_definition, normalized_groups.get(color_key, []))
		if not bool(validation.valid):
			return { valid = false, error = str(validation.error), groups = {} }
	var seen_all = {}
	for color_key in color_keys:
		for raw_city_id in normalized_groups[color_key]:
			var city_id = str(raw_city_id)
			if seen_all.has(city_id):
				return { valid = false, error = "Blocked space " + city_id + " assigned to multiple colors", groups = {} }
			seen_all[city_id] = true
	return { valid = true, error = "", groups = normalized_groups }

static func _validate_trust_setup_spaces(map_definition, city_ids):
	if city_ids.size() != TRUST_SETUP_COSTS.size():
		return { valid = false, error = "Trust setup needs 6 spaces", groups = {} }
	var seen = {}
	for index in range(city_ids.size()):
		var city_id = str(city_ids[index])
		if seen.has(city_id):
			return { valid = false, error = "Duplicate Trust setup space " + city_id, groups = {} }
		if not map_definition.cities.has(city_id):
			return { valid = false, error = "Unknown Trust setup space " + city_id, groups = {} }
		seen[city_id] = true
		var expected_cost = int(TRUST_SETUP_COSTS[index])
		var actual_cost = city_building_cost(map_definition, city_id)
		if actual_cost != expected_cost:
			return { valid = false, error = "Trust setup space " + str(index + 1) + " needs cost " + str(expected_cost) + "E (got " + str(actual_cost) + "E)", groups = {} }
	return { valid = true, error = "", groups = { trust = city_ids.duplicate() } }

static func validate_blocked_spaces(map_definition, seat_count, blocked_input):
	if map_definition == null:
		return { valid = false, error = "Missing map definition", groups = {} }
	if neutral_color_count(seat_count) == 0:
		return { valid = true, error = "", groups = {} }
	return _normalize_block_input(map_definition, seat_count, blocked_input, false)

static func validate_trust_blocked_spaces(map_definition, trust_input):
	if map_definition == null:
		return { valid = false, error = "Missing map definition", groups = {} }
	return _normalize_block_input(map_definition, 2, trust_input, true)

static func auto_select_blocked_space_groups(map_definition, seat_count):
	var color_keys = neutral_color_keys(seat_count)
	var groups = {}
	var used = {}
	if map_definition == null:
		return groups
	var sorted_city_ids = []
	for raw_city_id in map_definition.cities.keys():
		sorted_city_ids.append(str(raw_city_id))
	sorted_city_ids.sort()
	for color_key in color_keys:
		var group = []
		for cost_key in PREBLOCK_COSTS:
			var required_count = int(PREBLOCK_QUOTA[cost_key])
			var selected_count = 0
			for candidate_city_id in sorted_city_ids:
				if selected_count >= required_count:
					break
				if used.has(candidate_city_id):
					continue
				if city_building_cost(map_definition, candidate_city_id) != int(cost_key):
					continue
				group.append(candidate_city_id)
				used[candidate_city_id] = true
				selected_count += 1
		groups[color_key] = group
	return groups

static func auto_select_trust_setup_spaces(map_definition, state):
	var selected = []
	if map_definition == null:
		return selected
	var occupied = state.get("city_occupancy", {}) if state != null and typeof(state) == TYPE_DICTIONARY else {}
	var sorted_city_ids = []
	for raw_city_id in map_definition.cities.keys():
		sorted_city_ids.append(str(raw_city_id))
	sorted_city_ids.sort()
	for required_cost in TRUST_SETUP_COSTS:
		var chosen_city_id = ""
		for candidate_city_id in sorted_city_ids:
			if selected.has(candidate_city_id):
				continue
			var candidate_occupants = occupied.get(candidate_city_id, [])
			if typeof(candidate_occupants) == TYPE_ARRAY and not candidate_occupants.is_empty():
				continue
			if city_building_cost(map_definition, candidate_city_id) != int(required_cost):
				continue
			chosen_city_id = candidate_city_id
			break
		if chosen_city_id != "":
			selected.append(chosen_city_id)
	return selected

static func _reserve_blocked_city(state, map_definition, city_id, block_color, block_group, occupant):
	var occupancy = state.get("city_occupancy", {})
	var occupants = occupancy.get(city_id, [])
	if typeof(occupants) != TYPE_ARRAY:
		occupants = []
	if occupants.is_empty():
		occupants.append(int(occupant))
	occupancy[city_id] = occupants
	state["city_occupancy"] = occupancy
	var blocked_cities = state.get("blocked_cities", {})
	if typeof(blocked_cities) != TYPE_DICTIONARY:
		blocked_cities = {}
	var city_cost = city_building_cost(map_definition, city_id)
	blocked_cities[city_id] = {
		block_color = str(block_color),
		block_group = str(block_group),
		block_cost = city_cost,
		is_neutral = str(block_group) == "neutral",
		city_name = str(map_definition.cities[city_id].name) if map_definition != null and map_definition.cities.has(city_id) else str(city_id).capitalize()
	}
	state["blocked_cities"] = blocked_cities
	return city_cost

static func _log_system(state, engine, summary_text, detail_text, action_type, visual_targets = {}):
	var resolved_engine = engine if engine != null else load("res://script/instance/rules/game_engine.gd")
	resolved_engine.record_history(state, -1, summary_text, detail_text, action_type, visual_targets)

static func apply_preblock_spaces(state, map_definition, seat_count, blocked_input = null, engine = null):
	ensure_state_fields(state)
	if map_definition == null or not preblock_enabled(map_definition):
		return { applied = false, count = 0, error = "Pre-blocking not enabled" }
	if neutral_color_count(seat_count) == 0:
		return { applied = false, count = 0, error = "" }
	var raw_groups = blocked_input
	if raw_groups == null:
		raw_groups = auto_select_blocked_space_groups(map_definition, seat_count)
	var validation = validate_blocked_spaces(map_definition, seat_count, raw_groups)
	if not bool(validation.valid):
		raw_groups = auto_select_blocked_space_groups(map_definition, seat_count)
		validation = validate_blocked_spaces(map_definition, seat_count, raw_groups)
		if not bool(validation.valid):
			return { applied = false, count = 0, error = str(validation.error) }
	var applied_count = 0
	var color_count = neutral_color_count(seat_count)
	for color_key in validation.groups.keys():
		for raw_city_id in validation.groups[color_key]:
			var city_id = str(raw_city_id)
			var existing_occupants = state.get("city_occupancy", {}).get(city_id, [])
			if typeof(existing_occupants) == TYPE_ARRAY and not existing_occupants.is_empty():
				continue
			_reserve_blocked_city(state, map_definition, city_id, color_key, "neutral", NEUTRAL_OCCUPANT)
			applied_count += 1
	var summary_text = "[Manhattan] Blocked " + str(applied_count) + " spaces with " + str(color_count) + " neutral color(s) using quota 3x10E, 3x15E, 2x20E, 2x25E, 2x30E, 2x35E"
	var detail_text = "Manhattan pre-game space blocking: " + str(color_count) + " unchosen color(s) x 14 neutral houses; blocked spaces remain empty for building but may be transited for 5 Elektro"
	_log_system(state, engine, summary_text, detail_text, "map_setup", { city_id = "" })
	state["manhattan_neutral_block_count"] = applied_count
	return { applied = applied_count > 0, count = applied_count, error = "" }

static func apply_trust_setup_blocks(state, map_definition, trust_input = null, engine = null):
	ensure_state_fields(state)
	if not preblock_enabled(map_definition):
		return { applied = false, count = 0, error = "" }
	var trust_state = state.get("trust", {})
	if typeof(trust_state) != TYPE_DICTIONARY:
		return { applied = false, count = 0, error = "Missing trust state" }
	var chosen_spaces = []
	var validation = { valid = false, error = "" }
	if trust_input != null:
		validation = validate_trust_blocked_spaces(map_definition, trust_input)
		if bool(validation.valid):
			chosen_spaces = validation.groups.get("trust", []).duplicate()
	if chosen_spaces.is_empty():
		chosen_spaces = auto_select_trust_setup_spaces(map_definition, state)
	if chosen_spaces.size() != TRUST_SETUP_COSTS.size():
		return { applied = false, count = 0, error = "Unable to select 6 Trust setup spaces" }
	var placed_count = 0
	var placed_names = []
	for city_id in chosen_spaces:
		var existing_occupants = state.get("city_occupancy", {}).get(city_id, [])
		if typeof(existing_occupants) == TYPE_ARRAY and not existing_occupants.is_empty():
			continue
		var cost_value = _reserve_blocked_city(state, map_definition, city_id, "trust", "trust", TRUST_OCCUPANT)
		placed_count += 1
		var city_name = str(map_definition.cities[city_id].name) if map_definition.cities.has(city_id) else str(city_id).capitalize()
		placed_names.append(city_name + " (" + str(cost_value) + "E)")
		var trust_built = trust_state.get("built_cities", [])
		if not trust_built.has(city_id):
			trust_built.append(city_id)
		trust_state["built_cities"] = trust_built
	trust_state["supply_houses"] = max(0, int(trust_state.get("supply_houses", 16)) - placed_count)
	trust_state["setup_blocked_count"] = placed_count
	state["trust"] = trust_state
	if placed_count > 0:
		var summary_text = "[Manhattan - Trust] Placed " + str(placed_count) + " setup houses after neutral blocks (10 / 15+20 / 25+30 / 35); " + str(int(trust_state.supply_houses)) + " houses remain in supply"
		var detail_text = "Trust setup blocks: " + ", ".join(placed_names) + "; alternating sequence: starting player 10E, other player 15E and 20E, starting player 25E and 30E, other player 35E"
		_log_system(state, engine, summary_text, detail_text, "trust_setup")
	return { applied = placed_count > 0, count = placed_count, error = "" }

static func transit_count_for_path(path_city_ids):
	if typeof(path_city_ids) != TYPE_ARRAY or path_city_ids.size() <= 2:
		return 0
	return path_city_ids.size() - 2

static func transit_cost_for_path(path_city_ids):
	return transit_count_for_path(path_city_ids) * TRANSIT_SPACE_COST

static func transit_build_log_text(transit_spaces, building_cost, total_cost):
	var normalized_spaces = max(0, int(transit_spaces))
	var transit_cost = normalized_spaces * TRANSIT_SPACE_COST
	return "[Manhattan] Transit through " + str(normalized_spaces) + " space(s) (" + str(transit_cost) + "E) + building cost " + str(int(building_cost)) + "E = total " + str(int(total_cost)) + "E"

static func transit_preview_text(transit_spaces, building_cost, total_cost):
	var normalized_spaces = max(0, int(transit_spaces))
	var transit_cost = normalized_spaces * TRANSIT_SPACE_COST
	return "Transit " + str(normalized_spaces) + " space(s) (" + str(transit_cost) + "E) + building " + str(int(building_cost)) + "E = " + str(int(total_cost)) + "E"

static func unweighted_shortest_path(map_definition, player_cities, target_city_id, active_regions = []):
	if map_definition == null or not map_definition.cities.has(str(target_city_id)):
		return { valid = false, cost = 999999, path = [], hops = 0, transit_spaces = 0 }
	var target = str(target_city_id)
	if typeof(player_cities) != TYPE_ARRAY or player_cities.is_empty():
		return { valid = true, cost = 0, path = [target], hops = 0, transit_spaces = 0 }
	if player_cities.has(target):
		return { valid = false, cost = 999999, path = [], hops = 0, transit_spaces = 0 }
	var active_lookup = {}
	if typeof(active_regions) == TYPE_ARRAY:
		for raw_region_id in active_regions:
			active_lookup[str(raw_region_id)] = true
	var target_city = map_definition.cities.get(target, null)
	if target_city != null and not active_lookup.is_empty() and not active_lookup.has(str(target_city.region_id)):
		return { valid = false, cost = 999999, path = [], hops = 0, transit_spaces = 0 }
	var previous = {}
	var visited = {}
	var queue = []
	var sorted_sources = []
	for raw_source in player_cities:
		var source_city_id = str(raw_source)
		if map_definition.cities.has(source_city_id) and not sorted_sources.has(source_city_id):
			sorted_sources.append(source_city_id)
	sorted_sources.sort()
	for source_city_id in sorted_sources:
		visited[source_city_id] = true
		previous[source_city_id] = ""
		queue.append(source_city_id)
	var target_reached = false
	while not queue.is_empty():
		var current_city_id = str(queue.pop_front())
		if current_city_id == target:
			target_reached = true
			break
		var neighbor_ids = []
		for edge in map_definition.adjacency.get(current_city_id, []):
			var neighbor_id = str(edge.target)
			if visited.has(neighbor_id):
				continue
			var neighbor_city = map_definition.cities.get(neighbor_id, null)
			if neighbor_city == null:
				continue
			if not active_lookup.is_empty() and not active_lookup.has(str(neighbor_city.region_id)):
				continue
			neighbor_ids.append(neighbor_id)
		neighbor_ids.sort()
		for neighbor_id in neighbor_ids:
			if visited.has(neighbor_id):
				continue
			visited[neighbor_id] = true
			previous[neighbor_id] = current_city_id
			queue.append(neighbor_id)
	if not target_reached:
		return { valid = false, cost = 999999, path = [], hops = 0, transit_spaces = 0 }
	var path = []
	var cursor = target
	while cursor != "":
		path.push_front(cursor)
		cursor = str(previous.get(cursor, ""))
	var hops = max(0, path.size() - 1)
	var transit_spaces = max(0, path.size() - 2)
	return {
		valid = true,
		cost = transit_spaces * TRANSIT_SPACE_COST,
		path = path,
		hops = hops,
		transit_spaces = transit_spaces
	}

static func setup_manhattan_deck(deck, seat_count):
	var plug_cards = []
	var socket_cards = []
	var removed_step_three = false
	if deck != null:
		for deck_card in deck.cards:
			if bool(deck_card.is_step_three):
				removed_step_three = true
				continue
			var plant_number = int(deck_card.number)
			if plant_number >= 3 and plant_number <= 15:
				plug_cards.append(plant_number)
			elif plant_number >= 16 and plant_number <= 50:
				socket_cards.append(plant_number)
	var removed_plants = []
	if int(seat_count) <= 3:
		for removed_plant in [20, 22, 37]:
			if socket_cards.has(int(removed_plant)):
				socket_cards.erase(int(removed_plant))
			removed_plants.append(int(removed_plant))
	plug_cards.sort()
	socket_cards.sort()
	plug_cards.shuffle()
	var removed_plug_cards = []
	for _remove_index in range(4):
		if not plug_cards.is_empty():
			removed_plug_cards.append(int(plug_cards.pop_back()))
	socket_cards.shuffle()
	var draw_stack = []
	draw_stack.append_array(plug_cards)
	draw_stack.append_array(socket_cards)
	var opening_plants = []
	for _deal_index in range(8):
		if not draw_stack.is_empty():
			opening_plants.append(int(draw_stack.pop_front()))
	opening_plants.sort()
	var actual = []
	var futures = []
	for opening_index in range(opening_plants.size()):
		if opening_index < 4:
			actual.append(int(opening_plants[opening_index]))
		else:
			futures.append(int(opening_plants[opening_index]))
	return {
		actual = actual,
		futures = futures,
		draw_pile = draw_stack,
		reserve_plants = [],
		removed_step_three = removed_step_three,
		removed_plants = removed_plants,
		removed_plug_cards = removed_plug_cards
	}

static func deck_stage_number(state):
	var depletion_count = int(state.get("deck_depletion_count", 0)) if state != null and typeof(state) == TYPE_DICTIONARY else 0
	return clamp(depletion_count + 1, 1, 3)

static func deck_stage_label(state):
	return "Stage " + str(deck_stage_number(state))

static func deck_discard_count(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var discard_pile = state.get("plant_discard_pile", [])
	if typeof(discard_pile) != TYPE_ARRAY:
		return 0
	return discard_pile.size()

static func resolve_depletion_if_needed(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if not three_stage_deck_for_state(state):
		return false
	ensure_state_fields(state)
	if typeof(state.get("draw_pile", [])) != TYPE_ARRAY:
		state["draw_pile"] = []
	if not state.draw_pile.is_empty():
		return false
	var depletion_count = int(state.get("deck_depletion_count", 0))
	if depletion_count == 0:
		var discard_pile = state.get("plant_discard_pile", [])
		if typeof(discard_pile) != TYPE_ARRAY or discard_pile.is_empty():
			return false
		var new_stack = []
		for discard_plant in discard_pile:
			var numeric_plant = int(discard_plant)
			if numeric_plant > 0:
				new_stack.append(numeric_plant)
		new_stack.shuffle()
		state["draw_pile"] = new_stack
		state["plant_discard_pile"] = []
		state["deck_depletion_count"] = 1
		var first_summary = "[Manhattan] Deck depleted (1st time): reshuffled discard pile into new stack; Phase 5 now tucks 1 largest plant"
		var first_detail = "The power plant stack ran out; the " + str(new_stack.size()) + " discarded plants were shuffled into a new stack and future Phase 5 cycles tuck the 1 largest Future plant below the stack"
		_log_system(state, engine, first_summary, first_detail, "manhattan_deck_depletion")
		return true
	if depletion_count == 1:
		state["deck_depletion_count"] = 2
		state["all_market_buyable_next_round"] = true
		var second_summary = "[Manhattan] Deck depleted (2nd time): all market plants become buyable next round; Phase 5 now removes smallest plant"
		var second_detail = "The power plant stack ran out a second time; starting next round every plant in the market is buyable and Phase 5 removes the smallest market plant out of play"
		_log_system(state, engine, second_summary, second_detail, "manhattan_deck_depletion")
		return true
	return false

static func begin_phase_two(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if not three_stage_deck_for_state(state):
		return false
	ensure_state_fields(state)
	var changed = false
	if bool(state.get("all_market_buyable_next_round", false)):
		var combined = []
		for raw_plant in state.get("actual_market", []):
			var actual_plant = int(raw_plant)
			if actual_plant > 0:
				combined.append(actual_plant)
		for raw_plant in state.get("futures_market", []):
			var future_plant = int(raw_plant)
			if future_plant > 0:
				combined.append(future_plant)
		combined.sort()
		state["actual_market"] = combined
		state["futures_market"] = []
		state["all_market_buyable_next_round"] = false
		state["all_market_buyable"] = true
		changed = true
		var summary_text = "[Manhattan] Entire power plant market now buyable (no Future Market restriction)"
		var detail_text = "Second deck depletion took effect at the start of this round: all " + str(combined.size()) + " market plants were moved into the buyable market"
		_log_system(state, engine, summary_text, detail_text, "manhattan_market_buyable", { plant_number = combined[0] if not combined.is_empty() else 0 })
	elif bool(state.get("all_market_buyable", false)):
		var actual_market = []
		for raw_plant in state.get("actual_market", []):
			var actual_plant = int(raw_plant)
			if actual_plant > 0:
				actual_market.append(actual_plant)
		for raw_plant in state.get("futures_market", []):
			var future_plant = int(raw_plant)
			if future_plant > 0:
				actual_market.append(future_plant)
		actual_market.sort()
		state["actual_market"] = actual_market
		state["futures_market"] = []
	return changed

static func cycle_phase_five_market(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if not three_stage_deck_for_state(state):
		return false
	ensure_state_fields(state)
	if typeof(state.get("draw_pile", [])) != TYPE_ARRAY:
		state["draw_pile"] = []
	var depletion_count = int(state.get("deck_depletion_count", 0))
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	if depletion_count == 0:
		var futures_market = []
		for raw_plant in state.get("futures_market", []):
			var future_plant = int(raw_plant)
			if future_plant > 0:
				futures_market.append(future_plant)
		futures_market.sort()
		var moved_plants = []
		while moved_plants.size() < 2 and not futures_market.is_empty():
			moved_plants.append(int(futures_market.pop_back()))
		state["futures_market"] = futures_market
		var discard_pile = state.get("plant_discard_pile", [])
		if typeof(discard_pile) != TYPE_ARRAY:
			discard_pile = []
		for moved_plant in moved_plants:
			discard_pile.append(int(moved_plant))
		state["plant_discard_pile"] = discard_pile
		var stage_one_summary = "[Manhattan] Stage 1 cycle: moved 2 largest Future plants to discard pile"
		var moved_labels = []
		for moved_plant in moved_plants:
			moved_labels.append("#" + str(int(moved_plant)))
		var stage_one_detail = "Discarded Future plants " + (", ".join(moved_labels) if not moved_labels.is_empty() else "none") + "; discard pile now holds " + str(discard_pile.size()) + " plant(s)"
		_log_system(state, engine, stage_one_summary, stage_one_detail, "market_cycle", { plant_number = moved_plants[0] if not moved_plants.is_empty() else 0 })
		for _draw_index in range(2):
			if state.draw_pile.is_empty() and int(state.get("deck_depletion_count", 0)) < 2:
				resolve_depletion_if_needed(state, engine)
			if state.draw_pile.is_empty():
				break
			plant_market.draw_replacement(state, 0, engine)
		plant_market.sort_market(state, engine)
		return true
	if depletion_count == 1:
		var futures_market = []
		for raw_plant in state.get("futures_market", []):
			var future_plant = int(raw_plant)
			if future_plant > 0:
				futures_market.append(future_plant)
		futures_market.sort()
		var tucked_plant = -1
		if not futures_market.is_empty():
			tucked_plant = int(futures_market.pop_back())
		state["futures_market"] = futures_market
		if tucked_plant > 0:
			var draw_pile = state.get("draw_pile", [])
			draw_pile.append(tucked_plant)
			state["draw_pile"] = draw_pile
		var stage_two_summary = "[Manhattan] Stage 2 cycle: tucked 1 largest Future plant below draw pile"
		var stage_two_detail = "Placed Plant #" + str(tucked_plant) + " beneath the power plant stack; draw pile depth " + str(state.draw_pile.size())
		_log_system(state, engine, stage_two_summary, stage_two_detail, "market_cycle", { plant_number = max(0, tucked_plant) })
		plant_market.sort_market(state, engine)
		if state.draw_pile.is_empty() and int(state.get("deck_depletion_count", 0)) < 2:
			resolve_depletion_if_needed(state, engine)
		if not state.draw_pile.is_empty():
			plant_market.draw_replacement(state, 0, engine)
			plant_market.sort_market(state, engine)
		return true
	var combined = []
	for raw_plant in state.get("actual_market", []):
		var actual_plant = int(raw_plant)
		if actual_plant > 0:
			combined.append(actual_plant)
	for raw_plant in state.get("futures_market", []):
		var future_plant = int(raw_plant)
		if future_plant > 0:
			combined.append(future_plant)
	combined.sort()
	if combined.is_empty():
		state["actual_market"] = []
		state["futures_market"] = []
		return false
	var removed_plant = int(combined.pop_front())
	state["actual_market"] = combined
	state["futures_market"] = []
	var stage_three_summary = "[Manhattan] Stage 3 cycle: removed smallest Plant #" + str(removed_plant) + " from game"
	var stage_three_detail = "Phase 5 removes the smallest power plant in the market out of play; " + str(combined.size()) + " plant(s) remain in the market"
	_log_system(state, engine, stage_three_summary, stage_three_detail, "market_cycle", { plant_number = removed_plant })
	plant_market.sort_market(state, engine)
	return true

static func on_trust_built_response(state, built_city_id, map_definition, engine = null):
	if not preblock_enabled(map_definition):
		return false
	var trust_state = state.get("trust", {})
	if typeof(trust_state) != TYPE_DICTIONARY or int(trust_state.get("supply_houses", 0)) <= 0:
		return false
	var built_cost = city_building_cost(map_definition, built_city_id)
	var occupancy = state.get("city_occupancy", {})
	var eligible_costs = []
	for cost_key in PREBLOCK_COSTS:
		if int(cost_key) >= built_cost:
			eligible_costs.append(int(cost_key))
	for raw_city_id in map_definition.cities.keys():
		var probe_cost = city_building_cost(map_definition, str(raw_city_id))
		if probe_cost >= built_cost and not eligible_costs.has(probe_cost):
			eligible_costs.append(probe_cost)
	eligible_costs.sort()
	var sorted_city_ids = []
	for raw_city_id in map_definition.cities.keys():
		sorted_city_ids.append(str(raw_city_id))
	sorted_city_ids.sort()
	var chosen_city_id = ""
	for required_cost in eligible_costs:
		for candidate_city_id in sorted_city_ids:
			if candidate_city_id == str(built_city_id):
				continue
			var candidate_occupants = occupancy.get(candidate_city_id, [])
			if typeof(candidate_occupants) == TYPE_ARRAY and not candidate_occupants.is_empty():
				continue
			if city_building_cost(map_definition, candidate_city_id) != int(required_cost):
				continue
			chosen_city_id = candidate_city_id
			break
		if chosen_city_id != "":
			break
	if chosen_city_id == "":
		return false
	var chosen_cost = _reserve_blocked_city(state, map_definition, chosen_city_id, "trust", "trust", TRUST_OCCUPANT)
	trust_state["supply_houses"] = int(trust_state.get("supply_houses", 0)) - 1
	var trust_built = trust_state.get("built_cities", [])
	if not trust_built.has(chosen_city_id):
		trust_built.append(chosen_city_id)
	trust_state["built_cities"] = trust_built
	state["trust"] = trust_state
	var built_name = str(map_definition.cities[built_city_id].name) if map_definition.cities.has(built_city_id) else str(built_city_id).capitalize()
	var chosen_name = str(map_definition.cities[chosen_city_id].name) if map_definition.cities.has(chosen_city_id) else str(chosen_city_id).capitalize()
	var summary_text = "[Manhattan - Trust] Blocked " + chosen_name + " (" + str(chosen_cost) + "E) after human built " + built_name + " (" + str(built_cost) + "E)"
	var detail_text = "Trust placed a house on the cheapest empty space with the same or next higher building cost than " + str(built_cost) + "E; " + str(int(trust_state.supply_houses)) + " Trust houses remain in supply"
	_log_system(state, engine, summary_text, detail_text, "trust_block", { city_id = chosen_city_id })
	return true
