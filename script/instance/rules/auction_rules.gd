extends RefCounted

const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")

static func _frida_surcharge_for_human(state):
	return PlantMarket.compute_frida_surcharge(state)

static func _seat_list_contains(seat_list, target_seat):
	var normalized_target = int(target_seat)
	for seat_entry in seat_list:
		if int(seat_entry) == normalized_target:
			return true
	return false

static func _rebuild_awaiting_response_seats(state, actor_seat):
	var order = state.turn_order
	var actor_value = int(actor_seat)
	var passed_seats = state.auction.passed_seats
	var awaiting_seats = []
	var start_index = -1
	for order_index in range(order.size()):
		if int(order[order_index]) == actor_value:
			start_index = order_index
			break
	for offset in range(1, order.size() + 1):
		var candidate_index = (start_index + offset) % order.size()
		var candidate_seat = int(order[candidate_index])
		if candidate_seat != actor_value and not _seat_list_contains(passed_seats, candidate_seat):
			awaiting_seats.append(candidate_seat)
	state.auction["awaiting_response_seats"] = awaiting_seats

static func _handle_select_plant(state, seat_index, parameters, engine):
	if int(state.phase) != 2 or bool(state.auction.active):
		return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Cannot nominate plant now" }
	var plant_number = int(parameters.get("plant_number", 0))
	if not state.actual_market.has(plant_number):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Plant not in Actual Market" }
	var player = state.players[seat_index]
	var mode = str(player.control_mode)
	var surcharge = 0 if mode == "automa_frida" else _frida_surcharge_for_human(state)
	var min_bid = plant_number + surcharge
	var opening_bid = int(parameters.get("bid", min_bid))
	if opening_bid < min_bid:
		opening_bid = min_bid
	if mode != "automa_frida":
		var required_elektro = RobotsExpansion.effective_bid_cost(player, opening_bid) if mode == "automa_robots" else opening_bid
		if int(player.elektro) < required_elektro:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro" }

	state.auction.active = true
	state.auction.plant_number = plant_number
	state.auction.current_bid = opening_bid
	state.auction.high_bidder_seat = int(seat_index)
	state.auction["current_bidder_seat"] = int(seat_index)
	state.auction["auctioneer_seat"] = int(seat_index)
	state.auction["player_bids"] = { str(int(seat_index)): opening_bid }
	state.auction.passed_seats = []
	for done_seat in state.auction.bought_this_round:
		state.auction.passed_seats.append(int(done_seat))
	for passed_seat in state.auction.round_passed_seats:
		if not _seat_list_contains(state.auction.passed_seats, passed_seat):
			state.auction.passed_seats.append(int(passed_seat))
	_rebuild_awaiting_response_seats(state, seat_index)
	var summary_text = str(parameters.get("_log_summary", "Opened auction on Plant #" + str(plant_number) + " at " + str(opening_bid) + " elektro"))
	var default_detail = "Min bid " + str(min_bid) + " elektro" + (" (includes +" + str(surcharge) + " elektro Frida ante)" if surcharge > 0 else "") + "; " + str(player.elektro) + " elektro available"
	var detail_text = str(parameters.get("_log_detail", default_detail))
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
		plant_number = plant_number
	})
	_advance_auction_bidder(state, engine)
	PlantMarket.sync_market_minimum_costs(state)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _handle_place_bid(state, seat_index, parameters, engine):
	if int(state.phase) != 2 or not bool(state.auction.active):
		return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "No active auction" }
	var increment = int(parameters.get("increment", 1))
	var previous_bid = int(state.auction.current_bid)
	var next_bid = int(parameters.get("amount", previous_bid + increment))
	if next_bid <= previous_bid:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Bid must exceed current bid" }
	var player = state.players[seat_index]
	var mode = str(player.control_mode)
	var required_elektro = RobotsExpansion.effective_bid_cost(player, next_bid) if mode == "automa_robots" else next_bid
	if int(player.elektro) < required_elektro:
		return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro" }
	state.auction.current_bid = next_bid
	state.auction.high_bidder_seat = int(seat_index)
	state.auction["current_bidder_seat"] = int(seat_index)
	var player_bids = state.auction.get("player_bids", {})
	player_bids[str(int(seat_index))] = next_bid
	state.auction["player_bids"] = player_bids
	_rebuild_awaiting_response_seats(state, seat_index)
	var plant_number = int(state.auction.plant_number)
	var summary_text = "Bid " + str(next_bid) + " elektro on Plant #" + str(plant_number)
	var default_detail = "Raised from " + str(previous_bid) + " elektro; " + str(player.elektro) + " elektro available"
	var detail_text = str(parameters.get("_log_detail", default_detail))
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_PLACE_BID, {
		plant_number = plant_number
	})
	_advance_auction_bidder(state, engine)
	PlantMarket.sync_market_minimum_costs(state)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _handle_pass_auction(state, seat_index, engine, parameters = {}):
	if int(state.phase) != 2 or not bool(state.auction.active):
		return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "No active auction" }
	var plant_number = int(state.auction.plant_number)
	var current_bid = int(state.auction.current_bid)
	var summary_text = "Passed auction on Plant #" + str(plant_number) + " (at " + str(current_bid) + " elektro)"
	var detail_text = str(parameters.get("_log_detail", ""))
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_PASS_AUCTION, {
		plant_number = plant_number
	})
	pass_bidder(state, seat_index, engine)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func pass_bidder(state, seat_index, engine):
	var passing_seat = int(seat_index)
	if not _seat_list_contains(state.auction.passed_seats, passing_seat):
		state.auction.passed_seats.append(passing_seat)
	state.auction["current_bidder_seat"] = passing_seat
	if state.auction.has("awaiting_response_seats"):
		var remaining_awaiting = []
		for waiting_seat in state.auction["awaiting_response_seats"]:
			if int(waiting_seat) != passing_seat:
				remaining_awaiting.append(int(waiting_seat))
		state.auction["awaiting_response_seats"] = remaining_awaiting
	_advance_auction_bidder(state, engine)
	PlantMarket.sync_market_minimum_costs(state)

