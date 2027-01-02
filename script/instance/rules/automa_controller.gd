extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")

const DIRECTION_VECTORS = {
	"n": Vector2(0.0, -1.0),
	"ne": Vector2(0.707, -0.707),
	"e": Vector2(1.0, 0.0),
	"se": Vector2(0.707, 0.707),
	"s": Vector2(0.0, 1.0),
	"sw": Vector2(-0.707, 0.707),
	"w": Vector2(-1.0, 0.0),
	"nw": Vector2(-0.707, -0.707)
}

static func _ensure_frida_state(state):
	if state.has("frida_state"):
		return state.frida_state
	var cards = VW.Database.get_frida_cards()
	cards.shuffle()
	var discard = []
	if cards.size() > 3:
		for _skip in range(3):
			discard.append(cards.pop_back())
	var frida_state = {
		draw_pile = cards,
		discard_pile = discard,
		round_drawn = -1,
		phase_cards = [],
		build_targets = {}
	}
	state["frida_state"] = frida_state
	return frida_state

static func _draw_one_frida_card(frida_state):
	if frida_state.draw_pile.is_empty():
		var next_pile = frida_state.discard_pile.duplicate(true)
		frida_state.discard_pile.clear()
		next_pile.shuffle()
		if next_pile.size() > 3:
			for _skip in range(3):
				frida_state.discard_pile.append(next_pile.pop_back())
		frida_state.draw_pile = next_pile
	if frida_state.draw_pile.is_empty():
		return null
	return frida_state.draw_pile.pop_front()

static func _draw_frida_round_cards(state):
	var frida_state = _ensure_frida_state(state)
	var current_round = int(state.get("round_number", 1))
	if int(frida_state.round_drawn) == current_round and frida_state.phase_cards.size() == 3:
		return frida_state.phase_cards
	if not frida_state.phase_cards.is_empty():
		frida_state.discard_pile.append_array(frida_state.phase_cards)
		frida_state.phase_cards = []
	for _card_index in range(3):
		var drawn = _draw_one_frida_card(frida_state)
		if drawn != null:
			frida_state.phase_cards.append(drawn)
	if current_round == 1 and not frida_state.phase_cards.is_empty():
		var guard = 0
		while guard < 24 and (int(frida_state.phase_cards[0].get("market1", -1)) <= 0 or int(frida_state.phase_cards[0].get("market2", -1)) <= 0):
			frida_state.discard_pile.append(frida_state.phase_cards[0])
			var replacement = _draw_one_frida_card(frida_state)
			if replacement == null:
				break
			frida_state.phase_cards[0] = replacement
			guard += 1
	frida_state.round_drawn = current_round
	PlantMarket.sync_market_minimum_costs(state)
	return frida_state.phase_cards

static func _frida_side_for_seat(state, seat_index):
	var player = state.players[seat_index]
	var stored_side = int(player.get("frida_side", -1))
	if stored_side >= 0:
		return stored_side
	var automa_index = 0
	for some_player in state.players:
		if str(some_player.control_mode) == "automa_frida":
			if int(some_player.seat_index) == int(seat_index):
				return automa_index % 2
			automa_index += 1
	return 0

static func take_turn_if_automa(state):
	var seat_index = GameEngine.active_seat(state)
	if seat_index < 0 or seat_index >= state.players.size():
		return false
	var player = state.players[seat_index]
	var mode = str(player.control_mode)
	if mode != "automa_frida" and mode != "automa_robots":
		return false

	var phase_before = int(state.get("phase", 1))
	var step_before = int(state.get("step", 1))
	state.erase("_rng_revealed")
	var before_snapshot_state = UndoManager._copy_state_without_undo_stack(state)
	var acted = false
	if mode == "automa_frida":
		acted = _act_frida(state, seat_index)
	else:
		acted = _act_robots(state, seat_index)
	if acted:
		GameEngine._finalize_transition_flags(state, phase_before, step_before)
		if UndoManager.detect_hidden_reveal_between(before_snapshot_state, state):
			UndoManager.clear_undo_stack(state)
	state.erase("_rng_revealed")
	return acted

