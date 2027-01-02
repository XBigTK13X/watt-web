extends RefCounted

const EXPORT_MARKET_SPACE_COUNT = 12
const CO2_TAX_MAX_SHIFT_TOKENS = 6
const STANDARD_RESOURCE_KEYS = ["coal", "oil", "garbage"]

static func _map_definition_for_state(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return null
	if VW == null or VW.Database == null:
		return null
	return VW.Database.get_map(str(state.get("map_id", "")))

static func _rule_overrides_for_map(map_definition):
	if map_definition == null or typeof(map_definition.rule_overrides) != TYPE_DICTIONARY:
		return {}
	return map_definition.rule_overrides

static func rule_overrides(state):
	return _rule_overrides_for_map(_map_definition_for_state(state))

static func allow_non_adjacent_regions_for_map(map_definition):
	return bool(_rule_overrides_for_map(map_definition).get("allow_non_adjacent_regions", false))

static func allow_non_adjacent_regions(state):
	return allow_non_adjacent_regions_for_map(_map_definition_for_state(state))

static func uranium_mines_enabled_for_overrides(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(rule_overrides.get("nuclear_plants_are_uranium_mines", false))

static func uranium_mines_enabled_for_map(map_definition):
	return uranium_mines_enabled_for_overrides(_rule_overrides_for_map(map_definition))

static func uranium_mines_enabled(state):
	return uranium_mines_enabled_for_map(_map_definition_for_state(state))

static func export_market_enabled_for_map(map_definition):
	return uranium_mines_enabled_for_map(map_definition)

static func export_market_enabled(state):
	return uranium_mines_enabled(state)

static func step_three_co2_tax_enabled_for_overrides(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(rule_overrides.get("step_three_co2_tax", false))

static func step_three_co2_tax_enabled_for_map(map_definition):
	return step_three_co2_tax_enabled_for_overrides(_rule_overrides_for_map(map_definition))

static func step_three_co2_tax_enabled(state):
	return step_three_co2_tax_enabled_for_map(_map_definition_for_state(state))

static func global_connection_cost_cap_for_overrides(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return 0
	return max(0, int(rule_overrides.get("global_connection_cost_cap", 0)))

static func global_connection_cost_cap_for_map(map_definition):
	return global_connection_cost_cap_for_overrides(_rule_overrides_for_map(map_definition))

static func global_connection_cost_cap(state):
	return global_connection_cost_cap_for_map(_map_definition_for_state(state))

static func is_uranium_mine_definition(plant_definition):
	if plant_definition == null:
		return false
	if bool(plant_definition.is_ecological):
		return false
	return str(plant_definition.fuel_type).strip_edges().to_lower() == "uranium"

static func is_uranium_mine(state, plant_number):
	if not uranium_mines_enabled(state):
		return false
	if VW == null or VW.Database == null:
		return false
	var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
	return is_uranium_mine_definition(plant_definition)

static func _mine_number(raw_mine):
	if typeof(raw_mine) == TYPE_DICTIONARY:
		return int(raw_mine.get("number", raw_mine.get("plant_number", 0)))
	return int(raw_mine)

static func owned_uranium_mines(player, state):
	var mines = []
	if player == null or typeof(player) != TYPE_DICTIONARY:
		return mines
	var raw_mines = player.get("uranium_mines", [])
	if typeof(raw_mines) == TYPE_ARRAY:
		for raw_mine in raw_mines:
			var mine_number = _mine_number(raw_mine)
			if mine_number > 0 and not mines.has(mine_number):
				mines.append(mine_number)
	if state != null and uranium_mines_enabled(state):
		var owned_plants = player.get("plants", [])
		if typeof(owned_plants) == TYPE_ARRAY:
			for raw_plant in owned_plants:
				var plant_number = int(raw_plant)
				if plant_number > 0 and not mines.has(plant_number) and is_uranium_mine(state, plant_number):
					mines.append(plant_number)
	mines.sort()
	return mines

static func regular_plant_numbers(player, state):
	var regular_plants = []
	if player == null or typeof(player) != TYPE_DICTIONARY:
		return regular_plants
	var mine_lookup = {}
	for mine_number in owned_uranium_mines(player, state):
		mine_lookup[str(mine_number)] = true
	var owned_plants = player.get("plants", [])
	if typeof(owned_plants) != TYPE_ARRAY:
		return regular_plants
	for raw_plant in owned_plants:
		var plant_number = int(raw_plant)
		if plant_number <= 0:
			continue
		if mine_lookup.has(str(plant_number)):
			continue
		if state != null and is_uranium_mine(state, plant_number):
			continue
		regular_plants.append(plant_number)
	return regular_plants

static func effective_cities_powered(state, plant_definition):
	if plant_definition == null:
		return 0
	if uranium_mines_enabled(state) and is_uranium_mine_definition(plant_definition):
		return 0
	return int(plant_definition.cities_powered)

static func uranium_units(player, state):
	var total_units = 0
	if player == null or state == null:
		return total_units
	for mine_number in owned_uranium_mines(player, state):
		if VW == null or VW.Database == null:
			break
		var plant_definition = VW.Database.get_plant_for_state(state, mine_number)
		if plant_definition != null:
			total_units += int(plant_definition.cities_powered)
	return total_units

static func create_uranium_export_market():
	var market = []
	for _space_index in range(EXPORT_MARKET_SPACE_COUNT):
		market.append(1)
	return market

static func _normalize_export_market(raw_market):
	var normalized = []
	for space_index in range(EXPORT_MARKET_SPACE_COUNT):
		var amount = 0
		if typeof(raw_market) == TYPE_ARRAY and space_index < raw_market.size():
			var raw_entry = raw_market[space_index]
			if typeof(raw_entry) == TYPE_DICTIONARY:
				amount = int(raw_entry.get("amount", 0))
			else:
				amount = int(raw_entry)
		normalized.append(1 if amount > 0 else 0)
	return normalized

static func ensure_uranium_export_market(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return []
	var configured = state.get("uranium_export_market", [])
	if typeof(configured) != TYPE_ARRAY or configured.size() != EXPORT_MARKET_SPACE_COUNT:
		var created = create_uranium_export_market()
		state["uranium_export_market"] = created
		return created
	var normalized = _normalize_export_market(configured)
	state["uranium_export_market"] = normalized
	return normalized

static func export_market_space_amount(state, space_number):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var target_space = int(space_number)
	if target_space < 1 or target_space > EXPORT_MARKET_SPACE_COUNT:
		return 0
	var market = state.get("uranium_export_market", [])
	if typeof(market) != TYPE_ARRAY or target_space > market.size():
		return 0
	var raw_entry = market[target_space - 1]
	if typeof(raw_entry) == TYPE_DICTIONARY:
		return max(0, int(raw_entry.get("amount", 0)))
	return max(0, int(raw_entry))

static func export_market_token_count(state):
	var token_count = 0
	for space_number in range(1, EXPORT_MARKET_SPACE_COUNT + 1):
		if export_market_space_amount(state, space_number) > 0:
			token_count += 1
	return token_count

static func highest_available_export_space(state):
	for space_number in range(EXPORT_MARKET_SPACE_COUNT, 0, -1):
		if export_market_space_amount(state, space_number) <= 0:
			return space_number
	return 0

static func place_export_token_on_highest_space(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var available_space = highest_available_export_space(state)
	if available_space <= 0:
		return 0
	var market = ensure_uranium_export_market(state)
	market[available_space - 1] = 1
	state["uranium_export_market"] = market
	return available_space

static func remove_cheapest_export_tokens(state, requested_count):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var remaining_count = max(0, int(requested_count))
	var removed_count = 0
	var market = ensure_uranium_export_market(state)
	for space_index in range(EXPORT_MARKET_SPACE_COUNT):
		if remaining_count <= 0:
			break
		if int(market[space_index]) <= 0:
			continue
		market[space_index] = 0
		remaining_count -= 1
		removed_count += 1
	state["uranium_export_market"] = market
	return removed_count

static func _record_history(state, engine, seat_index, summary, detail, action_type, visual_targets = {}):
	var resolved_engine = engine
	if resolved_engine == null:
		resolved_engine = load("res://script/instance/rules/game_engine.gd")
	if resolved_engine != null and resolved_engine.has_method("record_history"):
		resolved_engine.record_history(state, seat_index, summary, detail, action_type, visual_targets)

static func initialize_match_state(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	if not state.has("uranium_sales_active"):
		state["uranium_sales_active"] = false
	if not state.has("uranium_sales_pending_seats"):
		state["uranium_sales_pending_seats"] = []
	if not state.has("uranium_sales_pending_initialized"):
		state["uranium_sales_pending_initialized"] = false
	if not state.has("uranium_sales_completed_round"):
		state["uranium_sales_completed_round"] = 0
	if not state.has("uranium_final_sales_completed"):
		state["uranium_final_sales_completed"] = false
	if not state.has("co2_tax_activated"):
		state["co2_tax_activated"] = false
	if not export_market_enabled(state):
		return
	state["uranium_export_market"] = create_uranium_export_market()
	state["uranium_foreign_demand_round"] = 0
	_record_history(
		state,
		engine,
		-1,
		"[Australia] Uranium Export Market initialized: 12 spaces with 1 Uranium token on each space (export price 0E until foreign demand frees spaces)",
		"The separate Uranium Export Market tracks export price with the highest empty space number; standard resource market Uranium stays empty",
		"map_setup"
	)

static func activate_step_three_co2_tax(state, engine = null):
	if not step_three_co2_tax_enabled(state):
		return false
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if bool(state.get("co2_tax_activated", false)):
		return false
	var market = state.get("resource_market", {})
	if typeof(market) != TYPE_DICTIONARY:
		return false
	var shifted_parts = []
	for resource_type in STANDARD_RESOURCE_KEYS:
		var bins = market.get(resource_type, [])
		if typeof(bins) != TYPE_ARRAY:
			continue
		var bins_by_price = {}
		for bin_entry in bins:
			if typeof(bin_entry) != TYPE_DICTIONARY:
				continue
			bins_by_price[int(bin_entry.get("price", 0))] = bin_entry
		var remaining_to_shift = CO2_TAX_MAX_SHIFT_TOKENS
		var shifted_amount = 0
		for cheap_price in [1, 2]:
			if not bins_by_price.has(cheap_price):
				continue
			var cheap_bin = bins_by_price[cheap_price]
			var cheap_amount = int(cheap_bin.get("amount", 0))
			var moved_amount = min(cheap_amount, remaining_to_shift)
			if moved_amount > 0:
				cheap_bin["amount"] = cheap_amount - moved_amount
				remaining_to_shift -= moved_amount
				shifted_amount += moved_amount
			cheap_bin["active"] = false
		var tokens_to_place = shifted_amount
		for expensive_price in [10, 9]:
			if not bins_by_price.has(expensive_price):
				continue
			var expensive_bin = bins_by_price[expensive_price]
			expensive_bin["active"] = true
			var capacity = max(0, int(expensive_bin.get("capacity", 3)))
			var current_amount = max(0, int(expensive_bin.get("amount", 0)))
			var available_space = max(0, capacity - current_amount)
			var placed_amount = min(available_space, tokens_to_place)
			if placed_amount > 0:
				expensive_bin["amount"] = current_amount + placed_amount
				tokens_to_place -= placed_amount
		shifted_parts.append(resource_type.capitalize() + " " + str(shifted_amount))
	state["co2_tax_activated"] = true
	var summary_text = "[Australia] Step 3 CO2 Tax: disabled spaces 1-2, unlocked spaces 9-10, shifted cheapest tokens"
	var detail_text = "Moved up to 6 cheapest tokens per resource from spaces 1-2 to spaces 9-10: " + ", ".join(shifted_parts) + "; spaces 1-2 are now permanently disabled and spaces 9-10 are active"
	_record_history(state, engine, -1, summary_text, detail_text, "co2_tax")
	return true

static func _refill_table_for_state(state):
	var map_definition = _map_definition_for_state(state)
	if map_definition == null:
		return []
	var players = state.get("players", [])
	var seat_count = players.size() if typeof(players) == TYPE_ARRAY else 0
	var count_info = map_definition.player_count_info.get(str(seat_count), {})
	if typeof(count_info) != TYPE_DICTIONARY:
		return []
	var refill_table = count_info.get("refill", [])
	if typeof(refill_table) != TYPE_ARRAY:
		return []
	return refill_table

static func process_foreign_uranium_demand(state, engine = null):
	if not export_market_enabled(state):
		return 0
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var current_round = int(state.get("round_number", 1))
	if int(state.get("uranium_foreign_demand_round", 0)) == current_round:
		return 0
	var refill_table = _refill_table_for_state(state)
	var current_step = int(state.get("step", 1))
	var demand_rate = 0
	if not refill_table.is_empty():
		var step_index = clamp(current_step - 1, 0, refill_table.size() - 1)
		var step_rates = refill_table[step_index]
		if typeof(step_rates) == TYPE_ARRAY and step_rates.size() > 3:
			demand_rate = abs(int(step_rates[3]))
	var removed_count = remove_cheapest_export_tokens(state, demand_rate)
	state["uranium_foreign_demand_round"] = current_round
	var summary_text = "[Australia] Foreign Uranium demand removed " + str(removed_count) + " token(s) from cheapest export spaces"
	var detail_text = "Step " + str(current_step) + " foreign demand rate -" + str(demand_rate) + "; Uranium Export Market now holds " + str(export_market_token_count(state)) + "/12 token(s)"
	_record_history(state, engine, -1, summary_text, detail_text, "foreign_uranium_demand")
	return removed_count

static func uranium_sales_pending_seats(state):
	var pending_seats = []
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return pending_seats
	var raw_pending = state.get("uranium_sales_pending_seats", [])
	if typeof(raw_pending) == TYPE_ARRAY:
		for raw_seat in raw_pending:
			pending_seats.append(int(raw_seat))
	return pending_seats

static func _compute_pending_sellers(state):
	var pending_seats = []
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return pending_seats
	var turn_order = state.get("turn_order", [])
	var players = state.get("players", [])
	if typeof(turn_order) == TYPE_ARRAY and typeof(players) == TYPE_ARRAY:
		for order_position in range(turn_order.size() - 1, -1, -1):
			var seat_index = int(turn_order[order_position])
			if seat_index < 0 or seat_index >= players.size():
				continue
			var player = players[seat_index]
			if owned_uranium_mines(player, state).size() > 0:
				pending_seats.append(seat_index)
	return pending_seats

static func ensure_uranium_sales_pending_seats(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return []
	if not bool(state.get("uranium_sales_active", false)):
		return uranium_sales_pending_seats(state)
	if bool(state.get("uranium_sales_pending_initialized", false)):
		return uranium_sales_pending_seats(state)
	var configured_seats = uranium_sales_pending_seats(state)
	if not configured_seats.is_empty():
		state["uranium_sales_pending_initialized"] = true
		return configured_seats
	var computed_seats = _compute_pending_sellers(state)
	state["uranium_sales_pending_seats"] = computed_seats
	state["uranium_sales_pending_initialized"] = true
	return computed_seats

static func active_sales_seat(state):
	var pending_seats = ensure_uranium_sales_pending_seats(state)
	if pending_seats.is_empty():
		return -1
	return int(pending_seats[0])

static func begin_uranium_sales(state, engine = null):
	if not export_market_enabled(state):
		return false
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	ensure_uranium_export_market(state)
	if bool(state.get("uranium_sales_active", false)):
		return true
	var current_round = int(state.get("round_number", 1))
	if int(state.get("uranium_sales_completed_round", 0)) == current_round:
		return false
	var pending_seats = _compute_pending_sellers(state)
	if pending_seats.is_empty():
		return false
	state["uranium_sales_active"] = true
	state["uranium_sales_pending_seats"] = pending_seats
	state["uranium_sales_pending_initialized"] = true
	_record_history(
		state,
		engine,
		-1,
		"[Australia] Uranium Sales sub-phase started in reverse turn order (" + str(pending_seats.size()) + " mine owner(s))",
		"Each mine owner sells all Uranium output or holds; 1 token per owned mine is placed on the highest available export spaces after selling",
		"uranium_sales"
	)
	return true

static func finish_uranium_sales_subphase(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	state["uranium_sales_active"] = false
	state["uranium_sales_pending_seats"] = []
	state["uranium_sales_pending_initialized"] = false
	state["uranium_sales_completed_round"] = int(state.get("round_number", 1))
	if bool(state.get("end_game_triggered", false)):
		state["uranium_final_sales_completed"] = true
	process_foreign_uranium_demand(state, engine)

static func sell_or_hold_uranium(state, seat_index, parameters, engine = null):
	if not export_market_enabled(state):
		return { accepted = false, error_code = "ILLEGAL_ACTION", message = "[Australia] No Uranium Export Market on this map" }
	if not bool(state.get("uranium_sales_active", false)):
		return { accepted = false, error_code = "ILLEGAL_ACTION", message = "[Australia] No Uranium Sales sub-phase is active" }
	var pending_seats = ensure_uranium_sales_pending_seats(state)
	if pending_seats.is_empty() or int(pending_seats[0]) != int(seat_index):
		return { accepted = false, error_code = "NOT_YOUR_TURN", message = "Not your Uranium Sales turn" }
	var players = state.get("players", [])
	if int(seat_index) < 0 or int(seat_index) >= players.size():
		return { accepted = false, error_code = "ILLEGAL_ACTION", message = "Invalid Uranium seller seat" }
	var player = players[int(seat_index)]
	var mines = owned_uranium_mines(player, state)
	if mines.is_empty():
		return { accepted = false, error_code = "ILLEGAL_ACTION", message = "[Australia] No Uranium Mines owned" }
	var should_sell = true
	if parameters != null and typeof(parameters) == TYPE_DICTIONARY and parameters.has("sell"):
		should_sell = bool(parameters.get("sell"))
	var remaining_pending = pending_seats.duplicate()
	remaining_pending.remove_at(0)
	state["uranium_sales_pending_seats"] = remaining_pending
	if should_sell:
		ensure_uranium_export_market(state)
		var units = uranium_units(player, state)
		var export_price = highest_available_export_space(state)
		var payout = units * export_price
		var before_elektro = int(player.get("elektro", 0))
		player["elektro"] = before_elektro + payout
		var placed_tokens = 0
		for _mine_number in mines:
			if place_export_token_on_highest_space(state) > 0:
				placed_tokens += 1
		var summary_text = "[Australia] Sold " + str(units) + " Uranium units at " + str(export_price) + "E/unit = +" + str(payout) + "E (placed " + str(placed_tokens) + " token(s) on Uranium export track)"
		var detail_text = "Owned Uranium Mines: " + str(mines) + "; Elektro: " + str(before_elektro) + " -> " + str(int(player.get("elektro", 0))) + "; export track " + str(export_market_token_count(state)) + "/12 full; next export price " + str(highest_available_export_space(state)) + "E"
		_record_history(state, engine, seat_index, summary_text, detail_text, "sell_uranium", {
			elektro_delta = payout
		})
		return { accepted = true, error_code = "", message = summary_text, detail = detail_text, action_type = "sell_uranium", history_recorded = true }
	var hold_summary = "[Australia] Held Uranium (no sale)"
	var hold_detail = "Owned Uranium Mines: " + str(mines) + "; Elektro kept: " + str(int(player.get("elektro", 0))) + "; export price " + str(highest_available_export_space(state)) + "E"
	_record_history(state, engine, seat_index, hold_summary, hold_detail, "sell_uranium")
	return { accepted = true, error_code = "", message = hold_summary, detail = hold_detail, action_type = "sell_uranium", history_recorded = true }

static func auto_resolve_final_uranium_sales(state, engine = null):
	if not export_market_enabled(state):
		return 0
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	if bool(state.get("uranium_final_sales_completed", false)):
		return 0
	var sold_count = 0
	if bool(state.get("uranium_sales_active", false)) or not uranium_sales_pending_seats(state).is_empty():
		ensure_uranium_sales_pending_seats(state)
		var guard = 0
		while not uranium_sales_pending_seats(state).is_empty() and guard < 32:
			guard += 1
			var seat_index = int(uranium_sales_pending_seats(state)[0])
			var sell_result = sell_or_hold_uranium(state, seat_index, { sell = true }, engine)
			if not bool(sell_result.get("accepted", false)):
				break
			sold_count += 1
		finish_uranium_sales_subphase(state, engine)
		state["uranium_final_sales_completed"] = true
		return sold_count
	var current_round = int(state.get("round_number", 1))
	if int(state.get("uranium_sales_completed_round", 0)) == current_round:
		state["uranium_final_sales_completed"] = true
		return 0
	if begin_uranium_sales(state, engine):
		return auto_resolve_final_uranium_sales(state, engine)
	finish_uranium_sales_subphase(state, engine)
	state["uranium_final_sales_completed"] = true
	return sold_count
