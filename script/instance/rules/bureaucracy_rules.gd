extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")

const BUREAUCRACY_PAYOUTS = [
	10, 22, 33, 44, 54, 64, 73, 82, 90, 98,
	105, 112, 118, 124, 129, 134, 138, 142, 145, 148, 150
]

static func _handle_power_plants(state, seat_index, parameters, engine):
	var player = state.players[seat_index]
	if str(player.control_mode) == "automa_frida":
		var frida_powered = engine.player_city_count(player)
		player["last_powered_cities"] = frida_powered
		engine._advance_reverse_or_forward_turn(state)
		return { accepted = true, error_code = "", message = "Frida powered " + str(frida_powered) + " cities" }
	var selected_plants = parameters.get("plants", player.plants)
	var powered_count = 0
	for plant_number in selected_plants:
		if not player.plants.has(int(plant_number)):
			continue
		var plant = VW.Database.get_plant(state.deck_id, int(plant_number))
		if plant == null:
			continue
		if _consume_fuel_for_plant(player, plant):
			powered_count += int(plant.cities_powered)
	var capped_powered = min(powered_count, player.built_cities.size())
	player["last_powered_cities"] = capped_powered
	if not bool(state.end_game_triggered):
		var bonus = 1 if RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_INCOME_PLUS_1) else 0
		var payout_index = clamp(capped_powered + bonus, 0, BUREAUCRACY_PAYOUTS.size() - 1)
		player.elektro += BUREAUCRACY_PAYOUTS[payout_index]
	engine._advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = "Powered " + str(capped_powered) + " cities" }

static func _consume_fuel_for_plant(player, plant):
	if plant.is_ecological:
		return true
	var needed = int(plant.fuel_cost)
	var stored = player.stored_resources
	if plant.fuel_type == "hybrid_oil_coal":
		var oil_avail = int(stored.get("oil", 0))
		var coal_avail = int(stored.get("coal", 0))
		if oil_avail + coal_avail < needed:
			return false
		var use_oil = min(oil_avail, needed)
		stored["oil"] = oil_avail - use_oil
		stored["coal"] = coal_avail - (needed - use_oil)
		return true
	if plant.fuel_type == "hybrid_oil_garbage":
		var oil_avail = int(stored.get("oil", 0))
		var garbage_avail = int(stored.get("garbage", 0))
		if oil_avail + garbage_avail < needed:
			return false
		var use_oil = min(oil_avail, needed)
		stored["oil"] = oil_avail - use_oil
		stored["garbage"] = garbage_avail - (needed - use_oil)
		return true
	var avail = int(stored.get(plant.fuel_type, 0))
	if avail < needed:
		return false
	stored[plant.fuel_type] = avail - needed
	return true


static func _restock_resources_and_cycle_market(state, engine):
	var map_definition = VW.Database.get_map(state.map_id)
	var count_info = engine._player_count_info(map_definition, state.players.size())
	var refill_table = count_info.get("refill", [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]])
	var step_index = clamp(int(state.step) - 1, 0, refill_table.size() - 1)
	var rates = refill_table[step_index]
	var resource_names = ["coal", "oil", "garbage", "uranium"]
	for idx in range(4):
		var resource_type = resource_names[idx]
		var held = 0
		for player in state.players:
			held += int(player.stored_resources.get(resource_type, 0))
		ResourceMarket.restock(state.resource_market, resource_type, int(rates[idx]), held)
	PlantMarket.cycle_bureaucracy_market(state)

static func _finalize_phase_four(state, engine):
	var map_definition = VW.Database.get_map(state.map_id)
	var count_info = engine._player_count_info(map_definition, state.players.size())
	var max_cities = engine._max_connected_cities(state)
	if int(state.step) == 1 and max_cities >= int(count_info.get("step_two_cities", 7)):
		state.step = 2
		var combined = []
		for plant_number in state.actual_market:
			if int(plant_number) > 0:
				combined.append(int(plant_number))
		for plant_number in state.futures_market:
			if int(plant_number) > 0:
				combined.append(int(plant_number))
		combined.sort()
		if not combined.is_empty():
			var lowest = int(combined[0])
			state.actual_market.erase(lowest)
			state.futures_market.erase(lowest)
			PlantMarket.draw_replacement(state, max_cities)
	PlantMarket.finalize_step_three_if_pending(state)
	if max_cities >= int(count_info.get("end_game_cities", 17)):
		state.end_game_triggered = true

static func _finalize_end_game(state, engine):
	var standings = []
	for player in state.players:
		var is_frida = str(player.control_mode) == "automa_frida"
		standings.append({
			seat_index = player.seat_index,
			player_name = player.player_name,
			powered_cities = engine.player_city_count(player) if is_frida else int(player.get("last_powered_cities", 0)),
			elektro = engine._highest_plant(player) if is_frida else int(player.elektro),
			built_cities = engine.player_city_count(player)
		})
	standings.sort_custom(func(first, second):
		if first.powered_cities != second.powered_cities:
			return first.powered_cities > second.powered_cities
		if first.elektro != second.elektro:
			return first.elektro > second.elektro
		return first.built_cities > second.built_cities
	)
	state.finished = true
	state.standings = standings
