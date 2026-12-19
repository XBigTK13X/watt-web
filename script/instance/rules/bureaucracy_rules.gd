extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

const BUREAUCRACY_PAYOUTS = [
	10, 22, 33, 44, 54, 64, 73, 82, 90, 98,
	105, 112, 118, 124, 129, 134, 138, 142, 145, 148, 150
]

static func _frida_standing_rank(state, seat_index, engine):
	var ranked = []
	for some_player in state.players:
		ranked.append({
			seat_index = int(some_player.seat_index),
			cities = engine.player_city_count(some_player),
			top_plant = engine._highest_plant(some_player)
		})
	ranked.sort_custom(func(first, second):
		if first.cities != second.cities:
			return first.cities > second.cities
		return first.top_plant > second.top_plant
	)
	for rank_index in range(ranked.size()):
		if int(ranked[rank_index].seat_index) == int(seat_index):
			return rank_index + 1
	return 1

static func _handle_power_plants(state, seat_index, parameters, engine):
	var player = state.players[seat_index]
	if str(player.control_mode) == "automa_frida":
		var frida_powered = engine.player_city_count(player)
		player["last_powered_cities"] = frida_powered
		var rank = _frida_standing_rank(state, seat_index, engine)
		var frida_summary = "Powered " + str(frida_powered) + " cities (Rank #" + str(rank) + ")"
		var frida_detail = "Frida city_score=" + str(frida_powered) + "; top plant #" + str(engine._highest_plant(player)) + "; standing #" + str(rank) + " of " + str(state.players.size())
		var frida_top = engine._highest_plant(player)
		var frida_plants = [frida_top] if frida_top > 0 else []
		engine.record_history(state, seat_index, frida_summary, frida_detail, "power_plants", {
			powered_plants = frida_plants,
			powered_cities = frida_powered
		})
		engine._advance_reverse_or_forward_turn(state)
		return { accepted = true, error_code = "", message = frida_summary, detail = frida_detail, history_recorded = true }
	var selected_plants = parameters.get("plants", player.plants)
	var fuel_allocations = parameters.get("fuel_allocations", {})
	ResourceMarket.ensure_plant_resources(player, state.deck_id)
	var plant_resources = player.get("plant_resources", {})
	var powered_count = 0
	var fired_plants = []
	var fired_plant_numbers = []
	var fuel_burned = {}
	for plant_number in selected_plants:
		var numeric_plant = int(plant_number)
		if not player.plants.has(numeric_plant) or fired_plant_numbers.has(numeric_plant):
			continue
		var plant = VW.Database.get_plant(state.deck_id, numeric_plant)
		if plant == null:
			continue
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var allocation = fuel_allocations.get(plant_key, null) if typeof(fuel_allocations) == TYPE_DICTIONARY and fuel_allocations.has(plant_key) else null
		var burned = _resolve_plant_fuel_from_tokens(plant, tokens, allocation)
		if bool(burned.fired):
			var remaining_tokens = []
			for token_index in range(tokens.size()):
				if not burned.consumed_indices.has(token_index):
					remaining_tokens.append(str(tokens[token_index]))
			plant_resources[plant_key] = remaining_tokens
			powered_count += int(plant.cities_powered)
			fired_plants.append("#" + str(plant.number))
			fired_plant_numbers.append(numeric_plant)
			for fuel_key in burned.used.keys():
				fuel_burned[fuel_key] = int(fuel_burned.get(fuel_key, 0)) + int(burned.used[fuel_key])
	ResourceMarket.sync_stored_resources_from_plants(player)
	var capped_powered = min(powered_count, player.built_cities.size())
	player["last_powered_cities"] = capped_powered
	var before_elektro = int(player.elektro)
	var payout = 0
	var bonus_note = ""
	if not bool(state.end_game_triggered):
		var has_income_bonus = str(player.control_mode) == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_INCOME_PLUS_1)
		var bonus = 1 if has_income_bonus else 0
		var payout_index = clamp(capped_powered + bonus, 0, BUREAUCRACY_PAYOUTS.size() - 1)
		payout = BUREAUCRACY_PAYOUTS[payout_index]
		player.elektro += payout
		if has_income_bonus:
			bonus_note = "; Slot 5 [Income +1 Tier]: tier " + str(capped_powered) + " -> " + str(payout_index)
	var fired_text = ", ".join(fired_plants) if not fired_plants.is_empty() else "none"
	var burned_parts = []
	for fuel_key in ["coal", "oil", "garbage", "uranium"]:
		var count = int(fuel_burned.get(fuel_key, 0))
		if count > 0:
			burned_parts.append(str(count) + " " + fuel_key)
	var burned_text = ", ".join(burned_parts) if not burned_parts.is_empty() else "none"
	var summary_text = "Powered " + str(capped_powered) + " cities" + (" (end game)" if bool(state.end_game_triggered) else " for +" + str(payout) + " elektro")
	var detail_text = "Fired: " + fired_text + "; Fuel burned: " + burned_text + bonus_note + "; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro"
	var burned_delta = {}
	for fuel_key in fuel_burned.keys():
		var used_amount = int(fuel_burned[fuel_key])
		if used_amount > 0:
			burned_delta[fuel_key] = -used_amount
	engine.record_history(state, seat_index, summary_text, detail_text, "power_plants", {
		powered_plants = fired_plant_numbers,
		powered_cities = capped_powered,
		elektro_delta = payout,
		resources_delta = burned_delta
	})
	engine._advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _resolve_plant_fuel(plant, available_resources):
	if plant == null:
		return { fired = false, used = {} }
	if plant.is_ecological:
		return { fired = true, used = {} }
	var needed = int(plant.fuel_cost)
	if plant.fuel_type == "hybrid_oil_coal":
		var oil_available = int(available_resources.get("oil", 0))
		var coal_available = int(available_resources.get("coal", 0))
		if oil_available + coal_available < needed:
			return { fired = false, used = {} }
		var use_oil = min(oil_available, needed)
		var use_coal = needed - use_oil
		var used_hybrid_coal = {}
		if use_oil > 0:
			used_hybrid_coal["oil"] = use_oil
		if use_coal > 0:
			used_hybrid_coal["coal"] = use_coal
		return { fired = true, used = used_hybrid_coal }
	if plant.fuel_type == "hybrid_oil_garbage":
		var oil_available = int(available_resources.get("oil", 0))
		var garbage_available = int(available_resources.get("garbage", 0))
		if oil_available + garbage_available < needed:
			return { fired = false, used = {} }
		var use_oil = min(oil_available, needed)
		var use_garbage = needed - use_oil
		var used_hybrid_garbage = {}
		if use_oil > 0:
			used_hybrid_garbage["oil"] = use_oil
		if use_garbage > 0:
			used_hybrid_garbage["garbage"] = use_garbage
		return { fired = true, used = used_hybrid_garbage }
	var fuel_available = int(available_resources.get(plant.fuel_type, 0))
	if fuel_available < needed:
		return { fired = false, used = {} }
	return { fired = true, used = { str(plant.fuel_type): needed } }

