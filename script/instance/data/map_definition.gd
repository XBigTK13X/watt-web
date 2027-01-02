extends RefCounted

const OPPOSITE_DIRECTIONS = {
	"n": "s",
	"s": "n",
	"e": "w",
	"w": "e",
	"ne": "sw",
	"sw": "ne",
	"nw": "se",
	"se": "nw"
}

const DEFAULT_EDITIONS = ["original", "recharged"]

var id = ""
var display_name = ""
var star_rating = 1
var editions = ["original", "recharged"]
var rules_summary = ""
var rules_notes_by_edition = {}
var enabled = true
var is_dev = false
var start_resources = []
var start_resources_by_edition = {}
var player_count_info = {}
var regions = {}
var region_connections = []
var cities = {}
var connections = []
var adjacency = {}
var automa_start_cities = {}
var rule_overrides = {}

static func _normalize_int_array(raw_values, fallback = []):
	var normalized = []
	if raw_values is Array:
		for raw_value in raw_values:
			normalized.append(int(raw_value))
		return normalized
	if fallback is Array:
		for fallback_value in fallback:
			normalized.append(int(fallback_value))
	return normalized

static func _normalize_refill_value(raw_refill):
	if raw_refill is Dictionary:
		var normalized_markets = {}
		for raw_market_key in raw_refill.keys():
			normalized_markets[str(raw_market_key).strip_edges().to_lower()] = _normalize_refill_steps(raw_refill[raw_market_key])
		return normalized_markets
	return _normalize_refill_steps(raw_refill)

static func _normalize_refill_steps(raw_steps):
	var normalized_steps = []
	if raw_steps is Array:
		for raw_step_rates in raw_steps:
			if raw_step_rates is Array:
				normalized_steps.append(_normalize_int_array(raw_step_rates))
	return normalized_steps

static func from_dictionary(payload):
	var definition = new()
	definition.id = str(payload.get("id", ""))
	definition.display_name = str(payload.get("display_name", definition.id))
	definition.star_rating = clampi(int(payload.get("star_rating", 1)), 1, 5)
	var parsed_editions = []
	var raw_editions = payload.get("editions", DEFAULT_EDITIONS)
	if raw_editions is Array:
		for raw_edition in raw_editions:
			var edition_id = str(raw_edition).strip_edges().to_lower()
			if edition_id != "" and not parsed_editions.has(edition_id):
				parsed_editions.append(edition_id)
	if parsed_editions.is_empty():
		for default_edition in DEFAULT_EDITIONS:
			parsed_editions.append(str(default_edition))
	definition.editions = parsed_editions
	definition.rules_summary = str(payload.get("rules_summary", "")).strip_edges()
	var raw_rules_notes = payload.get("rules_notes_by_edition", {})
	if raw_rules_notes is Dictionary:
		for raw_key in raw_rules_notes.keys():
			var note_key = str(raw_key).strip_edges().to_lower()
			var note_text = str(raw_rules_notes[raw_key]).strip_edges()
			if note_key != "" and note_text != "":
				definition.rules_notes_by_edition[note_key] = note_text
	definition.enabled = bool(payload.get("enabled", true))
	definition.is_dev = bool(payload.get("is_dev", false))
	definition.start_resources = _normalize_int_array(payload.get("start_resources", [1, 3, 7, 14]))
	var raw_start_resources_by_edition = payload.get("start_resources_by_edition", {})
	if raw_start_resources_by_edition is Dictionary:
		for raw_edition_key in raw_start_resources_by_edition.keys():
			var edition_key = str(raw_edition_key).strip_edges().to_lower()
			var edition_resources = raw_start_resources_by_edition[raw_edition_key]
			if edition_key != "" and edition_resources is Array:
				definition.start_resources_by_edition[edition_key] = _normalize_int_array(edition_resources)
	definition.player_count_info = payload.get("player_count_info", {}).duplicate(true)
	for seat_key in definition.player_count_info.keys():
		var seat_info = definition.player_count_info[seat_key]
		if typeof(seat_info) != TYPE_DICTIONARY:
			continue
		for refill_key in ["refill", "refill_by_market"]:
			if not seat_info.has(refill_key):
				continue
			seat_info[refill_key] = _normalize_refill_value(seat_info.get(refill_key, []))
	definition.regions = payload.get("regions", {}).duplicate(true)
	definition.region_connections = payload.get("region_connections", []).duplicate(true)
	definition.automa_start_cities = payload.get("automa_start_cities", {}).duplicate(true)
	definition.rule_overrides = payload.get("rule_overrides", {}).duplicate(true)
	for integer_array_key in ["remove_plants", "initial_market_plants", "top_cards", "step_two_reserve_plants"]:
		if definition.rule_overrides.has(integer_array_key) and definition.rule_overrides[integer_array_key] is Array:
			definition.rule_overrides[integer_array_key] = _normalize_int_array(definition.rule_overrides[integer_array_key])
	var remove_plants_by_edition = definition.rule_overrides.get("remove_plants_by_edition", {})
	if remove_plants_by_edition is Dictionary:
		for edition_key in remove_plants_by_edition.keys():
			if remove_plants_by_edition[edition_key] is Array:
				remove_plants_by_edition[edition_key] = _normalize_int_array(remove_plants_by_edition[edition_key])
	var remove_plants_by_player_count = definition.rule_overrides.get("remove_plants_by_player_count", {})
	if remove_plants_by_player_count is Dictionary:
		for player_count_key in remove_plants_by_player_count.keys():
			if remove_plants_by_player_count[player_count_key] is Array:
				remove_plants_by_player_count[player_count_key] = _normalize_int_array(remove_plants_by_player_count[player_count_key])
	var resource_pool_limits = definition.rule_overrides.get("resource_pool_limits", {})
	if resource_pool_limits is Dictionary:
		for resource_key in resource_pool_limits.keys():
			resource_pool_limits[resource_key] = int(resource_pool_limits[resource_key])

	for city_entry in payload.get("cities", []):
		var city_id = str(city_entry.get("id", ""))
		if city_id == "":
			continue
		var raw_position = city_entry.get("position", [0.0, 0.0])
		var city_position = Vector2(float(raw_position[0]), float(raw_position[1]))
		definition.cities[city_id] = {
			id = city_id,
			name = str(city_entry.get("name", city_id)),
			region_id = str(city_entry.get("region_id", "")),
			position = city_position,
			max_connections = int(city_entry.get("max_connections", 0)),
			district_cost = int(city_entry.get("district_cost", 0)),
			slot_costs = _normalize_int_array(city_entry.get("slot_costs", [10, 15, 20]), [10, 15, 20]),
			slot_min_steps = _normalize_int_array(city_entry.get("slot_min_steps", [1, 2, 3]), [1, 2, 3]),
			is_starting_city = bool(city_entry.get("is_starting_city", false))
		}
		definition.adjacency[city_id] = []

	for edge in payload.get("connections", []):
		var source_city = str(edge.get("from", ""))
		var target_city = str(edge.get("to", ""))
		var direction = str(edge.get("direction", ""))
		var cost = int(edge.get("cost", 0))
		if not definition.cities.has(source_city) or not definition.cities.has(target_city):
			continue
		definition.connections.append({
			from = source_city,
			to = target_city,
			direction = direction,
			cost = cost
		})
		definition._add_neighbor(source_city, target_city, direction, cost)
		var reverse_direction = OPPOSITE_DIRECTIONS.get(direction, "")
		definition._add_neighbor(target_city, source_city, reverse_direction, cost)

	return definition

