extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const MiddleEastRules = preload("res://script/instance/rules/middle_east_rules.gd")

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
	if bool(state.get("uranium_sales_active", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[Australia] Uranium Sales sub-phase in progress; Sell or Hold Uranium" }
	var player = state.players[seat_index]
	var resource_labels = ResourceLabels.for_state(state)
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
	ResourceMarket.ensure_plant_resources(player, state.deck_id, state)
	if IndiaRules.mandatory_max_powering(state):
		var built_count_for_check = player.built_cities.size()
		var max_powerable = IndiaRules.max_powerable_cities(player, state)
		var required_powered = min(built_count_for_check, max_powerable)
		var submitted_powered = min(built_count_for_check, _submitted_powered_cities(state, player, selected_plants, fuel_allocations))
		if submitted_powered < required_powered:
			var mandatory_message = "[India] Mandatory full powering: must power at least " + str(required_powered) + " cities (max powerable " + str(max_powerable) + " of " + str(built_count_for_check) + " connected cities); submitted " + str(submitted_powered)
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = mandatory_message }
	var plant_resources = player.get("plant_resources", {})
	var powered_count = 0
	var fired_plants = []
	var fired_plant_numbers = []
	var fuel_burned = {}
	var garbage_efficiency_notes = []
	var garbage_extra_cost = IndiaRules.garbage_extra_firing_cost(state)
	for plant_number in selected_plants:
		var numeric_plant = int(plant_number)
		if not player.plants.has(numeric_plant) or fired_plant_numbers.has(numeric_plant):
			continue
		var plant = VW.Database.get_plant_for_state(state, numeric_plant)
		if plant == null:
			continue
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var allocation = fuel_allocations.get(plant_key, null) if typeof(fuel_allocations) == TYPE_DICTIONARY and fuel_allocations.has(plant_key) else null
		var burned = _resolve_plant_fuel_from_tokens(plant, tokens, allocation, state)
		if bool(burned.fired):
			var remaining_tokens = []
			for token_index in range(tokens.size()):
				if not burned.consumed_indices.has(token_index):
					remaining_tokens.append(str(tokens[token_index]))
			plant_resources[plant_key] = remaining_tokens
			powered_count += int(plant.cities_powered)
			fired_plants.append("#" + str(plant.number))
			fired_plant_numbers.append(numeric_plant)
			if garbage_extra_cost > 0 and not bool(plant.is_hybrid) and str(plant.fuel_type) == "garbage":
				garbage_efficiency_notes.append("Plant #" + str(plant.number) + " burned " + str(IndiaRules.required_fuel_cost(plant, state)) + " Garbage (+" + str(garbage_extra_cost) + " low-efficiency rule)")
			for fuel_key in burned.used.keys():
				fuel_burned[fuel_key] = int(fuel_burned.get(fuel_key, 0)) + int(burned.used[fuel_key])
	var coal_burned = int(fuel_burned.get("coal", 0))
	var coal_storage_note = ""
	if coal_burned > 0 and RechargedRules.usa_coal_storage_active(state):
		var stored_coal = RechargedRules.add_coal_to_storage(state, coal_burned)
		coal_storage_note = "; Coal Storage Space: +" + str(stored_coal) + " coal (" + str(RechargedRules.coal_storage_count(state)) + " total)"
	ResourceMarket.sync_stored_resources_from_plants(player)
	var capped_powered = min(powered_count, player.built_cities.size())
	player["last_powered_cities"] = capped_powered
	var before_elektro = int(player.elektro)
	var payout = 0
	var bonus_note = ""
	var cash_bureaucracy = IndiaRules.cash_bureaucracy_active(state)
	if cash_bureaucracy:
		var has_income_bonus = str(player.control_mode) == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_INCOME_PLUS_1)
		var bonus = 1 if has_income_bonus else 0
		var payout_index = clamp(capped_powered + bonus, 0, BUREAUCRACY_PAYOUTS.size() - 1)
		payout = BUREAUCRACY_PAYOUTS[payout_index]
		if has_income_bonus:
			bonus_note = "; Slot 5 [Income +1 Tier]: tier " + str(capped_powered) + " -> " + str(payout_index)
	var outage_note = ""
	if IndiaRules.outage_penalty_applies(state):
		var outage_penalty = IndiaRules.outage_penalty_for_player(player)
		var payout_before_penalty = payout
		payout = max(0, payout - outage_penalty)
		outage_note = "; [India] Grid Outage penalty: -" + str(outage_penalty) + "E (3E x " + str(player.built_cities.size()) + " cities)"
		engine.record_history(state, seat_index, "[India] Grid Outage penalty: -" + str(outage_penalty) + "E (3E x " + str(player.built_cities.size()) + " cities)", "Phase 5 payout " + str(payout_before_penalty) + "E minus " + str(outage_penalty) + "E = " + str(payout) + "E (floored at 0)", "grid_outage_penalty", {
			elektro_delta = payout - payout_before_penalty
		})
	if cash_bureaucracy:
		player.elektro += payout
	var fired_text = ", ".join(fired_plants) if not fired_plants.is_empty() else "none"
	var burned_parts = []
	for fuel_key in ["coal", "oil", "garbage", "uranium"]:
		var count = int(fuel_burned.get(fuel_key, 0))
		if count > 0:
			burned_parts.append(str(count) + " " + ResourceLabels.log_name(fuel_key, resource_labels))
	var burned_text = ", ".join(burned_parts) if not burned_parts.is_empty() else "none"
	var garbage_efficiency_note = ""
	if not garbage_efficiency_notes.is_empty():
		garbage_efficiency_note = "; Garbage efficiency: " + "; ".join(garbage_efficiency_notes)
	var summary_text = "Powered " + str(capped_powered) + " cities" + ((" (end game)" if not cash_bureaucracy else " for +" + str(payout) + " elektro"))
	var detail_text = "Fired: " + fired_text + "; Fuel burned: " + burned_text + garbage_efficiency_note + bonus_note + coal_storage_note + outage_note + "; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro"
	var burned_delta = {}
	for fuel_key in fuel_burned.keys():
		var used_amount = int(fuel_burned[fuel_key])
		if used_amount > 0:
			burned_delta[fuel_key] = -used_amount
	engine.record_history(state, seat_index, summary_text, detail_text, "power_plants", {
		powered_plants = fired_plant_numbers,
		powered_cities = capped_powered,
		elektro_delta = payout if cash_bureaucracy else 0,
		resources_delta = burned_delta
	})
	engine._advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _submitted_powered_cities(state, player, selected_plants, fuel_allocations):
	if player == null:
		return 0
	var simulated_player = player.duplicate(true)
	ResourceMarket.ensure_plant_resources(simulated_player, state.deck_id, state)
	var simulated_resources = simulated_player.get("plant_resources", {})
	var simulated_fired = []
	var powered_count = 0
	for plant_number in selected_plants:
		var numeric_plant = int(plant_number)
		if not simulated_player.plants.has(numeric_plant) or simulated_fired.has(numeric_plant):
			continue
		var plant = VW.Database.get_plant_for_state(state, numeric_plant)
		if plant == null:
			continue
		var plant_key = str(numeric_plant)
		var tokens = simulated_resources.get(plant_key, [])
		var allocation = fuel_allocations.get(plant_key, null) if typeof(fuel_allocations) == TYPE_DICTIONARY and fuel_allocations.has(plant_key) else null
		var burned = _resolve_plant_fuel_from_tokens(plant, tokens, allocation, state)
		if bool(burned.fired):
			var remaining_tokens = []
			for token_index in range(tokens.size()):
				if not burned.consumed_indices.has(token_index):
					remaining_tokens.append(str(tokens[token_index]))
			simulated_resources[plant_key] = remaining_tokens
			powered_count += int(plant.cities_powered)
			simulated_fired.append(numeric_plant)
	return powered_count

