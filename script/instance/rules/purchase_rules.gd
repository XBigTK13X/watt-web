extends RefCounted

const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")

static func resolve_auto_passes(state, engine):
	while not state.finished and int(state.phase) in [2, 3, 4]:
		var seat_index = engine.active_seat(state)
		if seat_index < 0 or bool(state.get("pending_plant_replacement", {}).get("active", false)):
			return
		var player = state.players[seat_index]
		if player.control_mode == "automa_frida":
			return
		var minimum = _unaffordable_minimum(state, player)
		if minimum < 0:
			return

		var phase = int(state.phase)
		var bidding = phase == 2 and state.auction.active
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
		engine.record_history(state, seat_index, summary, detail, "auto_pass", targets)
		if bidding:
			AuctionRules.pass_bidder(state, seat_index, engine)
		elif phase == 2:
			AuctionRules.pass_nomination(state, seat_index, engine)
		else:
			engine._advance_turn(state)

static func _unaffordable_minimum(state, player):
	var budget = int(player.elektro)
	match int(state.phase):
		2:
			var minimum_bid = int(state.auction.current_bid) + 1
			if not state.auction.active:
				var costs = PlantMarket.compute_market_minimum_costs(state).values()
				if costs.is_empty():
					return -1
				minimum_bid = costs.min()
			if player.control_mode == "automa_robots":
				minimum_bid = RobotsExpansion.effective_bid_cost(player, minimum_bid)
			return minimum_bid if minimum_bid > budget else -1
		3:
			var minimum = -1
			var storage = player.duplicate(true)
			for resource_type in state.resource_market:
				var price = ResourceMarket.next_unit_price(state.resource_market, resource_type)
				if price >= 0 and ResourceMarket.can_store_resource(storage, state.deck_id, resource_type):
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
