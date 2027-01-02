extends RefCounted

const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const RechargedTrust = preload("res://script/instance/rules/recharged_trust.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const MiddleEastRules = preload("res://script/instance/rules/middle_east_rules.gd")

static func _frida_surcharge_for_human(state):
	return PlantMarket.compute_frida_surcharge(state)

static func _seat_list_contains(seat_list, target_seat):
	var normalized_target = int(target_seat)
	for seat_entry in seat_list:
		if int(seat_entry) == normalized_target:
			return true
	return false

static func map_name_for_state(state):
	var map_definition = RechargedRules.map_definition(state)
	if map_definition != null and str(map_definition.display_name).strip_edges() != "":
		return str(map_definition.display_name).strip_edges()
	return str(state.get("map_id", "")).replace("_", " ").capitalize()

static func swap_turn_order_and_auction_phases_enabled(state):
	return bool(RechargedRules.map_rule_overrides(state).get("swap_turn_order_and_auction_phases", false))

static func phase_order_swap_map_label(state):
	var map_definition = RechargedRules.map_definition(state)
	if map_definition != null and str(map_definition.id) == "baden_wurttemberg":
		return "Baden-Württemberg"
	return map_name_for_state(state)

static func _remove_lowest_market_plants(state, engine, remove_count):
	var combined = []
	for market_plant in state.actual_market:
		if int(market_plant) > 0:
			combined.append(int(market_plant))
	for market_plant in state.futures_market:
		if int(market_plant) > 0:
			combined.append(int(market_plant))
	combined.sort()
	var removed_numbers = []
	for _remove_index in range(min(int(remove_count), combined.size())):
		var lowest_plant = int(combined.pop_front())
		removed_numbers.append(lowest_plant)
		state.actual_market.erase(lowest_plant)
		state.futures_market.erase(lowest_plant)
	if removed_numbers.is_empty():
		return removed_numbers
	var max_cities = 0
	if engine != null:
		max_cities = int(engine._max_connected_cities(state))
	for _draw_index in range(removed_numbers.size()):
		PlantMarket.draw_replacement(state, max_cities, engine)
	return removed_numbers

static func nuclear_allowed_regions(state):
	var allowed_regions = []
	var overrides = RechargedRules.map_rule_overrides(state)
	var raw_regions = overrides.get("nuclear_allowed_regions", [])
	if raw_regions is Array:
		for raw_region in raw_regions:
			var region_id = str(raw_region)
			if region_id != "" and not allowed_regions.has(region_id):
				allowed_regions.append(region_id)
	return allowed_regions

static func nuclear_ban_reason(state):
	var overrides = RechargedRules.map_rule_overrides(state)
	var configured_reason = str(overrides.get("nuclear_ban_reason", "")).strip_edges()
	if configured_reason != "":
		return configured_reason
	return "Nuclear plants require at least 1 city in " + map_name_for_state(state)

static func nuclear_auto_pass_reason(state):
	var ban_reason = nuclear_ban_reason(state)
	var prefix = "Nuclear plants require at least 1 city in "
	if ban_reason.begins_with(prefix):
		return "no city in " + ban_reason.substr(prefix.length())
	return ban_reason

static func can_player_buy_plant(state, seat_index, plant_number):
	if state != null and typeof(state) == TYPE_DICTIONARY and AustraliaRules.is_uranium_mine(state, int(plant_number)):
		var players = state.get("players", [])
		var candidate_player = null
		if int(seat_index) >= 0 and int(seat_index) < players.size():
			candidate_player = players[int(seat_index)]
		if candidate_player != null and str(candidate_player.get("control_mode", "")) == "automa_robots":
			return { allowed = false, reason = "[Australia] Robots never bid on or buy Uranium Mines" }
	var allowed_regions = nuclear_allowed_regions(state)
	if allowed_regions.is_empty():
		return { allowed = true, reason = "" }
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return { allowed = true, reason = "" }
	var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
	if plant_definition == null or str(plant_definition.fuel_type).strip_edges().to_lower() != "uranium":
		return { allowed = true, reason = "" }
	var map_definition = RechargedRules.map_definition(state)
	if map_definition == null:
		return { allowed = true, reason = "" }
	var players = state.get("players", [])
	var normalized_seat = int(seat_index)
	var player = null
	if normalized_seat >= 0 and normalized_seat < players.size():
		player = players[normalized_seat]
	if player == null:
		for candidate_player in players:
			if int(candidate_player.get("seat_index", -1)) == normalized_seat:
				player = candidate_player
				break
	if player == null:
		return { allowed = true, reason = "" }
	for built_city_id in player.get("built_cities", []):
		var city_definition = map_definition.cities.get(str(built_city_id), null)
		if city_definition == null:
			continue
		if allowed_regions.has(str(city_definition.region_id)):
			return { allowed = true, reason = "" }
	return { allowed = false, reason = nuclear_ban_reason(state) }

static func _auto_pass_nuclear_restricted_seats(state, engine, plant_number, exempt_seat = -1):
	var allowed_regions = nuclear_allowed_regions(state)
	if allowed_regions.is_empty():
		return
	var plant_definition = VW.Database.get_plant_for_state(state, int(plant_number))
	if plant_definition == null or str(plant_definition.fuel_type).strip_edges().to_lower() != "uranium":
		return
	var auction = state.get("auction", {})
	if typeof(auction) != TYPE_DICTIONARY:
		return
	var passed_seats = auction.get("passed_seats", [])
	var summary_text = "[" + map_name_for_state(state) + "] Auto-passed Nuclear auction (" + nuclear_auto_pass_reason(state) + ")"
	var detail_text = nuclear_ban_reason(state)
	for raw_seat in state.get("turn_order", []):
		var seat_number = int(raw_seat)
		if seat_number == int(exempt_seat):
			continue
		if _seat_list_contains(passed_seats, seat_number):
			continue
		var eligibility = can_player_buy_plant(state, seat_number, plant_number)
		if bool(eligibility.get("allowed", true)):
			continue
		passed_seats.append(seat_number)
		if engine != null:
			engine.record_history(state, seat_number, summary_text, detail_text, "auto_pass", {
				plant_number = int(plant_number)
			})
	auction["passed_seats"] = passed_seats
	state["auction"] = auction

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
	var plant_eligibility = can_player_buy_plant(state, seat_index, plant_number)
	if not bool(plant_eligibility.get("allowed", true)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = str(plant_eligibility.get("reason", "Cannot buy this plant")) }
	var is_discounted = RechargedRules.is_discounted_plant(state, plant_number)
	var surcharge = 0 if mode == "automa_frida" else _frida_surcharge_for_human(state)
	var base_min_bid = 1 if is_discounted else plant_number
	var min_bid = base_min_bid + surcharge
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
	var discount_note = " (discounted min bid 1E)" if is_discounted else ""
	var default_summary = "Opened auction on Plant #" + str(plant_number) + " at " + str(opening_bid) + " elektro" + discount_note
	var summary_text = str(parameters.get("_log_summary", default_summary))
	if is_discounted and summary_text.find("(discounted min bid 1E)") < 0:
		summary_text += discount_note
	var default_detail = "Min bid " + str(min_bid) + " elektro" + discount_note + (" (includes +" + str(surcharge) + " elektro Frida ante)" if surcharge > 0 else "") + "; " + str(player.elektro) + " elektro available"
	var detail_text = str(parameters.get("_log_detail", default_detail))
	if is_discounted and detail_text.find("(discounted min bid 1E)") < 0:
		detail_text += discount_note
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
	var plant_number = int(state.auction.plant_number)
	var plant_eligibility = can_player_buy_plant(state, seat_index, plant_number)
	if not bool(plant_eligibility.get("allowed", true)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = str(plant_eligibility.get("reason", "Cannot buy this plant")) }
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

static func maybe_apply_first_pass_removal(state, engine):
	var overrides = RechargedRules.map_rule_overrides(state)
	if not bool(overrides.get("remove_smallest_on_first_pass", false)):
		return false
	var current_round = int(state.get("round_number", 1))
	if current_round < 2:
		return false
	var auction = state.get("auction", {})
	if typeof(auction) != TYPE_DICTIONARY:
		return false
	if int(auction.get("first_pass_removal_round", 0)) == current_round:
		return false
	auction["first_pass_removal_round"] = current_round
	state["auction"] = auction
	var actual_market = state.get("actual_market", [])
	var lowest_plant = -1
	for market_plant in actual_market:
		var numeric_plant = int(market_plant)
		if numeric_plant > 0 and (lowest_plant < 0 or numeric_plant < lowest_plant):
			lowest_plant = numeric_plant
	if lowest_plant <= 0:
		return false
	actual_market.erase(lowest_plant)
	state["actual_market"] = actual_market
	PlantMarket.draw_replacement(state, 0, engine)
	var map_name = map_name_for_state(state)
	var summary_text = "[" + map_name + "] First pass in Round " + str(current_round) + " removed lowest Plant #" + str(lowest_plant) + " and drew a replacement"
	var detail_text = map_name + " rule: the first pass instead of opening a Phase 2 auction in Round " + str(current_round) + " removes the smallest Actual Market plant from the game and replaces it from the top of the supply stack"
	if engine != null:
		engine.record_history(state, -1, summary_text, detail_text, "market_removal", {
			plant_number = lowest_plant
		})
	return true

static func pass_nomination(state, seat_index, engine):
	if int(state.auction.get("bought_discounted_seat", -1)) == int(seat_index):
		if not state.auction.bought_this_round.has(int(seat_index)):
			state.auction.bought_this_round.append(int(seat_index))
		state.auction["bought_discounted_seat"] = -1
	if not state.auction.round_passed_seats.has(seat_index):
		state.auction.round_passed_seats.append(seat_index)
	maybe_apply_first_pass_removal(state, engine)
	RechargedTrust.after_human_pass(state, engine)
	_advance_phase_two_turn(state, engine)
	PlantMarket.sync_market_minimum_costs(state)

static func _advance_auction_bidder(state, engine):
	if bool(state.get("auction", {}).get("active", false)):
		_auto_pass_nuclear_restricted_seats(state, engine, int(state.auction.plant_number), int(state.auction.get("auctioneer_seat", -1)))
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

static func _record_phase_two_purchase(state, seat_index, plant_number, was_discounted, engine):
	var bonus_buy_enabled = ManhattanRules.discounted_bonus_buy_for_state(state)
	var bought_discounted_seat = int(state.auction.get("bought_discounted_seat", -1))
	if bonus_buy_enabled:
		if was_discounted and bought_discounted_seat != int(seat_index):
			state.auction["bought_discounted_seat"] = int(seat_index)
			var existing_index = state.auction.bought_this_round.find(int(seat_index))
			if existing_index >= 0:
				state.auction.bought_this_round.remove_at(existing_index)
			var summary_text = "[Manhattan] Bought discounted Plant #" + str(int(plant_number)) + ": seat may purchase 1 additional plant this round"
			var detail_text = "Manhattan discounted plant bonus: this seat remains eligible in Phase 2 and may purchase 1 additional non-discounted plant this round"
			if engine != null:
				engine.record_history(state, int(seat_index), summary_text, detail_text, "manhattan_bonus_buy", {
					plant_number = int(plant_number)
				})
			return
		if bought_discounted_seat == int(seat_index):
			if not state.auction.bought_this_round.has(int(seat_index)):
				state.auction.bought_this_round.append(int(seat_index))
			state.auction["bought_discounted_seat"] = -1
			return
	if not state.auction.bought_this_round.has(int(seat_index)):
		state.auction.bought_this_round.append(int(seat_index))

static func _complete_auction(state, engine):
	var winner_seat = int(state.auction.high_bidder_seat)
	var plant_number = int(state.auction.plant_number)
	var cost = int(state.auction.current_bid)
	var player = state.players[winner_seat]
	var mode = str(player.control_mode)
	var paid_cost = cost
	var discarded_plant = -1
	var stack_position = ""
	var was_discounted = RechargedRules.is_discounted_plant(state, plant_number)
	var discount_note = " (discounted min bid 1E)" if was_discounted else ""
	var is_uranium_mine = AustraliaRules.is_uranium_mine(state, plant_number)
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
		var count_info = engine._player_count_info(map_definition, state.players.size(), str(state.get("ruleset", "original")))
		var max_plants = int(count_info.get("max_plants", 3))
		var regular_plants = AustraliaRules.regular_plant_numbers(player, state)
		if not is_uranium_mine and mode != "automa_robots" and regular_plants.size() >= max_plants:
			state.actual_market.erase(plant_number)
			RechargedRules.on_plant_acquired(state, plant_number, engine)
			state.auction.active = false
			state.auction["current_bidder_seat"] = -1
			state.auction["awaiting_response_seats"] = []
			state.auction["player_bids"] = {}
			state.auction["last_winner_seat"] = winner_seat
			_record_round_purchase(state, winner_seat, player, plant_number, paid_cost, false)
			state.auction.any_plant_sold_this_round = true
			PlantMarket.sync_market_minimum_costs(state)
			state["pending_plant_replacement"] = {
				active = true,
				seat_index = winner_seat,
				new_plant_number = plant_number,
				cost = paid_cost,
				was_discounted = was_discounted
			}
			return
		player.elektro = int(player.elektro) - paid_cost
		var discarded_resources = []
		if not is_uranium_mine and regular_plants.size() >= max_plants:
			var sorted_regular_plants = regular_plants.duplicate()
			sorted_regular_plants.sort()
			discarded_plant = int(sorted_regular_plants[0])
			player.plants.erase(discarded_plant)
			var plant_resources = ResourceMarket.ensure_plant_resources(player, state.deck_id, state)
			discarded_resources = plant_resources.get(str(discarded_plant), []).duplicate()
			plant_resources.erase(str(discarded_plant))
		player.plants.append(plant_number)
		player.plants.sort()
		if is_uranium_mine:
			var uranium_mines = player.get("uranium_mines", [])
			if typeof(uranium_mines) != TYPE_ARRAY:
				uranium_mines = []
			if not uranium_mines.has(plant_number):
				uranium_mines.append(plant_number)
			player["uranium_mines"] = uranium_mines
			var mine_resources = ResourceMarket.ensure_plant_resources(player, state.deck_id, state)
			mine_resources[str(plant_number)] = []
		ResourceMarket.shift_resources_from_discarded_plant(player, state.deck_id, discarded_resources, state)

	state.actual_market.erase(plant_number)
	RechargedRules.on_plant_acquired(state, plant_number, engine)
	state.auction.active = false
	state.auction["current_bidder_seat"] = -1
	state.auction["awaiting_response_seats"] = []
	state.auction["player_bids"] = {}
	state.auction["last_winner_seat"] = winner_seat
	_record_phase_two_purchase(state, winner_seat, plant_number, was_discounted, engine)
	_record_round_purchase(state, winner_seat, player, plant_number, paid_cost, mode == "automa_frida")
	state.auction.any_plant_sold_this_round = true
	var summary_text = "Won Plant #" + str(plant_number) + (" (Frida auction)" if mode == "automa_frida" else " for " + str(paid_cost) + " elektro") + discount_note
	var detail_parts = []
	if mode == "automa_frida":
		detail_parts.append(stack_position)
	else:
		if mode == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_HALF_BID):
			detail_parts.append("Slot 5 [Half Bid]: bid " + str(cost) + " elektro -> paid " + str(paid_cost) + " elektro")
		detail_parts.append("Elektro remaining: " + str(player.elektro) + " elektro")
	if discarded_plant > 0:
		detail_parts.append("discarded Plant #" + str(discarded_plant) + " (plant limit)")
	if was_discounted:
		detail_parts.append("(discounted min bid 1E)")
	var uranium_mine_note = ""
	if is_uranium_mine:
		uranium_mine_note = "[Australia] Acquired Uranium Mine #" + str(plant_number) + " (does not count toward plant limit)"
		detail_parts.append(uranium_mine_note)
	detail_parts.append("owned: " + str(player.plants))
	engine.record_history(state, winner_seat, summary_text, "; ".join(detail_parts), "auction_won", {
		plant_number = plant_number,
		elektro_delta = -paid_cost
	})
	if uranium_mine_note != "":
		engine.record_history(state, winner_seat, uranium_mine_note, "Nuclear card acts as a Uranium Mine in Australia: 0 cities powered, 0 fuel storage, unlimited ownership outside max_plants", "uranium_mine", {
			plant_number = plant_number
		})
	if not ChinaRules.skip_mid_phase_two_refill(state):
		PlantMarket.draw_replacement(state, engine._max_connected_cities(state), engine)
	RechargedTrust.after_human_purchase(state, engine)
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
	if AustraliaRules.is_uranium_mine(state, discard_plant_number):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Uranium Mines do not count toward plant limit and cannot be replaced" }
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
	var plant_resources = ResourceMarket.ensure_plant_resources(player, state.deck_id, state)
	var discarded_resources = plant_resources.get(str(discard_plant_number), []).duplicate()
	var next_plants = []
	for owned_plant in player.plants:
		if int(owned_plant) != discard_plant_number:
			next_plants.append(int(owned_plant))
	next_plants.append(new_plant_number)
	next_plants.sort()
	player.plants = next_plants
	plant_resources.erase(str(discard_plant_number))
	var shift_result = ResourceMarket.shift_resources_from_discarded_plant(player, state.deck_id, discarded_resources, state)
	var was_discounted = bool(pending.get("was_discounted", false))
	state["pending_plant_replacement"] = { active = false }
	RechargedRules.on_plant_acquired(state, new_plant_number, engine)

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
	if was_discounted:
		detail_parts.append("(discounted min bid 1E)")
	detail_parts.append("owned: " + str(player.plants))

	var replace_summary = "Won Plant #" + str(new_plant_number) + " for " + str(paid_cost) + " elektro" + (" (discounted min bid 1E)" if was_discounted else "")
	engine.record_history(state, seat_index, replace_summary, "; ".join(detail_parts), "auction_won", {
		plant_number = new_plant_number,
		elektro_delta = -paid_cost
	})
	_record_phase_two_purchase(state, seat_index, new_plant_number, was_discounted, engine)
	if not ChinaRules.skip_mid_phase_two_refill(state):
		PlantMarket.draw_replacement(state, engine._max_connected_cities(state), engine)
	RechargedTrust.after_human_purchase(state, engine)
	_advance_phase_two_turn(state, engine)
	PlantMarket.sync_market_minimum_costs(state)
	return {
		accepted = true,
		error_code = "",
		message = "Replaced Plant #" + str(discard_plant_number) + " with Plant #" + str(new_plant_number),
		history_recorded = true
	}

