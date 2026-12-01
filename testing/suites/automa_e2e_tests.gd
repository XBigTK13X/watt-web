extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

func run(runner):
	_run_frida_full_match(runner, "germany")
	_run_frida_full_match(runner, "united_states")
	_run_robots_full_match(runner, "germany")
	_run_robots_full_match(runner, "united_states")

func _run_frida_full_match(runner, map_id):
	var match_state = GameEngine.create_match({
		map_id = map_id,
		deck_id = "base_game",
		seats = [
			{ player_name = "Human", color = "yellow", control_mode = "local" },
			{ player_name = "Frida L", color = "red", control_mode = "automa_frida" },
			{ player_name = "Frida R", color = "blue", control_mode = "automa_frida" }
		]
	})
	_simulate_to_completion(runner, match_state, "Frida " + map_id, "automa_frida")

func _run_robots_full_match(runner, map_id):
	var profiles = RobotsExpansion.create_random_profiles(2)
	var match_state = GameEngine.create_match({
		map_id = map_id,
		deck_id = "base_game",
		seats = [
			{ player_name = "Human", color = "yellow", control_mode = "local" },
			{ player_name = "Robot 1", color = "red", control_mode = "automa_robots", robot_profile = profiles[0] },
			{ player_name = "Robot 2", color = "blue", control_mode = "automa_robots", robot_profile = profiles[1] }
		]
	})
	_simulate_to_completion(runner, match_state, "Robots " + map_id, "automa_robots")

func _simulate_to_completion(runner, match_state, label, automa_mode):
	var steps = 0
	var max_steps = 900
	var reached_step_two = false
	var all_invariants_ok = true
	var invariant_error = ""
	var automa_entries_checked = 0
	var automa_logs_valid = true
	var last_seen_id = 0
	var robot_phase_two = false
	var robot_phase_three = false
	var robot_phase_four = false

	while not bool(match_state.get("finished", false)) and steps < max_steps:
		steps += 1
		if int(match_state.step) >= 2:
			reached_step_two = true
		var ran_automa = AutomaController.take_turn_if_automa(match_state)
		if not ran_automa:
			var human_ok = _take_human_bot_turn(match_state)
			if not human_ok:
				invariant_error = "Human bot stalled at phase=" + str(match_state.phase) + " round=" + str(match_state.round_number)
				all_invariants_ok = false
				break

		var check = _check_invariants(match_state)
		if not bool(check.ok):
			all_invariants_ok = false
			invariant_error = str(check.reason)
			break

		var structured = match_state.get("structured_history", [])
		for entry in structured:
			var entry_id = int(entry.get("id", 0))
			if entry_id <= last_seen_id:
				continue
			last_seen_id = entry_id
			if str(entry.get("control_mode", "")) == automa_mode:
				automa_entries_checked += 1
				var detail_text = str(entry.get("detail", ""))
				var summary_text = str(entry.get("summary", ""))
				var action_type = str(entry.get("action_type", ""))
				var phase_number = int(entry.get("phase", 0))
				if automa_mode == "automa_frida":
					if phase_number in [2, 3, 4] and action_type != "auction_won" and not detail_text.contains("Card ") and not detail_text.contains("Frida"):
						automa_logs_valid = false
					elif phase_number == 5 and not detail_text.contains("standing #") and not summary_text.contains("Powered"):
						automa_logs_valid = false
				elif automa_mode == "automa_robots":
					if detail_text.contains("Slot 2 ["):
						robot_phase_two = true
					if detail_text.contains("Slot 3 ["):
						robot_phase_three = true
					if detail_text.contains("Slot 4 ["):
						robot_phase_four = true
					if action_type in [NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, NetworkProtocol.ACTION_PLACE_BID, NetworkProtocol.ACTION_PASS_AUCTION, NetworkProtocol.ACTION_BUY_RESOURCE, NetworkProtocol.ACTION_BUILD_CITY, NetworkProtocol.ACTION_PASS_PHASE]:
						if not detail_text.contains("Slot "):
							automa_logs_valid = false

	if automa_mode == "automa_robots":
		automa_logs_valid = automa_logs_valid and robot_phase_two and robot_phase_three and robot_phase_four

	runner.assert_true(bool(match_state.get("finished", false)), label + " completes full match without stall (" + str(steps) + " steps)")
	runner.assert_true(reached_step_two, label + " progresses into Step 2+")
	runner.assert_true(all_invariants_ok, label + " maintains all game-state invariants" + (": " + invariant_error if invariant_error != "" else ""))
	runner.assert_true(automa_entries_checked > 10 and automa_logs_valid, label + " emits structured reasoning logs for every Automa turn")
	runner.assert_true(match_state.get("standings", []).size() == 3, label + " produces complete 3-player standings")