static func max_powerable_cities(player, state):
	return IndiaRules.max_powerable_cities(player, state)

static func _resolve_plant_fuel(plant, available_resources, state = null):
	if plant == null:
		return { fired = false, used = {} }
	if state != null and AustraliaRules.is_uranium_mine(state, int(plant.number)):
		return { fired = false, used = {} }
	if plant.is_ecological:
		return { fired = true, used = {} }
	var needed = IndiaRules.required_fuel_cost(plant, state)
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

static func can_power_plant_with_resources(plant, available_resources, state = null):
	return bool(_resolve_plant_fuel(plant, available_resources, state).fired)

static func can_power_plant_with_tokens(plant, tokens, state = null):
	return bool(_resolve_plant_fuel_from_tokens(plant, tokens, null, state).fired)

static func _resolve_plant_fuel_from_tokens(plant, tokens, allocation = null, state = null):
	if plant == null:
		return { fired = false, used = {}, consumed_indices = [] }
	if state != null and AustraliaRules.is_uranium_mine(state, int(plant.number)):
		return { fired = false, used = {}, consumed_indices = [] }
	if bool(plant.is_ecological):
		return { fired = true, used = {}, consumed_indices = [] }
	var needed = IndiaRules.required_fuel_cost(plant, state)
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
		var resolved = _resolve_plant_fuel(plant, token_counts, state)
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
	ResourceMarket.ensure_plant_resources(player, deck_id, state)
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
		var plant = VW.Database.get_plant_for_state(state, numeric_plant)
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var allocation = fuel_allocations.get(plant_key, null) if typeof(fuel_allocations) == TYPE_DICTIONARY and fuel_allocations.has(plant_key) else null
		var resolved = _resolve_plant_fuel_from_tokens(plant, tokens, allocation, state)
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
	if IndiaRules.cash_bureaucracy_active(state):
		var has_income_bonus = str(player.get("control_mode", "")) == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_INCOME_PLUS_1)
		var bonus = 1 if has_income_bonus else 0
		var payout_index = clamp(capped_powered + bonus, 0, BUREAUCRACY_PAYOUTS.size() - 1)
		payout = BUREAUCRACY_PAYOUTS[payout_index]
	var grid_outage_penalty = 0
	if IndiaRules.outage_penalty_applies(state):
		grid_outage_penalty = IndiaRules.outage_penalty_for_player(player)
		payout = max(0, payout - grid_outage_penalty)
	return {
		fired_plants = fired_plants,
		used_resources = used_total,
		remaining_resources = remaining,
		plant_consumed_indices = plant_consumed_indices,
		powered_cities_raw = powered_cities_raw,
		capped_powered = capped_powered,
		built_cities = built_cities_count,
		payout = payout,
		grid_outage_penalty = grid_outage_penalty
	}

