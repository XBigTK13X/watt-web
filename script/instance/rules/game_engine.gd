extends RefCounted

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const PurchaseRules = preload("res://script/instance/rules/purchase_rules.gd")
const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const RechargedTrust = preload("res://script/instance/rules/recharged_trust.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const MiddleEastRules = preload("res://script/instance/rules/middle_east_rules.gd")

const BUREAUCRACY_PAYOUTS = BureaucracyRules.BUREAUCRACY_PAYOUTS

static func create_match(config):
	var state = MatchSetupRules.create_match(config)
	for player in state.get("players", []):
		if str(player.get("control_mode", "")) == "automa_robots" and RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_START_100_ELEKTRO):
			record_history(
				state,
				int(player.seat_index),
				"Started with 100 Elektro",
				"Slot 5 [" + RobotsExpansion.tile_label(RobotsExpansion.ABILITY_START_100_ELEKTRO) + "]: starting Elektro set to 100E instead of 50E",
				"robot_ability"
			)
	RechargedRules.begin_phase_two(state, load("res://script/instance/rules/game_engine.gd"))
	resolve_auto_passes(state)
	return state

static func _player_count_info(map_definition, seat_count, ruleset_id = "original"):
	return MatchSetupRules._player_count_info(map_definition, seat_count, ruleset_id)

static func get_plant(state, plant_number):
	return VW.Database.get_plant_for_state(state, plant_number)

static func active_region_city_count(active_regions, map_definition):
	if map_definition == null or typeof(active_regions) != TYPE_ARRAY or active_regions.is_empty():
		return 0
	var active_lookup = {}
	for raw_region_id in active_regions:
		active_lookup[str(raw_region_id)] = true
	var city_count = 0
	for city_id in map_definition.cities.keys():
		var city_definition = map_definition.cities[city_id]
		if typeof(city_definition) == TYPE_DICTIONARY and active_lookup.has(str(city_definition.get("region_id", ""))):
			city_count += 1
	return city_count

static func end_game_city_threshold(state, map_definition):
	var seat_count = 0
	var ruleset_id = "original"
	var active_regions = []
	if typeof(state) == TYPE_DICTIONARY:
		var players = state.get("players", [])
		if players is Array:
			seat_count = players.size()
		ruleset_id = str(state.get("ruleset", "original"))
		var raw_active_regions = state.get("active_regions", [])
		if raw_active_regions is Array:
			active_regions = raw_active_regions
	var count_info = _player_count_info(map_definition, seat_count, ruleset_id)
	var configured_threshold = int(count_info.get("end_game_cities", 17))
	if int(seat_count) == 2 and map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY:
		if bool(map_definition.rule_overrides.get("two_player_end_game_all_cities", false)):
			var active_city_count = active_region_city_count(active_regions, map_definition)
			if active_city_count > 0:
				return active_city_count
	return configured_threshold

static func _advance_phase_two_turn(state):
	AuctionRules._advance_phase_two_turn(state, load("res://script/instance/rules/game_engine.gd"))
	resolve_auto_passes(state)

static func resolve_auto_passes(state):
	PurchaseRules.resolve_auto_passes(state, load("res://script/instance/rules/game_engine.gd"))

static func resume_turn(state):
	var phase = int(state.phase)
	if phase in [3, 4]:
		var history = state.get("structured_history", [])
		var seat_index = active_seat(state)
		for index in range(history.size() - 1, -1, -1):
			var entry = history[index]
			if int(entry.round) != int(state.round_number) or int(entry.phase) != phase:
				break
			if int(entry.seat_index) == seat_index and entry.action_type in [NetworkProtocol.ACTION_BUY_RESOURCE, NetworkProtocol.ACTION_BUILD_CITY]:
				return
	var before = UndoManager._copy_state_without_undo_stack(state)
	resolve_auto_passes(state)
	_finalize_transition_flags(state, phase, before.step)
	if UndoManager.detect_hidden_reveal_between(before, state):
		UndoManager.clear_undo_stack(state)

static func _frida_surcharge_for_human(state):
	return AuctionRules._frida_surcharge_for_human(state)

static func plant_minimum_cost(state, plant_number):
	return PlantMarket.minimum_plant_cost(state, plant_number)

static func market_minimum_costs(state):
	return PlantMarket.compute_market_minimum_costs(state)

static func player_city_count(player):
	return max(player.built_cities.size(), int(player.get("city_score", 0)))

static func _max_connected_cities(state):
	var max_cities = 0
	for some_player in state.players:
		max_cities = max(max_cities, player_city_count(some_player))
	return max_cities