static func pass_nomination(state, seat_index, engine):
	if not state.auction.round_passed_seats.has(seat_index):
		state.auction.round_passed_seats.append(seat_index)
	_advance_phase_two_turn(state, engine)
	PlantMarket.sync_market_minimum_costs(state)

static func _advance_auction_bidder(state, engine):
	var order = state.turn_order
	var high_seat = int(state.auction.high_bidder_seat)
	var eligible = []
	for seat in order:
		var normalized_seat = int(seat)
		if not _seat_list_contains(state.auction.passed_seats, normalized_seat):
			eligible.append(normalized_seat)
	if eligible.size() <= 1:
		_complete_auction(state, engine)
		return
	if state.auction.has("awaiting_response_seats"):
		var cleaned_awaiting = []
		for waiting_seat in state.auction["awaiting_response_seats"]:
			var normalized_waiting = int(waiting_seat)
			if normalized_waiting != high_seat and not _seat_list_contains(state.auction.passed_seats, normalized_waiting) and not cleaned_awaiting.has(normalized_waiting):
				cleaned_awaiting.append(normalized_waiting)
		state.auction["awaiting_response_seats"] = cleaned_awaiting
		if not cleaned_awaiting.is_empty():
			state.auction["current_bidder_seat"] = int(cleaned_awaiting[0])
			return
	var current_bidder = int(state.auction.get("current_bidder_seat", high_seat))
	var start_index = -1
	for order_index in range(order.size()):
		if int(order[order_index]) == current_bidder:
			start_index = order_index
			break
	if start_index < 0:
		for order_index in range(order.size()):
			if int(order[order_index]) == high_seat:
				start_index = order_index
				break
	for offset in range(1, order.size() + 1):
		var candidate = int(order[(start_index + offset) % order.size()])
		if not _seat_list_contains(state.auction.passed_seats, candidate) and candidate != high_seat:
			state.auction["current_bidder_seat"] = candidate
			return
	_complete_auction(state, engine)

static func _record_round_purchase(state, winner_seat, player, plant_number, paid_cost, is_frida):
	var round_purchases = state.auction.get("round_purchases", [])
	round_purchases.append({
		seat_index = int(winner_seat),
		player_name = str(player.get("player_name", "Player")),
		player_color = str(player.get("color", "")),
		plant_number = int(plant_number),
		cost = int(paid_cost),
		is_frida = bool(is_frida)
	})
	state.auction["round_purchases"] = round_purchases

