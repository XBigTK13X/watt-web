extends RefCounted

static func setup_deck_and_market(deck_id, removed_count):
	var deck = VW.Database.get_deck(deck_id)
	if deck == null:
		return { actual = [], futures = [], draw_pile = [] }

	var sorted_cards = []
	var step_three_present = false
	for card in deck.cards:
		if card.is_step_three:
			step_three_present = true
		else:
			sorted_cards.append(card.number)
	sorted_cards.sort()

	var actual = []
	var futures = []
	var pool = []
	var plant_thirteen_index = -1

	for index in range(sorted_cards.size()):
		var plant_number = sorted_cards[index]
		if index < 4:
			actual.append(plant_number)
		elif index < 8:
			futures.append(plant_number)
		else:
			if plant_number == 13 and plant_thirteen_index == -1:
				plant_thirteen_index = pool.size()
			pool.append(plant_number)

	var top_card = -1
	if plant_thirteen_index != -1:
		top_card = pool[plant_thirteen_index]
		pool.remove_at(plant_thirteen_index)

	pool.shuffle()
	var trim_amount = min(int(removed_count), pool.size())
	for _trim in range(trim_amount):
		pool.pop_back()

	if top_card != -1:
		pool.push_front(top_card)
	if step_three_present:
		pool.append(0)

	return {
		actual = actual,
		futures = futures,
		draw_pile = pool
	}

static func sort_market(state):
	var combined = []
	for plant_number in state.actual_market:
		if int(plant_number) > 0:
			combined.append(int(plant_number))
	for plant_number in state.futures_market:
		if int(plant_number) > 0:
			combined.append(int(plant_number))
	combined.sort()

	var step = int(state.step)
	var pending_step_three = bool(state.get("step_three_pending", false))
	state.actual_market.clear()
	state.futures_market.clear()
	if step == 3:
		for plant_number in combined:
			state.actual_market.append(plant_number)
	else:
		var actual_limit = min(4, combined.size())
		for index in range(combined.size()):
			if index < actual_limit:
				state.actual_market.append(combined[index])
			else:
				state.futures_market.append(combined[index])
		if pending_step_three and int(state.get("phase", 0)) == 2:
			state.futures_market.append(0)

static func draw_replacement(state, max_cities = 0, engine = null):
	if state.draw_pile.is_empty():
		sort_market(state)
		return false
	var next_card = int(state.draw_pile.pop_front())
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
	if next_card == 0:
		var phase = int(state.get("phase", 2))
		state.draw_pile.shuffle()
		if phase == 2:
			state["step_three_pending"] = true
			sort_market(state)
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
			if engine != null:
				var detail_text = "Futures market cleared" + ("; removed lowest Plant #" + str(removed_lowest) if removed_lowest > 0 else "")
				engine.record_history(state, -1, "Step 3 activated", detail_text, "step_three", {
					plant_number = max(0, removed_lowest),
					step_changed = true,
					to_step = 3
				})
		sort_market(state)
		return true
	state.futures_market.append(next_card)
	sort_market(state)
	if max_cities > 0:
		remove_plants_at_or_below(state, max_cities, engine)
	return false

static func finalize_step_three_if_pending(state, engine = null):
	if not bool(state.get("step_three_pending", false)):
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
	sort_market(state)
	if engine != null:
		var detail_text = "Futures market cleared" + ("; removed lowest Plant #" + str(removed_lowest) if removed_lowest > 0 else "")
		engine.record_history(state, -1, "Step 3 activated", detail_text, "step_three", {
			plant_number = max(0, removed_lowest),
			step_changed = true,
			to_step = 3
		})
	return true

static func remove_plants_at_or_below(state, threshold, engine = null):
	var removed_any = false
	var removed_list = []
	var target_size = 6 if int(state.step) == 3 else 8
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
		sort_market(state)
		while state.actual_market.size() + state.futures_market.size() < target_size and not state.draw_pile.is_empty():
			var step_three_triggered = draw_replacement(state, 0, engine)
			if step_three_triggered:
				target_size = 6
				break
		sort_market(state)
	if removed_any and engine != null:
		engine.record_history(state, -1, "Removed obsolete plants: " + ", ".join(removed_list), "Plant number <= max built cities (" + str(threshold) + ")", "market_removal")
	return removed_any

static func cycle_bureaucracy_market(state, engine = null):
	var combined = state.actual_market + state.futures_market
	combined.sort()
	if combined.is_empty():
		return
	if int(state.step) == 3:
		var lowest = int(combined.pop_front())
		state.actual_market = combined
		state.futures_market.clear()
		if engine != null:
			engine.record_history(state, -1, "Cycled plant market (Step 3)", "Removed lowest Plant #" + str(lowest) + " from game", "market_cycle", {
				plant_number = lowest
			})
		state["_cycling_market"] = true
		draw_replacement(state, 0, engine)
		state.erase("_cycling_market")
	else:
		var highest = int(combined.pop_back())
		state.actual_market = combined
		state.futures_market.clear()
		var was_draw_pile_empty = state.draw_pile.is_empty()
		state.draw_pile.append(highest)
		if engine != null:
			engine.record_history(state, -1, "Cycled plant market", "Moved highest Plant #" + str(highest) + " to bottom of draw pile", "market_cycle", {
				plant_number = highest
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
	var auction = state.get("auction", {})
	if bool(auction.get("active", false)):
		if int(auction.get("plant_number", 0)) == numeric_plant:
			return max(numeric_plant, int(auction.get("current_bid", numeric_plant)))
		return numeric_plant
	var surcharge = compute_frida_surcharge(state) if state.has("frida_state") else int(state.get("frida_surcharge", 0))
	return numeric_plant + max(0, surcharge)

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
