extends RefCounted

const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const MiddleEastRules = preload("res://script/instance/rules/middle_east_rules.gd")

static func _get_market_size_value(rule_overrides, key, fallback):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return int(fallback)
	return max(1, int(rule_overrides.get(str(key), int(fallback))))

static func get_market_configuration(rule_overrides, step = 1):
	var futures_size = _get_market_size_value(rule_overrides, "futures_market_size", 4)
	if int(step) >= 2 and typeof(rule_overrides) == TYPE_DICTIONARY and rule_overrides.has("step_two_futures_market_size"):
		futures_size = _get_market_size_value(rule_overrides, "step_two_futures_market_size", futures_size)
	return {
		actual = _get_market_size_value(rule_overrides, "actual_market_size", 4),
		futures = futures_size,
		step_three = _get_market_size_value(rule_overrides, "step_three_market_size", 6)
	}

static func get_market_configuration_for_state(state):
	var rule_overrides = {}
	var current_step = 1
	if state != null and typeof(state) == TYPE_DICTIONARY:
		rule_overrides = RechargedRules.map_rule_overrides(state)
		current_step = int(state.get("step", 1))
	return get_market_configuration(rule_overrides, current_step)

static func no_plug_card_on_draw_stack(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(rule_overrides.get("no_plug_card_on_draw_stack", false))

static func step_two_remove_lowest_without_replacement(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(rule_overrides.get("step_two_remove_lowest_without_replacement", false))

static func no_future_market_enabled(state):
	return ChinaRules.no_future_market(state)

static func get_removed_plants(rule_overrides, ruleset_id = "original", seat_count = 0):
	var removed_plants = []
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return removed_plants
	var raw_removed = rule_overrides.get("remove_plants", [])
	if raw_removed is Array:
		for raw_plant in raw_removed:
			var plant_number = int(raw_plant)
			if plant_number > 0 and not removed_plants.has(plant_number):
				removed_plants.append(plant_number)
	var by_edition = rule_overrides.get("remove_plants_by_edition", {})
	if by_edition is Dictionary:
		var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
		var raw_edition_removed = by_edition.get(normalized_ruleset, [])
		if raw_edition_removed is Array:
			for raw_plant in raw_edition_removed:
				var plant_number = int(raw_plant)
				if plant_number > 0 and not removed_plants.has(plant_number):
					removed_plants.append(plant_number)
	var by_player_count = rule_overrides.get("remove_plants_by_player_count", {})
	if typeof(by_player_count) == TYPE_DICTIONARY and int(seat_count) > 0:
		var raw_seat_removed = by_player_count.get(str(int(seat_count)), [])
		if raw_seat_removed is Array:
			for raw_plant in raw_seat_removed:
				var plant_number = int(raw_plant)
				if plant_number > 0 and not removed_plants.has(plant_number):
					removed_plants.append(plant_number)
	return removed_plants

static func random_plant_removals_disabled(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return bool(rule_overrides.get("disable_random_plant_removals", false))

static func get_initial_market_plants(rule_overrides):
	var initial_market_plants = []
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return initial_market_plants
	var raw_initial = rule_overrides.get("initial_market_plants", [])
	if raw_initial is Array:
		for raw_plant in raw_initial:
			var plant_number = int(raw_plant)
			if plant_number > 0 and not initial_market_plants.has(plant_number):
				initial_market_plants.append(plant_number)
	return initial_market_plants

static func get_top_cards(rule_overrides, default_to_thirteen = true):
	var top_cards = []
	if typeof(rule_overrides) == TYPE_DICTIONARY:
		var raw_top_cards = rule_overrides.get("top_cards", null)
		if raw_top_cards is Array:
			for raw_card in raw_top_cards:
				var plant_number = int(raw_card)
				if plant_number > 0 and not top_cards.has(plant_number):
					top_cards.append(plant_number)
		if top_cards.is_empty() and rule_overrides.has("top_card_number"):
			var configured_top_card = int(rule_overrides.get("top_card_number", 0))
			if configured_top_card > 0:
				top_cards.append(configured_top_card)
	if top_cards.is_empty() and default_to_thirteen:
		top_cards.append(13)
	return top_cards

static func get_step_three_cards_underneath(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return 0
	return max(0, int(rule_overrides.get("step_three_cards_underneath", 0)))

static func _place_step_three_card(cards, cards_underneath):
	var normalized_underneath = max(0, int(cards_underneath))
	if normalized_underneath == 0:
		cards.append(0)
		return
	var insert_index = max(0, cards.size() - normalized_underneath)
	cards.insert(insert_index, 0)

static func get_protected_fuel_types(rule_overrides):
	var protected_fuel_types = []
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return protected_fuel_types
	var raw_protected = rule_overrides.get("protect_fuel_types_from_removal", [])
	if raw_protected is Array:
		for raw_fuel_type in raw_protected:
			var fuel_type = str(raw_fuel_type).strip_edges().to_lower()
			if fuel_type != "" and not protected_fuel_types.has(fuel_type):
				protected_fuel_types.append(fuel_type)
	return protected_fuel_types

static func get_step_two_reserve_plants(rule_overrides, deck = null):
	var reserve_plants = []
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return reserve_plants
	var raw_reserve = rule_overrides.get("step_two_reserve_plants", [])
	if raw_reserve is Array:
		for raw_plant in raw_reserve:
			var plant_number = int(raw_plant)
			if plant_number <= 0 or reserve_plants.has(plant_number):
				continue
			if deck != null:
				var plant_definition = _get_plant_definition(deck, plant_number)
				if plant_definition == null or bool(plant_definition.is_step_three):
					continue
			reserve_plants.append(plant_number)
	reserve_plants.sort()
	return reserve_plants

static func _get_plant_definition(deck, plant_number):
	if deck == null:
		return null
	var by_number = deck.get("by_number", {})
	if typeof(by_number) == TYPE_DICTIONARY and by_number.has(int(plant_number)):
		return by_number.get(int(plant_number), null)
	for deck_card in deck.get("cards", []):
		if int(deck_card.number) == int(plant_number):
			return deck_card
	return null

static func _plant_matches_protected_fuel_types(plant_definition, protected_fuel_types):
	if plant_definition == null or protected_fuel_types.is_empty():
		return false
	if protected_fuel_types.has("ecological") and bool(plant_definition.is_ecological):
		return true
	var fuel_type = str(plant_definition.fuel_type).strip_edges().to_lower()
	if protected_fuel_types.has(fuel_type):
		return true
	if fuel_type.begins_with("hybrid_"):
		for fuel_component in fuel_type.substr(7).split("_", false):
			if protected_fuel_types.has(str(fuel_component)):
				return true
	for accepted_fuel in plant_definition.accepted_fuels:
		if protected_fuel_types.has(str(accepted_fuel).strip_edges().to_lower()):
			return true
	return false

static func setup_deck_and_market(deck_id, removed_count, ruleset_id = "original", seat_count = 0, removed_plug = -1, removed_socket = -1, rule_overrides = {}):
	var deck = VW.Database.get_deck(deck_id)
	if deck == null:
		return { actual = [], futures = [], draw_pile = [], reserve_plants = [] }
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	var disable_random_removals = random_plant_removals_disabled(rule_overrides)
	var removed_plants = get_removed_plants(rule_overrides, normalized_ruleset, seat_count)
	var protected_fuel_types = get_protected_fuel_types(rule_overrides)
	var reserve_plants = get_step_two_reserve_plants(rule_overrides, deck)
	var initial_market_plants = get_initial_market_plants(rule_overrides)
	var step_three_cards_underneath = get_step_three_cards_underneath(rule_overrides)
	var market_configuration = get_market_configuration(rule_overrides)
	var deck_mode = ""
	if typeof(rule_overrides) == TYPE_DICTIONARY:
		deck_mode = str(rule_overrides.get("deck_mode", "")).strip_edges().to_lower()
	if deck_mode == "china_planned":
		var planned_setup = ChinaRules.setup_planned_deck(deck, normalized_ruleset, seat_count)
		planned_setup["reserve_plants"] = []
		return planned_setup
	if deck_mode == "manhattan_recharged":
		return ManhattanRules.setup_manhattan_deck(deck, seat_count)
	if deck_mode == "plug_socket":
		var configured_setup = _setup_plug_socket_deck(deck, normalized_ruleset, seat_count, removed_count, removed_plants, protected_fuel_types, reserve_plants, step_three_cards_underneath, market_configuration)
		configured_setup["reserve_plants"] = reserve_plants
		return configured_setup
	if normalized_ruleset == "recharged":
		var plug_removal = int(removed_plug)
		var socket_removal = int(removed_socket)
		if disable_random_removals:
			plug_removal = 0
			socket_removal = 0
		elif plug_removal < 0 or socket_removal < 0:
			plug_removal = 0
			socket_removal = 0
			if int(seat_count) == 2:
				plug_removal = 1
				socket_removal = 5
			elif int(seat_count) == 3:
				plug_removal = 2
				socket_removal = 6
			elif int(seat_count) == 4:
				plug_removal = 1
				socket_removal = 3
		var recharged_top_cards = []
		if initial_market_plants.is_empty():
			recharged_top_cards = get_top_cards(rule_overrides, false)
		var no_top_plug_card = no_plug_card_on_draw_stack(rule_overrides)
		var recharged_setup = _setup_recharged_deck(deck, plug_removal, socket_removal, removed_plants, initial_market_plants, protected_fuel_types, reserve_plants, step_three_cards_underneath, market_configuration, recharged_top_cards, no_top_plug_card)
		recharged_setup["reserve_plants"] = reserve_plants
		return recharged_setup

	var sorted_cards = []
	var step_three_present = false
	for deck_card in deck.cards:
		if deck_card.is_step_three:
			step_three_present = true
			continue
		var plant_number = int(deck_card.number)
		if removed_plants.has(plant_number) or reserve_plants.has(plant_number):
			continue
		sorted_cards.append(plant_number)
	sorted_cards.sort()

	var configured_actual_size = int(market_configuration.actual)
	var configured_futures_size = int(market_configuration.futures)
	var actual = []
	var futures = []
	var pool = []
	for sorted_index in range(sorted_cards.size()):
		var plant_number = sorted_cards[sorted_index]
		if sorted_index < configured_actual_size:
			actual.append(plant_number)
		elif sorted_index < configured_actual_size + configured_futures_size:
			futures.append(plant_number)
		else:
			pool.append(plant_number)

	var configured_top_cards = get_top_cards(rule_overrides, true)
	var reserved_top_cards = []
	for configured_top_card in configured_top_cards:
		for pool_index in range(pool.size()):
			if pool[pool_index] == int(configured_top_card):
				reserved_top_cards.append(int(configured_top_card))
				pool.remove_at(pool_index)
				break

	var protected_plants = []
	if not protected_fuel_types.is_empty():
		var unprotected_pool = []
		for pool_plant in pool:
			var plant_definition = _get_plant_definition(deck, int(pool_plant))
			if _plant_matches_protected_fuel_types(plant_definition, protected_fuel_types):
				protected_plants.append(int(pool_plant))
			else:
				unprotected_pool.append(int(pool_plant))
		pool = unprotected_pool

	pool.shuffle()
	var trim_amount = 0 if disable_random_removals else min(int(removed_count), pool.size())
	for _trim_index in range(trim_amount):
		pool.pop_back()

	if not protected_plants.is_empty():
		pool.append_array(protected_plants)
		pool.shuffle()
	for top_index in range(reserved_top_cards.size() - 1, -1, -1):
		pool.push_front(int(reserved_top_cards[top_index]))
	if step_three_present:
		_place_step_three_card(pool, step_three_cards_underneath)

	return {
		actual = actual,
		futures = futures,
		draw_pile = pool,
		reserve_plants = reserve_plants
	}

static func _setup_plug_socket_deck(deck, normalized_ruleset, seat_count, removed_count, removed_plants, protected_fuel_types, reserve_plants, step_three_cards_underneath, market_configuration):
	var step_three_present = false
	var pool = []
	for deck_card in deck.cards:
		if deck_card.is_step_three:
			step_three_present = true
			continue
		var plant_number = int(deck_card.number)
		if removed_plants.has(plant_number) or reserve_plants.has(plant_number):
			continue
		pool.append(plant_number)
	var draw_stack = []
	if normalized_ruleset == "recharged":
		var plug_cards = []
		var socket_cards = []
		for plant_number in pool:
			if int(plant_number) >= 3 and int(plant_number) <= 15:
				plug_cards.append(int(plant_number))
			else:
				socket_cards.append(int(plant_number))
		plug_cards.shuffle()
		socket_cards.shuffle()
		var socket_removal = 0
		if int(seat_count) == 2:
			socket_removal = 6
		elif int(seat_count) == 3:
			socket_removal = 8
		elif int(seat_count) == 4:
			socket_removal = 4
		for _remove_index in range(min(socket_removal, socket_cards.size())):
			socket_cards.pop_back()
		draw_stack.append_array(plug_cards)
		draw_stack.append_array(socket_cards)
	else:
		pool.shuffle()
		var trim_amount = min(max(0, int(removed_count)), pool.size())
		for _trim_index in range(trim_amount):
			pool.pop_back()
		draw_stack = pool
	var opening_count = int(market_configuration.actual) + int(market_configuration.futures)
	var opening_plants = []
	var deal_count = min(opening_count, draw_stack.size())
	for _deal_index in range(deal_count):
		opening_plants.append(int(draw_stack.pop_front()))
	opening_plants.sort()
	var actual = []
	var futures = []
	var actual_size = min(int(market_configuration.actual), opening_plants.size())
	for plant_index in range(opening_plants.size()):
		if plant_index < actual_size:
			actual.append(int(opening_plants[plant_index]))
		elif futures.size() < int(market_configuration.futures):
			futures.append(int(opening_plants[plant_index]))
	if step_three_present:
		_place_step_three_card(draw_stack, step_three_cards_underneath)
	return {
		actual = actual,
		futures = futures,
		draw_pile = draw_stack
	}

static func _setup_recharged_deck(deck, removed_plug, removed_socket, removed_plants = [], initial_market_plants = [], protected_fuel_types = [], reserve_plants = [], step_three_cards_underneath = 0, market_configuration = {}, top_cards = [], no_top_plug_card = false):
	var actual_size = int(market_configuration.get("actual", 4))
	var futures_size = int(market_configuration.get("futures", 4))
	var deal_count = actual_size + futures_size

	var step_three_present = false
	var plug_cards = []
	var socket_cards = []
	for deck_card in deck.cards:
		if deck_card.is_step_three:
			step_three_present = true
			continue
		var plant_number = int(deck_card.number)
		if removed_plants.has(plant_number) or reserve_plants.has(plant_number):
			continue
		if plant_number >= 3 and plant_number <= 15:
			plug_cards.append(plant_number)
		else:
			socket_cards.append(plant_number)
	var reserved_top_cards = []
	for raw_top_card in top_cards:
		var top_card_number = int(raw_top_card)
		if plug_cards.has(top_card_number):
			plug_cards.erase(top_card_number)
			reserved_top_cards.append(top_card_number)
		elif socket_cards.has(top_card_number):
			socket_cards.erase(top_card_number)
			reserved_top_cards.append(top_card_number)
	plug_cards.shuffle()
	var dealt_plug = []
	for requested_plant in initial_market_plants:
		if dealt_plug.size() >= deal_count:
			break
		if plug_cards.has(requested_plant):
			dealt_plug.append(requested_plant)
			plug_cards.erase(requested_plant)
		elif socket_cards.has(requested_plant):
			dealt_plug.append(requested_plant)
			socket_cards.erase(requested_plant)
	var remaining_deal_count = max(0, min(deal_count, plug_cards.size() + socket_cards.size()) - dealt_plug.size())
	for _deal_index in range(remaining_deal_count):
		if not plug_cards.is_empty():
			dealt_plug.append(int(plug_cards.pop_back()))
		elif not socket_cards.is_empty():
			dealt_plug.append(int(socket_cards.pop_back()))
	dealt_plug.sort()
	var protected_cards = []
	if not protected_fuel_types.is_empty():
		var unprotected_plug = []
		for plug_plant in plug_cards:
			if _plant_matches_protected_fuel_types(_get_plant_definition(deck, int(plug_plant)), protected_fuel_types):
				protected_cards.append(int(plug_plant))
			else:
				unprotected_plug.append(int(plug_plant))
		var unprotected_socket = []
		for socket_plant in socket_cards:
			if _plant_matches_protected_fuel_types(_get_plant_definition(deck, int(socket_plant)), protected_fuel_types):
				protected_cards.append(int(socket_plant))
			else:
				unprotected_socket.append(int(socket_plant))
		plug_cards = unprotected_plug
		socket_cards = unprotected_socket
	var actual = []
	var futures = []
	for dealt_index in range(dealt_plug.size()):
		if dealt_index < actual_size:
			actual.append(int(dealt_plug[dealt_index]))
		else:
			futures.append(int(dealt_plug[dealt_index]))
	var top_card = -1
	if not no_top_plug_card and not plug_cards.is_empty():
		top_card = int(plug_cards.pop_back())
	socket_cards.shuffle()
	for _plug_remove_index in range(min(max(0, int(removed_plug)), plug_cards.size())):
		plug_cards.pop_back()
	for _socket_remove_index in range(min(max(0, int(removed_socket)), socket_cards.size())):
		socket_cards.pop_back()
	var supply_stack = plug_cards.duplicate()
	supply_stack.append_array(socket_cards)
	supply_stack.append_array(protected_cards)
	supply_stack.shuffle()
	if no_top_plug_card and not supply_stack.is_empty():
		var socket_index = -1
		for supply_index in range(supply_stack.size()):
			if int(supply_stack[supply_index]) >= 16:
				socket_index = supply_index
				break
		if socket_index > 0:
			var leading_card = int(supply_stack[0])
			supply_stack[0] = int(supply_stack[socket_index])
			supply_stack[socket_index] = leading_card
	if step_three_present:
		_place_step_three_card(supply_stack, step_three_cards_underneath)
	if top_card != -1:
		supply_stack.push_front(top_card)
	for top_index in range(reserved_top_cards.size() - 1, -1, -1):
		supply_stack.push_front(int(reserved_top_cards[top_index]))
	return {
		actual = actual,
		futures = futures,
		draw_pile = supply_stack
	}

static func _rule_override_enabled(state, override_key):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var overrides = RechargedRules.map_rule_overrides(state)
	if typeof(overrides) != TYPE_DICTIONARY:
		return false
	return bool(overrides.get(str(override_key), false))

static func sort_market(state, engine = null):
	var combined = []
	for plant_number in state.actual_market:
		if int(plant_number) > 0:
			combined.append(int(plant_number))
	for plant_number in state.futures_market:
		if int(plant_number) > 0:
			combined.append(int(plant_number))
	combined.sort()
	if ChinaRules.no_future_market(state):
		state.actual_market.clear()
		state.futures_market.clear()
		for plant_number in combined:
			state.actual_market.append(int(plant_number))
		return
	if ManhattanRules.three_stage_deck_for_state(state) and bool(state.get("all_market_buyable", false)):
		state.actual_market.clear()
		state.futures_market.clear()
		for plant_number in combined:
			state.actual_market.append(int(plant_number))
		return

	var previous_actual = []
	for plant_number in state.actual_market:
		if int(plant_number) > 0:
			previous_actual.append(int(plant_number))
	var market_configuration = get_market_configuration_for_state(state)
	var step = int(state.step)
	if ManhattanRules.permanent_step_one(state):
		step = 1
		state["step"] = 1
	var pending_step_three = bool(state.get("step_three_pending", false)) and not ManhattanRules.permanent_step_one(state)
	state.actual_market.clear()
	state.futures_market.clear()
	if step == 3:
		var step_three_limit = min(int(market_configuration.step_three), combined.size())
		for combined_index in range(step_three_limit):
			state.actual_market.append(combined[combined_index])
	else:
		var configured_actual_limit = int(market_configuration.actual)
		var actual_limit = min(configured_actual_limit, combined.size())
		var promoted_plant = 0
		if (step == 1 or step == 2) and combined.size() > configured_actual_limit and _rule_override_enabled(state, "promote_lowest_future_ecological"):
			var candidate_definition = VW.Database.get_plant_for_state(state, int(combined[configured_actual_limit]))
			if candidate_definition != null and bool(candidate_definition.is_ecological):
				actual_limit = min(configured_actual_limit + 1, combined.size())
				promoted_plant = int(combined[configured_actual_limit])
		var configured_futures_limit = int(market_configuration.futures)
		for index in range(combined.size()):
			if index < actual_limit:
				state.actual_market.append(combined[index])
			elif state.futures_market.size() < configured_futures_limit:
				state.futures_market.append(combined[index])
		if pending_step_three and int(state.get("phase", 0)) == 2:
			state.futures_market.append(0)
		if promoted_plant > 0 and not previous_actual.has(promoted_plant):
			var map_definition = VW.Database.get_map(str(state.get("map_id", "")))
			var map_name = map_definition.display_name if map_definition != null else "Benelux"
			var summary_text = "[" + map_name + "] Promoted Ecological Plant #" + str(promoted_plant) + " from Future Market into Actual Market (5 plants available)"
			var detail_text = "Lowest Future Market plant is Ecological during Step " + str(step) + "; dynamic Actual Market expands to 5 plants and Future Market keeps 3"
			RechargedRules.record_system_history(state, engine, summary_text, detail_text, "market_promotion", {
				plant_number = promoted_plant
			})

static func draw_replacement(state, max_cities = 0, engine = null):
	if ManhattanRules.three_stage_deck_for_state(state):
		ManhattanRules.ensure_state_fields(state)
		ManhattanRules.resolve_depletion_if_needed(state, engine)
	if state.draw_pile.is_empty():
		sort_market(state, engine)
		return false
	var next_card = int(state.draw_pile.pop_front())
	if ManhattanRules.three_stage_deck_for_state(state) and state.draw_pile.is_empty():
		ManhattanRules.resolve_depletion_if_needed(state, engine)
	if not bool(state.get("_cycling_empty_draw_pile", false)) and state.has("_reveal_reasons"):
		var reveal_reasons = state["_reveal_reasons"]
		var reason_text = "Draws a new Power Plant from the deck"
		if next_card == 0:
			reason_text = "Draws the Step 3 card and shuffles the Power Plant deck"
		elif bool(state.get("_triggering_step_two", false)):
			reason_text = "Triggers Step 2 and draws a new Power Plant"
		elif bool(state.get("_cycling_market", false)):
			reason_text = "Cycles the Power Plant market and draws a new card"
		if not reveal_reasons.has(reason_text):
			reveal_reasons.append(reason_text)
	if RechargedRules.should_discard_lower_draw(state, next_card):
		RechargedRules.handle_lower_discount_draw(state, next_card, engine)
		return draw_replacement(state, max_cities, engine)
	if next_card == 0:
		if MiddleEastRules.step_three_draw_rule_enabled(state):
			return MiddleEastRules.handle_step_three_card_draw(state, max_cities, engine)
		if ChinaRules.is_planned(state):
			var china_phase = int(state.get("phase", 2))
			if china_phase == 5:
				return ChinaRules.activate_step_three_in_phase_five(state, engine)
			state["step_three_pending"] = true
			if engine != null:
				engine.record_history(state, -1, "[China] Step 3 card drawn (deferred to Phase 5)", "Step 3 only begins in Phase 5", "step_three_deferred")
			return true
		var phase = int(state.get("phase", 2))
		state.draw_pile.shuffle()
		if phase == 2:
			state["step_three_pending"] = true
			sort_market(state, engine)
			if engine != null:
				engine.record_history(state, -1, "Step 3 card drawn (deferred)", "Step 3 will activate at the end of Phase 2", "step_three_deferred")
			return true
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
			removed_lowest = int(combined.pop_front())
		state.actual_market = combined
		state.futures_market.clear()
		if phase == 4:
			state["step_three_pending"] = true
			if engine != null:
				var detail_text = "Futures market cleared" + ("; removed lowest Plant #" + str(removed_lowest) if removed_lowest > 0 else "") + "; Step 3 pending end of Phase 4"
				engine.record_history(state, -1, "Step 3 card drawn", detail_text, "step_three_deferred", {
					plant_number = max(0, removed_lowest)
				})
		else:
			state.step = 3
			state["step_three_pending"] = false
			AustraliaRules.activate_step_three_co2_tax(state, engine)
			if engine != null:
				var detail_text = "Futures market cleared" + ("; removed lowest Plant #" + str(removed_lowest) if removed_lowest > 0 else "")
				engine.record_history(state, -1, "Step 3 activated", detail_text, "step_three", {
					plant_number = max(0, removed_lowest),
					step_changed = true,
					to_step = 3
				})
		sort_market(state, engine)
		return true
	state.futures_market.append(next_card)
	sort_market(state, engine)
	if MiddleEastRules.step_one_filter_enabled(state) and not bool(state.get("_middle_east_filter_active", false)):
		MiddleEastRules.filter_step_one_current_market(state, engine)
	if max_cities > 0:
		remove_plants_at_or_below(state, max_cities, engine)
	return false

static func finalize_step_three_if_pending(state, engine = null):
	if MiddleEastRules.step_three_draw_rule_enabled(state):
		return false
	if ManhattanRules.permanent_step_one(state):
		state["step"] = 1
		state["step_three_pending"] = false
		return false
	if not bool(state.get("step_three_pending", false)):
		return false
	if ChinaRules.is_planned(state):
		if int(state.get("phase", 0)) == 5:
			return ChinaRules.activate_step_three_in_phase_five(state, engine)
		return false
	var combined = []
	for plant_number in state.actual_market:
		if int(plant_number) > 0:
			combined.append(int(plant_number))
	for plant_number in state.futures_market:
		if int(plant_number) > 0:
			combined.append(int(plant_number))
	combined.sort()
	var removed_lowest = -1
	if int(state.get("phase", 2)) == 2 and not combined.is_empty():
		removed_lowest = int(combined.pop_front())
	state.actual_market = combined
	state.futures_market.clear()
	state.step = 3
	state["step_three_pending"] = false
	AustraliaRules.activate_step_three_co2_tax(state, engine)
	sort_market(state, engine)
	if engine != null:
		var detail_text = "Futures market cleared" + ("; removed lowest Plant #" + str(removed_lowest) if removed_lowest > 0 else "")
		engine.record_history(state, -1, "Step 3 activated", detail_text, "step_three", {
			plant_number = max(0, removed_lowest),
			step_changed = true,
			to_step = 3
		})
	return true

static func remove_plants_at_or_below(state, threshold, engine = null):
	if RechargedRules.is_recharged(state) or _rule_override_enabled(state, "disable_city_count_removal") or ChinaRules.is_planned(state):
		return false
	var market_configuration = get_market_configuration_for_state(state)
	var removed_any = false
	var removed_list = []
	var target_size = int(market_configuration.step_three) if int(state.step) == 3 else int(market_configuration.actual) + int(market_configuration.futures)
	while true:
		var combined = state.actual_market + state.futures_market
		var kept = []
		var removed_pass = false
		for plant_number in combined:
			var num = int(plant_number)
			if num > 0 and num <= int(threshold):
				removed_pass = true
				removed_any = true
				removed_list.append("#" + str(num))
			elif num > 0:
				kept.append(num)
		if not removed_pass:
			break
		state.actual_market = kept
		state.futures_market.clear()
		sort_market(state, engine)
		while state.actual_market.size() + state.futures_market.size() < target_size and not state.draw_pile.is_empty():
			var step_three_triggered = draw_replacement(state, 0, engine)
			if step_three_triggered:
				target_size = int(market_configuration.step_three)
				break
		sort_market(state, engine)
	if removed_any and engine != null:
		engine.record_history(state, -1, "Removed obsolete plants: " + ", ".join(removed_list), "Plant number <= max built cities (" + str(threshold) + ")", "market_removal")
	return removed_any

static func _plant_is_ecological_for_state(state, plant_number):
	if VW == null or VW.Database == null:
		return false
	var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
	if plant_definition == null:
		return false
	return bool(plant_definition.is_ecological)

static func _choose_highest_tuck_plant(state, combined, skip_ecological):
	var skipped_ecological = 0
	for combined_index in range(combined.size() - 1, -1, -1):
		var candidate_number = int(combined[combined_index])
		if skip_ecological and _plant_is_ecological_for_state(state, candidate_number):
			if skipped_ecological == 0:
				skipped_ecological = candidate_number
			continue
		return {
			found = true,
			index = combined_index,
			plant_number = candidate_number,
			skipped_ecological = skipped_ecological
		}
	return {
		found = false,
		index = -1,
		plant_number = 0,
		skipped_ecological = skipped_ecological
	}

static func cycle_bureaucracy_market(state, engine = null):
	if ChinaRules.is_planned(state):
		ChinaRules.refill_phase_five_market(state, engine)
		return
	if ManhattanRules.three_stage_deck_for_state(state):
		ManhattanRules.cycle_phase_five_market(state, engine)
		return
	if int(state.get("step", 1)) == 2 and MiddleEastRules.step_two_tuck_two_largest_enabled(state):
		MiddleEastRules.cycle_phase_five_market(state, engine)
		return
	var combined = state.actual_market + state.futures_market
	combined.sort()
	if combined.is_empty():
		return
	var step = int(state.step)
	var accelerated_cycling = (step == 1 or step == 2) and _rule_override_enabled(state, "remove_lowest_in_all_steps")
	if step == 3 or accelerated_cycling:
		var lowest = int(combined.pop_front())
		state.actual_market = combined
		state.futures_market.clear()
		if engine != null:
			if accelerated_cycling:
				var map_definition = VW.Database.get_map(str(state.get("map_id", "")))
				var map_name = map_definition.display_name if map_definition != null else "Benelux"
				var summary_text = "[" + map_name + "] Removed lowest Plant #" + str(lowest) + " from game (" + map_name + " Step 1/2 accelerated cycling)"
				var detail_text = map_name + " rule removes the lowest-numbered plant during Step " + str(step) + " Bureaucracy and draws a replacement instead of moving the highest plant to the bottom of the draw pile"
				engine.record_history(state, -1, summary_text, detail_text, "market_cycle", {
					plant_number = lowest
				})
			else:
				engine.record_history(state, -1, "Cycled plant market (Step 3)", "Removed lowest Plant #" + str(lowest) + " from game", "market_cycle", {
					plant_number = lowest
				})
		state["_cycling_market"] = true
		draw_replacement(state, 0, engine)
		state.erase("_cycling_market")
	else:
		var skip_ecological = _rule_override_enabled(state, "skip_ecological_on_highest_tuck")
		var tuck_choice = _choose_highest_tuck_plant(state, combined, skip_ecological)
		if not bool(tuck_choice.found):
			if engine != null and int(tuck_choice.skipped_ecological) > 0 and skip_ecological:
				var all_ecological_map = VW.Database.get_map(str(state.get("map_id", "")))
				var all_ecological_map_name = all_ecological_map.display_name if all_ecological_map != null else str(state.get("map_id", "")).capitalize()
				var all_ecological_summary = "[" + all_ecological_map_name + "] Skipped ecological Plant #" + str(int(tuck_choice.skipped_ecological)) + " when tucking highest plant; no non-ecological plant available to tuck"
				var all_ecological_detail = all_ecological_map_name + " Phase 5 never tucks ecological plants beneath the draw deck; every market plant is ecological, so the market is unchanged"
				engine.record_history(state, -1, all_ecological_summary, all_ecological_detail, "market_cycle", {
					plant_number = int(tuck_choice.skipped_ecological)
				})
			return
		var tucked_plant = int(tuck_choice.plant_number)
		combined.remove_at(int(tuck_choice.index))
		state.actual_market = combined
		state.futures_market.clear()
		var was_draw_pile_empty = state.draw_pile.is_empty()
		state.draw_pile.append(tucked_plant)
		if engine != null:
			if int(tuck_choice.skipped_ecological) > 0:
				var skip_map_definition = VW.Database.get_map(str(state.get("map_id", "")))
				var skip_map_name = skip_map_definition.display_name if skip_map_definition != null else str(state.get("map_id", "")).capitalize()
				var skip_summary = "[" + skip_map_name + "] Skipped ecological Plant #" + str(int(tuck_choice.skipped_ecological)) + " when tucking highest plant; tucked Plant #" + str(tucked_plant) + " under draw deck"
				var skip_detail = skip_map_name + " Phase 5 never tucks ecological plants beneath the draw deck; the next highest non-ecological plant is tucked instead"
				engine.record_history(state, -1, skip_summary, skip_detail, "market_cycle", {
					plant_number = tucked_plant
				})
			else:
				engine.record_history(state, -1, "Cycled plant market", "Moved highest Plant #" + str(tucked_plant) + " to bottom of draw pile", "market_cycle", {
					plant_number = tucked_plant
				})
		if was_draw_pile_empty:
			state["_cycling_empty_draw_pile"] = true
		else:
			state["_cycling_market"] = true
		draw_replacement(state, 0, engine)
		state.erase("_cycling_empty_draw_pile")
		state.erase("_cycling_market")

static func compute_frida_surcharge(state):
	if not state.has("frida_state"):
		return 0
	var phase_cards = state.frida_state.get("phase_cards", [])
	if phase_cards.is_empty():
		return 0
	var card = phase_cards[0]
	var auction = state.get("auction", {})
	var bought_this_round = auction.get("bought_this_round", [])
	var round_passed_seats = auction.get("round_passed_seats", [])
	var maximum_ante = 0
	for player in state.get("players", []):
		if str(player.get("control_mode", "")) != "automa_frida":
			continue
		var seat_number = int(player.get("seat_index", -1))
		var already_done = false
		for bought_seat in bought_this_round:
			if int(bought_seat) == seat_number:
				already_done = true
				break
		if already_done:
			continue
		var already_passed = false
		for passed_seat in round_passed_seats:
			if int(passed_seat) == seat_number:
				already_passed = true
				break
		if already_passed:
			continue
		var side = int(player.get("frida_side", 0))
		var choice = int(card.get("market1" if side == 0 else "market2", -1))
		if choice <= 0:
			continue
		var ante = int(card.get("ante1" if side == 0 else "ante2", 0))
		maximum_ante = max(maximum_ante, ante)
	return maximum_ante

static func minimum_plant_cost(state, plant_number):
	var numeric_plant = int(plant_number)
	if numeric_plant <= 0:
		return 0
	if int(state.get("phase", 0)) != 2:
		return numeric_plant
	var in_actual_market = false
	for market_plant in state.get("actual_market", []):
		if int(market_plant) == numeric_plant:
			in_actual_market = true
			break
	if not in_actual_market:
		return numeric_plant
	var base_cost = 1 if RechargedRules.is_discounted_plant(state, numeric_plant) else numeric_plant
	var auction = state.get("auction", {})
	if bool(auction.get("active", false)):
		if int(auction.get("plant_number", 0)) == numeric_plant:
			return max(base_cost, int(auction.get("current_bid", base_cost)))
		return base_cost
	var surcharge = compute_frida_surcharge(state) if state.has("frida_state") else int(state.get("frida_surcharge", 0))
	return base_cost + max(0, surcharge)

static func compute_market_minimum_costs(state):
	var minimum_costs = {}
	for market_plant in state.get("actual_market", []):
		var numeric_plant = int(market_plant)
		if numeric_plant > 0:
			minimum_costs[str(numeric_plant)] = minimum_plant_cost(state, numeric_plant)
	return minimum_costs

static func sync_market_minimum_costs(state):
	if state.has("frida_state"):
		state["frida_surcharge"] = compute_frida_surcharge(state)
	state["market_min_costs"] = compute_market_minimum_costs(state)
	return state["market_min_costs"]