static func _complete_auction(state, engine):
	var winner_seat = int(state.auction.high_bidder_seat)
	var plant_number = int(state.auction.plant_number)
	var cost = int(state.auction.current_bid)
	var player = state.players[winner_seat]
	var mode = str(player.control_mode)
	var paid_cost = cost
	var discarded_plant = -1
	var stack_position = ""
	if mode == "automa_frida":
		paid_cost = 0
		if player.plants.is_empty():
			player.plants.append(plant_number)
			stack_position = "placed on top (first plant)"
		elif plant_number > int(player.plants[0]):
			player.plants.push_front(plant_number)
			stack_position = "placed on top of stack"
		else:
			player.plants.insert(1, plant_number)
			stack_position = "tucked underneath top plant #" + str(player.plants[0])
		if player.plants.size() > 3:
			discarded_plant = int(player.plants.pop_back())
	else:
		paid_cost = RobotsExpansion.effective_bid_cost(player, cost) if mode == "automa_robots" else cost
		var map_definition = VW.Database.get_map(state.map_id)
		var count_info = engine._player_count_info(map_definition, state.players.size())
		var max_plants = int(count_info.get("max_plants", 3))
		if mode != "automa_robots" and player.plants.size() >= max_plants:
			state.actual_market.erase(plant_number)
			state.auction.active = false
			state.auction["current_bidder_seat"] = -1
			state.auction["awaiting_response_seats"] = []
			state.auction["player_bids"] = {}
			state.auction["last_winner_seat"] = winner_seat
			state.auction.bought_this_round.append(winner_seat)
			_record_round_purchase(state, winner_seat, player, plant_number, paid_cost, false)
			state.auction.any_plant_sold_this_round = true
			PlantMarket.sync_market_minimum_costs(state)
			state["pending_plant_replacement"] = {
				active = true,
				seat_index = winner_seat,
				new_plant_number = plant_number,
				cost = paid_cost
			}
			return
		player.elektro = int(player.elektro) - paid_cost
		var discarded_resources = []
		if player.plants.size() >= max_plants:
			player.plants.sort()
			discarded_plant = int(player.plants.pop_front())
			var plant_resources = ResourceMarket.ensure_plant_resources(player, state.deck_id)
			discarded_resources = plant_resources.get(str(discarded_plant), []).duplicate()
			plant_resources.erase(str(discarded_plant))
		player.plants.append(plant_number)
		player.plants.sort()
		ResourceMarket.shift_resources_from_discarded_plant(player, state.deck_id, discarded_resources)

	state.actual_market.erase(plant_number)
	state.auction.active = false
	state.auction["current_bidder_seat"] = -1
	state.auction["awaiting_response_seats"] = []
	state.auction["player_bids"] = {}
	state.auction["last_winner_seat"] = winner_seat
	state.auction.bought_this_round.append(winner_seat)
	_record_round_purchase(state, winner_seat, player, plant_number, paid_cost, mode == "automa_frida")
	state.auction.any_plant_sold_this_round = true
	var summary_text = "Won Plant #" + str(plant_number) + (" (Frida auction)" if mode == "automa_frida" else " for " + str(paid_cost) + " elektro")
	var detail_parts = []
	if mode == "automa_frida":
		detail_parts.append(stack_position)
	else:
		if mode == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_HALF_BID):
			detail_parts.append("Slot 5 [Half Bid]: bid " + str(cost) + " elektro -> paid " + str(paid_cost) + " elektro")
		detail_parts.append("Elektro remaining: " + str(player.elektro) + " elektro")
	if discarded_plant > 0:
		detail_parts.append("discarded Plant #" + str(discarded_plant) + " (plant limit)")
	detail_parts.append("owned: " + str(player.plants))
	engine.record_history(state, winner_seat, summary_text, "; ".join(detail_parts), "auction_won", {
		plant_number = plant_number,
		elektro_delta = -paid_cost
	})
	PlantMarket.draw_replacement(state, engine._max_connected_cities(state), engine)
	_advance_phase_two_turn(state, engine)
	PlantMarket.sync_market_minimum_costs(state)