static func _has_eligible_humans_in_phase_two(state):
	for some_player in state.players:
		var mode = str(some_player.control_mode)
		if mode != "automa_frida" and mode != "automa_robots":
			var seat = int(some_player.seat_index)
			if not state.auction.bought_this_round.has(seat) and not state.auction.round_passed_seats.has(seat):
				return true
	return false

static func _frida_side_label(side):
	return "Left" if int(side) == 0 else "Right"

static func _frida_claim_plant_directly(state, seat_index, plant_number, reason_prefix = ""):
	var player = state.players[seat_index]
	var stack_note = ""
	if player.plants.is_empty():
		player.plants.append(plant_number)
		stack_note = "placed on top (first plant)"
	elif plant_number > int(player.plants[0]):
		player.plants.push_front(plant_number)
		stack_note = "placed on top of stack"
	else:
		player.plants.insert(1, plant_number)
		stack_note = "tucked underneath top plant #" + str(player.plants[0])
	var discarded_plant = -1
	if player.plants.size() > 3:
		discarded_plant = int(player.plants.pop_back())
		stack_note += "; discarded bottom Plant #" + str(discarded_plant) + " (3-plant limit)"
	state.actual_market.erase(plant_number)
	RechargedRules.on_plant_acquired(state, plant_number, load("res://script/instance/rules/game_engine.gd"))
	state.auction.bought_this_round.append(seat_index)
	var round_purchases = state.auction.get("round_purchases", [])
	round_purchases.append({
		seat_index = int(seat_index),
		player_name = str(player.get("player_name", "Frida")),
		player_color = str(player.get("color", "")),
		plant_number = int(plant_number),
		cost = 0,
		is_frida = true
	})
	state.auction["round_purchases"] = round_purchases
	state.auction.any_plant_sold_this_round = true
	state.auction["last_winner_seat"] = seat_index
	var detail_text = (reason_prefix + "; " if reason_prefix != "" else "") + stack_note + "; stack: " + str(player.plants)
	GameEngine.record_history(state, seat_index, "Claimed Plant #" + str(plant_number), detail_text, "frida_claim", {
		plant_number = plant_number
	})
	if not ChinaRules.skip_mid_phase_two_refill(state):
		PlantMarket.draw_replacement(state, GameEngine._max_connected_cities(state), load("res://script/instance/rules/game_engine.gd"))
	GameEngine._advance_phase_two_turn(state)
	PlantMarket.sync_market_minimum_costs(state)