static func can_power_plant_with_resources(plant, available_resources):
	return bool(_resolve_plant_fuel(plant, available_resources).fired)

static func can_power_plant_with_tokens(plant, tokens):
	return bool(_resolve_plant_fuel_from_tokens(plant, tokens, null).fired)

static func _resolve_plant_fuel_from_tokens(plant, tokens, allocation = null):
	if plant == null:
		return { fired = false, used = {}, consumed_indices = [] }
	if bool(plant.is_ecological):
		return { fired = true, used = {}, consumed_indices = [] }
	var needed = int(plant.fuel_cost)
	var token_counts = {}
	for token in tokens:
		var resource_name = str(token)
		if ResourceMarket.plant_accepts_resource(plant, resource_name):
			token_counts[resource_name] = int(token_counts.get(resource_name, 0)) + 1

	var target_counts = {}
	if allocation != null:
		if typeof(allocation) == TYPE_ARRAY:
			for item in allocation:
				var resource_name = str(item)
				target_counts[resource_name] = int(target_counts.get(resource_name, 0)) + 1
		elif typeof(allocation) == TYPE_DICTIONARY:
			for key in allocation.keys():
				var count = int(allocation[key])
				if count > 0:
					target_counts[str(key)] = count
		else:
			return { fired = false, used = {}, consumed_indices = [] }
		var requested_total = 0
		for fuel_key in target_counts.keys():
			var amount = int(target_counts[fuel_key])
			if not ResourceMarket.plant_accepts_resource(plant, fuel_key):
				return { fired = false, used = {}, consumed_indices = [] }
			if amount > int(token_counts.get(fuel_key, 0)):
				return { fired = false, used = {}, consumed_indices = [] }
			requested_total += amount
		if requested_total != needed:
			return { fired = false, used = {}, consumed_indices = [] }
	else:
		var resolved = _resolve_plant_fuel(plant, token_counts)
		if not bool(resolved.fired):
			return { fired = false, used = {}, consumed_indices = [] }
		target_counts = resolved.used

	var remaining_to_pick = target_counts.duplicate(true)
	var consumed_indices = []
	for token_index in range(tokens.size()):
		var resource_name = str(tokens[token_index])
		var left = int(remaining_to_pick.get(resource_name, 0))
		if left > 0:
			consumed_indices.append(token_index)
			remaining_to_pick[resource_name] = left - 1
	return { fired = true, used = target_counts, consumed_indices = consumed_indices }