static func find_move_targets_for_resource(player, deck_id, from_plant, resource_type, state = null):
	var targets = []
	if player == null or str(resource_type) == "":
		return targets
	var source_number = int(from_plant)
	ResourceMarket.ensure_plant_resources(player, deck_id, state)
	for owned_number in player.get("plants", []):
		var candidate_number = int(owned_number)
		if candidate_number == source_number:
			continue
		if ResourceMarket.can_store_resource_on_plant(player, deck_id, candidate_number, resource_type, 1, state):
			targets.append(candidate_number)
	return targets

static func can_move_resource(player, deck_id, from_plant, to_plant, resource_type = "", slot_index = -1, state = null):
	if player == null:
		return { allowed = false, reason = "Invalid player", resource = "", slot_index = -1 }
	var source_number = int(from_plant)
	var target_number = int(to_plant)
	if state != null and AustraliaRules.is_uranium_mine(state, target_number):
		return { allowed = false, reason = "Uranium Mines cannot store fuel", resource = "", slot_index = -1 }
	if source_number <= 0 or target_number <= 0 or source_number == target_number:
		return { allowed = false, reason = "Select two different owned plants", resource = "", slot_index = -1 }
	var owned_plants = player.get("plants", [])
	if not owned_plants.has(source_number) or not owned_plants.has(target_number):
		return { allowed = false, reason = "Both plants must be owned by the active player", resource = "", slot_index = -1 }
	ResourceMarket.ensure_plant_resources(player, deck_id, state)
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
	var target_plant = ResourceMarket._resolve_plant_definition(deck_id, target_number, state)
	if not ResourceMarket.plant_accepts_resource(target_plant, resolved_resource):
		return { allowed = false, reason = "Plant #" + str(target_number) + " does not accept " + resolved_resource, resource = resolved_resource, slot_index = resolved_slot }
	var target_tokens = plant_resources.get(str(target_number), [])
	if target_tokens.size() >= ResourceMarket.plant_storage_capacity(target_plant):
		return { allowed = false, reason = "Plant #" + str(target_number) + " storage is full", resource = resolved_resource, slot_index = resolved_slot }
	return { allowed = true, reason = "", resource = resolved_resource, slot_index = resolved_slot }