static func _act_frida(state, seat_index):
	var phase_cards = _draw_frida_round_cards(state)
	var side = _frida_side_for_seat(state, seat_index)
	var side_label = _frida_side_label(side)
	var phase = int(state.phase)
	var player = state.players[seat_index]

	if phase == 2:
		if bool(state.auction.active):
			GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_PASS_AUCTION, {
				_log_detail = "Frida (" + side_label + ") never outbids in active auctions"
			})
			return true
		var market_size = state.actual_market.size() + state.futures_market.size()
		var auction_card = phase_cards[0] if not phase_cards.is_empty() else {}
		var card_id = str(auction_card.get("id", "none"))
		if phase_cards.is_empty() or market_size <= 3:
			if not state.auction.round_passed_seats.has(seat_index):
				state.auction.round_passed_seats.append(seat_index)
			GameEngine.record_history(
				state,
				seat_index,
				"Passed Phase 2",
				"Card " + card_id + " (" + side_label + "): market size " + str(market_size) + " <= 3, so Frida passes",
				"frida_pass"
			)
			AuctionRules.maybe_apply_first_pass_removal(state, GameEngine)
			GameEngine._advance_phase_two_turn(state)
			PlantMarket.sync_market_minimum_costs(state)
			return true
		var market_choice = int(auction_card.get("market1" if side == 0 else "market2", -1))
		var ante = int(auction_card.get("ante1" if side == 0 else "ante2", 0))
		if market_choice > 0 and not state.actual_market.is_empty():
			var idx = clamp(market_choice - 1, 0, state.actual_market.size() - 1)
			var candidate = int(state.actual_market[idx])
			var card_prefix = "Card " + card_id + " (" + side_label + "): market" + str(side + 1) + "=" + str(market_choice) + ", ante" + str(side + 1) + "=" + str(ante)
			var candidate_eligibility = AuctionRules.can_player_buy_plant(state, seat_index, candidate)
			if not bool(candidate_eligibility.get("allowed", true)):
				if not state.auction.round_passed_seats.has(seat_index):
					state.auction.round_passed_seats.append(seat_index)
				GameEngine.record_history(
					state,
					seat_index,
					"Passed Phase 2",
					card_prefix + ": Plant #" + str(candidate) + " restricted by regional Nuclear ban (" + str(candidate_eligibility.get("reason", "")) + ")",
					"frida_pass"
				)
				AuctionRules.maybe_apply_first_pass_removal(state, GameEngine)
				GameEngine._advance_phase_two_turn(state)
				PlantMarket.sync_market_minimum_costs(state)
				return true
			if int(state.round_number) == 1 or not _has_eligible_humans_in_phase_two(state):
				var claim_reason = "Round 1 direct claim" if int(state.round_number) == 1 else "direct claim (no eligible humans)"
				_frida_claim_plant_directly(state, seat_index, candidate, card_prefix + "; " + claim_reason)
			else:
				var opening_bid = candidate + ante
				GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
					plant_number = candidate,
					bid = opening_bid,
					_log_summary = "Opened auction on Plant #" + str(candidate) + " at " + str(opening_bid) + " elektro",
					_log_detail = card_prefix + "; opening bid " + str(candidate) + "+" + str(ante) + "=" + str(opening_bid) + " elektro"
				})
			return true
		if not state.auction.round_passed_seats.has(seat_index):
			state.auction.round_passed_seats.append(seat_index)
		GameEngine.record_history(
			state,
			seat_index,
			"Passed Phase 2",
			"Card " + card_id + " (" + side_label + "): market" + str(side + 1) + "=" + str(market_choice) + ", ante" + str(side + 1) + "=" + str(ante) + " -> no purchase",
			"frida_pass"
		)
		AuctionRules.maybe_apply_first_pass_removal(state, GameEngine)
		GameEngine._advance_phase_two_turn(state)
		PlantMarket.sync_market_minimum_costs(state)
		return true

	if phase == 3:
		var removed_summary = []
		var plant_notes = []
		var card_id = "?"
		var resource_mode = 0
		var removed_counts = {}
		var price_bins = []
		var step_max_price = IndiaRules.step_max_resource_price(state)
		var round_robin_phase_three = IndiaRules.round_robin_single_token_buy(state)
		var chosen_market_id = KoreaRules.pick_best_market(state, player, true, false)
		var active_market = KoreaRules.market_for_id(state, chosen_market_id) if chosen_market_id != "" else state.resource_market
		if chosen_market_id != "":
			player["round_resource_market"] = chosen_market_id
		if phase_cards.size() >= 2:
			var resource_card = phase_cards[1]
			card_id = str(resource_card.get("id", "?"))
			resource_mode = int(resource_card.get("resource1" if side == 0 else "resource2", 0))
			if resource_mode > 0:
				var price_counts = {}
				for plant_idx in range(player.plants.size()):
					var plant = VW.Database.get_plant_for_state(state, int(player.plants[plant_idx]))
					if plant == null:
						continue
					if plant.is_ecological:
						plant_notes.append("#" + str(plant.number) + " (ecological)")
						continue
					var multiplier = 2 if (resource_mode == 2 and plant_idx == 0) else 1
					var needed = IndiaRules.required_fuel_cost(plant, state) * multiplier
					var chosen_fuel = ""
					var tie_note = ""
					if plant.is_hybrid:
						var primary_fuel = "garbage" if plant.accepted_fuels.has("garbage") else "coal"
						var secondary_fuel = "oil"
						var primary_price = ResourceMarket.next_unit_price(active_market, primary_fuel, step_max_price)
						if primary_price >= 0:
							primary_price = ResourceMarket.effective_unit_price(state, player, primary_fuel, primary_price)
						var secondary_price = ResourceMarket.next_unit_price(active_market, secondary_fuel, step_max_price)
						if secondary_price >= 0:
							secondary_price = ResourceMarket.effective_unit_price(state, player, secondary_fuel, secondary_price)
						if primary_price >= 0 and (secondary_price < 0 or primary_price <= secondary_price):
							chosen_fuel = primary_fuel
							tie_note = " (hybrid: " + primary_fuel + " " + str(primary_price) + " elektro <= " + secondary_fuel + " " + (str(secondary_price) + " elektro" if secondary_price >= 0 else "empty") + ")"
						elif secondary_price >= 0:
							chosen_fuel = secondary_fuel
							tie_note = " (hybrid: " + secondary_fuel + " " + str(secondary_price) + " elektro < " + primary_fuel + " " + (str(primary_price) + " elektro" if primary_price >= 0 else "empty") + ")"
					else:
						chosen_fuel = str(plant.fuel_type)
					var taken = 0
					if chosen_fuel != "":
						for _unit in range(needed):
							var removed_price = ResourceMarket.buy_one(active_market, chosen_fuel, step_max_price)
							if removed_price < 0:
								break
							taken += 1
							removed_counts[chosen_fuel] = int(removed_counts.get(chosen_fuel, 0)) + 1
							var bin_key = chosen_fuel + ":" + str(removed_price)
							price_counts[bin_key] = int(price_counts.get(bin_key, 0)) + 1
					plant_notes.append("#" + str(plant.number) + " needs " + str(needed) + " " + (chosen_fuel if chosen_fuel != "" else str(plant.fuel_type)) + ", took " + str(taken) + tie_note)
				for fuel_key in removed_counts.keys():
					removed_summary.append(str(removed_counts[fuel_key]) + " " + fuel_key)
				for bin_key in price_counts.keys():
					var parts = str(bin_key).split(":")
					price_bins.append({ resource = parts[0], price = int(parts[1]), count = int(price_counts[bin_key]), kind = "remove" })
		var mode_desc = "none" if resource_mode == 0 else ("normal" if resource_mode == 1 else "double top plant")
		var removed_text = ", ".join(removed_summary) if not removed_summary.is_empty() else "none"
		var plants_text = "; ".join(plant_notes) if not plant_notes.is_empty() else "no fuel needed"
		var summary_text = "Removed " + removed_text + " from market" if not removed_summary.is_empty() else "Removed no resources from market"
		var detail_text = "Card " + card_id + " (" + side_label + "): mode=" + str(resource_mode) + " (" + mode_desc + "); " + plants_text
		if chosen_market_id != "":
			detail_text += "; [Korea] Chose " + KoreaRules.market_label(chosen_market_id) + " market (locked for this round)"
		var removed_delta = {}
		for fuel_key in removed_counts.keys():
			removed_delta[fuel_key] = -int(removed_counts[fuel_key])
		GameEngine.record_history(state, seat_index, summary_text, detail_text, "frida_resources", {
			resources_delta = removed_delta,
			resource_prices = price_bins
		})
		if round_robin_phase_three:
			IndiaRules.mark_seat_passed_phase_three(state, seat_index)
			IndiaRules.advance_round_robin_after_action(state, GameEngine)
			GameEngine.resolve_auto_passes(state)
		else:
			GameEngine._advance_reverse_or_forward_turn(state)
		return true

	if phase == 4:
		var card_id = "?"
		var direction = "n"
		var build_count = 0
		var step_notes = []
		var built_names = []
		var fallback_count = 0
		if phase_cards.size() >= 3:
			var build_card = phase_cards[2]
			card_id = str(build_card.get("id", "?"))
			direction = str(build_card.get("compass_direction_1" if side == 0 else "compass_direction_2", "n"))
			build_count = int(build_card.get("build1" if side == 0 else "build2", 1))
			for _step in range(build_count):
				var pick = _pick_frida_city_with_reason(state, seat_index, direction)
				var target_city = str(pick.city_id)
				var pick_reason = str(pick.reason)
				if target_city == "":
					player["city_score"] = int(player.get("city_score", player.built_cities.size())) + 1
					fallback_count += 1
					step_notes.append(pick_reason + " -> +1 city_score (" + str(player["city_score"]) + ")")
					continue
				var build_result = GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_BUILD_CITY, { city_id = target_city })
				if not build_result.accepted:
					player["city_score"] = int(player.get("city_score", player.built_cities.size())) + 1
					fallback_count += 1
					step_notes.append(target_city.capitalize() + " rejected -> +1 city_score (" + str(player["city_score"]) + ")")
					continue
				state.frida_state.build_targets[str(seat_index)] = target_city
				built_names.append(target_city.capitalize())
				step_notes.append("built " + target_city.capitalize() + " (" + pick_reason + ")")
		var phase_summary = "Built " + ", ".join(built_names) if not built_names.is_empty() else ("Gained +" + str(fallback_count) + " city score (fallback)" if fallback_count > 0 else "Built no cities")
		if not built_names.is_empty() and fallback_count > 0:
			phase_summary += " + " + str(fallback_count) + " fallback"
		var phase_detail = "Card " + card_id + " (" + side_label + "): dir=" + direction.to_upper() + ", count=" + str(build_count) + "; " + ("; ".join(step_notes) if not step_notes.is_empty() else "no build card")
		GameEngine.record_history(state, seat_index, phase_summary, phase_detail, "frida_build")
		GameEngine._advance_reverse_or_forward_turn(state)
		return true

	if phase == 5:
		if bool(state.get("uranium_sales_active", false)):
			GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_SELL_URANIUM, { sell = true })
			return true
		GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
		return true
	return false

