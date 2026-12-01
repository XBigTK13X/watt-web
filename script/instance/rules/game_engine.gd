extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")

const BUREAUCRACY_PAYOUTS = BureaucracyRules.BUREAUCRACY_PAYOUTS

static func create_match(config):
	return MatchSetupRules.create_match(config)

static func _player_count_info(map_definition, seat_count):
	return MatchSetupRules._player_count_info(map_definition, seat_count)

static func _advance_phase_two_turn(state):
	AuctionRules._advance_phase_two_turn(state, load("res://script/instance/rules/game_engine.gd"))

static func _frida_surcharge_for_human(state):
	return AuctionRules._frida_surcharge_for_human(state)

static func player_city_count(player):
	return max(player.built_cities.size(), int(player.get("city_score", 0)))

static func _max_connected_cities(state):
	var max_cities = 0
	for some_player in state.players:
		max_cities = max(max_cities, player_city_count(some_player))
	return max_cities

static func determine_player_order(state):
	var order = state.turn_order.duplicate()
	var players = state.players
	order.sort_custom(func(seat_first, seat_second):
		var player_first = players[seat_first]
		var player_second = players[seat_second]
		var last_first = RobotsExpansion.has_ability(player_first, RobotsExpansion.ABILITY_ALWAYS_LAST_ORDER)
		var last_second = RobotsExpansion.has_ability(player_second, RobotsExpansion.ABILITY_ALWAYS_LAST_ORDER)
		if last_first != last_second:
			return not last_first
		var cities_first = player_city_count(player_first)
		var cities_second = player_city_count(player_second)
		if cities_first != cities_second:
			return cities_first > cities_second
		var max_plant_first = _highest_plant(player_first)
		var max_plant_second = _highest_plant(player_second)
		return max_plant_first > max_plant_second
	)
	state.turn_order = order
	return order

static func _highest_plant(player):
	if str(player.get("control_mode", "")) == "automa_frida":
		return int(player.plants[0]) if not player.plants.is_empty() else 0
	var best = 0
	for plant_number in player.plants:
		best = max(best, int(plant_number))
	return best

static func active_seat(state):
	if int(state.phase) == 2 and bool(state.auction.get("active", false)):
		return int(state.auction.get("current_bidder_seat", -1))
	var order = state.get("turn_order", [])
	var position = int(state.get("active_turn_position", 0))
	if position >= 0 and position < order.size():
		return int(order[position])
	return -1

static func record_history(state, seat_index, message):
	var players = state.get("players", [])
	var actor_name = players[seat_index].player_name if seat_index >= 0 and seat_index < players.size() else "System"
	var entry = "[R" + str(int(state.get("round_number", 1))) + " P" + str(int(state.get("phase", 1))) + "] " + str(actor_name) + ": " + str(message)
	var history = state.get("history", [])
	history.append(entry)
	if history.size() > 200:
		history.pop_front()
	state["history"] = history
	var next_seq = int(state.get("action_seq", 0)) + 1
	state["action_seq"] = next_seq
	state["last_action_event"] = {
		id = next_seq,
		seat_index = seat_index,
		player_name = str(actor_name),
		message = str(message),
		entry = entry,
		phase = int(state.get("phase", 1))
	}
	if VW != null and VW.EventLog != null:
		VW.EventLog.notify(entry)
	return entry