static func preview_power_plants(state, seat_index, selected_plants, fuel_allocations = {}):
	var players = state.get("players", [])
	if seat_index < 0 or seat_index >= players.size():
		return {
			fired_plants = [],
			used_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
			remaining_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 },
			plant_consumed_indices = {},
			powered_cities_raw = 0,
			capped_powered = 0,
			built_cities = 0,
			payout = 0
		}
	var deck_id = str(state.get("deck_id", "base_game"))
	var player = players[seat_index].duplicate(true)
	ResourceMarket.ensure_plant_resources(player, deck_id)
	var plant_resources = player.get("plant_resources", {})
	var stored = player.get("stored_resources", {})
	var remaining = {
		coal = int(stored.get("coal", 0)),
		oil = int(stored.get("oil", 0)),
		garbage = int(stored.get("garbage", 0)),
		uranium = int(stored.get("uranium", 0))
	}
	var used_total = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var fired_plants = []
	var plant_consumed_indices = {}
	var powered_cities_raw = 0
	var owned_plants = player.get("plants", [])
	for plant_number in selected_plants:
		var numeric_plant = int(plant_number)
		if not owned_plants.has(numeric_plant) or fired_plants.has(numeric_plant):
			continue
		var plant = VW.Database.get_plant(deck_id, numeric_plant)
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var allocation = fuel_allocations.get(plant_key, null) if typeof(fuel_allocations) == TYPE_DICTIONARY and fuel_allocations.has(plant_key) else null
		var resolved = _resolve_plant_fuel_from_tokens(plant, tokens, allocation)
		if bool(resolved.fired):
			fired_plants.append(numeric_plant)
			plant_consumed_indices[plant_key] = resolved.consumed_indices
			powered_cities_raw += int(plant.cities_powered)
			for fuel_key in resolved.used.keys():
				var amount = int(resolved.used[fuel_key])
				remaining[fuel_key] = int(remaining.get(fuel_key, 0)) - amount
				used_total[fuel_key] = int(used_total.get(fuel_key, 0)) + amount
	var built_cities_count = player.get("built_cities", []).size()
	var capped_powered = min(powered_cities_raw, built_cities_count)
	var payout = 0
	if not bool(state.get("end_game_triggered", false)):
		var has_income_bonus = str(player.get("control_mode", "")) == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_INCOME_PLUS_1)
		var bonus = 1 if has_income_bonus else 0
		var payout_index = clamp(capped_powered + bonus, 0, BUREAUCRACY_PAYOUTS.size() - 1)
		payout = BUREAUCRACY_PAYOUTS[payout_index]
	return {
		fired_plants = fired_plants,
		used_resources = used_total,
		remaining_resources = remaining,
		plant_consumed_indices = plant_consumed_indices,
		powered_cities_raw = powered_cities_raw,
		capped_powered = capped_powered,
		built_cities = built_cities_count,
		payout = payout
	}

static func find_move_targets_for_resource(player, deck_id, from_plant, resource_type):
	var targets = []
	if player == null or str(resource_type) == "":
		return targets
	var source_number = int(from_plant)
	ResourceMarket.ensure_plant_resources(player, deck_id)
	for owned_number in player.get("plants", []):
		var candidate_number = int(owned_number)
		if candidate_number == source_number:
			continue
		if ResourceMarket.can_store_resource_on_plant(player, deck_id, candidate_number, resource_type, 1):
			targets.append(candidate_number)
	return targets

