extends RefCounted

const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")

const STANDARD_PRICES = [1, 2, 3, 4, 5, 6, 7, 8]
const CO2_TAX_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
const URANIUM_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16]
const NINE_SPACE_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 9]
const NINE_SPACE_CAPACITIES = {
	coal = [4, 4, 4, 2, 2, 2, 2, 2, 2],
	oil = [2, 2, 2, 2, 2, 2, 2, 2, 4],
	garbage = [3, 3, 3, 3, 3, 3, 3, 3, 0],
	uranium = [1, 1, 1, 1, 1, 1, 2, 2, 2]
}
const DEFAULT_MAX_SUPPLY = {
	coal = 24,
	oil = 24,
	garbage = 24,
	uranium = 12
}

static func uses_nine_space_track(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	return str(rule_overrides.get("resource_track_mode", "")).strip_edges().to_lower() == "nine_space"

static func resource_min_price_for(rule_overrides, resource_type):
	var normalized_resource = str(resource_type).strip_edges().to_lower()
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return 1
	var configured_min_prices = rule_overrides.get("resource_min_price", {})
	if typeof(configured_min_prices) != TYPE_DICTIONARY:
		return 1
	return max(1, int(configured_min_prices.get(normalized_resource, 1)))

static func unlimited_space_one_enabled(rule_overrides, resource_type):
	var normalized_resource = str(resource_type).strip_edges().to_lower()
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return false
	var configured_resources = rule_overrides.get("unlimited_space_one_resources", [])
	if typeof(configured_resources) != TYPE_ARRAY:
		return false
	for raw_resource in configured_resources:
		if str(raw_resource).strip_edges().to_lower() == normalized_resource:
			return true
	return false

static func is_unlimited_space_bin(rule_overrides, resource_type, price):
	return int(price) == 1 and unlimited_space_one_enabled(rule_overrides, resource_type)

static func uses_nine_space_track_for_map(map_definition):
	if map_definition == null:
		return false
	return uses_nine_space_track(map_definition.rule_overrides)

static func nine_space_capacities_for(resource_type):
	var normalized_resource = str(resource_type).strip_edges().to_lower()
	if not NINE_SPACE_CAPACITIES.has(normalized_resource):
		return []
	return NINE_SPACE_CAPACITIES[normalized_resource].duplicate()

static func nine_space_capacity_for(resource_type, price):
	var capacities = nine_space_capacities_for(resource_type)
	var price_value = int(price)
	if price_value < 1 or price_value > capacities.size():
		return 0
	return int(capacities[price_value - 1])

static func max_price_space_for(resource_type, rule_overrides = {}):
	var normalized_resource = str(resource_type).strip_edges().to_lower()
	if uses_nine_space_track(rule_overrides):
		if normalized_resource == "garbage":
			return 8
		return 9
	if normalized_resource == "uranium":
		return 16
	return 8

static func default_max_supply(resource_type):
	return int(DEFAULT_MAX_SUPPLY.get(str(resource_type).strip_edges().to_lower(), 24))

static func max_supply_for(rule_overrides, resource_type):
	var normalized_resource = str(resource_type).strip_edges().to_lower()
	var fallback_supply = default_max_supply(normalized_resource)
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return fallback_supply
	var configured_limits = rule_overrides.get("resource_pool_limits", {})
	if typeof(configured_limits) != TYPE_DICTIONARY:
		return fallback_supply
	if configured_limits.has(normalized_resource):
		return max(0, int(configured_limits.get(normalized_resource, fallback_supply)))
	return fallback_supply

static func create_market(start_resources, rule_overrides = {}):
	var coal_start = int(start_resources[0]) if start_resources.size() > 0 else 1
	var oil_start = int(start_resources[1]) if start_resources.size() > 1 else 3
	var garbage_start = int(start_resources[2]) if start_resources.size() > 2 else 7
	var uranium_start = int(start_resources[3]) if start_resources.size() > 3 else 14
	if uses_nine_space_track(rule_overrides):
		return {
			coal = _build_nine_space_bins("coal", coal_start, max_supply_for(rule_overrides, "coal")),
			oil = _build_nine_space_bins("oil", oil_start, max_supply_for(rule_overrides, "oil")),
			garbage = _build_nine_space_bins("garbage", garbage_start, max_supply_for(rule_overrides, "garbage")),
			uranium = _build_nine_space_bins("uranium", uranium_start, max_supply_for(rule_overrides, "uranium"))
		}
	if AustraliaRules.step_three_co2_tax_enabled_for_overrides(rule_overrides):
		return {
			coal = _build_co2_bins(CO2_TAX_PRICES, 3, coal_start, max_supply_for(rule_overrides, "coal")),
			oil = _build_co2_bins(CO2_TAX_PRICES, 3, oil_start, max_supply_for(rule_overrides, "oil")),
			garbage = _build_co2_bins(CO2_TAX_PRICES, 3, garbage_start, max_supply_for(rule_overrides, "garbage")),
			uranium = _build_inactive_bins(URANIUM_PRICES, 1)
		}
	return {
		coal = _build_bins(STANDARD_PRICES, 3, coal_start, max_supply_for(rule_overrides, "coal"), resource_min_price_for(rule_overrides, "coal")),
		oil = _build_bins(STANDARD_PRICES, 3, oil_start, max_supply_for(rule_overrides, "oil"), resource_min_price_for(rule_overrides, "oil")),
		garbage = _build_bins(STANDARD_PRICES, 3, garbage_start, max_supply_for(rule_overrides, "garbage"), resource_min_price_for(rule_overrides, "garbage")),
		uranium = _build_bins(URANIUM_PRICES, 1, uranium_start, max_supply_for(rule_overrides, "uranium"), resource_min_price_for(rule_overrides, "uranium"))
	}

static func create_dual_markets(start_resources, rule_overrides = {}):
	var coal_start = int(start_resources[0]) if start_resources.size() > 0 else 1
	var oil_start = int(start_resources[1]) if start_resources.size() > 1 else 3
	var garbage_start = int(start_resources[2]) if start_resources.size() > 2 else 7
	var uranium_start = int(start_resources[3]) if start_resources.size() > 3 else 14
	var coal_supply = max_supply_for(rule_overrides, "coal")
	var oil_supply = max_supply_for(rule_overrides, "oil")
	var garbage_supply = max_supply_for(rule_overrides, "garbage")
	var uranium_supply = max_supply_for(rule_overrides, "uranium")
	return {
		north = {
			coal = _build_dual_bins(STANDARD_PRICES, 1, coal_start, coal_supply),
			oil = _build_dual_bins(STANDARD_PRICES, 1, oil_start, oil_supply),
			garbage = _build_dual_bins(STANDARD_PRICES, 1, garbage_start, garbage_supply),
			uranium = []
		},
		south = {
			coal = _build_dual_bins(STANDARD_PRICES, 1, coal_start, coal_supply),
			oil = _build_dual_bins(STANDARD_PRICES, 1, oil_start, oil_supply),
			garbage = _build_dual_bins(STANDARD_PRICES, 1, garbage_start, garbage_supply),
			uranium = _build_dual_bins(URANIUM_PRICES, 1, uranium_start, uranium_supply)
		}
	}

static func _build_bins(prices, capacity, minimum_fill_price, max_supply = -1, minimum_allowed_price = 1):
	var bins = []
	var remaining_supply = int(max_supply)
	for price in prices:
		var bin_capacity = int(capacity) if int(price) >= int(minimum_allowed_price) else 0
		var eligible_bin = bin_capacity > 0 and int(minimum_fill_price) > 0 and price >= int(minimum_fill_price)
		var initial_amount = bin_capacity if eligible_bin else 0
		if remaining_supply >= 0:
			if not eligible_bin or remaining_supply <= 0:
				initial_amount = 0
			else:
				initial_amount = min(bin_capacity, remaining_supply)
				remaining_supply -= initial_amount
		bins.append({
			price = price,
			capacity = bin_capacity,
			amount = initial_amount
		})
	return bins

static func _build_nine_space_bins(resource_type, minimum_fill_price, max_supply = -1):
	var bins = []
	var capacities = nine_space_capacities_for(resource_type)
	var remaining_supply = int(max_supply)
	for space_index in range(NINE_SPACE_PRICES.size()):
		var price = int(NINE_SPACE_PRICES[space_index])
		var capacity = int(capacities[space_index]) if space_index < capacities.size() else 0
		var amount = 0
		if int(minimum_fill_price) > 0 and price >= int(minimum_fill_price) and capacity > 0:
			amount = capacity
			if remaining_supply >= 0:
				amount = min(capacity, remaining_supply)
				remaining_supply -= amount
		bins.append({
			price = price,
			capacity = capacity,
			amount = amount
		})
	return bins

static func _build_co2_bins(prices, capacity, minimum_fill_price, max_supply = -1):
	var bins = []
	var remaining_supply = int(max_supply)
	for price in prices:
		var active_bin = int(price) <= 8
		var eligible_bin = active_bin and int(minimum_fill_price) > 0 and int(price) >= int(minimum_fill_price)
		var initial_amount = 0
		if eligible_bin:
			if remaining_supply < 0:
				initial_amount = int(capacity)
			elif remaining_supply > 0:
				initial_amount = min(int(capacity), remaining_supply)
				remaining_supply -= initial_amount
		bins.append({
			price = price,
			capacity = capacity,
			amount = initial_amount,
			active = active_bin
		})
	return bins

static func _build_inactive_bins(prices, capacity):
	var bins = []
	for price in prices:
		bins.append({
			price = price,
			capacity = capacity,
			amount = 0,
			active = false
		})
	return bins

static func _build_dual_bins(prices, capacity, minimum_fill_price, max_supply = -1):
	var bins = []
	var remaining_supply = int(max_supply)
	for price in prices:
		var eligible_bin = int(minimum_fill_price) > 0 and price >= int(minimum_fill_price)
		var initial_amount = 0
		if eligible_bin:
			if remaining_supply < 0:
				initial_amount = int(capacity)
			elif remaining_supply > 0:
				initial_amount = min(int(capacity), remaining_supply)
				remaining_supply -= initial_amount
		bins.append({
			price = price,
			capacity = capacity,
			amount = initial_amount
		})
	return bins

static func next_unit_price(market, resource_type, max_price = -1):
	var bins = market.get(resource_type, [])
	for bin_entry in bins:
		if bin_entry.has("active") and not bool(bin_entry.get("active", true)):
			continue
		if int(bin_entry.amount) > 0:
			var price = int(bin_entry.price)
			if int(max_price) >= 0 and price > int(max_price):
				return -1
			return price
	return -1

static func total_stock(market, resource_type):
	var total = 0
	for bin_entry in market.get(resource_type, []):
		total += int(bin_entry.amount)
	return total

static func buy_one(market, resource_type, max_price = -1):
	var bins = market.get(resource_type, [])
	for bin_entry in bins:
		if bin_entry.has("active") and not bool(bin_entry.get("active", true)):
			continue
		if int(bin_entry.amount) > 0:
			var price = int(bin_entry.price)
			if int(max_price) >= 0 and price > int(max_price):
				return -1
			bin_entry.amount = int(bin_entry.amount) - 1
			return price
	return -1

static func matching_city_discounts(state, player, resource_type):
	var discounts = []
	if typeof(state) != TYPE_DICTIONARY or typeof(player) != TYPE_DICTIONARY:
		return discounts
	if VW == null or VW.Database == null:
		return discounts
	var map_definition = VW.Database.get_map(str(state.get("map_id", "")))
	if map_definition == null:
		return discounts
	var overrides = map_definition.rule_overrides
	if typeof(overrides) != TYPE_DICTIONARY:
		return discounts
	var configured_discounts = overrides.get("city_resource_discounts", {})
	if typeof(configured_discounts) != TYPE_DICTIONARY:
		return discounts
	var built_cities = player.get("built_cities", [])
	if typeof(built_cities) != TYPE_ARRAY:
		return discounts
	var built_lookup = {}
	for raw_city_id in built_cities:
		built_lookup[str(raw_city_id).strip_edges().to_lower()] = true
	var normalized_resource = str(resource_type).strip_edges().to_lower()
	for raw_city_key in configured_discounts.keys():
		var city_key = str(raw_city_key).strip_edges().to_lower()
		if city_key == "" or not built_lookup.has(city_key):
			continue
		var discount_entry = configured_discounts[raw_city_key]
		if typeof(discount_entry) != TYPE_DICTIONARY:
			continue
		var entry_resource = str(discount_entry.get("resource", "")).strip_edges().to_lower()
		if entry_resource != "" and entry_resource != normalized_resource:
			continue
		var discount_amount = int(discount_entry.get("discount", 0))
		if discount_amount <= 0:
			continue
		var minimum_price = int(discount_entry.get("min_price", 1))
		var discount_label = str(discount_entry.get("label", "")).strip_edges()
		if discount_label == "":
			discount_label = city_key.capitalize() + " discount"
		discounts.append({
			city_id = city_key,
			resource = normalized_resource,
			discount = discount_amount,
			min_price = minimum_price,
			label = discount_label
		})
	return discounts

static func apply_city_discounts(state, player, resource_type, base_price):
	var original_price = int(base_price)
	var applications = []
	if original_price < 0:
		return { price = original_price, applications = applications }
	var discounted_price = original_price
	for discount_entry in matching_city_discounts(state, player, resource_type):
		var next_price = max(int(discount_entry.min_price), discounted_price - int(discount_entry.discount))
		applications.append({
			city_id = str(discount_entry.city_id),
			resource = str(discount_entry.resource),
			discount = int(discount_entry.discount),
			min_price = int(discount_entry.min_price),
			label = str(discount_entry.label),
			saved = discounted_price - next_price
		})
		discounted_price = next_price
	return { price = discounted_price, applications = applications }

static func effective_unit_price(state, player, resource_type, base_price):
	return int(apply_city_discounts(state, player, resource_type, base_price).price)

static func restock(market, resource_type, refill_amount, held_by_players, max_supply = -1, other_markets_stock = 0, rule_overrides = {}):
	var resolved_max_supply = -1
	if typeof(max_supply) == TYPE_DICTIONARY:
		resolved_max_supply = max_supply_for(max_supply, resource_type)
	else:
		resolved_max_supply = int(max_supply)
	if resolved_max_supply < 0:
		resolved_max_supply = default_max_supply(resource_type)
	var current_market_stock = total_stock(market, resource_type)
	var available_supply = max(0, resolved_max_supply - current_market_stock - int(held_by_players) - int(other_markets_stock))
	var to_add = min(int(refill_amount), available_supply)
	var bins = market.get(resource_type, [])
	var index = bins.size() - 1
	while index >= 0 and to_add > 0:
		var bin_entry = bins[index]
		index -= 1
		if bin_entry.has("active") and not bool(bin_entry.get("active", true)):
			continue
		var bin_capacity = int(bin_entry.capacity)
		if is_unlimited_space_bin(rule_overrides, resource_type, int(bin_entry.get("price", 0))):
			bin_capacity = max(bin_capacity, int(bin_entry.amount) + to_add)
		var space = bin_capacity - int(bin_entry.amount)
		if space > 0:
			var added = min(space, to_add)
			bin_entry.amount = int(bin_entry.amount) + added
			to_add -= added

static func plant_storage_capacity(plant_definition, state = null):
	if plant_definition == null or bool(plant_definition.is_ecological):
		return 0
	if state != null and AustraliaRules.is_uranium_mine(state, int(plant_definition.number)):
		return 0
	return int(plant_definition.fuel_cost) * 2

static func plant_accepts_resource(plant_definition, resource_type):
	if plant_definition == null or bool(plant_definition.is_ecological):
		return false
	var target_resource = str(resource_type)
	if target_resource == "":
		return false
	if target_resource in plant_definition.accepted_fuels:
		return true
	return str(plant_definition.fuel_type) == target_resource

static func sync_stored_resources_from_plants(player):
	var totals = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	var plant_resources = player.get("plant_resources", {})
	if typeof(plant_resources) == TYPE_DICTIONARY:
		for plant_key in plant_resources.keys():
			var tokens = plant_resources.get(plant_key, [])
			if typeof(tokens) != TYPE_ARRAY:
				continue
			for token in tokens:
				var resource_name = str(token)
				if totals.has(resource_name):
					totals[resource_name] = int(totals[resource_name]) + 1
	player["stored_resources"] = totals
	return totals

static func _resolve_plant_definition(deck_id, plant_number, state = null):
	if state != null:
		return VW.Database.get_plant_for_state(state, plant_number)
	return VW.Database.get_plant(deck_id, plant_number)

static func ensure_plant_resources(player, deck_id, state = null):
	var plant_resources = player.get("plant_resources", null)
	if typeof(plant_resources) != TYPE_DICTIONARY:
		plant_resources = {}
		player["plant_resources"] = plant_resources
	var owned_keys = {}
	var owned_plants = player.get("plants", [])
	for plant_number in owned_plants:
		var plant_key = str(int(plant_number))
		owned_keys[plant_key] = true
		if not plant_resources.has(plant_key) or typeof(plant_resources.get(plant_key)) != TYPE_ARRAY:
			plant_resources[plant_key] = []
	for existing_key in plant_resources.keys().duplicate():
		if not owned_keys.has(str(existing_key)):
			plant_resources.erase(existing_key)
	var has_any_plant_tokens = false
	for owned_key in owned_keys.keys():
		if not plant_resources[owned_key].is_empty():
			has_any_plant_tokens = true
			break
	if not has_any_plant_tokens:
		var stored = player.get("stored_resources", {})
		if typeof(stored) == TYPE_DICTIONARY:
			var has_legacy_tokens = false
			for resource_name in ["coal", "oil", "garbage", "uranium"]:
				if int(stored.get(resource_name, 0)) > 0:
					has_legacy_tokens = true
					break
			if has_legacy_tokens:
				_migrate_legacy_stored_resources(player, deck_id, stored, state)
	return plant_resources

static func _migrate_legacy_stored_resources(player, deck_id, stored, state = null):
	var plant_resources = player.get("plant_resources", {})
	var pure_candidates = []
	var hybrid_candidates = []
	for plant_number in player.get("plants", []):
		var plant = _resolve_plant_definition(deck_id, int(plant_number), state)
		if plant == null or bool(plant.is_ecological):
			continue
		if state != null and AustraliaRules.is_uranium_mine(state, int(plant_number)):
			continue
		if bool(plant.is_hybrid):
			hybrid_candidates.append(plant)
		else:
			pure_candidates.append(plant)
	for resource_name in ["uranium", "coal", "garbage", "oil"]:
		var remaining = int(stored.get(resource_name, 0))
		for candidate in pure_candidates:
			if remaining <= 0:
				break
			if not plant_accepts_resource(candidate, resource_name):
				continue
			var plant_key = str(int(candidate.number))
			var tokens = plant_resources[plant_key]
			var capacity = plant_storage_capacity(candidate, state)
			while remaining > 0 and tokens.size() < capacity:
				tokens.append(resource_name)
				remaining -= 1
		for candidate in hybrid_candidates:
			if remaining <= 0:
				break
			if not plant_accepts_resource(candidate, resource_name):
				continue
			var plant_key = str(int(candidate.number))
			var tokens = plant_resources[plant_key]
			var capacity = plant_storage_capacity(candidate, state)
			while remaining > 0 and tokens.size() < capacity:
				tokens.append(resource_name)
				remaining -= 1
	sync_stored_resources_from_plants(player)

static func can_store_resource_on_plant(player, deck_id, plant_number, resource_type, add_amount = 1, state = null):
	var target_number = int(plant_number)
	var owns_plant = false
	for owned_number in player.get("plants", []):
		if int(owned_number) == target_number:
			owns_plant = true
			break
	if not owns_plant:
		return false
	if state != null and AustraliaRules.is_uranium_mine(state, target_number):
		return false
	var plant = _resolve_plant_definition(deck_id, target_number, state)
	if not plant_accepts_resource(plant, resource_type):
		return false
	var plant_resources = ensure_plant_resources(player, deck_id, state)
	var tokens = plant_resources.get(str(target_number), [])
	return tokens.size() + int(add_amount) <= plant_storage_capacity(plant, state)

static func _compare_plant_efficiency(first_plant, second_plant):
	var first_cities = int(first_plant.cities_powered)
	var second_cities = int(second_plant.cities_powered)
	var first_cost = int(first_plant.fuel_cost)
	var second_cost = int(second_plant.fuel_cost)
	if first_cities > 0 and second_cities > 0:
		var first_cross = first_cost * second_cities
		var second_cross = second_cost * first_cities
		if first_cross != second_cross:
			return first_cross < second_cross
	elif first_cities != second_cities:
		return first_cities > second_cities
	if first_cities != second_cities:
		return first_cities > second_cities
	return int(first_plant.number) > int(second_plant.number)

static func sort_plants_by_efficiency(plant_numbers, deck_id, state = null):
	var definitions = []
	for plant_number in plant_numbers:
		var plant_definition = _resolve_plant_definition(deck_id, int(plant_number), state)
		if plant_definition != null:
			definitions.append(plant_definition)
	definitions.sort_custom(_compare_plant_efficiency)
	var sorted_numbers = []
	for plant_definition in definitions:
		sorted_numbers.append(int(plant_definition.number))
	return sorted_numbers

static func find_valid_plants_for_resource(player, deck_id, resource_type, state = null):
	ensure_plant_resources(player, deck_id, state)
	var valid_plants = []
	for owned_number in player.get("plants", []):
		var plant_number = int(owned_number)
		if can_store_resource_on_plant(player, deck_id, plant_number, resource_type, 1, state):
			valid_plants.append(plant_number)
	return sort_plants_by_efficiency(valid_plants, deck_id, state)

static func add_resource_to_plant(player, deck_id, plant_number, resource_type, state = null):
	var plant_resources = ensure_plant_resources(player, deck_id, state)
	var target_number = int(plant_number)
	if target_number <= 0:
		var valid_plants = find_valid_plants_for_resource(player, deck_id, resource_type, state)
		if valid_plants.is_empty():
			return false
		target_number = int(valid_plants[0])
	if not can_store_resource_on_plant(player, deck_id, target_number, resource_type, 1, state):
		return false
	var plant_key = str(target_number)
	plant_resources[plant_key].append(str(resource_type))
	sync_stored_resources_from_plants(player)
	return true

static func can_store_resource(player, deck_id, resource_type, add_amount = 1, state = null):
	var plant_resources = ensure_plant_resources(player, deck_id, state)
	var free_capacity = 0
	for owned_number in player.get("plants", []):
		var plant_number = int(owned_number)
		if state != null and AustraliaRules.is_uranium_mine(state, plant_number):
			continue
		var plant = _resolve_plant_definition(deck_id, plant_number, state)
		if not plant_accepts_resource(plant, resource_type):
			continue
		var tokens = plant_resources.get(str(plant_number), [])
		free_capacity += max(0, plant_storage_capacity(plant, state) - tokens.size())
	return free_capacity >= int(add_amount)

static func clamp_stored_resources(player, deck_id, state = null):
	var plant_resources = ensure_plant_resources(player, deck_id, state)
	for owned_number in player.get("plants", []):
		var plant_number = int(owned_number)
		var plant_key = str(plant_number)
		if state != null and AustraliaRules.is_uranium_mine(state, plant_number):
			plant_resources[plant_key] = []
			continue
		var plant = _resolve_plant_definition(deck_id, plant_number, state)
		var capacity = plant_storage_capacity(plant, state)
		var filtered = []
		for token in plant_resources.get(plant_key, []):
			var resource_name = str(token)
			if plant_accepts_resource(plant, resource_name) and filtered.size() < capacity:
				filtered.append(resource_name)
		plant_resources[plant_key] = filtered
	sync_stored_resources_from_plants(player)

static func shift_resources_from_discarded_plant(player, deck_id, discarded_resources, state = null):
	ensure_plant_resources(player, deck_id, state)
	var shifted = {}
	var discarded = {}
	for token in discarded_resources:
		var resource_name = str(token)
		if resource_name == "":
			continue
		if add_resource_to_plant(player, deck_id, 0, resource_name, state):
			shifted[resource_name] = int(shifted.get(resource_name, 0)) + 1
		else:
			discarded[resource_name] = int(discarded.get(resource_name, 0)) + 1
	sync_stored_resources_from_plants(player)
	return {
		shifted = shifted,
		discarded = discarded
	}