static func _advance_phase_two_turn(state, engine):
	var skip_to_finalize = ChinaRules.should_advance_depleted_market(state)
	if skip_to_finalize:
		ChinaRules.record_market_depleted(state, engine)
	if not skip_to_finalize:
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
	var phase_two_overrides = RechargedRules.map_rule_overrides(state)
	if RechargedRules.is_recharged(state):
		RechargedRules.finalize_discount_phase_two(state, engine)
	elif not bool(state.auction.any_plant_sold_this_round) and not bool(phase_two_overrides.get("disable_no_buy_removal", false)):
		var no_buy_remove_count = max(1, int(phase_two_overrides.get("no_buy_remove_count", 1)))
		if no_buy_remove_count > 1:
			var removed_numbers = _remove_lowest_market_plants(state, engine, no_buy_remove_count)
			if not removed_numbers.is_empty():
				var removed_labels = []
				for removed_plant in removed_numbers:
					removed_labels.append("#" + str(int(removed_plant)))
				var swap_map_label = phase_order_swap_map_label(state)
				var removed_summary = "[" + swap_map_label + "] No plants sold: removed " + str(removed_numbers.size()) + " lowest plants (" + ", ".join(removed_labels) + ") and drew " + str(removed_numbers.size()) + " replacements"
				engine.record_history(state, -1, removed_summary, "No plants were sold in Round " + str(int(state.round_number)) + " auction; removed the two lowest-numbered market plants and drew two replacements", "market_removal", {
					plant_number = int(removed_numbers[0])
				})
		else:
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
	if not ChinaRules.is_planned(state):
		PlantMarket.finalize_step_three_if_pending(state, engine)
	var swapped_phases = swap_turn_order_and_auction_phases_enabled(state)
	if int(state.round_number) == 1 or swapped_phases:
		engine.determine_player_order(state, true)
	if swapped_phases:
		var swap_map_label = phase_order_swap_map_label(state)
		engine.record_history(state, -1, "[" + swap_map_label + "] Swapped Phase 1/2: rearranged player order after power plant auctions", "Phase 1 auctions completed; Phase 2 sets player order by connected cities and highest power plant before Phases 3-4 run in reverse order", "turn_order")
	state.phase = 3
	MiddleEastRules.apply_pending_phase_transitions(state, engine)
	KoreaRules.begin_phase_three(state)
	IndiaRules.begin_phase_three(state)
	state.phase_done_seats = []
	state.active_turn_position = state.turn_order.size() - 1