static func can_move_resource(player, deck_id, from_plant, to_plant, resource_type = "", slot_index = -1):
	if player == null:
		return { allowed = false, reason = "Invalid player", resource = "", slot_index = -1 }
	var source_number = int(from_plant)
	var target_number = int(to_plant)
	if source_number <= 0 or target_number <= 0 or source_number == target_number:
		return { allowed = false, reason = "Select two different owned plants", resource = "", slot_index = -1 }
	var owned_plants = player.get("plants", [])
	if not owned_plants.has(source_number) or not owned_plants.has(target_number):
		return { allowed = false, reason = "Both plants must be owned by the active player", resource = "", slot_index = -1 }
	ResourceMarket.ensure_plant_resources(player, deck_id)
	var plant_resources = player.get("plant_resources", {})
	var source_tokens = plant_resources.get(str(source_number), [])
	var requested_resource = str(resource_type)
	var requested_slot = int(slot_index)
	var resolved_slot = -1
	var resolved_resource = ""
	if requested_slot >= 0:
		if requested_slot >= source_tokens.size():
			return { allowed = false, reason = "Selected resource slot is empty", resource = "", slot_index = -1 }
		resolved_resource = str(source_tokens[requested_slot])
		if requested_resource != "" and resolved_resource != requested_resource:
			return { allowed = false, reason = "Selected slot does not hold " + requested_resource, resource = "", slot_index = -1 }
		resolved_slot = requested_slot
	else:
		if requested_resource == "":
			return { allowed = false, reason = "No resource specified", resource = "", slot_index = -1 }
		for token_index in range(source_tokens.size()):
			if str(source_tokens[token_index]) == requested_resource:
				resolved_slot = token_index
				resolved_resource = requested_resource
				break
		if resolved_slot < 0:
			return { allowed = false, reason = "Plant #" + str(source_number) + " has no " + requested_resource, resource = "", slot_index = -1 }
	var target_plant = VW.Database.get_plant(deck_id, target_number)
	if not ResourceMarket.plant_accepts_resource(target_plant, resolved_resource):
		return { allowed = false, reason = "Plant #" + str(target_number) + " does not accept " + resolved_resource, resource = resolved_resource, slot_index = resolved_slot }
	var target_tokens = plant_resources.get(str(target_number), [])
	if target_tokens.size() >= ResourceMarket.plant_storage_capacity(target_plant):
		return { allowed = false, reason = "Plant #" + str(target_number) + " storage is full", resource = resolved_resource, slot_index = resolved_slot }
	return { allowed = true, reason = "", resource = resolved_resource, slot_index = resolved_slot }

static func _handle_move_resource(state, seat_index, parameters, engine):
	var player = state.players[seat_index]
	var from_plant = int(parameters.get("from_plant", 0))
	var to_plant = int(parameters.get("to_plant", 0))
	var resource_type = str(parameters.get("resource", ""))
	var slot_index = int(parameters.get("slot_index", -1))
	var validation = can_move_resource(player, state.deck_id, from_plant, to_plant, resource_type, slot_index)
	if not bool(validation.get("allowed", false)):
		return {
			accepted = false,
			error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION,
			message = str(validation.get("reason", "Cannot move resource"))
		}
	var resolved_resource = str(validation.resource)
	var resolved_slot = int(validation.slot_index)
	var plant_resources = player.get("plant_resources", {})
	var source_tokens = plant_resources.get(str(from_plant), [])
	var target_tokens = plant_resources.get(str(to_plant), [])
	source_tokens.remove_at(resolved_slot)
	target_tokens.append(resolved_resource)
	plant_resources[str(from_plant)] = source_tokens
	plant_resources[str(to_plant)] = target_tokens
	ResourceMarket.sync_stored_resources_from_plants(player)
	var summary_text = "Moved 1 " + resolved_resource + " from Plant #" + str(from_plant) + " to Plant #" + str(to_plant)
	var detail_text = "Plant #" + str(from_plant) + " now holds " + str(source_tokens.size()) + "; Plant #" + str(to_plant) + " now holds " + str(target_tokens.size())
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_MOVE_RESOURCE)
	return {
		accepted = true,
		error_code = "",
		message = summary_text,
		detail = detail_text,
		action_type = NetworkProtocol.ACTION_MOVE_RESOURCE,
		history_recorded = true
	}

