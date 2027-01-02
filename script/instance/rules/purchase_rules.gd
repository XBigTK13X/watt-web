extends RefCounted

const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const ChinaRules = preload("res://script/instance/rules/china_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")

static func resolve_auto_passes(state, engine):
	while not state.finished and int(state.phase) in [2, 3, 4]:
		if int(state.phase) == 2 and ChinaRules.should_advance_depleted_market(state):
			AuctionRules._advance_phase_two_turn(state, engine)
			continue
		var seat_index = engine.active_seat(state)
		if seat_index < 0 or bool(state.get("pending_plant_replacement", {}).get("active", false)):
			return
		var player = state.players[seat_index]
		if not SeatRegistry.is_human_mode(player.control_mode):
			return
		var minimum = _unaffordable_minimum(state, player)
		if minimum < 0:
			return

		var phase = int(state.phase)
		var bidding = phase == 2 and state.auction.active
		var nuclear_restricted = false
		var restriction_reason = ""
		if bidding:
			var eligibility = AuctionRules.can_player_buy_plant(state, seat_index, int(state.auction.plant_number))
			nuclear_restricted = not bool(eligibility.get("allowed", true))
			restriction_reason = str(eligibility.get("reason", ""))
		var decision = "opening an auction"
		var targets = {}
		if bidding:
			decision = "bidding on Plant #" + str(state.auction.plant_number)
			targets.plant_number = state.auction.plant_number
		elif phase == 3:
			decision = "buying resources"
		elif phase == 4:
			decision = "building a city"
		player["auto_pass_round"] = int(state.round_number)
		var summary = "Auto-passed " + decision + " (not enough Elektro)"
		var detail = "Minimum cost " + str(minimum) + " Elektro, available " + str(player.elektro) + " Elektro"
		if nuclear_restricted:
			var map_definition = RechargedRules.map_definition(state)
			var map_name = map_definition.display_name if map_definition != null else str(state.get("map_id", "")).capitalize()
			summary = "[" + map_name + "] Auto-passed Nuclear auction (" + AuctionRules.nuclear_auto_pass_reason(state) + ")"
			detail = restriction_reason
		elif phase == 2 and not bidding and minimum == 0:
			summary = "Auto-passed opening an auction (no eligible plants)"
			detail = "No Actual Market plant available to this seat"
		engine.record_history(state, seat_index, summary, detail, "auto_pass", targets)
		if bidding:
			AuctionRules.pass_bidder(state, seat_index, engine)
		elif phase == 2:
			AuctionRules.pass_nomination(state, seat_index, engine)
		elif phase == 3 and IndiaRules.round_robin_single_token_buy(state):
			IndiaRules.pass_round_robin_seat(state, seat_index, engine)
		else:
			engine._advance_turn(state)

static func _unaffordable_minimum(state, player):
	var budget = int(player.elektro)
	match int(state.phase):
		2:
			var seat_index = int(player.get("seat_index", -1))
			if state.auction.active:
				var plant_number = int(state.auction.plant_number)
				var eligibility = AuctionRules.can_player_buy_plant(state, seat_index, plant_number)
				if not bool(eligibility.get("allowed", true)):
					return 0
				var auction_minimum_bid = int(state.auction.current_bid) + 1
				return auction_minimum_bid if auction_minimum_bid > budget else -1
			var costs = PlantMarket.compute_market_minimum_costs(state)
			if costs.is_empty():
				return 0
			var minimum_bid = -1
			for plant_key in costs.keys():
				var eligibility = AuctionRules.can_player_buy_plant(state, seat_index, int(plant_key))
				if not bool(eligibility.get("allowed", true)):
					continue
				var plant_cost = int(costs[plant_key])
				if minimum_bid < 0 or plant_cost < minimum_bid:
					minimum_bid = plant_cost
			if minimum_bid < 0:
				return 0
			return minimum_bid if minimum_bid > budget else -1
		3:
			var minimum = -1
			var storage = player.duplicate(true)
			var candidate_markets = []
			var step_max_price = IndiaRules.step_max_resource_price(state)
			if KoreaRules.is_dual_market_state(state):
				var locked_market = KoreaRules.player_locked_market(player)
				if locked_market != "":
					candidate_markets.append(KoreaRules.market_for_id(state, locked_market))
				else:
					for market_id in KoreaRules.MARKET_IDS:
						candidate_markets.append(KoreaRules.market_for_id(state, market_id))
			else:
				candidate_markets.append(state.resource_market)
			for candidate_market in candidate_markets:
				for resource_type in candidate_market:
					var base_price = ResourceMarket.next_unit_price(candidate_market, resource_type, step_max_price)
					if base_price < 0 and resource_type == "coal" and RechargedRules.can_buy_coal_from_storage(state, -1, candidate_market):
						if ResourceMarket.can_store_resource(storage, state.deck_id, resource_type, 1, state):
							base_price = RechargedRules.COAL_STORAGE_PRICE
					if base_price >= 0 and ResourceMarket.can_store_resource(storage, state.deck_id, resource_type, 1, state):
						var price = ResourceMarket.effective_unit_price(state, player, resource_type, base_price)
						if price <= budget:
							return -1
						minimum = price if minimum < 0 else min(minimum, price)
			return minimum
		4:
			var map_definition = VW.Database.get_map(state.map_id)
			if map_definition == null:
				return -1
			var minimum = -1
			for city_id in map_definition.cities:
				var cost = city_cost(map_definition, state, player, city_id)
				if cost >= 0:
					if cost <= budget:
						return -1
					minimum = cost if minimum < 0 else min(minimum, cost)
			return minimum
	return -1

static func city_cost(map_definition, state, player, city_id):
	if player.control_mode == "automa_robots":
		var forbid_pass_through = str(player.get("robot_profile", {}).get("build", "")) == RobotsExpansion.BUILD_LAST_PLAYER_CHOOSES
		return RobotsExpansion._city_cost_for_robot(map_definition, state, player, city_id, forbid_pass_through)
	var cost = MapGraph.city_build_cost(map_definition, state, player.seat_index, city_id)
	return 0 if cost >= 0 and player.control_mode == "automa_frida" else cost