static func apply_action(state, seat_index, action_name, parameters = {}):
	if bool(state.get("finished", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Match is already finished" }
	if seat_index != active_seat(state):
		return { accepted = false, error_code = NetworkProtocol.ERROR_NOT_YOUR_TURN, message = "Not your turn" }

	var phase = int(state.phase)
	var result = { accepted = false, error_code = NetworkProtocol.ERROR_UNKNOWN_ACTION, message = "Unknown action" }
	if action_name == NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION:
		result = AuctionRules._handle_select_plant(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_PLACE_BID:
		result = AuctionRules._handle_place_bid(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_PASS_AUCTION:
		result = AuctionRules._handle_pass_auction(state, seat_index, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_BUY_RESOURCE:
		if phase != 3:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 3" }
		result = _handle_buy_resource(state, seat_index, parameters)
	elif action_name == NetworkProtocol.ACTION_BUILD_CITY:
		if phase != 4:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 4" }
		result = _handle_build_city(state, seat_index, parameters)
	elif action_name == NetworkProtocol.ACTION_POWER_PLANTS:
		if phase != 5:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 5" }
		result = BureaucracyRules._handle_power_plants(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_PASS_PHASE:
		result = _handle_pass_phase(state, seat_index)

	if bool(result.get("accepted", false)):
		record_history(state, seat_index, str(result.get("message", action_name)))
	return result


static func _handle_buy_resource(state, seat_index, parameters):
	var resource_type = str(parameters.get("resource", ""))
	var amount = max(1, int(parameters.get("amount", 1)))
	var player = state.players[seat_index]
	for _unit in range(amount):
		if not ResourceMarket.can_store_resource(player, state.deck_id, resource_type, 1):
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Storage capacity full for " + resource_type }
		var price = ResourceMarket.next_unit_price(state.resource_market, resource_type)
		if price < 0:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No " + resource_type + " remaining" }
		if int(player.elektro) < price:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro" }
		ResourceMarket.buy_one(state.resource_market, resource_type)
		player.elektro -= price
		player.stored_resources[resource_type] = int(player.stored_resources.get(resource_type, 0)) + 1
	return { accepted = true, error_code = "", message = "Bought " + str(amount) + " " + resource_type }

static func _handle_build_city(state, seat_index, parameters):
	var city_id = str(parameters.get("city_id", ""))
	var map_definition = VW.Database.get_map(state.map_id)
	var player = state.players[seat_index]
	var mode = str(player.control_mode)
	var total_cost = 0
	if mode == "automa_frida":
		var check_cost = MapGraph.city_build_cost(map_definition, state, seat_index, city_id)
		if check_cost < 0:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Cannot build in " + city_id }
	elif mode == "automa_robots":
		var forbid_pass_through = str(player.get("robot_profile", {}).get("build", "")) == RobotsExpansion.BUILD_LAST_PLAYER_CHOOSES
		total_cost = RobotsExpansion._city_cost_for_robot(map_definition, state, player, city_id, forbid_pass_through)
		if total_cost < 0:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Cannot build in " + city_id }
		if int(player.elektro) < total_cost:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro (need " + str(total_cost) + ")" }
	else:
		total_cost = MapGraph.city_build_cost(map_definition, state, seat_index, city_id)
		if total_cost < 0:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Cannot build in " + city_id }
		if int(player.elektro) < total_cost:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro (need " + str(total_cost) + ")" }

	player.elektro -= total_cost
	player.built_cities.append(city_id)
	player["city_score"] = max(player.built_cities.size(), int(player.get("city_score", 0)) + 1)
	player["built_this_round"] = int(player.get("built_this_round", 0)) + 1
	var occupants = state.city_occupancy.get(city_id, [])
	occupants.append(seat_index)
	state.city_occupancy[city_id] = occupants

	var max_cities = _max_connected_cities(state)
	PlantMarket.remove_plants_at_or_below(state, max_cities)

	return { accepted = true, error_code = "", message = "Built " + city_id + " for " + str(total_cost) + " Elektro" }


static func _handle_pass_phase(state, seat_index):
	var phase = int(state.phase)
	if phase == 2:
		if bool(state.auction.active):
			return AuctionRules._handle_pass_auction(state, seat_index, load("res://script/instance/rules/game_engine.gd"))
		if int(state.round_number) == 1:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Cannot pass Phase 2 in Round 1" }
		if not state.auction.round_passed_seats.has(seat_index):
			state.auction.round_passed_seats.append(seat_index)
		AuctionRules._advance_phase_two_turn(state, load("res://script/instance/rules/game_engine.gd"))
		return { accepted = true, error_code = "", message = "Passed Phase 2" }
	if phase == 5:
		return BureaucracyRules._handle_power_plants(state, seat_index, { plants = [] }, load("res://script/instance/rules/game_engine.gd"))
	_advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = "Ended turn in Phase " + str(phase) }

static func _advance_reverse_or_forward_turn(state):
	var phase = int(state.phase)
	if phase == 3 or phase == 4:
		if int(state.active_turn_position) > 0:
			state.active_turn_position = int(state.active_turn_position) - 1
			return
		if phase == 3:
			for some_player in state.players:
				some_player["built_this_round"] = 0
			state.phase = 4
			state.active_turn_position = state.turn_order.size() - 1
			return
		BureaucracyRules._finalize_phase_four(state, load("res://script/instance/rules/game_engine.gd"))
		state.phase = 5
		state.active_turn_position = 0
		return
	if phase == 5:
		if int(state.active_turn_position) < state.turn_order.size() - 1:
			state.active_turn_position = int(state.active_turn_position) + 1
			return
		if bool(state.end_game_triggered):
			BureaucracyRules._finalize_end_game(state, load("res://script/instance/rules/game_engine.gd"))
			return
		BureaucracyRules._restock_resources_and_cycle_market(state, load("res://script/instance/rules/game_engine.gd"))
		state.round_number = int(state.round_number) + 1
		determine_player_order(state)
		state.phase = 2
		state.active_turn_position = 0
		state.auction.bought_this_round = []
		state.auction.round_passed_seats = []
		state.auction.any_plant_sold_this_round = false

