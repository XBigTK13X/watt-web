extends RefCounted

const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")

const STEP_ONE_FILTER_LOG_PREFIX = "[Middle East] Step 1 filter removed "
const STEP_TWO_LOG_PREFIX = "[Middle East] 1st Step 3 draw triggered Step 2: reshuffled Step 3 under deck and removed 2 lowest plants "
const STEP_THREE_LOG = "[Middle East] 2nd Step 3 draw triggered Step 3"
const TUCK_TWO_LARGEST_LOG_PREFIX = "[Middle East] Step 2 Phase 5 tucked 2 largest plants "
const RELOCATE_LOG_PREFIX = "[Middle East] Relocated "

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

static func rule_overrides_for_state(state):
	return _rule_overrides_for_map(_map_definition_for_state(state))

static func _banned_fuels_for_overrides(rule_overrides):
	var banned_fuels = []
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return banned_fuels
	var configured_fuels = rule_overrides.get("step_one_ban_current_market_fuels", [])
	if typeof(configured_fuels) != TYPE_ARRAY:
		return banned_fuels
	for raw_fuel in configured_fuels:
		var fuel_name = str(raw_fuel).strip_edges().to_lower()
		if fuel_name != "" and not banned_fuels.has(fuel_name):
			banned_fuels.append(fuel_name)
	return banned_fuels

static func _banned_fuels_for_state(state):
	return _banned_fuels_for_overrides(rule_overrides_for_state(state))

static func step_one_filter_enabled(state):
	return not _banned_fuels_for_state(state).is_empty()

static func step_three_draw_rule_enabled(state):
	return bool(rule_overrides_for_state(state).get("step_two_on_first_step_three_draw", false))

static func step_two_tuck_two_largest_enabled(state):
	return bool(rule_overrides_for_state(state).get("step_two_tuck_two_largest", false))

static func oil_relocation_enabled(state):
	return bool(rule_overrides_for_state(state).get("oil_relocate_to_space_one_on_shortage", false))

static func step_two_city_trigger_enabled(state):
	return not step_three_draw_rule_enabled(state)

static func _record_history(state, engine, seat_index, summary, detail = "", action_type = "", visual_targets = {}):
	var resolved_engine = engine
	if resolved_engine == null:
		resolved_engine = load("res://script/instance/rules/game_engine.gd")
	if resolved_engine != null and resolved_engine.has_method("record_history"):
		resolved_engine.record_history(state, seat_index, summary, detail, action_type, visual_targets)

static func is_banned_fuel_plant(state, plant_number):
	if state == null or VW == null or VW.Database == null:
		return false
	var banned_fuels = _banned_fuels_for_state(state)
	if banned_fuels.is_empty():
		return false
	var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
	if plant_definition == null or bool(plant_definition.is_ecological):
		return false
	var fuel_type = str(plant_definition.fuel_type).strip_edges().to_lower()
	if banned_fuels.has(fuel_type):
		return true
	if fuel_type.begins_with("hybrid_"):
		for fuel_component in fuel_type.substr(7).split("_", false):
			if banned_fuels.has(str(fuel_component)):
				return true
	var accepted_fuels = plant_definition.get("accepted_fuels", [])
	if typeof(accepted_fuels) == TYPE_ARRAY:
		for raw_accepted_fuel in accepted_fuels:
			if banned_fuels.has(str(raw_accepted_fuel).strip_edges().to_lower()):
				return true
	return false

static func _lowest_banned_plant_in_current_market(state):
	var lowest_number = 0
	for raw_number in state.get("actual_market", []):
		var plant_number = int(raw_number)
		if plant_number <= 0:
			continue
		if not is_banned_fuel_plant(state, plant_number):
			continue
		if lowest_number == 0 or plant_number < lowest_number:
			lowest_number = plant_number
	return lowest_number

static func _lowest_plant_in_current_market(state):
	var lowest_number = 0
	for raw_number in state.get("actual_market", []):
		var plant_number = int(raw_number)
		if plant_number <= 0:
			continue
		if lowest_number == 0 or plant_number < lowest_number:
			lowest_number = plant_number
	return lowest_number

static func _largest_plant_in_future_market(state):
	var largest_number = 0
	for raw_number in state.get("futures_market", []):
		var plant_number = int(raw_number)
		if plant_number <= 0:
			continue
		if plant_number > largest_number:
			largest_number = plant_number
	return largest_number