static func determine_player_order(state, log_change = false):
	var order = state.turn_order.duplicate()
	var players = state.players
	order.sort_custom(func(seat_first, seat_second):
		var player_first = players[seat_first]
		var player_second = players[seat_second]
		var last_first = RobotsExpansion.has_ability(player_first, RobotsExpansion.ABILITY_ALWAYS_LAST_ORDER)
		var last_second = RobotsExpansion.has_ability(player_second, RobotsExpansion.ABILITY_ALWAYS_LAST_ORDER)
		if last_first != last_second:
			return not last_first
		var cities_first = player_city_count(player_first)
		var cities_second = player_city_count(player_second)
		if cities_first != cities_second:
			return cities_first > cities_second
		var max_plant_first = _highest_plant(player_first)
		var max_plant_second = _highest_plant(player_second)
		return max_plant_first > max_plant_second
	)
	state.turn_order = order
	RechargedTrust.on_trust_phase_one(state)
	if log_change:
		var order_parts = []
		var ability_notes = []
		for rank_index in range(order.size()):
			var seat = int(order[rank_index])
			var player_entry = players[seat]
			var cities = player_city_count(player_entry)
			var top_plant = _highest_plant(player_entry)
			order_parts.append(str(rank_index + 1) + ". " + str(player_entry.player_name) + " (" + str(cities) + "c, #" + str(top_plant) + ")")
			if str(player_entry.get("control_mode", "")) == "automa_robots" and RobotsExpansion.has_ability(player_entry, RobotsExpansion.ABILITY_ALWAYS_LAST_ORDER):
				ability_notes.append(str(player_entry.player_name) + " forced last by Slot 5 [Always Last in Turn Order]")
		var detail_text = ", ".join(order_parts)
		if not ability_notes.is_empty():
			detail_text += " | " + "; ".join(ability_notes)
		record_history(state, -1, "Turn order updated", detail_text, "turn_order")
	return order

static func _highest_plant(player):
	if str(player.get("control_mode", "")) == "automa_frida":
		return int(player.plants[0]) if not player.plants.is_empty() else 0
	var best = 0
	for plant_number in player.get("plants", []):
		best = max(best, int(plant_number))
	for mine_number in player.get("uranium_mines", []):
		best = max(best, int(mine_number))
	return best

static func active_seat(state):
	var pending_replacement = state.get("pending_plant_replacement", {})
	if bool(pending_replacement.get("active", false)):
		return int(pending_replacement.get("seat_index", -1))
	if int(state.phase) == 2 and bool(state.auction.get("active", false)):
		return int(state.auction.get("current_bidder_seat", -1))
	if int(state.phase) == 5 and bool(state.get("uranium_sales_active", false)):
		return AustraliaRules.active_sales_seat(state)
	var order = state.get("turn_order", [])
	var position = int(state.get("active_turn_position", 0))
	if position >= 0 and position < order.size():
		return int(order[position])
	return -1

static func record_history(state, seat_index, message, detail = "", action_type = "", visual_targets = {}):
	var players = state.get("players", [])
	var has_actor = seat_index >= 0 and seat_index < players.size()
	var actor_name = str(players[seat_index].player_name) if has_actor else "System"
	var actor_color = str(players[seat_index].get("color", "")) if has_actor else ""
	var control_mode = str(players[seat_index].get("control_mode", "local")) if has_actor else "system"
	var round_number = int(state.get("round_number", 1))
	var step_number = int(state.get("step", 1))
	var phase_number = int(state.get("phase", 1))
	var entry = "[R" + str(round_number) + " P" + str(phase_number) + "] " + actor_name + ": " + str(message)
	var history = state.get("history", [])
	history.append(entry)
	if history.size() > 200:
		history.pop_front()
	state["history"] = history
	var next_seq = int(state.get("action_seq", 0)) + 1
	state["action_seq"] = next_seq
	var resolved_type = str(action_type) if str(action_type) != "" else ("system" if not has_actor else "action")
	var structured_entry = {
		id = next_seq,
		round = round_number,
		step = step_number,
		phase = phase_number,
		seat_index = int(seat_index),
		actor_name = actor_name,
		actor_color = actor_color,
		control_mode = control_mode,
		action_type = resolved_type,
		summary = str(message),
		detail = str(detail),
		entry = entry
	}
	var structured_history = state.get("structured_history", [])
	structured_history.append(structured_entry)
	if structured_history.size() > 200:
		structured_history.pop_front()
	state["structured_history"] = structured_history
	var event_payload = {
		id = next_seq,
		seq = next_seq,
		round = round_number,
		step = step_number,
		phase = phase_number,
		seat_index = int(seat_index),
		player_name = actor_name,
		player_color = actor_color,
		control_mode = control_mode,
		action_type = resolved_type,
		message = str(message),
		summary = str(message),
		detail = str(detail),
		entry = entry,
		plant_number = int(visual_targets.get("plant_number", 0)),
		city_id = str(visual_targets.get("city_id", "")),
		connection_path = visual_targets.get("connection_path", []).duplicate(),
		resources_delta = visual_targets.get("resources_delta", {}).duplicate(true),
		resource_prices = visual_targets.get("resource_prices", []).duplicate(true),
		elektro_delta = int(visual_targets.get("elektro_delta", 0)),
		powered_plants = visual_targets.get("powered_plants", []).duplicate(),
		powered_cities = int(visual_targets.get("powered_cities", 0)),
		phase_changed = bool(visual_targets.get("phase_changed", false)),
		step_changed = bool(visual_targets.get("step_changed", false)),
		from_phase = int(visual_targets.get("from_phase", phase_number)),
		to_phase = int(visual_targets.get("to_phase", phase_number)),
		from_step = int(visual_targets.get("from_step", step_number)),
		to_step = int(visual_targets.get("to_step", step_number))
	}
	state["last_action_event"] = event_payload
	var recent_events = state.get("recent_action_events", [])
	recent_events.append(event_payload)
	if recent_events.size() > 24:
		recent_events.pop_front()
	state["recent_action_events"] = recent_events
	if not bool(state.get("_dry_run", false)) and VW != null and VW.EventLog != null:
		VW.EventLog.notify(entry, structured_entry)
	return entry