static func _clockwise_angle_offset(from_vec, dir_vec):
	var from_angle = atan2(from_vec.y, from_vec.x)
	var dir_angle = atan2(dir_vec.y, dir_vec.x)
	var diff = dir_angle - from_angle
	while diff < 0.0:
		diff += TAU
	while diff >= TAU:
		diff -= TAU
	return diff

static func _pick_frida_city(state, seat_index, direction):
	return str(_pick_frida_city_with_reason(state, seat_index, direction).city_id)

static func _pick_frida_city_with_reason(state, seat_index, direction):
	var map_definition = VW.Database.get_map(state.map_id)
	if map_definition == null:
		return { city_id = "", reason = "missing map definition" }
	var player = state.players[seat_index]
	var dir_vec = DIRECTION_VECTORS.get(direction, Vector2(0.0, -1.0))

	if player.built_cities.is_empty():
		var start_city = str(map_definition.automa_start_cities.get(direction, ""))
		if start_city != "" and MapGraph.city_build_cost(map_definition, state, seat_index, start_city) >= 0:
			return { city_id = start_city, reason = "starting city for " + direction.to_upper() }
		var center = Vector2.ZERO
		var count = 0
		for city_id in map_definition.cities.keys():
			var city = map_definition.cities[city_id]
			if state.active_regions.is_empty() or state.active_regions.has(city.region_id):
				center += city.position
				count += 1
		if count > 0:
			center /= float(count)
		var opposite_vec = -dir_vec
		var best_city = ""
		var best_score = -999999.0
		for city_id in map_definition.cities.keys():
			if MapGraph.city_build_cost(map_definition, state, seat_index, city_id) < 0:
				continue
			var pos = map_definition.cities[city_id].position
			var score = (pos - center).dot(opposite_vec)
			if score > best_score:
				best_score = score
				best_city = city_id
		if best_city == "":
			return { city_id = "", reason = "no legal starting city" }
		return { city_id = best_city, reason = "opposite-edge fallback from " + direction.to_upper() }

	var anchor = str(state.frida_state.build_targets.get(str(seat_index), player.built_cities[player.built_cities.size() - 1]))
	var visited = {}
	var queue = [anchor]
	visited[anchor] = true
	while not queue.is_empty():
		var current_id = queue.pop_front()
		if current_id != anchor and MapGraph.city_build_cost(map_definition, state, seat_index, current_id) >= 0:
			return { city_id = current_id, reason = "clockwise " + direction.to_upper() + " from anchor " + anchor.capitalize() }
		var current_pos = map_definition.cities[current_id].position
		var edges = map_definition.adjacency.get(current_id, []).duplicate()
		edges.sort_custom(func(edge_a, edge_b):
			var pos_a = map_definition.cities[edge_a.target].position - current_pos
			var pos_b = map_definition.cities[edge_b.target].position - current_pos
			return _clockwise_angle_offset(dir_vec, pos_a) < _clockwise_angle_offset(dir_vec, pos_b)
		)
		for edge in edges:
			var neighbor_id = str(edge.target)
			if visited.has(neighbor_id):
				continue
			var neighbor_city = map_definition.cities.get(neighbor_id, null)
			if neighbor_city == null:
				continue
			if not state.active_regions.is_empty() and not state.active_regions.has(neighbor_city.region_id):
				continue
			visited[neighbor_id] = true
			queue.append(neighbor_id)
	return { city_id = "", reason = "no legal city from anchor " + anchor.capitalize() }