static func initialize_match_state(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	if not step_three_draw_rule_enabled(state):
		return
	if not state.has("step_three_card_draws"):
		state["step_three_card_draws"] = 0
	if not state.has("step_two_pending"):
		state["step_two_pending"] = false
	if not state.has("step_three_pending"):
		state["step_three_pending"] = false
	_record_history(
		state,
		engine,
		-1,
		"[Middle East] Setup: Natural Gas replaces Coal; Garbage 21 and Uranium 11 token pools; Garbage and Uranium minimum price 2 Elektro; Oil Space 1 unlimited",
		"Starting market Natural Gas 2..8, Oil 2..8, Garbage 8, Uranium 12..16; Step 1 removes Garbage and Nuclear plants from the Current Market; Step 2 begins on the 1st Step 3 card draw and Step 3 begins on the 2nd Step 3 card draw; Phase 5 uses the Middle East Resource Supply Table",
		"map_setup"
	)
	filter_step_one_current_market(state, engine, "map_setup")

static func filter_step_one_current_market(state, engine = null, action_type = "market_filter"):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	if not step_one_filter_enabled(state) or int(state.get("step", 1)) != 1:
		return 0
	if bool(state.get("_middle_east_filter_active", false)):
		return 0
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	state["_middle_east_filter_active"] = true
	var removed_count = 0
	var guard_count = 0
	var resource_labels = ResourceLabels.for_state(state)
	while guard_count < 256:
		guard_count += 1
		if int(state.get("step", 1)) != 1:
			break
		var candidate_number = _lowest_banned_plant_in_current_market(state)
		if candidate_number <= 0:
			break
		var plant_definition = VW.Database.get_plant_for_state(state, candidate_number)
		var fuel_type = str(plant_definition.fuel_type) if plant_definition != null else ""
		var fuel_label = ResourceLabels.fuel_display_name(fuel_type, resource_labels)
		state.actual_market.erase(candidate_number)
		state.futures_market.erase(candidate_number)
		var destination_text = "under draw stack"
		if candidate_number <= 15:
			destination_text = "out of game"
		var draw_stack_had_cards = not state.draw_pile.is_empty()
		if candidate_number > 15:
			state.draw_pile.append(candidate_number)
		removed_count += 1
		_record_history(
			state,
			engine,
			-1,
			STEP_ONE_FILTER_LOG_PREFIX + fuel_label + " Plant #" + str(candidate_number) + " (" + destination_text + ")",
			"Middle East Step 1 filter removes Garbage and Hybrid Oil/Garbage and Nuclear plants from the Current Market; plug-back plants #06, #11, and #14 go out of game and larger plants go face down beneath the draw stack",
			action_type,
			{ plant_number = candidate_number }
		)
		if not draw_stack_had_cards or state.draw_pile.is_empty():
			plant_market.sort_market(state, engine)
			break
		plant_market.draw_replacement(state, 0, engine)
	state.erase("_middle_east_filter_active")
	return removed_count

static func handle_step_three_card_draw(state, max_cities = 0, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	var draw_count = int(state.get("step_three_card_draws", 0)) + 1
	state["step_three_card_draws"] = draw_count
	if draw_count == 1:
		state["step_two_pending"] = true
		state.draw_pile.shuffle()
		state.draw_pile.append(0)
		_record_history(
			state,
			engine,
			-1,
			"[Middle East] Drew Step 3 card (1st time): Step 2 queued for start of next phase; reshuffled draw stack with Step 3 card underneath",
			"Step 2 is not triggered by connected city count on Middle East; the reshuffled draw stack continues the current phase with the Step 3 card placed face down beneath it",
			"step_three_card",
			{ step_changed = false }
		)
		if not state.draw_pile.is_empty():
			plant_market.draw_replacement(state, max_cities, engine)
		else:
			plant_market.sort_market(state, engine)
		return false
	state["step_three_pending"] = true
	state.draw_pile.shuffle()
	_record_history(
		state,
		engine,
		-1,
		"[Middle East] Drew Step 3 card (2nd time): Step 3 queued for start of next phase",
		"Second Step 3 card draw triggers Step 3 at the start of the next phase",
		"step_three_card"
	)
	plant_market.sort_market(state, engine)
	return true

static func apply_pending_phase_transitions(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if not step_three_draw_rule_enabled(state):
		return false
	var handled = false
	if bool(state.get("step_two_pending", false)) and int(state.get("step", 1)) == 1:
		_start_step_two(state, engine)
		handled = true
	if bool(state.get("step_three_pending", false)) and int(state.get("step", 1)) < 3:
		_start_step_three(state, engine)
		handled = true
	return handled

static func _start_step_two(state, engine = null):
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	state["step_two_pending"] = false
	state["step"] = 2
	var max_cities = 0
	if engine != null:
		max_cities = int(engine._max_connected_cities(state))
	var removed_numbers = []
	for _removal_index in range(2):
		var lowest_number = _lowest_plant_in_current_market(state)
		if lowest_number <= 0:
			break
		state.actual_market.erase(lowest_number)
		state.futures_market.erase(lowest_number)
		removed_numbers.append(lowest_number)
		if not state.draw_pile.is_empty():
			plant_market.draw_replacement(state, max_cities, engine)
		else:
			plant_market.sort_market(state, engine)
	var removed_labels = []
	for removed_number in removed_numbers:
		removed_labels.append("#" + str(int(removed_number)))
	var removed_text = ", ".join(removed_labels)
	if removed_text == "":
		removed_text = "none"
	var summary_text = STEP_TWO_LOG_PREFIX + "(" + removed_text + ")"
	var detail_text = "1st Step 3 card draw queued Step 2 for the start of this phase; reshuffled remaining draw stack with the Step 3 card underneath; removed the 2 lowest Current Market plants one after another with a replacement draw between them"
	_record_history(state, engine, -1, summary_text, detail_text, "step_two", {
		plant_number = int(removed_numbers[0]) if not removed_numbers.is_empty() else 0,
		step_changed = true,
		from_step = 1,
		to_step = 2
	})

static func _start_step_three(state, engine = null):
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	state["step_three_pending"] = false
	var combined = []
	for raw_number in state.actual_market:
		var plant_number = int(raw_number)
		if plant_number > 0:
			combined.append(plant_number)
	for raw_number in state.futures_market:
		var plant_number = int(raw_number)
		if plant_number > 0:
			combined.append(plant_number)
	combined.sort()
	var removed_lowest = -1
	if not combined.is_empty():
		removed_lowest = int(combined.pop_front())
	state.actual_market = combined
	state.futures_market.clear()
	state["step"] = 3
	plant_market.sort_market(state, engine)
	var detail_text = "2nd Step 3 card draw queued Step 3 for the start of this phase; futures market cleared"
	if removed_lowest > 0:
		detail_text += "; removed lowest Plant #" + str(removed_lowest)
	_record_history(state, engine, -1, STEP_THREE_LOG, detail_text, "step_three", {
		plant_number = max(0, removed_lowest),
		step_changed = true,
		from_step = 2,
		to_step = 3
	})

static func cycle_phase_five_market(state, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	var max_cities = 0
	if engine != null:
		max_cities = int(engine._max_connected_cities(state))
	var tucked_numbers = []
	for _tuck_index in range(2):
		var candidate_number = _largest_plant_in_future_market(state)
		if candidate_number <= 0:
			break
		state.futures_market.erase(candidate_number)
		state.actual_market.erase(candidate_number)
		state.draw_pile.append(candidate_number)
		tucked_numbers.append(candidate_number)
		plant_market.draw_replacement(state, max_cities, engine)
	plant_market.sort_market(state, engine)
	if tucked_numbers.is_empty():
		return 0
	var tucked_labels = []
	for tucked_number in tucked_numbers:
		tucked_labels.append("#" + str(int(tucked_number)))
	var tucked_text = ", ".join(tucked_labels)
	var summary_text = TUCK_TWO_LARGEST_LOG_PREFIX + "(" + tucked_text + ") under draw stack"
	var detail_text = "Middle East Phase 5 during Step 2 tucks the 2 largest Future Market plants beneath the draw stack one after another, drawing a replacement between tucks"
	_record_history(state, engine, -1, summary_text, detail_text, "market_cycle", {
		plant_number = int(tucked_numbers[0])
	})
	return tucked_numbers.size()

static func relocate_oil_tokens_to_space_one(state, requested_amount, engine = null):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	if not oil_relocation_enabled(state):
		return 0
	var remaining_needed = max(0, int(requested_amount))
	if remaining_needed <= 0:
		return 0
	var oil_bins = state.get("resource_market", {}).get("oil", [])
	if typeof(oil_bins) != TYPE_ARRAY:
		return 0
	var space_one_bin = null
	for bin_entry in oil_bins:
		if int(bin_entry.get("price", 0)) == 1:
			space_one_bin = bin_entry
			break
	if space_one_bin == null:
		return 0
	var relocated_count = 0
	var guard_count = 0
	while remaining_needed > 0 and guard_count < 256:
		guard_count += 1
		var source_bin = null
		var highest_price = 1
		for bin_entry in oil_bins:
			var price = int(bin_entry.get("price", 0))
			if price < 2:
				continue
			if int(bin_entry.get("amount", 0)) > 0 and price > highest_price:
				highest_price = price
				source_bin = bin_entry
		if source_bin == null:
			break
		source_bin["amount"] = int(source_bin.get("amount", 0)) - 1
		space_one_bin["amount"] = int(space_one_bin.get("amount", 0)) + 1
		remaining_needed -= 1
		relocated_count += 1
	if relocated_count > 0:
		_record_history(
			state,
			engine,
			-1,
			RELOCATE_LOG_PREFIX + str(relocated_count) + " Oil token(s) to 1E space",
			"Oil supply ran short during Phase 5 resupply; relocated tokens one by one from the most expensive occupied Oil spaces (8..2) directly onto Space 1 (1 Elektro), which has unlimited capacity",
			"oil_relocation"
		)
	return relocated_count
