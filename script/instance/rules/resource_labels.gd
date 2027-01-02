extends RefCounted

static func normalize(raw_labels):
	var normalized = {}
	if typeof(raw_labels) != TYPE_DICTIONARY:
		return normalized
	for raw_key in raw_labels.keys():
		var normalized_key = str(raw_key).strip_edges().to_lower()
		var label_text = str(raw_labels[raw_key]).strip_edges()
		if normalized_key != "" and label_text != "":
			normalized[normalized_key] = label_text
	return normalized

static func from_rule_overrides(rule_overrides):
	if typeof(rule_overrides) != TYPE_DICTIONARY:
		return {}
	return normalize(rule_overrides.get("resource_labels", {}))

static func for_map(map_definition):
	if map_definition == null:
		return {}
	return from_rule_overrides(map_definition.rule_overrides)

static func for_map_id(map_id):
	if str(map_id) == "":
		return {}
	if VW == null or VW.Database == null:
		return {}
	var map_definition = VW.Database.get_map(str(map_id))
	if map_definition == null:
		return {}
	return for_map(map_definition)

static func for_state(game_state):
	if typeof(game_state) != TYPE_DICTIONARY:
		return {}
	if game_state.has("resource_labels"):
		var direct_labels = normalize(game_state.get("resource_labels", {}))
		if not direct_labels.is_empty():
			return direct_labels
	return for_map_id(str(game_state.get("map_id", "")))

static func resolve(map_definition = null, game_state = {}):
	var labels = for_map(map_definition)
	if labels.is_empty():
		labels = for_state(game_state)
	return labels

static func from_options(options):
	if typeof(options) != TYPE_DICTIONARY:
		return {}
	if options.has("resource_labels"):
		var direct_labels = normalize(options.get("resource_labels", {}))
		if not direct_labels.is_empty():
			return direct_labels
	if options.has("map_definition"):
		var map_labels = for_map(options.get("map_definition"))
		if not map_labels.is_empty():
			return map_labels
	if options.has("game_state"):
		var game_labels = for_state(options.get("game_state"))
		if not game_labels.is_empty():
			return game_labels
	if options.has("state"):
		var state_labels = for_state(options.get("state"))
		if not state_labels.is_empty():
			return state_labels
	if options.has("map_id"):
		return for_map_id(str(options.get("map_id")))
	return {}

static func display_name(resource_type, resource_labels = {}):
	var normalized_key = str(resource_type).strip_edges().to_lower()
	if resource_labels.has(normalized_key):
		return str(resource_labels[normalized_key])
	return normalized_key.capitalize()

static func log_name(resource_type, resource_labels = {}):
	var normalized_key = str(resource_type).strip_edges().to_lower()
	if resource_labels.has(normalized_key):
		return str(resource_labels[normalized_key])
	return normalized_key

static func fuel_has_alias(fuel_type, resource_labels = {}):
	var normalized_key = str(fuel_type).strip_edges().to_lower()
	if resource_labels.has(normalized_key):
		return true
	if normalized_key.begins_with("hybrid_"):
		for fuel_component in normalized_key.substr(7).split("_", false):
			if resource_labels.has(str(fuel_component)):
				return true
	return false

static func fuel_display_name(fuel_type, resource_labels = {}):
	var normalized_key = str(fuel_type).strip_edges().to_lower()
	if normalized_key == "":
		return ""
	if resource_labels.has(normalized_key):
		return str(resource_labels[normalized_key])
	if normalized_key.begins_with("hybrid_"):
		var component_names = []
		var fuel_components = normalized_key.substr(7).split("_", false)
		for fuel_component in fuel_components:
			var component_key = str(fuel_component)
			if resource_labels.has(component_key):
				component_names.append(str(resource_labels[component_key]))
			else:
				component_names.append(component_key.capitalize())
		return " / ".join(component_names)
	return normalized_key.capitalize()

static func thematic_name(resource_type, resource_labels = {}):
	var normalized_key = str(resource_type).strip_edges().to_lower()
	var base_name = normalized_key.capitalize()
	var alias_name = display_name(normalized_key, resource_labels)
	if alias_name == base_name:
		return base_name
	return alias_name + " (" + base_name + ")"

static func protected_fuel_summary(protected_fuel_types, resource_labels = {}):
	var labels = []
	for protected_fuel in protected_fuel_types:
		var thematic_label = thematic_name(str(protected_fuel), resource_labels)
		if not labels.has(thematic_label):
			labels.append(thematic_label)
	return ", ".join(labels)