static func _handle_move_resource(state, seat_index, parameters, engine):
	if bool(state.get("uranium_sales_active", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[Australia] Uranium Sales sub-phase in progress; Sell or Hold Uranium" }
	var player = state.players[seat_index]
	var from_plant = int(parameters.get("from_plant", 0))
	var to_plant = int(parameters.get("to_plant", 0))
	var resource_type = str(parameters.get("resource", ""))
	var slot_index = int(parameters.get("slot_index", -1))
	var validation = can_move_resource(player, state.deck_id, from_plant, to_plant, resource_type, slot_index, state)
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
	var resource_labels = ResourceLabels.for_state(state)
	var summary_text = "Moved 1 " + ResourceLabels.log_name(resolved_resource, resource_labels) + " from Plant #" + str(from_plant) + " to Plant #" + str(to_plant)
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
	if bool(state.get("uranium_sales_active", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[Australia] Uranium Sales sub-phase in progress; Sell or Hold Uranium" }
	var player = state.players[seat_index]
	if IndiaRules.mandatory_max_powering(state):
		var built_count_for_check = player.built_cities.size()
		var max_powerable = IndiaRules.max_powerable_cities(player, state)
		var required_powered = min(built_count_for_check, max_powerable)
		if required_powered > 0:
			var mandatory_message = "[India] Mandatory full powering: cannot pass Phase 5 while you can power " + str(required_powered) + " cities (max powerable " + str(max_powerable) + " of " + str(built_count_for_check) + " connected cities)"
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = mandatory_message }
	player["last_powered_cities"] = 0
	var before_elektro = int(player.elektro)
	var cash_bureaucracy = IndiaRules.cash_bureaucracy_active(state)
	var payout = BUREAUCRACY_PAYOUTS[0] if cash_bureaucracy else 0
	var outage_note = ""
	if IndiaRules.outage_penalty_applies(state):
		var outage_penalty = IndiaRules.outage_penalty_for_player(player)
		var payout_before_penalty = payout
		payout = max(0, payout - outage_penalty)
		outage_note = "; [India] Grid Outage penalty: -" + str(outage_penalty) + "E (3E x " + str(player.built_cities.size()) + " cities)"
		engine.record_history(state, seat_index, "[India] Grid Outage penalty: -" + str(outage_penalty) + "E (3E x " + str(player.built_cities.size()) + " cities)", "Phase 5 payout " + str(payout_before_penalty) + "E minus " + str(outage_penalty) + "E = " + str(payout) + "E (floored at 0)", "grid_outage_penalty", {
			elektro_delta = payout - payout_before_penalty
		})
	if cash_bureaucracy:
		player.elektro += payout
	var summary_text = "Passed Phase 5" + ((" (+" + str(payout) + " elektro)") if cash_bureaucracy else " (end game)")
	var detail_text = "Passed Bureaucracy; Powered 0 cities" + outage_note + "; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro"
	engine.record_history(state, seat_index, summary_text, detail_text, "pass_phase", {
		powered_plants = [],
		powered_cities = 0,
		elektro_delta = payout if cash_bureaucracy else 0,
		resources_delta = {}
	})
	engine._advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _consume_fuel_for_plant_with_detail(player, plant, state = null):
	var stored = player.stored_resources
	var resolved = _resolve_plant_fuel(plant, stored, state)
	if not bool(resolved.fired):
		return { fired = false, used = {} }
	for fuel_key in resolved.used.keys():
		stored[fuel_key] = int(stored.get(fuel_key, 0)) - int(resolved.used[fuel_key])
	return resolved

static func _consume_fuel_for_plant(player, plant, state = null):
	return bool(_consume_fuel_for_plant_with_detail(player, plant, state).fired)


static func _restock_dual_markets(state, engine, count_info, resource_labels, map_rule_overrides):
	var north_market = state.resource_markets.get(KoreaRules.MARKET_NORTH, {})
	var south_market = state.resource_markets.get(KoreaRules.MARKET_SOUTH, {})
	var resource_names = ["coal", "oil", "garbage", "uranium"]
	var north_rates = KoreaRules.refill_rates_for_step(count_info, KoreaRules.MARKET_NORTH, int(state.step))
	var south_rates = KoreaRules.refill_rates_for_step(count_info, KoreaRules.MARKET_SOUTH, int(state.step))
	var north_parts = []
	var south_parts = []
	var refill_delta = {}
	for resource_index in range(4):
		var resource_type = resource_names[resource_index]
		var resource_label = ResourceLabels.log_name(resource_type, resource_labels)
		if resource_type == "uranium" and bool(state.get("uranium_restock_disabled", false)):
			var north_halted_stock = ResourceMarket.total_stock(north_market, resource_type)
			var south_halted_stock = ResourceMarket.total_stock(south_market, resource_type)
			north_parts.append(resource_label + " +0 (" + str(north_halted_stock) + ") (" + RechargedRules.phase_out_status_label(state) + ": " + resource_label + " halted)")
			south_parts.append(resource_label + " +0 (" + str(south_halted_stock) + ") (" + RechargedRules.phase_out_status_label(state) + ": " + resource_label + " halted)")
			continue
		var held = 0
		for player in state.players:
			held += int(player.stored_resources.get(resource_type, 0))
		var resource_max_supply = ResourceMarket.max_supply_for(map_rule_overrides, resource_type)
		var north_before = ResourceMarket.total_stock(north_market, resource_type)
		var south_before = ResourceMarket.total_stock(south_market, resource_type)
		ResourceMarket.restock(north_market, resource_type, int(north_rates[resource_index]), held, resource_max_supply, south_before)
		var north_after = ResourceMarket.total_stock(north_market, resource_type)
		var north_added = north_after - north_before
		ResourceMarket.restock(south_market, resource_type, int(south_rates[resource_index]), held, resource_max_supply, north_after)
		var south_after = ResourceMarket.total_stock(south_market, resource_type)
		var south_added = south_after - south_before
		north_parts.append(resource_label + " +" + str(north_added) + " (" + str(north_after) + ")")
		south_parts.append(resource_label + " +" + str(south_added) + " (" + str(south_after) + ")")
		var total_added = north_added + south_added
		if total_added > 0:
			refill_delta[resource_type] = int(refill_delta.get(resource_type, 0)) + total_added
	var summary_text = "[Korea] Refilled North market first (" + ", ".join(north_parts) + "), then South market (" + ", ".join(south_parts) + ")"
	var detail_text = "Step " + str(state.step) + " shared supply restock: North received priority, South received remaining tokens; North rates " + str(north_rates) + ", South rates " + str(south_rates)
	engine.record_history(state, -1, summary_text, detail_text, "resource_refill", {
		resources_delta = refill_delta
	})

static func _restock_resources_and_cycle_market(state, engine):
	var map_definition = VW.Database.get_map(state.map_id)
	var count_info = engine._player_count_info(map_definition, state.players.size(), str(state.get("ruleset", "original")))
	var resource_labels = ResourceLabels.resolve(map_definition, state)
	var map_rule_overrides = map_definition.rule_overrides if map_definition != null else {}
	if KoreaRules.is_dual_market_state(state):
		_restock_dual_markets(state, engine, count_info, resource_labels, map_rule_overrides)
		PlantMarket.cycle_bureaucracy_market(state, engine)
		return
	if AustraliaRules.export_market_enabled(state):
		AustraliaRules.process_foreign_uranium_demand(state, engine)
	var refill_table = count_info.get("refill", [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]])
	var step_index = clamp(int(state.step) - 1, 0, refill_table.size() - 1)
	var rates = refill_table[step_index]
	var resource_names = ["coal", "oil", "garbage", "uranium"]
	var refill_parts = []
	var refill_delta = {}
	for idx in range(4):
		var resource_type = resource_names[idx]
		var resource_label = ResourceLabels.log_name(resource_type, resource_labels)
		if resource_type == "uranium" and AustraliaRules.export_market_enabled(state):
			refill_parts.append(resource_label + " +0 (" + str(AustraliaRules.export_market_token_count(state)) + " export) (foreign demand applied on Uranium Export Market)")
			continue
		if resource_type == "uranium" and bool(state.get("uranium_restock_disabled", false)):
			var halted_stock = ResourceMarket.total_stock(state.resource_market, resource_type)
			refill_parts.append(resource_label + " +0 (" + str(halted_stock) + ") (" + RechargedRules.phase_out_status_label(state) + ": " + resource_label + " halted)")
			continue
		var held = 0
		for player in state.players:
			held += int(player.stored_resources.get(resource_type, 0))
		var before_stock = ResourceMarket.total_stock(state.resource_market, resource_type)
		var storage_before = int(state.get("usa_coal_storage", 0))
		var resource_max_supply = ResourceMarket.max_supply_for(map_rule_overrides, resource_type)
		ResourceMarket.restock(state.resource_market, resource_type, int(rates[idx]), held, resource_max_supply, 0, map_rule_overrides)
		var after_stock = ResourceMarket.total_stock(state.resource_market, resource_type)
		var added_amount = after_stock - before_stock
		if resource_type == "oil" and MiddleEastRules.oil_relocation_enabled(state) and added_amount < int(rates[idx]):
			var missing_oil = int(rates[idx]) - added_amount
			var relocated_oil = MiddleEastRules.relocate_oil_tokens_to_space_one(state, missing_oil, engine)
			if relocated_oil > 0:
				refill_parts.append(resource_label + " relocated " + str(relocated_oil) + " -> Space 1 (unlimited)")
		if resource_type == "coal" and RechargedRules.usa_coal_storage_active(state):
			var from_storage = min(added_amount, storage_before)
			state["usa_coal_storage"] = storage_before - from_storage
			if from_storage > 0:
				refill_parts.append(resource_label + " +" + str(added_amount) + " (" + str(after_stock) + ", " + str(from_storage) + " from Coal Storage Space)")
			else:
				refill_parts.append(resource_label + " +" + str(added_amount) + " (" + str(after_stock) + ")")
		else:
			refill_parts.append(resource_label + " +" + str(added_amount) + " (" + str(after_stock) + ")")
		if added_amount > 0:
			refill_delta[resource_type] = added_amount
	engine.record_history(state, -1, "Refilled resource market (Step " + str(state.step) + ")", "Added: " + ", ".join(refill_parts), "resource_refill", {
		resources_delta = refill_delta
	})
	PlantMarket.cycle_bureaucracy_market(state, engine)

static func _all_active_region_cities_occupied(state, map_definition):
	if map_definition == null:
		return false
	var active_lookup = {}
	for raw_region_id in state.get("active_regions", []):
		active_lookup[str(raw_region_id)] = true
	if active_lookup.is_empty():
		return false
	var occupancy = state.get("city_occupancy", {})
	if typeof(occupancy) != TYPE_DICTIONARY:
		return false
	var active_city_count = 0
	for city_id in map_definition.cities.keys():
		var city_definition = map_definition.cities[city_id]
		if typeof(city_definition) != TYPE_DICTIONARY:
			continue
		if not active_lookup.has(str(city_definition.get("region_id", ""))):
			continue
		active_city_count += 1
		var occupants = occupancy.get(city_id, [])
		if typeof(occupants) != TYPE_ARRAY or occupants.is_empty():
			return false
	return active_city_count > 0

static func _finalize_phase_four(state, engine):
	var map_definition = VW.Database.get_map(state.map_id)
	var count_info = engine._player_count_info(map_definition, state.players.size(), str(state.get("ruleset", "original")))
	var max_cities = engine._max_connected_cities(state)
	var step_two_cities = int(count_info.get("step_two_cities", 7))
	var all_cities_occupied = false
	var remove_lowest_without_replacement = false
	if map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY:
		if bool(map_definition.rule_overrides.get("step_two_when_all_cities_occupied", false)):
			all_cities_occupied = _all_active_region_cities_occupied(state, map_definition)
		remove_lowest_without_replacement = PlantMarket.step_two_remove_lowest_without_replacement(map_definition.rule_overrides)
	var permanent_step_one = ManhattanRules.permanent_step_one(state)
	if permanent_step_one:
		state["step"] = 1
		state["step_three_pending"] = false
	if not permanent_step_one and MiddleEastRules.step_two_city_trigger_enabled(state) and int(state.step) == 1 and (max_cities >= step_two_cities or all_cities_occupied):
		state.step = 2
		var reserve_plants = []
		var raw_reserve_plants = state.get("step_two_reserve_plants", [])
		if raw_reserve_plants is Array:
			for raw_reserve_plant in raw_reserve_plants:
				var reserve_plant_number = int(raw_reserve_plant)
				if reserve_plant_number > 0 and not reserve_plants.has(reserve_plant_number):
					reserve_plants.append(reserve_plant_number)
		reserve_plants.sort()
		if not reserve_plants.is_empty():
			var injected_draw_pile = []
			var reserve_labels = []
			for reserve_plant_number in reserve_plants:
				injected_draw_pile.append(reserve_plant_number)
				reserve_labels.append("#" + str(reserve_plant_number))
			for existing_card in state.draw_pile:
				injected_draw_pile.append(existing_card)
			state["draw_pile"] = injected_draw_pile
			state["step_two_reserve_plants"] = []
			var reserve_map_definition = VW.Database.get_map(state.map_id)
			var map_name = reserve_map_definition.display_name if reserve_map_definition != null else str(state.get("map_id", "")).capitalize()
			var injection_summary = "[" + map_name + "] Step 2 Wind Power Reserve injected Plants " + ", ".join(reserve_labels) + " on top of draw deck"
			var injection_detail = "Reserve Plants " + ", ".join(reserve_labels) + " placed on top of the draw deck in ascending order before the Step 2 lowest-plant replacement draw"
			engine.record_history(state, -1, injection_summary, injection_detail, "step_two_reserve", {
				plant_number = int(reserve_plants[0])
			})
		var china_planned = ChinaRules.is_planned(state)
		var shrink_already_applied = bool(state.get("step_two_shrink_applied", false))
		var removed_lowest = -1
		if not china_planned and not shrink_already_applied:
			var combined = []
			for plant_number in state.actual_market:
				if int(plant_number) > 0:
					combined.append(int(plant_number))
			for plant_number in state.futures_market:
				if int(plant_number) > 0:
					combined.append(int(plant_number))
			combined.sort()
			if not combined.is_empty():
				removed_lowest = int(combined[0])
				state.actual_market.erase(removed_lowest)
				state.futures_market.erase(removed_lowest)
		var step_two_detail = "Max cities reached " + str(max_cities) + " (threshold " + str(step_two_cities) + ")"
		if all_cities_occupied:
			var full_map_name = map_definition.display_name if map_definition != null else str(state.get("map_id", "")).replace("_", " ").capitalize()
			step_two_detail = "All cities in active regions occupied (1+ house each); [" + full_map_name + "] full-map Step 2 trigger; " + step_two_detail
		if not china_planned and removed_lowest > 0:
			step_two_detail += "; removed lowest Plant #" + str(removed_lowest)
		if china_planned:
			engine.record_history(state, -1, "Step 2 triggered", step_two_detail, "step_two")
			ChinaRules.perform_step_two_replacement(state, engine)
		elif remove_lowest_without_replacement:
			if not shrink_already_applied:
				state["step_two_shrink_applied"] = true
				PlantMarket.sort_market(state, engine)
				var shrink_map_name = map_definition.display_name if map_definition != null else str(state.get("map_id", "")).capitalize()
				var shrink_configuration = PlantMarket.get_market_configuration_for_state(state)
				var shrink_summary = "[" + shrink_map_name + "] Step 2 began: removed lowest Plant #" + str(removed_lowest) + " without replacement (market reduced to " + str(int(shrink_configuration.actual)) + " Current + " + str(int(shrink_configuration.futures)) + " Future)"
				var shrink_detail = step_two_detail + "; removed lowest Current Market Plant without drawing a replacement; market is now " + str(int(shrink_configuration.actual)) + " Current + " + str(int(shrink_configuration.futures)) + " Future plants"
				engine.record_history(state, -1, shrink_summary, shrink_detail, "step_two", {
					plant_number = max(0, removed_lowest)
				})
		else:
			engine.record_history(state, -1, "Step 2 triggered", step_two_detail, "step_two")
			if removed_lowest > 0:
				state["_triggering_step_two"] = true
				PlantMarket.draw_replacement(state, max_cities, engine)
				state.erase("_triggering_step_two")
	if not ChinaRules.is_planned(state) and not permanent_step_one:
		PlantMarket.finalize_step_three_if_pending(state, engine)
	var end_game_cities = engine.end_game_city_threshold(state, map_definition)
	if max_cities >= end_game_cities and not bool(state.end_game_triggered):
		state.end_game_triggered = true
		engine.record_history(state, -1, "End game triggered", "Max cities reached " + str(max_cities) + " (threshold " + str(end_game_cities) + "); final Bureaucracy next", "end_game_trigger")
	if IndiaRules.grid_outage_enabled(state):
		var player_count = state.players.size()
		var outage_threshold = IndiaRules.outage_threshold(player_count)
		var new_cities_built = int(state.get("round_new_cities_built", 0))
		var outage_triggered = new_cities_built > outage_threshold
		state["grid_outage_active"] = outage_triggered
		var map_label = map_definition.display_name if map_definition != null else str(state.get("map_id", "")).capitalize()
		if outage_triggered:
			var outage_summary = "[" + map_label + "] Grid Power Outage triggered (" + str(new_cities_built) + " new cities built > 2 * " + str(player_count) + " players): all players lose 3E per connected city in Phase 5"
			var outage_detail = "Round " + str(state.get("round_number", 1)) + " Phase 4 built " + str(new_cities_built) + " new cities across all players; outage threshold is more than " + str(outage_threshold)
			engine.record_history(state, -1, outage_summary, outage_detail, "grid_outage")
			if bool(state.get("end_game_triggered", false)):
				state["final_round_cash_bureaucracy"] = true
				var final_outage_summary = "[" + map_label + "] Final-round Grid Power Outage triggered: resolving cash Bureaucracy with penalty before final standings"
				var final_outage_detail = "Game end and Grid Power Outage both occurred in Round " + str(state.get("round_number", 1)) + " Phase 4; Phase 5 pays normal city income minus 3E per connected city before final standings"
				engine.record_history(state, -1, final_outage_summary, final_outage_detail, "grid_outage")
			else:
				state["final_round_cash_bureaucracy"] = false
		else:
			state["final_round_cash_bureaucracy"] = false

static func _handle_sell_uranium(state, seat_index, parameters, engine):
	if not AustraliaRules.export_market_enabled(state):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[Australia] No Uranium Export Market on this map" }
	if not bool(state.get("uranium_sales_active", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[Australia] No Uranium Sales sub-phase is active" }
	var sell_result = AustraliaRules.sell_or_hold_uranium(state, seat_index, parameters, engine)
	if not bool(sell_result.get("accepted", false)):
		return sell_result
	if AustraliaRules.uranium_sales_pending_seats(state).is_empty():
		AustraliaRules.finish_uranium_sales_subphase(state, engine)
		var resolved_engine = engine if engine != null else load("res://script/instance/rules/game_engine.gd")
		if bool(state.get("end_game_triggered", false)):
			_finalize_end_game(state, resolved_engine)
		else:
			resolved_engine._complete_phase_five_round(state)
	return sell_result

static func _finalize_end_game(state, engine):
	if AustraliaRules.export_market_enabled(state) and not bool(state.get("uranium_final_sales_completed", false)):
		AustraliaRules.auto_resolve_final_uranium_sales(state, engine)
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
