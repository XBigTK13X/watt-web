extends RefCounted

const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")

const COAL_STORAGE_PRICE = 8

static func is_recharged(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	return str(state.get("ruleset", "original")).strip_edges().to_lower() == "recharged"

static func map_definition(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return null
	return VW.Database.get_map(str(state.get("map_id", "")))

static func map_rule_overrides(state):
	var definition = map_definition(state)
	if definition == null:
		return {}
	return definition.rule_overrides

static func record_system_history(state, engine, summary, detail, action_type, visual_targets = {}):
	var resolved_engine = engine
	if resolved_engine == null:
		resolved_engine = load("res://script/instance/rules/game_engine.gd")
	resolved_engine.record_history(state, -1, summary, detail, action_type, visual_targets)

static func discount_token_disabled(state):
	var overrides = map_rule_overrides(state)
	return bool(overrides.get("disable_discount_token", false))

static func clear_discount_token(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	state["discount_token"] = {
		active = false,
		plant_number = 0
	}

static func begin_phase_two(state, engine):
	if not is_recharged(state):
		return
	ManhattanRules.begin_phase_two(state, engine)
	if not state.has("discount_token") or typeof(state.get("discount_token")) != TYPE_DICTIONARY:
		state["discount_token"] = {
			active = false,
			plant_number = 0
		}
	if discount_token_disabled(state):
		clear_discount_token(state)
		return
	var lowest_plant = -1
	for market_plant in state.get("actual_market", []):
		var numeric_plant = int(market_plant)
		if numeric_plant > 0 and (lowest_plant < 0 or numeric_plant < lowest_plant):
			lowest_plant = numeric_plant
	if lowest_plant <= 0:
		clear_discount_token(state)
		return
	state["discount_token"] = {
		active = true,
		plant_number = lowest_plant
	}
	var message = "[Recharged] Discount token placed on Plant #" + str(lowest_plant) + " (min bid 1E)"
	record_system_history(
		state,
		engine,
		message,
		"Discount token lowers the minimum opening bid to 1 Elektro",
		"recharged_discount",
		{ plant_number = lowest_plant }
	)

static func is_discounted_plant(state, plant_number):
	if not is_recharged(state):
		return false
	if state == null or typeof(state) != TYPE_DICTIONARY or not state.has("discount_token"):
		return false
	var token = state.get("discount_token", {})
	if typeof(token) != TYPE_DICTIONARY or not bool(token.get("active", false)):
		return false
	return int(token.get("plant_number", 0)) == int(plant_number)

static func should_discard_lower_draw(state, drawn_plant):
	if not is_recharged(state):
		return false
	var numeric_plant = int(drawn_plant)
	if numeric_plant <= 0:
		return false
	if state == null or typeof(state) != TYPE_DICTIONARY or not state.has("discount_token"):
		return false
	var token = state.get("discount_token", {})
	if typeof(token) != TYPE_DICTIONARY or not bool(token.get("active", false)):
		return false
	var discounted_plant = int(token.get("plant_number", 0))
	return discounted_plant > 0 and numeric_plant < discounted_plant

static func handle_lower_discount_draw(state, drawn_plant, engine):
	var token = state.get("discount_token", {})
	var discounted_plant = int(token.get("plant_number", 0))
	clear_discount_token(state)
	var message = "[Recharged] Removed drawn Plant #" + str(int(drawn_plant)) + " (lower than discounted Plant #" + str(discounted_plant) + ") and cleared discount token"
	record_system_history(
		state,
		engine,
		message,
		"Drawn replacement lower than discounted Plant #" + str(discounted_plant),
		"recharged_discount",
		{ plant_number = int(drawn_plant) }
	)

static func finalize_discount_phase_two(state, engine):
	if not is_recharged(state):
		return false
	if state == null or typeof(state) != TYPE_DICTIONARY or not state.has("discount_token"):
		return false
	var token = state.get("discount_token", {})
	if typeof(token) != TYPE_DICTIONARY or not bool(token.get("active", false)):
		return false
	var discounted_plant = int(token.get("plant_number", 0))
	clear_discount_token(state)
	if discounted_plant <= 0:
		return false
	var actual_market = state.get("actual_market", [])
	if actual_market.has(discounted_plant):
		actual_market.erase(discounted_plant)
	var futures_market = state.get("futures_market", [])
	if futures_market.has(discounted_plant):
		futures_market.erase(discounted_plant)
	var message = "[Recharged] Removed unbought discounted Plant #" + str(discounted_plant) + " at end of Phase 2"
	record_system_history(
		state,
		engine,
		message,
		"Discounted plant went unbought during Phase 2",
		"recharged_discount",
		{ plant_number = discounted_plant }
	)
	var max_cities = 0
	if engine != null:
		max_cities = int(engine._max_connected_cities(state))
	var plant_market = load("res://script/instance/rules/plant_market.gd")
	plant_market.draw_replacement(state, max_cities, engine)
	return true

static func phase_out_plant_for_deck(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	var overrides = map_rule_overrides(state)
	var phase_out_plants = overrides.get("recharged_uranium_phase_out_plants", {})
	if typeof(phase_out_plants) != TYPE_DICTIONARY:
		return 0
	var deck_id = str(state.get("deck_id", "base_game"))
	if not phase_out_plants.has(deck_id):
		return 0
	return int(phase_out_plants.get(deck_id, 0))

static func phase_out_status_label(state):
	var definition = map_definition(state)
	var map_name = definition.display_name if definition != null else str(state.get("map_id", "Germany")).capitalize()
	return map_name + " Nuclear Phase-Out"

static func on_plant_acquired(state, plant_number, engine, trigger_phase_out = true):
	if not is_recharged(state):
		return
	var numeric_plant = int(plant_number)
	if is_discounted_plant(state, numeric_plant):
		clear_discount_token(state)
	if not bool(trigger_phase_out):
		return
	var target_plant = phase_out_plant_for_deck(state)
	if target_plant <= 0 or numeric_plant != target_plant:
		return
	if bool(state.get("uranium_restock_disabled", false)):
		return
	state["uranium_restock_disabled"] = true
	var definition = map_definition(state)
	var map_id = str(state.get("map_id", "germany"))
	var map_name = definition.display_name if definition != null else map_id.capitalize()
	var message = ""
	if map_id == "italy":
		message = "[" + map_name + " - Recharged] Nuclear Power Phase-Out triggered by Plant #" + str(target_plant) + ": Uranium will no longer be restocked"
	else:
		message = "[" + map_name + " - Recharged] Nuclear Phase-Out triggered by Plant #" + str(target_plant) + ": Uranium resupply halted"
	record_system_history(
		state,
		engine,
		message,
		"All further Uranium resupply is skipped for the rest of the game",
		"recharged_phase_out",
		{ plant_number = target_plant }
	)

static func coal_storage_active(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	var overrides = map_rule_overrides(state)
	if typeof(overrides) == TYPE_DICTIONARY and bool(overrides.get("coal_storage_enabled", false)):
		return true
	return is_recharged(state) and str(state.get("map_id", "")) == "united_states"

static func usa_coal_storage_active(state):
	return coal_storage_active(state)

static func coal_storage_map_name(state):
	var definition = map_definition(state)
	if definition != null and str(definition.display_name).strip_edges() != "":
		return str(definition.display_name).strip_edges()
	return str(state.get("map_id", "")).replace("_", " ").capitalize() if state != null and typeof(state) == TYPE_DICTIONARY else ""

static func coal_storage_space_title(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return "Coal Storage Space"
	if str(state.get("map_id", "")) == "united_states":
		return "USA Coal Storage Space"
	return coal_storage_map_name(state) + " Coal Storage Space"

static func coal_storage_display_label(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return "Coal Storage"
	if str(state.get("map_id", "")) == "united_states":
		return "USA Coal Storage"
	return coal_storage_map_name(state) + " Coal Storage"

static func coal_storage_purchase_message(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return "Bought Coal from Coal Storage Space for 8 Elektro"
	if str(state.get("map_id", "")) == "united_states":
		return "[USA - Recharged] Bought Coal from Coal Storage Space for 8E"
	return "[" + coal_storage_map_name(state) + "] Bought Coal from Coal Storage Space for 8 Elektro"

static func coal_storage_count(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return 0
	return int(state.get("usa_coal_storage", 0))

static func coal_market_low_depleted(resource_market):
	if typeof(resource_market) != TYPE_DICTIONARY:
		return false
	var bins = resource_market.get("coal", [])
	var has_low_bin = false
	for bin_entry in bins:
		var price_value = int(bin_entry.get("price", 0))
		if price_value >= 1 and price_value <= 8:
			has_low_bin = true
			if int(bin_entry.get("amount", 0)) > 0:
				return false
	return has_low_bin

static func can_buy_coal_from_storage(state, available_storage = -1, market_override = null):
	if not coal_storage_active(state):
		return false
	var storage_count = int(available_storage) if int(available_storage) >= 0 else int(state.get("usa_coal_storage", 0))
	if storage_count <= 0:
		return false
	var market = market_override if typeof(market_override) == TYPE_DICTIONARY else state.get("resource_market", {})
	return coal_market_low_depleted(market)

static func add_coal_to_storage(state, amount):
	if not coal_storage_active(state):
		return 0
	var added_amount = max(0, int(amount))
	state["usa_coal_storage"] = int(state.get("usa_coal_storage", 0)) + added_amount
	return added_amount

static func status_summary(state):
	if not is_recharged(state):
		return ""
	var parts = []
	var discount_token = state.get("discount_token", {})
	if typeof(discount_token) == TYPE_DICTIONARY and bool(discount_token.get("active", false)):
		parts.append("Discount Token: Plant #" + str(int(discount_token.get("plant_number", 0))) + " (1E)")
	else:
		parts.append("Discount Token: aside")
	if bool(state.get("uranium_restock_disabled", false)):
		parts.append(phase_out_status_label(state) + ": Uranium halted")
	if coal_storage_active(state):
		parts.append(coal_storage_display_label(state) + ": " + str(coal_storage_count(state)) + " coal (8E)")
	var trust_state = state.get("trust", {})
	if typeof(trust_state) == TYPE_DICTIONARY and trust_state.has("houses_total"):
		var trust_plants = trust_state.get("plants", [])
		parts.append("Against the Trust: 2nd in order, " + str(int(trust_state.get("supply_houses", 0))) + " houses, plants " + str(trust_plants))
	if ManhattanRules.three_stage_deck_for_state(state):
		parts.append("Manhattan Deck: Stage " + str(ManhattanRules.deck_stage_number(state)) + " (depletions " + str(int(state.get("deck_depletion_count", 0))) + ", discard " + str(ManhattanRules.deck_discard_count(state)) + ")")
	var blocked_cities = state.get("blocked_cities", {})
	if typeof(blocked_cities) == TYPE_DICTIONARY and not blocked_cities.is_empty():
		parts.append("Manhattan Blocked Spaces: " + str(blocked_cities.size()))
	return " | ".join(parts)