static func _handle_pass_bureaucracy(state, seat_index, engine):
	var player = state.players[seat_index]
	player["last_powered_cities"] = 0
	var before_elektro = int(player.elektro)
	var payout = 0 if bool(state.get("end_game_triggered", false)) else BUREAUCRACY_PAYOUTS[0]
	player.elektro += payout
	var summary_text = "Passed Phase 5" + (" (end game)" if bool(state.get("end_game_triggered", false)) else " (+" + str(payout) + " elektro)")
	var detail_text = "Passed Bureaucracy; Powered 0 cities; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro"
	engine.record_history(state, seat_index, summary_text, detail_text, "pass_phase", {
		powered_plants = [],
		powered_cities = 0,
		elektro_delta = payout,
		resources_delta = {}
	})
	engine._advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _consume_fuel_for_plant_with_detail(player, plant):
	var stored = player.stored_resources
	var resolved = _resolve_plant_fuel(plant, stored)
	if not bool(resolved.fired):
		return { fired = false, used = {} }
	for fuel_key in resolved.used.keys():
		stored[fuel_key] = int(stored.get(fuel_key, 0)) - int(resolved.used[fuel_key])
	return resolved

static func _consume_fuel_for_plant(player, plant):
	return bool(_consume_fuel_for_plant_with_detail(player, plant).fired)


static func _restock_resources_and_cycle_market(state, engine):
	var map_definition = VW.Database.get_map(state.map_id)
	var count_info = engine._player_count_info(map_definition, state.players.size())
	var refill_table = count_info.get("refill", [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]])
	var step_index = clamp(int(state.step) - 1, 0, refill_table.size() - 1)
	var rates = refill_table[step_index]
	var resource_names = ["coal", "oil", "garbage", "uranium"]
	var refill_parts = []
	var refill_delta = {}
	for idx in range(4):
		var resource_type = resource_names[idx]
		var held = 0
		for player in state.players:
			held += int(player.stored_resources.get(resource_type, 0))
		var before_stock = ResourceMarket.total_stock(state.resource_market, resource_type)
		ResourceMarket.restock(state.resource_market, resource_type, int(rates[idx]), held)
		var after_stock = ResourceMarket.total_stock(state.resource_market, resource_type)
		var added_amount = after_stock - before_stock
		if added_amount > 0:
			refill_delta[resource_type] = added_amount
		refill_parts.append(resource_type + " +" + str(added_amount) + " (" + str(after_stock) + ")")
	engine.record_history(state, -1, "Refilled resource market (Step " + str(state.step) + ")", "Added: " + ", ".join(refill_parts), "resource_refill", {
		resources_delta = refill_delta
	})
	PlantMarket.cycle_bureaucracy_market(state, engine)

static func _finalize_phase_four(state, engine):
	var map_definition = VW.Database.get_map(state.map_id)
	var count_info = engine._player_count_info(map_definition, state.players.size())
	var max_cities = engine._max_connected_cities(state)
	var step_two_cities = int(count_info.get("step_two_cities", 7))
	if int(state.step) == 1 and max_cities >= step_two_cities:
		state.step = 2
		var combined = []
		for plant_number in state.actual_market:
			if int(plant_number) > 0:
				combined.append(int(plant_number))
		for plant_number in state.futures_market:
			if int(plant_number) > 0:
				combined.append(int(plant_number))
		combined.sort()
		var removed_lowest = -1
		if not combined.is_empty():
			removed_lowest = int(combined[0])
			state.actual_market.erase(removed_lowest)
			state.futures_market.erase(removed_lowest)
		engine.record_history(
			state,
			-1,
			"Step 2 triggered",
			"Max cities reached " + str(max_cities) + " (threshold " + str(step_two_cities) + ")" + ("; removed lowest Plant #" + str(removed_lowest) if removed_lowest > 0 else ""),
			"step_two"
		)
		if removed_lowest > 0:
			state["_triggering_step_two"] = true
			PlantMarket.draw_replacement(state, max_cities, engine)
			state.erase("_triggering_step_two")
	PlantMarket.finalize_step_three_if_pending(state, engine)
	var end_game_cities = int(count_info.get("end_game_cities", 17))
	if max_cities >= end_game_cities and not bool(state.end_game_triggered):
		state.end_game_triggered = true
		engine.record_history(state, -1, "End game triggered", "Max cities reached " + str(max_cities) + " (threshold " + str(end_game_cities) + "); final Bureaucracy next", "end_game_trigger")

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
	if not standings.is_empty():
		var standing_parts = []
		for rank_index in range(standings.size()):
			var entry = standings[rank_index]
			standing_parts.append(str(rank_index + 1) + ". " + str(entry.player_name) + " (" + str(entry.powered_cities) + " powered, " + str(entry.elektro) + "E)")
		engine.record_history(state, -1, "Match finished: " + str(standings[0].player_name) + " wins!", ", ".join(standing_parts), "end_game")