static func _finalize_transition_flags(state, phase_before, step_before):
	var phase_after = int(state.get("phase", 1))
	var step_after = int(state.get("step", 1))
	var phase_changed = phase_after != int(phase_before)
	var step_changed = step_after != int(step_before)
	if not phase_changed and not step_changed:
		return
	var recent_events = state.get("recent_action_events", [])
	if recent_events.is_empty():
		record_history(state, -1, "Phase/Step transition", "", "transition", {
			phase_changed = phase_changed,
			step_changed = step_changed,
			from_phase = int(phase_before),
			to_phase = phase_after,
			from_step = int(step_before),
			to_step = step_after
		})
		return
	var latest = recent_events[recent_events.size() - 1]
	if phase_changed:
		latest["phase_changed"] = true
		latest["from_phase"] = int(phase_before)
		latest["to_phase"] = phase_after
	if step_changed:
		latest["step_changed"] = true
		latest["from_step"] = int(step_before)
		latest["to_step"] = step_after
	state["last_action_event"] = latest

static func apply_action(state, seat_index, action_name, parameters = {}):
	if bool(state.get("finished", false)):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Match is already finished" }
	if seat_index != active_seat(state):
		return { accepted = false, error_code = NetworkProtocol.ERROR_NOT_YOUR_TURN, message = "Not your turn" }

	var phase = int(state.phase)
	var step_before = int(state.get("step", 1))
	var pending_replacement = state.get("pending_plant_replacement", {})
	if bool(pending_replacement.get("active", false)) and action_name != NetworkProtocol.ACTION_REPLACE_PLANT:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Must select a plant to replace first" }
	var result = { accepted = false, error_code = NetworkProtocol.ERROR_UNKNOWN_ACTION, message = "Unknown action" }
	if action_name == NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION:
		result = AuctionRules._handle_select_plant(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_PLACE_BID:
		result = AuctionRules._handle_place_bid(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_PASS_AUCTION:
		result = AuctionRules._handle_pass_auction(state, seat_index, load("res://script/instance/rules/game_engine.gd"), parameters)
	elif action_name == NetworkProtocol.ACTION_REPLACE_PLANT:
		result = AuctionRules._handle_replace_plant(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_BUY_RESOURCE:
		if phase != 3:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 3" }
		result = _handle_buy_resource(state, seat_index, parameters)
	elif action_name == NetworkProtocol.ACTION_BUILD_CITY:
		if phase != 4:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 4" }
		result = _handle_build_city(state, seat_index, parameters)
	elif action_name == NetworkProtocol.ACTION_POWER_PLANTS:
		if phase != 5:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 5" }
		result = BureaucracyRules._handle_power_plants(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_MOVE_RESOURCE:
		if phase != 5:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 5" }
		result = BureaucracyRules._handle_move_resource(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_SELL_URANIUM:
		if phase != 5:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INVALID_PHASE, message = "Not in Phase 5" }
		result = BureaucracyRules._handle_sell_uranium(state, seat_index, parameters, load("res://script/instance/rules/game_engine.gd"))
	elif action_name == NetworkProtocol.ACTION_PASS_PHASE:
		result = _handle_pass_phase(state, seat_index)

	if bool(result.get("accepted", false)):
		if not bool(state.get("_dry_run", false)):
			state["last_action_at"] = int(Time.get_unix_time_from_system())
		if not bool(result.get("history_recorded", false)):
			record_history(
				state,
				seat_index,
				str(result.get("message", action_name)),
				str(result.get("detail", "")),
				str(result.get("action_type", action_name)),
				result.get("visual_targets", {})
			)
		if phase == 2:
			resolve_auto_passes(state)
		_finalize_transition_flags(state, phase, step_before)
	return result

static func submit_player_action(state, seat_index, action_name, parameters = {}, require_hidden_confirmation = true):
	var prediction = UndoManager.predict_hidden_info_reveal(state, seat_index, action_name, parameters)
	if not bool(prediction.get("valid", false)):
		return {
			accepted = false,
			error_code = str(prediction.get("error_code", NetworkProtocol.ERROR_ILLEGAL_ACTION)),
			message = str(prediction.get("message", "Illegal action"))
		}
	var reveals_hidden_info = bool(prediction.get("reveals_hidden_info", false))
	if require_hidden_confirmation and reveals_hidden_info and not bool(parameters.get("confirm_hidden_info", false)):
		var reasons = prediction.get("reasons", [])
		return {
			accepted = false,
			error_code = NetworkProtocol.ERROR_CONFIRMATION_REQUIRED,
			message = "; ".join(reasons),
			confirmation_reasons = reasons.duplicate(),
			action_name = str(action_name),
			parameters = parameters.duplicate(true)
		}
	var before_snapshot_state = UndoManager._copy_state_without_undo_stack(state)
	var captured_snapshot = false
	if not reveals_hidden_info:
		UndoManager.capture_snapshot(state, seat_index, action_name, str(action_name))
		captured_snapshot = true
	var result = apply_action(state, seat_index, action_name, parameters)
	if not bool(result.get("accepted", false)):
		if captured_snapshot:
			UndoManager.discard_top_snapshot(state)
		return result
	if captured_snapshot:
		var undo_stack = state.get("undo_stack", [])
		if typeof(undo_stack) == TYPE_ARRAY and not undo_stack.is_empty():
			undo_stack[undo_stack.size() - 1]["summary"] = str(result.get("message", action_name))
	if reveals_hidden_info or UndoManager.detect_hidden_reveal_between(before_snapshot_state, state):
		UndoManager.clear_undo_stack(state)
	return result


static func _format_stored_resources(stored, resource_labels = {}):
	var parts = []
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		var count = int(stored.get(resource_key, 0))
		if count > 0:
			parts.append(str(count) + " " + ResourceLabels.log_name(resource_key, resource_labels))
	return ", ".join(parts) if not parts.is_empty() else "none"


static func _handle_buy_resource(state, seat_index, parameters):
	var player = state.players[seat_index]
	var resource_labels = ResourceLabels.for_state(state)
	ResourceMarket.ensure_plant_resources(player, state.deck_id, state)
	var standard_uranium_blocked = AustraliaRules.export_market_enabled(state)
	var requests = []
	if parameters.has("placements") and typeof(parameters.get("placements")) == TYPE_ARRAY:
		for item in parameters.get("placements", []):
			if typeof(item) != TYPE_DICTIONARY:
				continue
			requests.append({
				resource = str(item.get("resource", "")),
				plant_number = int(item.get("plant_number", 0))
			})
	else:
		var resource_type = str(parameters.get("resource", ""))
		var amount = max(1, int(parameters.get("amount", 1)))
		var target_plant = int(parameters.get("plant_number", 0))
		for _unit in range(amount):
			requests.append({
				resource = resource_type,
				plant_number = target_plant
			})
	if requests.is_empty():
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No resource placements requested" }
	if standard_uranium_blocked:
		for request_item in requests:
			if str(request_item.resource) == "uranium":
				return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[Australia] Uranium is not sold on the standard resource market; use the Uranium Export Market in Phase 5" }
	var round_robin_single_token = IndiaRules.round_robin_single_token_buy(state)
	if round_robin_single_token and IndiaRules.seat_passed_phase_three(state, seat_index):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[India] You already passed Phase 3 and cannot buy resources again this round" }
	if round_robin_single_token and requests.size() > 1:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[India] Round-robin Phase 3 allows at most 1 resource token per turn" }
	var step_max_price = IndiaRules.step_max_resource_price(state)
	var step_number = int(state.get("step", 1))

	var market_resolution = KoreaRules.resolve_purchase_market(state, player, parameters)
	if not bool(market_resolution.valid):
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = str(market_resolution.message) }
	var chosen_market_id = str(market_resolution.market_id)
	var active_market = market_resolution.market

	var simulated_market = active_market.duplicate(true)
	var simulated_player = player.duplicate(true)
	var simulated_storage = int(state.get("usa_coal_storage", 0))
	for request_item in requests:
		var resource_type = str(request_item.resource)
		var target_plant = int(request_item.plant_number)
		var can_store = false
		if target_plant > 0:
			can_store = ResourceMarket.can_store_resource_on_plant(simulated_player, state.deck_id, target_plant, resource_type, 1, state)
		else:
			can_store = ResourceMarket.can_store_resource(simulated_player, state.deck_id, resource_type, 1, state)
		if not can_store:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Storage capacity full for " + ResourceLabels.log_name(resource_type, resource_labels) }
		var raw_price = ResourceMarket.next_unit_price(simulated_market, resource_type)
		if raw_price >= 0 and step_max_price >= 0 and raw_price > step_max_price:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[India] Step-locked resource price: Step " + str(step_number) + " only allows market spaces up to " + str(step_max_price) + " Elektro" }
		var price = raw_price
		var use_storage = false
		if price < 0 and resource_type == "coal" and RechargedRules.can_buy_coal_from_storage(state, simulated_storage, simulated_market):
			price = RechargedRules.COAL_STORAGE_PRICE
			use_storage = true
		if price < 0:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No " + ResourceLabels.log_name(resource_type, resource_labels) + " remaining" }
		price = ResourceMarket.effective_unit_price(state, simulated_player, resource_type, price)
		if int(simulated_player.elektro) < price:
			return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro" }
		if use_storage:
			simulated_storage -= 1
		else:
			ResourceMarket.buy_one(simulated_market, resource_type, step_max_price)
		simulated_player.elektro -= price
		ResourceMarket.add_resource_to_plant(simulated_player, state.deck_id, target_plant, resource_type, state)

	var before_elektro = int(player.elektro)
	var spent_total = 0
	var unit_prices = []
	var price_counts = {}
	var resources_delta = {}
	var storage_bought_count = 0
	var discount_notes = {}
	for request_item in requests:
		var resource_type = str(request_item.resource)
		var target_plant = int(request_item.plant_number)
		var market_price = ResourceMarket.next_unit_price(active_market, resource_type)
		if market_price >= 0 and step_max_price >= 0 and market_price > step_max_price:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[India] Step-locked resource price: Step " + str(step_number) + " only allows market spaces up to " + str(step_max_price) + " Elektro" }
		var price = market_price
		var bought_from_storage = false
		if price < 0 and resource_type == "coal" and RechargedRules.can_buy_coal_from_storage(state):
			price = RechargedRules.COAL_STORAGE_PRICE
			bought_from_storage = true
		if price < 0:
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No " + ResourceLabels.log_name(resource_type, resource_labels) + " remaining" }
		var bin_price = price
		if bought_from_storage:
			state["usa_coal_storage"] = int(state.get("usa_coal_storage", 0)) - 1
			storage_bought_count += 1
		else:
			ResourceMarket.buy_one(active_market, resource_type, step_max_price)
		var discount_result = ResourceMarket.apply_city_discounts(state, player, resource_type, price)
		for discount_application in discount_result.applications:
			var note_label = str(discount_application.label)
			if not discount_notes.has(note_label):
				discount_notes[note_label] = {
					label = note_label,
					resource = str(discount_application.resource),
					discount = int(discount_application.discount),
					min_price = int(discount_application.min_price),
					saved = 0
				}
			discount_notes[note_label].saved = int(discount_notes[note_label].saved) + int(discount_application.saved)
		var effective_price = int(discount_result.price)
		player.elektro -= effective_price
		spent_total += effective_price
		unit_prices.append(str(effective_price) + " elektro")
		var price_key = resource_type + ":" + str(bin_price)
		if not price_counts.has(price_key):
			price_counts[price_key] = { resource = resource_type, price = int(bin_price), count = 0, kind = "buy" }
		price_counts[price_key].count = int(price_counts[price_key].count) + 1
		resources_delta[resource_type] = int(resources_delta.get(resource_type, 0)) + 1
		ResourceMarket.add_resource_to_plant(player, state.deck_id, target_plant, resource_type, state)
	var price_bins = []
	for price_entry in price_counts.values():
		price_bins.append(price_entry)
	var summary_parts = []
	for resource_key in ["coal", "oil", "garbage", "uranium"]:
		var bought_count = int(resources_delta.get(resource_key, 0))
		if bought_count > 0:
			summary_parts.append(str(bought_count) + " " + ResourceLabels.log_name(resource_key, resource_labels))
	var summary_label = ", ".join(summary_parts)
	var detail_text = "Units: " + ", ".join(unit_prices) + " = " + str(spent_total) + " elektro; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro; stored: " + _format_stored_resources(player.stored_resources, resource_labels)
	var message_text = "Bought " + summary_label + " for " + str(spent_total) + " elektro"
	if storage_bought_count > 0:
		var storage_message = RechargedRules.coal_storage_purchase_message(state)
		if storage_bought_count == requests.size():
			message_text = storage_message
		else:
			message_text = message_text + " | " + storage_message
		detail_text = detail_text + "; " + storage_message + " (x" + str(storage_bought_count) + ")"
	if not discount_notes.is_empty():
		var map_definition = RechargedRules.map_definition(state)
		var map_name = str(map_definition.display_name) if map_definition != null else str(state.get("map_id", "")).replace("_", " ").capitalize()
		var discount_note_parts = []
		for discount_note in discount_notes.values():
			discount_note_parts.append(
				"[" + map_name + "] " + str(discount_note.label) + " (-" + str(int(discount_note.discount)) + "E/" + ResourceLabels.log_name(str(discount_note.resource), resource_labels) + ", min " + str(int(discount_note.min_price)) + "E) saved " + str(int(discount_note.saved)) + "E"
			)
		detail_text = detail_text + "; " + "; ".join(discount_note_parts)
	if chosen_market_id != "":
		var korea_lock_note = "[Korea] Bought from " + KoreaRules.market_label(chosen_market_id) + " market (locked for this round)"
		player["round_resource_market"] = chosen_market_id
		message_text = message_text + " | " + korea_lock_note
		detail_text = detail_text + "; " + korea_lock_note
	var visual_targets = {
		resources_delta = resources_delta,
		resource_prices = price_bins,
		elektro_delta = -spent_total
	}
	if round_robin_single_token:
		detail_text += "; [India] Round-robin: 1 token purchased, turn advances to the next seat in reverse order"
		record_history(state, seat_index, message_text, detail_text, NetworkProtocol.ACTION_BUY_RESOURCE, visual_targets)
		IndiaRules.advance_round_robin_after_action(state, load("res://script/instance/rules/game_engine.gd"))
		resolve_auto_passes(state)
		return {
			accepted = true,
			error_code = "",
			message = message_text,
			detail = detail_text,
			action_type = NetworkProtocol.ACTION_BUY_RESOURCE,
			history_recorded = true
		}
	var should_end_phase = bool(parameters.get("end_phase", false))
	if should_end_phase:
		record_history(state, seat_index, message_text, detail_text, NetworkProtocol.ACTION_BUY_RESOURCE, visual_targets)
		_advance_reverse_or_forward_turn(state)
		return {
			accepted = true,
			error_code = "",
			message = message_text,
			detail = detail_text,
			action_type = NetworkProtocol.ACTION_BUY_RESOURCE,
			history_recorded = true
		}
	return {
		accepted = true,
		error_code = "",
		message = message_text,
		detail = detail_text,
		action_type = NetworkProtocol.ACTION_BUY_RESOURCE,
		visual_targets = visual_targets
	}

static func _build_single_city_step(state, seat_index, city_id, map_definition):
	var player = state.players[seat_index]
	var mode = str(player.control_mode)
	var before_elektro = int(player.elektro)
	var occupants = state.city_occupancy.get(city_id, [])
	var was_empty_city = occupants.is_empty()
	var total_cost = PurchaseRules.city_cost(map_definition, state, player, city_id)
	if total_cost < 0:
		return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Cannot build in " + city_id }
	if int(player.elektro) < total_cost:
		return { accepted = false, error_code = NetworkProtocol.ERROR_INSUFFICIENT_ELEKTRO, message = "Insufficient Elektro (need " + str(total_cost) + ")" }
	var base_slot_cost = MapGraph.get_next_open_slot_cost(map_definition, city_id, occupants.size(), int(state.get("step", 1)))
	if base_slot_cost < 0:
		base_slot_cost = 0
	var slot_cost = base_slot_cost
	var ability_note = ""
	if mode == "automa_frida":
		slot_cost = 0
	elif mode == "automa_robots":
		if RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_FIRST_CITY_FREE) and int(player.get("built_this_round", 0)) == 0:
			slot_cost = 0
			ability_note = " (Slot 5 [First City Free])"
		elif RobotsExpansion.has_ability(player, RobotsExpansion.ABILITY_CITIES_COST_10):
			slot_cost = 10
			ability_note = " (Slot 5 [Cities Cost 10E])"
	var connection_cost = max(0, total_cost - slot_cost)

	var connection_path = []
	var sea_crossing_note = ""
	var global_cap_note = ""
	var network_start_note = ""
	var network_number = 0
	var existing_built_cities = player.built_cities.duplicate()
	var city_display = str(city_id).capitalize()
	if map_definition != null and map_definition.cities.has(city_id):
		city_display = str(map_definition.cities[city_id].name)
	if mode != "automa_frida":
		var path_result = MapGraph.shortest_connection_path(map_definition, player.built_cities, city_id, state.active_regions)
		if int(path_result.cost) < MapGraph.INFINITY_COST:
			connection_path = path_result.path
			if bool(path_result.get("used_global_cap", false)):
				var cap_map_name = str(map_definition.display_name).strip_edges() if map_definition != null else ""
				if cap_map_name == "":
					cap_map_name = str(state.get("map_id", "")).replace("_", " ").capitalize()
				global_cap_note = "[" + cap_map_name + "] Used " + str(MapGraph.global_connection_cost_cap(map_definition)) + "E global connection cap to reach " + city_display
			if bool(path_result.get("sea_crossing", false)):
				var map_name = str(map_definition.display_name).strip_edges() if map_definition != null else ""
				if map_name == "":
					map_name = str(state.get("map_id", "")).replace("_", " ").capitalize()
				sea_crossing_note = "[" + map_name + "] Paid " + str(int(path_result.cost)) + "E sea crossing to start second island network"
	var network_starts = MapGraph.network_starts_for_player(player)
	if MapGraph.restricted_starting_cities(map_definition) and MapGraph.is_starting_city(map_definition, city_id):
		if network_starts.size() < MapGraph.max_separate_networks(map_definition) and not network_starts.has(city_id):
			network_number = network_starts.size() + 1
			var updated_network_starts = network_starts.duplicate()
			updated_network_starts.append(city_id)
			player["network_starts"] = updated_network_starts
			var network_map_name = str(map_definition.display_name).strip_edges() if map_definition != null else ""
			if network_map_name == "":
				network_map_name = str(state.get("map_id", "")).replace("_", " ").capitalize()
			network_start_note = "[" + network_map_name + "] Started Network #" + str(network_number) + " in " + city_display + " (" + str(base_slot_cost) + "E starting slot)"
			connection_path = [city_id]
	player.elektro -= total_cost
	player.built_cities.append(city_id)
	player["city_score"] = max(player.built_cities.size(), int(player.get("city_score", 0)) + 1)
	player["built_this_round"] = int(player.get("built_this_round", 0)) + 1
	occupants.append(seat_index)
	state.city_occupancy[city_id] = occupants
	IndiaRules.register_new_city_built(state)

	var summary_text = "Built " + city_display + " for " + str(total_cost) + " elektro"
	var detail_text = "Connection " + str(connection_cost) + " elektro + Slot " + str(slot_cost) + " elektro = " + str(total_cost) + " elektro" + ability_note + "; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro (" + str(player.built_cities.size()) + " cities)"
	if MapGraph.uses_district_cost(map_definition) and mode != "automa_frida" and not existing_built_cities.is_empty():
		var district_map_name = str(map_definition.display_name).strip_edges() if map_definition != null else ""
		if district_map_name == "":
			district_map_name = str(state.get("map_id", "")).replace("_", " ").capitalize()
		var entered_city_ids = []
		for path_city_id in connection_path:
			var normalized_path_city_id = str(path_city_id)
			if entered_city_ids.is_empty() and existing_built_cities.has(normalized_path_city_id):
				continue
			entered_city_ids.append(normalized_path_city_id)
		var district_parts = []
		var district_cost_total = 0
		for entered_city_id in entered_city_ids:
			var entered_city = map_definition.cities.get(entered_city_id, {})
			var entered_display = str(entered_city.get("name", entered_city_id.capitalize()))
			var entered_district_cost = MapGraph.get_city_district_cost(map_definition, entered_city_id)
			district_cost_total += entered_district_cost
			district_parts.append(entered_display + " " + str(entered_district_cost) + "E")
		var district_part_text = ""
		if not district_parts.is_empty():
			district_part_text = " (" + " + ".join(district_parts) + ")"
		var resolved_slot_cost = max(0, total_cost - connection_cost)
		detail_text = "[" + district_map_name + "] District costs " + str(district_cost_total) + "E" + district_part_text + " + " + str(resolved_slot_cost) + "E slot = " + str(total_cost) + "E; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro (" + str(player.built_cities.size()) + " cities)"
	if MapGraph.uses_transit_cost(map_definition) and mode != "automa_frida":
		var transit_spaces = 0
		if not existing_built_cities.is_empty():
			transit_spaces = ManhattanRules.transit_count_for_path(connection_path)
		var resolved_building_cost = slot_cost
		var transit_cost = transit_spaces * ManhattanRules.TRANSIT_SPACE_COST
		var resolved_total_cost = transit_cost + resolved_building_cost
		detail_text = ManhattanRules.transit_build_log_text(transit_spaces, resolved_building_cost, resolved_total_cost) + "; Elektro: " + str(before_elektro) + " elektro -> " + str(player.elektro) + " elektro (" + str(player.built_cities.size()) + " cities)"
	if sea_crossing_note != "":
		detail_text += "; " + sea_crossing_note
	if global_cap_note != "":
		detail_text += "; " + global_cap_note
	if network_start_note != "":
		detail_text += "; " + network_start_note
	if MapGraph.is_international_flag_city(map_definition, city_id):
		var international_message = "[" + str(map_definition.display_name) + "] Built international connection to " + city_display + " (30E flat total)"
		summary_text = international_message
		detail_text = international_message + "; " + detail_text
	if mode == "automa_frida":
		summary_text = "Built " + city_display
		detail_text = "Frida occupies slot #" + str(occupants.size()) + " (" + str(player.built_cities.size()) + " cities)"
	record_history(state, seat_index, summary_text, detail_text, NetworkProtocol.ACTION_BUILD_CITY, {
		city_id = city_id,
		connection_path = connection_path,
		elektro_delta = -total_cost
	})
	if sea_crossing_note != "":
		record_history(state, -1, sea_crossing_note, "First city on the opposite island (" + city_display + "); Connection " + str(connection_cost) + " elektro + Slot " + str(slot_cost) + " elektro = " + str(total_cost) + " elektro", "sea_crossing", {
			city_id = city_id,
			elektro_delta = -total_cost
		})
	if global_cap_note != "":
		record_history(state, -1, global_cap_note, "Connection cost capped at " + str(MapGraph.global_connection_cost_cap(map_definition)) + " Elektro (printed path exceeded cap or no printed path existed); Connection " + str(connection_cost) + " elektro + Slot " + str(slot_cost) + " elektro = " + str(total_cost) + " elektro", "global_connection_cap", {
			city_id = city_id,
			connection_path = connection_path,
			elektro_delta = -total_cost
		})
	if network_start_note != "":
		record_history(state, -1, network_start_note, "Started Network #" + str(network_number) + " (" + city_display + "); Connection " + str(connection_cost) + " elektro + Slot " + str(slot_cost) + " elektro = " + str(total_cost) + " elektro", "network_start", {
			city_id = city_id,
			network_number = network_number,
			elektro_delta = -total_cost
		})
	if was_empty_city:
		RechargedTrust.on_human_built_empty_city(state, city_id, map_definition, load("res://script/instance/rules/game_engine.gd"))
	return {
		accepted = true,
		error_code = "",
		message = summary_text,
		detail = detail_text
	}

static func _handle_build_city(state, seat_index, parameters):
	var map_definition = VW.Database.get_map(state.map_id)
	var target_cities = []
	if parameters.has("city_ids") and typeof(parameters.get("city_ids")) == TYPE_ARRAY:
		for raw_city_id in parameters.get("city_ids", []):
			var city_text = str(raw_city_id)
			if city_text != "":
				target_cities.append(city_text)
		if target_cities.is_empty():
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "No cities selected" }
	else:
		target_cities.append(str(parameters.get("city_id", "")))

	if target_cities.size() > 1:
		var active_player = state.players[seat_index]
		var player_mode = str(active_player.get("control_mode", "local"))
		if player_mode != "automa_frida" and player_mode != "automa_robots":
			var planned_cart = MapGraph.calculate_staged_cart(map_definition, state, seat_index, active_player.built_cities, target_cities)
			if bool(planned_cart.valid) and planned_cart.ordered_cities.size() == target_cities.size():
				target_cities = planned_cart.ordered_cities
		var simulated_state = state.duplicate(true)
		simulated_state["_dry_run"] = true
		for city_id in target_cities:
			var simulated_result = _build_single_city_step(simulated_state, seat_index, city_id, map_definition)
			if not bool(simulated_result.get("accepted", false)):
				return simulated_result

	var built_messages = []
	var built_details = []
	for city_id in target_cities:
		var step_result = _build_single_city_step(state, seat_index, city_id, map_definition)
		if not bool(step_result.get("accepted", false)):
			return step_result
		built_messages.append(str(step_result.get("message", "")))
		built_details.append(str(step_result.get("detail", "")))

	var max_cities = _max_connected_cities(state)
	PlantMarket.remove_plants_at_or_below(state, max_cities, load("res://script/instance/rules/game_engine.gd"))

	var should_end_phase = bool(parameters.get("end_phase", false))
	if should_end_phase:
		_advance_reverse_or_forward_turn(state)

	var summary_text = built_messages[0] if built_messages.size() == 1 else "Built " + str(target_cities.size()) + " cities"
	var detail_text = built_details[0] if built_details.size() == 1 else "; ".join(built_messages)
	return {
		accepted = true,
		error_code = "",
		message = summary_text,
		detail = detail_text,
		action_type = NetworkProtocol.ACTION_BUILD_CITY,
		history_recorded = true
	}


static func _handle_pass_phase(state, seat_index):
	var phase = int(state.phase)
	var player = state.players[seat_index]
	if phase == 2:
		if bool(state.auction.active):
			return AuctionRules._handle_pass_auction(state, seat_index, load("res://script/instance/rules/game_engine.gd"))
		if int(state.round_number) == 1 and int(state.auction.get("bought_discounted_seat", -1)) != int(seat_index):
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "Cannot pass Phase 2 in Round 1" }
		record_history(state, seat_index, "Passed Phase 2", "No plant bought in Round " + str(state.round_number) + " (" + str(player.elektro) + " elektro)", "pass_phase")
		AuctionRules.pass_nomination(state, seat_index, load("res://script/instance/rules/game_engine.gd"))
		return { accepted = true, error_code = "", message = "Passed Phase 2", history_recorded = true }
	if phase == 5:
		return BureaucracyRules._handle_pass_bureaucracy(state, seat_index, load("res://script/instance/rules/game_engine.gd"))
	if phase == 3 and IndiaRules.round_robin_single_token_buy(state):
		if IndiaRules.seat_passed_phase_three(state, seat_index):
			return { accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = "[India] You already passed Phase 3 this round" }
		IndiaRules.mark_seat_passed_phase_three(state, seat_index)
		var pass_summary = "Passed Phase 3 (Resource Market)"
		var pass_detail = "Round-robin pass: cannot buy resources again this round; Elektro: " + str(player.elektro) + " elektro; stored: " + _format_stored_resources(player.stored_resources, ResourceLabels.for_state(state))
		record_history(state, seat_index, pass_summary, pass_detail, "pass_phase")
		IndiaRules.advance_round_robin_after_action(state, load("res://script/instance/rules/game_engine.gd"))
		resolve_auto_passes(state)
		return { accepted = true, error_code = "", message = pass_summary, history_recorded = true }
	var summary_text = "Ended Phase 3 (Resource Market)" if phase == 3 else "Ended Phase 4 (Building)"
	var detail_text = (
		"Elektro: " + str(player.elektro) + " elektro; stored: " + _format_stored_resources(player.stored_resources, ResourceLabels.for_state(state))
		if phase == 3
		else "Cities: " + str(player_city_count(player)) + "; Elektro: " + str(player.elektro) + " elektro"
	)
	record_history(state, seat_index, summary_text, detail_text, "pass_phase")
	_advance_reverse_or_forward_turn(state)
	return { accepted = true, error_code = "", message = summary_text, history_recorded = true }