func _take_human_bot_turn(state):
	var seat = GameEngine.active_seat(state)
	if seat < 0:
		return false
	var player = state.players[seat]
	var phase = int(state.phase)
	if phase == 2:
		if bool(state.auction.active):
			return bool(GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_PASS_AUCTION, {}).accepted)
		var surcharge = AuctionRules._frida_surcharge_for_human(state)
		var best_plant = -1
		for candidate in state.actual_market:
			var plant_number = int(candidate)
			if plant_number > 0 and plant_number + surcharge <= int(player.elektro):
				best_plant = plant_number
				break
		if best_plant > 0 and (int(state.round_number) == 1 or player.plants.size() < 3):
			return bool(GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = best_plant }).accepted)
		return bool(GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_PASS_PHASE, {}).accepted)
	if phase == 3:
		for plant_number in player.plants:
			var plant = VW.Database.get_plant(state.deck_id, int(plant_number))
			if plant == null or plant.is_ecological:
				continue
			var fuel_options = [plant.fuel_type]
			if plant.fuel_type == "hybrid_oil_coal":
				fuel_options = ["coal", "oil"]
			elif plant.fuel_type == "hybrid_oil_garbage":
				fuel_options = ["oil", "garbage"]
			for fuel in fuel_options:
				for _unit in range(2):
					if ResourceMarket.can_store_resource(player, state.deck_id, fuel, 1):
						var price = ResourceMarket.next_unit_price(state.resource_market, fuel)
						if price > 0 and int(player.elektro) >= price:
							GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = fuel, amount = 1 })
		return bool(GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_PASS_PHASE, {}).accepted)
	if phase == 4:
		var map_def = VW.Database.get_map(state.map_id)
		for _build_attempt in range(3):
			var best_city = ""
			var best_cost = 999999
			for city_id in map_def.cities.keys():
				var city_data = map_def.cities[city_id]
				if not state.active_regions.has(city_data.region_id):
					continue
				var cost = MapGraph.city_build_cost(map_def, state, seat, city_id)
				if cost >= 0 and cost <= int(player.elektro) and cost < best_cost:
					best_cost = cost
					best_city = city_id
			if best_city == "":
				break
			var res = GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_BUILD_CITY, { city_id = best_city })
			if not bool(res.accepted):
				break
		return bool(GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_PASS_PHASE, {}).accepted)
	if phase == 5:
		return bool(GameEngine.apply_action(state, seat, NetworkProtocol.ACTION_POWER_PLANTS, { plants = player.plants.duplicate() }).accepted)
	return false

func _check_invariants(state):
	var step = int(state.step)
	for player in state.players:
		if int(player.elektro) < 0:
			return { ok = false, reason = "Negative Elektro for " + str(player.player_name) }
		if str(player.control_mode) == "automa_frida":
			for fuel_key in ["coal", "oil", "garbage", "uranium"]:
				if int(player.stored_resources.get(fuel_key, 0)) != 0:
					return { ok = false, reason = "Frida holds personal fuel" }
		else:
			if not ResourceMarket.can_store_resource(player, state.deck_id, "coal", 0):
				return { ok = false, reason = "Storage exceeds capacity for " + str(player.player_name) }

	for city_id in state.city_occupancy.keys():
		var occupants = state.city_occupancy[city_id]
		if occupants.size() > step:
			return { ok = false, reason = "City " + str(city_id) + " exceeds step " + str(step) + " slot limit" }
		var seen = {}
		for occ in occupants:
			if seen.has(int(occ)):
				return { ok = false, reason = "Duplicate occupant in city " + str(city_id) }
			seen[int(occ)] = true

	if step == 3:
		if not state.futures_market.is_empty() or state.actual_market.size() > 6:
			return { ok = false, reason = "Invalid Step 3 market size" }
	else:
		var max_futures = 5 if bool(state.get("step_three_pending", false)) else 4
		if state.actual_market.size() > 4 or state.futures_market.size() > max_futures:
			return { ok = false, reason = "Invalid Step 1/2 market size" }

	return { ok = true, reason = "" }