func supports_ruleset(ruleset_id):
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	if normalized_ruleset == "":
		return true
	return editions.has(normalized_ruleset)

func get_start_resources_for_ruleset(ruleset_id):
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	if start_resources_by_edition.has(normalized_ruleset):
		var edition_resources = start_resources_by_edition.get(normalized_ruleset, [])
		if edition_resources is Array and not edition_resources.is_empty():
			return edition_resources.duplicate()
	return start_resources.duplicate()

func get_rules_summary_for_ruleset(ruleset_id):
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	var summary = str(rules_summary).strip_edges()
	var edition_note = str(rules_notes_by_edition.get(normalized_ruleset, "")).strip_edges()
	if edition_note == "":
		return summary
	if summary == "":
		return edition_note
	if summary.find(edition_note) >= 0:
		return summary
	return summary + " " + edition_note

func region_island_id(region_id):
	var normalized_region_id = str(region_id)
	if not regions.has(normalized_region_id):
		return ""
	var region_info = regions[normalized_region_id]
	if typeof(region_info) != TYPE_DICTIONARY:
		return ""
	return str(region_info.get("island_id", "")).strip_edges().to_lower()

func city_island_id(city_id):
	var normalized_city_id = str(city_id)
	if not cities.has(normalized_city_id):
		return ""
	var city_info = cities[normalized_city_id]
	if typeof(city_info) != TYPE_DICTIONARY:
		return ""
	return region_island_id(str(city_info.get("region_id", "")))

func _add_neighbor(source_city, target_city, direction, cost):
	for existing in adjacency[source_city]:
		if existing.target == target_city:
			return
	adjacency[source_city].append({
		target = target_city,
		direction = direction,
		cost = cost
	})

func is_adjacency_symmetric():
	for source_city in adjacency.keys():
		for edge in adjacency[source_city]:
			var found_reverse = false
			for reverse_edge in adjacency.get(edge.target, []):
				if reverse_edge.target == source_city and reverse_edge.cost == edge.cost:
					found_reverse = true
					break
			if not found_reverse:
				return false
	return true
