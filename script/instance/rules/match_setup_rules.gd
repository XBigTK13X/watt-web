extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")

static func create_match(config):
	VW.Database.ensure_loaded()
	var map_id = str(config.get("map_id", "germany"))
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

	var count_info = _player_count_info(map_definition, seat_count)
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
			stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
			built_cities = [],
			city_score = 0,
			built_this_round = 0,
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
	var deck_setup = PlantMarket.setup_deck_and_market(deck_id, int(count_info.get("removed_plants", 0)))
	var start_resources = map_definition.start_resources if map_definition != null else [1, 3, 7, 14]

	var game_id = "match_" + str(Time.get_unix_time_from_system()) + "_" + str(randi() % 1000)
	return {
		game_id = game_id,
		title = str(config.get("title", map_id.capitalize() + " (" + str(seat_count) + "P)")),
		map_id = map_id,
		deck_id = deck_id,
		updated_at = int(Time.get_unix_time_from_system()),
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
		city_occupancy = {},
		resource_market = ResourceMarket.create_market(start_resources),
		auction = {
			active = false,
			plant_number = 0,
			current_bid = 0,
			high_bidder_seat = -1,
			auctioneer_seat = -1,
			last_winner_seat = -1,
			passed_seats = [],
			bought_this_round = [],
			round_passed_seats = [],
			any_plant_sold_this_round = false
		},
		phase_done_seats = [],
		history = [],
		structured_history = [],
		action_seq = 0,
		last_action_event = {},
		recent_action_events = [],
		end_game_triggered = false,
		finished = false,
		standings = []
	}

static func _player_count_info(map_definition, seat_count):
	if map_definition != null and map_definition.player_count_info.has(str(seat_count)):
		return map_definition.player_count_info[str(seat_count)]
	return {
		regions = 3,
		removed_plants = 8,
		max_plants = 4 if seat_count <= 2 else 3,
		step_two_cities = 10 if seat_count <= 2 else 7,
		end_game_cities = 21 if seat_count <= 2 else 17,
		refill = [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]
	}

static func _select_active_regions(map_definition, target_count):
	if map_definition == null:
		return []
	var region_keys = map_definition.regions.keys()
	region_keys.sort()
	if region_keys.is_empty():
		return []
	var count = min(target_count, region_keys.size())
	var selected = []
	var queue = [region_keys[0]]
	while not queue.is_empty() and selected.size() < count:
		var current_region = queue.pop_front()
		if selected.has(current_region):
			continue
		selected.append(current_region)
		var neighbors = []
		for pair in map_definition.region_connections:
			if pair.size() >= 2:
				if str(pair[0]) == current_region and not selected.has(str(pair[1])):
					neighbors.append(str(pair[1]))
				elif str(pair[1]) == current_region and not selected.has(str(pair[0])):
					neighbors.append(str(pair[0]))
		neighbors.sort()
		for neighbor in neighbors:
			queue.append(neighbor)
	for fallback_region in region_keys:
		if selected.size() >= count:
			break
		if not selected.has(fallback_region):
			selected.append(fallback_region)
	return selected