static func _format_fuel_counts(counts_map):
	var parts = []
	for fuel_key in ["coal", "oil", "garbage", "uranium"]:
		var count = int(counts_map.get(fuel_key, 0))
		if count > 0:
			parts.append(str(count) + " " + fuel_key)
	return ", ".join(parts) if not parts.is_empty() else "none"

static func _act_robots(state, seat_index):
	var player = state.players[seat_index]
	var profile = player.get("robot_profile", {})
	var phase = int(state.phase)
	if phase == 2:
		var auction_tile = str(profile.get("auction", RobotsExpansion.AUCTION_CHEAPEST_RESOURCES))
		var auction_label = RobotsExpansion.tile_label(auction_tile)
		var has_half_bid = RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_HALF_BID)
		var half_bid_note = "; Slot 5 [Half Bid] active" if has_half_bid else ""
		if bool(state.auction.active):
			var plant_number = int(state.auction.plant_number)
			var next_bid = int(state.auction.current_bid) + 1
			var candidates = RobotsExpansion.filter_auction_candidates(state, player)
			var max_cap = RobotsExpansion.max_bid_for_plant(state, player, plant_number)
			var cap_desc = RobotsExpansion.bid_cap_description(state, player, plant_number)
			var cost = RobotsExpansion.effective_bid_cost(player, next_bid)
			if candidates.has(plant_number) and next_bid <= max_cap and int(player.elektro) >= cost:
				var bid_detail = "Slot 2 [" + auction_label + "]: Plant #" + str(plant_number) + " in candidates; cap " + cap_desc + "; pays " + str(cost) + " elektro" + half_bid_note
				GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_PLACE_BID, {
					amount = next_bid,
					_log_detail = bid_detail
				})
			else:
				var pass_reason = "not in candidates " + str(candidates) if not candidates.has(plant_number) else ("next bid " + str(next_bid) + " elektro > cap " + cap_desc if next_bid > max_cap else "need " + str(cost) + " elektro, have " + str(player.elektro) + " elektro")
				GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_PASS_AUCTION, {
					_log_detail = "Slot 2 [" + auction_label + "]: " + pass_reason + half_bid_note
				})
			return true
		var power_cap = RobotsExpansion.total_power_capacity(state, player)
		var city_threshold = player.built_cities.size() + 2
		var candidates = RobotsExpansion.filter_auction_candidates(state, player)
		var target_plant = RobotsExpansion.select_auction_target(state, player)
		if target_plant > 0:
			var cap_desc = RobotsExpansion.bid_cap_description(state, player, target_plant)
			var opening_cost = RobotsExpansion.effective_bid_cost(player, target_plant)
			var open_detail = "Slot 2 [" + auction_label + "]: capacity " + str(power_cap) + " < " + str(city_threshold) + "; picked #" + str(target_plant) + " from " + str(candidates) + "; cap " + cap_desc + "; min cost " + str(opening_cost) + " elektro" + half_bid_note
			GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
				plant_number = target_plant,
				_log_detail = open_detail
			})
			return true
		if int(state.round_number) == 1 and not state.actual_market.is_empty():
			var fallback = -1
			for market_plant in state.actual_market:
				var candidate_plant = int(market_plant)
				if candidate_plant <= 0:
					continue
				var candidate_eligibility = AuctionRules.can_player_buy_plant(state, seat_index, candidate_plant)
				if not bool(candidate_eligibility.get("allowed", true)):
					continue
				if RobotsExpansion.effective_bid_cost(player, candidate_plant) <= int(player.elektro):
					fallback = candidate_plant
					break
			if fallback > 0:
				GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, {
					plant_number = fallback,
					_log_detail = "Slot 2 [" + auction_label + "]: Round 1 mandatory fallback to lowest legal Plant #" + str(fallback) + half_bid_note
				})
				return true
		if not state.auction.round_passed_seats.has(seat_index):
			state.auction.round_passed_seats.append(seat_index)
		var skip_reason = "power capacity " + str(power_cap) + " >= cities+2 (" + str(city_threshold) + ")" if power_cap >= city_threshold else "no affordable/upgrade candidates in " + str(state.actual_market)
		GameEngine.record_history(state, seat_index, "Passed Phase 2", "Slot 2 [" + auction_label + "]: " + skip_reason, "robot_pass")
		AuctionRules.maybe_apply_first_pass_removal(state, GameEngine)
		GameEngine._advance_phase_two_turn(state)
		PlantMarket.sync_market_minimum_costs(state)
		return true

	if phase == 3:
		var resource_tile = str(profile.get("resource", RobotsExpansion.RESOURCE_NORMAL))
		var resource_label = RobotsExpansion.tile_label(resource_tile)
		var round_robin_phase_three = IndiaRules.round_robin_single_token_buy(state)
		var chosen_market_id = RobotsExpansion.select_phase_three_market(state, player)
		var active_market = KoreaRules.market_for_id(state, chosen_market_id) if chosen_market_id != "" else state.resource_market
		var before_bins = _snapshot_market_bins(active_market)
		var report = RobotsExpansion.execute_phase_three_with_report(state, player, chosen_market_id, 1 if round_robin_phase_three else -1)
		var price_bins = _diff_market_bins(before_bins, active_market, "buy")
		var bought_delta = {}
		for fuel_key in report.normal_bought.keys():
			bought_delta[fuel_key] = int(bought_delta.get(fuel_key, 0)) + int(report.normal_bought[fuel_key])
		for fuel_key in report.bonus_bought.keys():
			bought_delta[fuel_key] = int(bought_delta.get(fuel_key, 0)) + int(report.bonus_bought[fuel_key])
		var normal_text = _format_fuel_counts(report.normal_bought)
		var bonus_text = _format_fuel_counts(report.bonus_bought)
		var total_spent = int(report.total_spent)
		var summary_text = "Bought fuel for " + str(total_spent) + " elektro" if total_spent > 0 else "Bought no resources"
		var detail_parts = ["Slot 3 [" + resource_label + "]"]
		if str(report.rule_note) != "":
			detail_parts.append(str(report.rule_note))
		detail_parts.append("normal: " + normal_text)
		if bonus_text != "none" or str(report.bonus_note) != "":
			detail_parts.append("bonus (" + (str(report.bonus_note) if str(report.bonus_note) != "" else "extra") + "): " + bonus_text)
		detail_parts.append("Elektro: " + str(report.before_elektro) + " elektro -> " + str(report.after_elektro) + " elektro")
		if str(report.get("market_id", "")) != "":
			detail_parts.append("[Korea] Bought from " + KoreaRules.market_label(str(report.market_id)) + " market (locked for this round)")
		if round_robin_phase_three:
			detail_parts.append("[India] Round-robin: buys at most 1 token per turn")
		GameEngine.record_history(state, seat_index, summary_text, "; ".join(detail_parts), "robot_resources", {
			resources_delta = bought_delta,
			resource_prices = price_bins,
			elektro_delta = -total_spent
		})
		if round_robin_phase_three:
			if int(report.get("bought_count", 0)) <= 0:
				IndiaRules.mark_seat_passed_phase_three(state, seat_index)
			IndiaRules.advance_round_robin_after_action(state, GameEngine)
			GameEngine.resolve_auto_passes(state)
		else:
			GameEngine._advance_reverse_or_forward_turn(state)
		return true

	if phase == 4:
		var build_tile = str(profile.get("build", RobotsExpansion.BUILD_ALL_CITIES))
		var build_label = RobotsExpansion.tile_label(build_tile)
		var first_city_tile = str(profile.get("first_city", RobotsExpansion.FIRST_CITY_RANDOM_CHOICE))
		var built_names = []
		var stop_reason = "completed build loop"
		var used_slot_label = build_label
		var guard = 0
		while guard < 42:
			guard += 1
			var pick = RobotsExpansion.pick_next_city_with_reason(state, player)
			var target_city = str(pick.city_id)
			if target_city == "":
				stop_reason = str(pick.reason)
				break
			if str(pick.tile_slot) == "Slot 1":
				used_slot_label = RobotsExpansion.tile_label(first_city_tile)
			var res = GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_BUILD_CITY, { city_id = target_city })
			if not res.accepted:
				stop_reason = str(res.get("message", "build rejected"))
				break
			built_names.append(target_city.capitalize() + " (" + str(pick.reason) + ")")
		var summary_text = "Built " + str(built_names.size()) + " city(s)" if not built_names.is_empty() else "Built no cities"
		var detail_text = "Slot 4 [" + build_label + "]" + (" / Slot 1 [" + used_slot_label + "]" if used_slot_label != build_label else "") + "; " + ("built: " + ", ".join(built_names) + "; " if not built_names.is_empty() else "") + "stopped: " + stop_reason
		GameEngine.record_history(state, seat_index, summary_text, detail_text, "robot_build")
		GameEngine._advance_reverse_or_forward_turn(state)
		return true

	if phase == 5:
		if bool(state.get("uranium_sales_active", false)):
			GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_SELL_URANIUM, { sell = true })
			return true
		var chosen_plants = RobotsExpansion.select_plants_to_power(state, player)
		GameEngine.apply_action(state, seat_index, NetworkProtocol.ACTION_POWER_PLANTS, { plants = chosen_plants })
		return true
	return false

static func _snapshot_market_bins(market):
	var snapshot = {}
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		var amounts = {}
		for bin_entry in market.get(resource_type, []):
			amounts[int(bin_entry.get("price", 0))] = int(bin_entry.get("amount", 0))
		snapshot[resource_type] = amounts
	return snapshot

static func _diff_market_bins(before_snapshot, after_market, kind):
	var bins = []
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		var before_amounts = before_snapshot.get(resource_type, {})
		for bin_entry in after_market.get(resource_type, []):
			var price_value = int(bin_entry.get("price", 0))
			var delta = int(before_amounts.get(price_value, 0)) - int(bin_entry.get("amount", 0))
			if delta > 0:
				bins.append({ resource = resource_type, price = price_value, count = delta, kind = kind })
	return bins
