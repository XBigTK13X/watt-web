extends RefCounted

const STANDARD_PRICES = [1, 2, 3, 4, 5, 6, 7, 8]
const URANIUM_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16]

static func create_market(start_resources):
	var coal_start = int(start_resources[0]) if start_resources.size() > 0 else 1
	var oil_start = int(start_resources[1]) if start_resources.size() > 1 else 3
	var garbage_start = int(start_resources[2]) if start_resources.size() > 2 else 7
	var uranium_start = int(start_resources[3]) if start_resources.size() > 3 else 14
	return {
		coal = _build_bins(STANDARD_PRICES, 3, coal_start),
		oil = _build_bins(STANDARD_PRICES, 3, oil_start),
		garbage = _build_bins(STANDARD_PRICES, 3, garbage_start),
		uranium = _build_bins(URANIUM_PRICES, 1, uranium_start)
	}

static func _build_bins(prices, capacity, minimum_fill_price):
	var bins = []
	for price in prices:
		bins.append({
			price = price,
			capacity = capacity,
			amount = capacity if price >= minimum_fill_price else 0
		})
	return bins

static func next_unit_price(market, resource_type):
	var bins = market.get(resource_type, [])
	for bin_entry in bins:
		if int(bin_entry.amount) > 0:
			return int(bin_entry.price)
	return -1

static func total_stock(market, resource_type):
	var total = 0
	for bin_entry in market.get(resource_type, []):
		total += int(bin_entry.amount)
	return total

static func buy_one(market, resource_type):
	var bins = market.get(resource_type, [])
	for bin_entry in bins:
		if int(bin_entry.amount) > 0:
			bin_entry.amount = int(bin_entry.amount) - 1
			return int(bin_entry.price)
	return -1

static func restock(market, resource_type, refill_amount, held_by_players):
	var max_supply = 12 if resource_type == "uranium" else 24
	var current_market_stock = total_stock(market, resource_type)
	var available_supply = max(0, max_supply - current_market_stock - int(held_by_players))
	var to_add = min(int(refill_amount), available_supply)
	var bins = market.get(resource_type, [])
	var index = bins.size() - 1
	while index >= 0 and to_add > 0:
		var bin_entry = bins[index]
		var space = int(bin_entry.capacity) - int(bin_entry.amount)
		if space > 0:
			var added = min(space, to_add)
			bin_entry.amount = int(bin_entry.amount) + added
			to_add -= added
		index -= 1

static func plant_storage_capacity(plant_definition):
	if plant_definition == null or bool(plant_definition.is_ecological):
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

static func ensure_plant_resources(player, deck_id):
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
				_migrate_legacy_stored_resources(player, deck_id, stored)
	return plant_resources

static func _migrate_legacy_stored_resources(player, deck_id, stored):
	var plant_resources = player.get("plant_resources", {})
	var pure_candidates = []
	var hybrid_candidates = []
	for plant_number in player.get("plants", []):
		var plant = VW.Database.get_plant(deck_id, int(plant_number))
		if plant == null or bool(plant.is_ecological):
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
			var capacity = plant_storage_capacity(candidate)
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
			var capacity = plant_storage_capacity(candidate)
			while remaining > 0 and tokens.size() < capacity:
				tokens.append(resource_name)
				remaining -= 1
	sync_stored_resources_from_plants(player)

static func can_store_resource_on_plant(player, deck_id, plant_number, resource_type, add_amount = 1):
	var target_number = int(plant_number)
	var owns_plant = false
	for owned_number in player.get("plants", []):
		if int(owned_number) == target_number:
			owns_plant = true
			break
	if not owns_plant:
		return false
	var plant = VW.Database.get_plant(deck_id, target_number)
	if not plant_accepts_resource(plant, resource_type):
		return false
	var plant_resources = ensure_plant_resources(player, deck_id)
	var tokens = plant_resources.get(str(target_number), [])
	return tokens.size() + int(add_amount) <= plant_storage_capacity(plant)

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

static func sort_plants_by_efficiency(plant_numbers, deck_id):
	var definitions = []
	for plant_number in plant_numbers:
		var plant_definition = VW.Database.get_plant(deck_id, int(plant_number))
		if plant_definition != null:
			definitions.append(plant_definition)
	definitions.sort_custom(_compare_plant_efficiency)
	var sorted_numbers = []
	for plant_definition in definitions:
		sorted_numbers.append(int(plant_definition.number))
	return sorted_numbers

static func find_valid_plants_for_resource(player, deck_id, resource_type):
	ensure_plant_resources(player, deck_id)
	var valid_plants = []
	for owned_number in player.get("plants", []):
		var plant_number = int(owned_number)
		if can_store_resource_on_plant(player, deck_id, plant_number, resource_type, 1):
			valid_plants.append(plant_number)
	return sort_plants_by_efficiency(valid_plants, deck_id)

static func add_resource_to_plant(player, deck_id, plant_number, resource_type):
	var plant_resources = ensure_plant_resources(player, deck_id)
	var target_number = int(plant_number)
	if target_number <= 0:
		var valid_plants = find_valid_plants_for_resource(player, deck_id, resource_type)
		if valid_plants.is_empty():
			return false
		target_number = int(valid_plants[0])
	if not can_store_resource_on_plant(player, deck_id, target_number, resource_type, 1):
		return false
	var plant_key = str(target_number)
	plant_resources[plant_key].append(str(resource_type))
	sync_stored_resources_from_plants(player)
	return true

static func can_store_resource(player, deck_id, resource_type, add_amount = 1):
	var plant_resources = ensure_plant_resources(player, deck_id)
	var free_capacity = 0
	for owned_number in player.get("plants", []):
		var plant_number = int(owned_number)
		var plant = VW.Database.get_plant(deck_id, plant_number)
		if not plant_accepts_resource(plant, resource_type):
			continue
		var tokens = plant_resources.get(str(plant_number), [])
		free_capacity += max(0, plant_storage_capacity(plant) - tokens.size())
	return free_capacity >= int(add_amount)

static func clamp_stored_resources(player, deck_id):
	var plant_resources = ensure_plant_resources(player, deck_id)
	for owned_number in player.get("plants", []):
		var plant_number = int(owned_number)
		var plant_key = str(plant_number)
		var plant = VW.Database.get_plant(deck_id, plant_number)
		var capacity = plant_storage_capacity(plant)
		var filtered = []
		for token in plant_resources.get(plant_key, []):
			var resource_name = str(token)
			if plant_accepts_resource(plant, resource_name) and filtered.size() < capacity:
				filtered.append(resource_name)
		plant_resources[plant_key] = filtered
	sync_stored_resources_from_plants(player)

static func shift_resources_from_discarded_plant(player, deck_id, discarded_resources):
	ensure_plant_resources(player, deck_id)
	var shifted = {}
	var discarded = {}
	for token in discarded_resources:
		var resource_name = str(token)
		if resource_name == "":
			continue
		if add_resource_to_plant(player, deck_id, 0, resource_name):
			shifted[resource_name] = int(shifted.get(resource_name, 0)) + 1
		else:
			discarded[resource_name] = int(discarded.get(resource_name, 0)) + 1
	sync_stored_resources_from_plants(player)
	return {
		shifted = shifted,
		discarded = discarded
	}