static func _advance_reverse_or_forward_turn(state):
	_advance_turn(state)
	resolve_auto_passes(state)

static func _advance_turn(state):
	var phase = int(state.phase)
	if phase == 3 or phase == 4:
		if int(state.active_turn_position) > 0:
			if phase == 3 and int(state.active_turn_position) == state.turn_order.size() - 1:
				RechargedTrust.consume_phase_three_resources(state, load("res://script/instance/rules/game_engine.gd"))
			state.active_turn_position = int(state.active_turn_position) - 1
			return
		if phase == 3:
			for some_player in state.players:
				some_player["built_this_round"] = 0
			state.phase = 4
			IndiaRules.reset_phase_four_tracking(state)
			state.active_turn_position = state.turn_order.size() - 1
			MiddleEastRules.apply_pending_phase_transitions(state, load("res://script/instance/rules/game_engine.gd"))
			return
		BureaucracyRules._finalize_phase_four(state, load("res://script/instance/rules/game_engine.gd"))
		state.phase = 5
		state.active_turn_position = 0
		MiddleEastRules.apply_pending_phase_transitions(state, load("res://script/instance/rules/game_engine.gd"))
		return
	if phase == 5:
		if int(state.active_turn_position) < state.turn_order.size() - 1:
			if int(state.active_turn_position) == 0:
				RechargedTrust.return_phase_five_resources(state, load("res://script/instance/rules/game_engine.gd"))
			state.active_turn_position = int(state.active_turn_position) + 1
			return
		if AustraliaRules.export_market_enabled(state) and not bool(state.get("uranium_sales_active", false)) and int(state.get("uranium_sales_completed_round", 0)) != int(state.get("round_number", 1)):
			if AustraliaRules.begin_uranium_sales(state, load("res://script/instance/rules/game_engine.gd")):
				return
			AustraliaRules.finish_uranium_sales_subphase(state, load("res://script/instance/rules/game_engine.gd"))
		if bool(state.end_game_triggered):
			BureaucracyRules._finalize_end_game(state, load("res://script/instance/rules/game_engine.gd"))
			return
		_complete_phase_five_round(state)

static func _complete_phase_five_round(state):
	var engine = load("res://script/instance/rules/game_engine.gd")
	state["uranium_sales_active"] = false
	state["uranium_sales_pending_seats"] = []
	state["uranium_sales_pending_initialized"] = false
	BureaucracyRules._restock_resources_and_cycle_market(state, engine)
	state.round_number = int(state.round_number) + 1
	if not AuctionRules.swap_turn_order_and_auction_phases_enabled(state):
		determine_player_order(state, true)
	state.phase = 2
	state.active_turn_position = 0
	MiddleEastRules.apply_pending_phase_transitions(state, engine)
	state.auction.bought_this_round = []
	state.auction.round_passed_seats = []
	state.auction["player_bids"] = {}
	state.auction["round_purchases"] = []
	state.auction["bought_discounted_seat"] = -1
	state.auction.any_plant_sold_this_round = false
	RechargedRules.begin_phase_two(state, engine)
	PlantMarket.sync_market_minimum_costs(state)

