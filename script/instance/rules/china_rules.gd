extends RefCounted

const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")

static func is_planned_overrides(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return str(rule_overrides.get("deck_mode", "")).strip_edges().to_lower() == "china_planned"

static func is_planned(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	return is_planned_overrides(RechargedRules.map_rule_overrides(state))

static func removed_plants_for_seat_count(seat_count):
	var normalized_seats = int(seat_count)
	if normalized_seats <= 3:
		return [3, 4, 9, 11, 16, 18, 20, 24, 30, 33, 46]
	if normalized_seats == 4:
		return [3, 4, 11, 18, 24, 33, 46]
	return [3, 4, 33]

static func setup_planned_deck(deck, ruleset_id, seat_count):
	var removed_plants = removed_plants_for_seat_count(seat_count)
	var low_plants = []
	var middle_cards = []
	var high_plants = []
	var step_three_present = false
	for deck_card in deck.cards:
		if bool(deck_card.is_step_three):
			step_three_present = true
			continue
		var plant_number = int(deck_card.number)
		if plant_number <= 0 or removed_plants.has(plant_number):
			continue
		if plant_number >= 5 and plant_number <= 30:
			low_plants.append(plant_number)
		elif plant_number >= 31 and plant_number <= 35:
			middle_cards.append(plant_number)
		elif plant_number >= 36 and plant_number <= 50:
			high_plants.append(plant_number)
	low_plants.sort()
	if step_three_present:
		middle_cards.append(0)
	middle_cards.shuffle()
	high_plants.shuffle()
	var supply_stack = []
	supply_stack.append_array(low_plants)
	supply_stack.append_array(middle_cards)
	supply_stack.append_array(high_plants)
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	var participant_count = int(seat_count)
	if normalized_ruleset == "recharged" and int(seat_count) == 2:
		participant_count += 1
	participant_count = max(1, participant_count)
	var actual_market = []
	var deal_count = min(participant_count, supply_stack.size())
	for _deal_index in range(deal_count):
		actual_market.append(int(supply_stack.pop_front()))
	return {
		actual = actual_market,
		futures = [],
		draw_pile = supply_stack
	}

static func no_future_market(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var overrides = RechargedRules.map_rule_overrides(state)
	return bool(overrides.get("no_future_market", false)) or is_planned_overrides(overrides)

static func skip_mid_phase_two_refill(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var overrides = RechargedRules.map_rule_overrides(state)
	if not bool(overrides.get("no_mid_phase_two_refill_before_step_three", false)):
		return false
	return int(state.get("step", 1)) < 3

static func market_is_depleted(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return true
	for market_plant in state.get("actual_market", []):
		if int(market_plant) > 0:
			return false
	return true

static func remaining_phase_two_seats(state):
	var remaining_seats = []
	var auction = state.get("auction", {})
	if typeof(auction) != TYPE_DICTIONARY:
		return remaining_seats
	var bought_this_round = auction.get("bought_this_round", [])
	var round_passed_seats = auction.get("round_passed_seats", [])
	for raw_seat in state.get("turn_order", []):
		var seat_number = int(raw_seat)
		if bought_this_round.has(seat_number) or round_passed_seats.has(seat_number):
			continue
		remaining_seats.append(seat_number)
	return remaining_seats

static func should_advance_depleted_market(state):
	if not is_planned(state):
		return false
	if int(state.get("phase", 0)) != 2:
		return false
	var auction = state.get("auction", {})
	if typeof(auction) == TYPE_DICTIONARY and bool(auction.get("active", false)):
		return false
	if not market_is_depleted(state):
		return false
	return not remaining_phase_two_seats(state).is_empty()

static func record_market_depleted(state, engine):
	var summary_text = "[China] Market depleted for this round; remaining seats advance to Phase 3"
	var detail_text = "No power plants remain in the Current Market during Phase 2; all remaining seats skip Phase 2 and play continues in Phase 3"
	RechargedRules.record_system_history(state, engine, summary_text, detail_text, "market_depleted")

static func perform_step_two_replacement(state, engine):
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
	var removed_lowest = -1
	if not combined.is_empty():
		removed_lowest = int(combined[0])
		combined.remove_at(0)
	var draw_pile = state.get("draw_pile", [])
	var added_plant = -1
	var step_three_deferred = false
	while not draw_pile.is_empty():
		var next_card = int(draw_pile.pop_front())
		if next_card == 0:
			step_three_deferred = true
			state["step_three_pending"] = true
			break
		if next_card > 0:
			added_plant = next_card
			combined.append(next_card)
			break
	combined.sort()
	state["actual_market"] = combined
	state["futures_market"] = []
	state["draw_pile"] = draw_pile
	var summary_text = ""
	var detail_text = ""
	if step_three_deferred:
		summary_text = "[China] Step 2 replaced lowest Plant #" + str(removed_lowest) + " with next planned Step 3 card (activation deferred to Phase 5)"
		detail_text = "Step 2 removes the smallest market plant and replaces it from the top of the planned supply stack; the Step 3 card only activates in Phase 5"
	else:
		summary_text = "[China] Step 2 replaced lowest Plant #" + str(removed_lowest) + " with next planned Plant #" + str(added_plant)
		detail_text = "Step 2 removes the smallest market plant and replaces it with the top plant from the planned supply stack"
	RechargedRules.record_system_history(state, engine, summary_text, detail_text, "step_two", {
		plant_number = max(0, added_plant)
	})
	return {
		removed_lowest = removed_lowest,
		added_plant = added_plant,
		step_three_deferred = step_three_deferred
	}

static func activate_step_three_in_phase_five(state, engine):
	var actual_market = []
	for raw_plant in state.get("actual_market", []):
		var actual_plant = int(raw_plant)
		if actual_plant > 0:
			actual_market.append(actual_plant)
	actual_market.sort()
	var removed_lowest = -1
	if not actual_market.is_empty():
		removed_lowest = int(actual_market[0])
		actual_market.remove_at(0)
	var draw_pile = state.get("draw_pile", [])
	var drawn_plants = []
	while actual_market.size() < 4 and not draw_pile.is_empty():
		var next_card = int(draw_pile.pop_front())
		if next_card <= 0:
			continue
		actual_market.append(next_card)
		drawn_plants.append(next_card)
	actual_market.sort()
	state["actual_market"] = actual_market
	state["futures_market"] = []
	state["draw_pile"] = draw_pile
	state["step"] = 3
	state["step_three_pending"] = false
	var summary_text = "[China] Step 3 activated in Phase 5 (4-plant market active; mid-auction refill enabled)"
	var detail_text = "Removed smallest Plant #" + str(removed_lowest) + " and drew " + str(drawn_plants.size()) + " plant(s) to fill the 4-plant Step 3 market"
	RechargedRules.record_system_history(state, engine, summary_text, detail_text, "step_three", {
		plant_number = max(0, removed_lowest),
		step_changed = true,
		to_step = 3
	})
	return true

static func target_market_size(player_count):
	var normalized_players = int(player_count)
	if normalized_players <= 2:
		return 2
	return max(2, normalized_players - 1)

static func minimum_draw(player_count):
	var normalized_players = int(player_count)
	if normalized_players <= 3:
		return 1
	if normalized_players <= 5:
		return 2
	return 3

static func cycle_step_three_phase_five(state, engine):
	var actual_market = []
	for raw_plant in state.get("actual_market", []):
		var actual_plant = int(raw_plant)
		if actual_plant > 0:
			actual_market.append(actual_plant)
	actual_market.sort()
	if actual_market.is_empty():
		state["actual_market"] = actual_market
		state["futures_market"] = []
		return false
	var removed_lowest = int(actual_market[0])
	actual_market.remove_at(0)
	var draw_pile = state.get("draw_pile", [])
	var added_plant = -1
	while not draw_pile.is_empty():
		var next_card = int(draw_pile.pop_front())
		if next_card <= 0:
			continue
		added_plant = next_card
		actual_market.append(added_plant)
		break
	actual_market.sort()
	state["actual_market"] = actual_market
	state["futures_market"] = []
	state["draw_pile"] = draw_pile
	var summary_text = ""
	if added_plant > 0:
		summary_text = "[China] Step 3 Phase 5 replaced lowest Plant #" + str(removed_lowest) + " with Plant #" + str(added_plant)
	else:
		summary_text = "[China] Step 3 Phase 5 removed lowest Plant #" + str(removed_lowest) + " (supply empty)"
	var detail_text = "Step 3 keeps a 4-plant market by removing the smallest plant and replacing it with the next plant from the planned supply stack"
	RechargedRules.record_system_history(state, engine, summary_text, detail_text, "market_cycle", {
		plant_number = removed_lowest
	})
	return true

static func refill_phase_five_market(state, engine):
	if bool(state.get("step_three_pending", false)):
		return activate_step_three_in_phase_five(state, engine)
	if int(state.get("step", 1)) >= 3:
		return cycle_step_three_phase_five(state, engine)
	var actual_market = []
	for raw_plant in state.get("actual_market", []):
		var actual_plant = int(raw_plant)
		if actual_plant > 0:
			actual_market.append(actual_plant)
	actual_market.sort()
	var player_count = state.get("players", []).size()
	var target_size = target_market_size(player_count)
	var minimum_plants = minimum_draw(player_count)
	var draw_pile = state.get("draw_pile", [])
	var drawn_plants = []
	var step_three_triggered = false
	while drawn_plants.size() < minimum_plants or actual_market.size() < target_size:
		if draw_pile.is_empty():
			break
		var next_card = int(draw_pile.pop_front())
		if next_card == 0:
			step_three_triggered = true
			break
		if next_card > 0:
			actual_market.append(next_card)
			drawn_plants.append(next_card)
	if step_three_triggered:
		state["actual_market"] = actual_market
		state["futures_market"] = []
		state["draw_pile"] = draw_pile
		var refill_summary = "[China] Phase 5 planned-economy refill drew " + str(drawn_plants.size()) + " plant(s) and pruned [] to target market size " + str(target_size)
		var refill_detail = "Drew " + str(drawn_plants.size()) + " plant(s) (minimum " + str(minimum_plants) + " for " + str(player_count) + " players); Step 3 card was drawn during the refill"
		RechargedRules.record_system_history(state, engine, refill_summary, refill_detail, "market_cycle")
		return activate_step_three_in_phase_five(state, engine)
	actual_market.sort()
	var pruned_plants = []
	while actual_market.size() > target_size:
		var lowest_plant = int(actual_market[0])
		actual_market.remove_at(0)
		pruned_plants.append(lowest_plant)
	actual_market.sort()
	state["actual_market"] = actual_market
	state["futures_market"] = []
	state["draw_pile"] = draw_pile
	var pruned_labels = []
	for pruned_plant in pruned_plants:
		pruned_labels.append("#" + str(pruned_plant))
	var pruned_text = "[" + ", ".join(pruned_labels) + "]"
	var summary_text = "[China] Phase 5 planned-economy refill drew " + str(drawn_plants.size()) + " plant(s) and pruned " + pruned_text + " to target market size " + str(target_size)
	var detail_text = "Minimum draw was " + str(minimum_plants) + " plant(s) for " + str(player_count) + " players; lowest-numbered plants are pruned to keep " + str(target_size) + " plants and the largest plant is never removed in Steps 1-2"
	RechargedRules.record_system_history(state, engine, summary_text, detail_text, "market_cycle")
	return true