static func _handle_replace_plant(state, seat_index, parameters, engine):
	var pending = state.get("pending_plant_replacement", {})
	if not bool(pending.get("active", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No plant replacement pending" }
	if int(pending.get("seat_index", -1)) != int(seat_index):
		return { accepted = false, error_code = NetworkProtocol.ERROR_NOT_YOUR_TURN, message = "Not your plant replacement" }
	var player = state.players[seat_index]
	var discard_plant_number = int(parameters.get("discard_plant_number", 0))
	var owns_discard = false
	for owned_plant in player.plants:
		if int(owned_plant) == discard_plant_number:
			owns_discard = true
			break
	if not owns_discard:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "You do not own Plant #" + str(discard_plant_number) }
	var new_plant_number = int(pending.get("new_plant_number", 0))
	var paid_cost = int(pending.get("cost", 0))
	player.elektro = int(player.elektro) - paid_cost
	var plant_resources = ResourceMarket.ensure_plant_resources(player, state.deck_id)
	var discarded_resources = plant_resources.get(str(discard_plant_number), []).duplicate()
	var next_plants = []
	for owned_plant in player.plants:
		if int(owned_plant) != discard_plant_number:
			next_plants.append(int(owned_plant))
	next_plants.append(new_plant_number)
	next_plants.sort()
	player.plants = next_plants
	plant_resources.erase(str(discard_plant_number))
	var shift_result = ResourceMarket.shift_resources_from_discarded_plant(player, state.deck_id, discarded_resources)
	state["pending_plant_replacement"] = { active = false }

	var detail_parts = [
		"Elektro remaining: " + str(player.elektro) + " elektro",
		"replaced Plant #" + str(discard_plant_number)
	]
	var shifted_parts = []
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		var shifted_count = int(shift_result.shifted.get(resource_key, 0))
		if shifted_count > 0:
			shifted_parts.append(str(shifted_count) + " " + resource_key)
	if not shifted_parts.is_empty():
		detail_parts.append("shifted fuel: " + ", ".join(shifted_parts))
	var returned_parts = []
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		var returned_count = int(shift_result.discarded.get(resource_key, 0))
		if returned_count > 0:
			returned_parts.append(str(returned_count) + " " + resource_key)
	if not returned_parts.is_empty():
		detail_parts.append("returned fuel: " + ", ".join(returned_parts))
	detail_parts.append("owned: " + str(player.plants))

	engine.record_history(state, seat_index, "Won Plant #" + str(new_plant_number) + " for " + str(paid_cost) + " elektro", "; ".join(detail_parts), "auction_won", {
		plant_number = new_plant_number,
		elektro_delta = -paid_cost
	})
	PlantMarket.draw_replacement(state, engine._max_connected_cities(state), engine)
	_advance_phase_two_turn(state, engine)
	PlantMarket.sync_market_minimum_costs(state)
	return {
		accepted = true,
		error_code = "",
		message = "Replaced Plant #" + str(discard_plant_number) + " with Plant #" + str(new_plant_number),
		history_recorded = true
	}

static func _advance_phase_two_turn(state, engine):
	var order = state.turn_order
	var auctioneer_seat = int(state.auction.get("auctioneer_seat", -1))
	var last_winner = int(state.auction.get("last_winner_seat", -1))
	if auctioneer_seat >= 0 and last_winner >= 0 and last_winner != auctioneer_seat:
		var auctioneer_player = state.players[auctioneer_seat]
		if str(auctioneer_player.control_mode) != "automa_frida" and not state.auction.bought_this_round.has(auctioneer_seat) and not state.auction.round_passed_seats.has(auctioneer_seat):
			var retained_index = order.find(auctioneer_seat)
			if retained_index >= 0:
				state.auction["last_winner_seat"] = -1
				state.active_turn_position = retained_index
				return
	for index in range(order.size()):
		var candidate = int(order[index])
		if not state.auction.bought_this_round.has(candidate) and not state.auction.round_passed_seats.has(candidate):
			state.auction["last_winner_seat"] = -1
			state.active_turn_position = index
			return
	if not bool(state.auction.any_plant_sold_this_round):
		var combined = state.actual_market + state.futures_market
		combined.sort()
		if not combined.is_empty():
			var lowest = int(combined[0])
			state.actual_market.erase(lowest)
			state.futures_market.erase(lowest)
			engine.record_history(state, -1, "Removed lowest Plant #" + str(lowest), "No plants were sold in Phase 2", "market_removal", {
				plant_number = lowest
			})
			PlantMarket.draw_replacement(state, engine._max_connected_cities(state), engine)
	PlantMarket.finalize_step_three_if_pending(state, engine)
	if int(state.round_number) == 1:
		engine.determine_player_order(state, true)
	state.phase = 3
	state.phase_done_seats = []
	state.active_turn_position = state.turn_order.size() - 1

