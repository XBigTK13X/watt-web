extends RefCounted

const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")

static func _frida_surcharge_for_human(state):
	if not state.has("frida_state"):
		return 0
	var phase_cards = state.frida_state.get("phase_cards", [])
	if phase_cards.is_empty():
		return 0
	var card = phase_cards[0]
	var max_ante = 0
	for player in state.players:
		if str(player.control_mode) != "automa_frida":
			continue
		var seat = int(player.seat_index)
		if state.auction.bought_this_round.has(seat) or state.auction.round_passed_seats.has(seat):
			continue
		var side = int(player.get("frida_side", 0))
		var choice = int(card.get("market1" if side == 0 else "market2", -1))
		if choice <= 0:
			continue
		var ante = int(card.get("ante1" if side == 0 else "ante2", 0))
		max_ante = max(max_ante, ante)
	return max_ante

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
	state.auction.high_bidder_seat = seat_index
	state.auction["auctioneer_seat"] = seat_index
	state.auction.passed_seats = []
	for done_seat in state.auction.bought_this_round:
		state.auction.passed_seats.append(done_seat)
	for passed_seat in state.auction.round_passed_seats:
		if not state.auction.passed_seats.has(passed_seat):
			state.auction.passed_seats.append(passed_seat)
	var summary_text = str(parameters.get("_log_summary", "Opened auction on Plant #" + str(plant_number) + " at " + str(opening_bid) + " elektro"))
	var default_detail = "Min bid " + str(min_bid) + " elektro" + (" (includes +" + str(surcharge) + " elektro Frida ante)" if surcharge > 0 else "") + "; " + str(player.elektro) + " elektro available"
	var detail_text = str(parameters.get("_log_detail", default_detail))
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
		plant_number = plant_number
	})
	_advance_auction_bidder(state, engine)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _handle_place_bid(state, seat_index, parameters, engine):
	if int(state.phase) != 2 or not bool(state.auction.active):
		return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "No active auction" }
	var increment = int(parameters.get("increment", 1))
	var prev_bid = int(state.auction.current_bid)
	var next_bid = int(parameters.get("amount", prev_bid + increment))
	if next_bid <= prev_bid:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Bid must exceed current bid" }
	var player = state.players[seat_index]
	var mode = str(player.control_mode)
	var required_elektro = RobotsExpansion.effective_bid_cost(player, next_bid) if mode == "automa_robots" else next_bid
	if int(player.elektro) < required_elektro:
		return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro" }
	state.auction.current_bid = next_bid
	state.auction.high_bidder_seat = seat_index
	var plant_number = int(state.auction.plant_number)
	var summary_text = "Bid " + str(next_bid) + " elektro on Plant #" + str(plant_number)
	var default_detail = "Raised from " + str(prev_bid) + " elektro; " + str(player.elektro) + " elektro available"
	var detail_text = str(parameters.get("_log_detail", default_detail))
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_PLACE_BID, {
		plant_number = plant_number
	})
	_advance_auction_bidder(state, engine)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _handle_pass_auction(state, seat_index, engine, parameters = {}):
	if int(state.phase) != 2 or not bool(state.auction.active):
		return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "No active auction" }
	if not state.auction.passed_seats.has(seat_index):
		state.auction.passed_seats.append(seat_index)
	var plant_number = int(state.auction.plant_number)
	var current_bid = int(state.auction.current_bid)
	var summary_text = "Passed auction on Plant #" + str(plant_number) + " (at " + str(current_bid) + " elektro)"
	var detail_text = str(parameters.get("_log_detail", ""))
	engine.record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_PASS_AUCTION, {
		plant_number = plant_number
	})
	_advance_auction_bidder(state, engine)
	return { accepted = true, error_code = "", message = summary_text, detail = detail_text, history_recorded = true }

static func _advance_auction_bidder(state, engine):
	var order = state.turn_order
	var high_seat = int(state.auction.high_bidder_seat)
	var eligible = []
	for seat in order:
		if not state.auction.passed_seats.has(seat):
			eligible.append(seat)
	if eligible.size() <= 1:
		_complete_auction(state, engine)
		return
	var current_bidder = int(state.auction.get("current_bidder_seat", high_seat))
	var start_idx = order.find(current_bidder)
	for offset in range(1, order.size() + 1):
		var candidate = int(order[(start_idx + offset) % order.size()])
		if not state.auction.passed_seats.has(candidate) and candidate != high_seat:
			state.auction["current_bidder_seat"] = candidate
			return
	_complete_auction(state, engine)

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
		player.elektro = int(player.elektro) - paid_cost

		var map_definition = VW.Database.get_map(state.map_id)
		var count_info = engine._player_count_info(map_definition, state.players.size())
		var max_plants = int(count_info.get("max_plants", 3))
		if player.plants.size() >= max_plants:
			player.plants.sort()
			discarded_plant = int(player.plants.pop_front())
		player.plants.append(plant_number)
		player.plants.sort()
		ResourceMarket.clamp_stored_resources(player, state.deck_id)

	state.actual_market.erase(plant_number)
	state.auction.active = false
	state.auction["last_winner_seat"] = winner_seat
	state.auction.bought_this_round.append(winner_seat)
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

