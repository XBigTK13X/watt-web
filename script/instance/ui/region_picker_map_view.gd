extends Control

signal region_clicked(region_id)
signal city_clicked(city_id)

const GameConstants = preload("res://script/generated/game_constants.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")

var _map_definition = null
var _chosen_regions = []
var _fit_zoom = 1.0
var _fit_offset = Vector2.ZERO
var _backdrop_rect = null
var _map_base_rect = null
var _interactive = false
var _mask_image = null
var _mask_map_id = ""
var _preblock_mode = false
var _blocked_cities = {}

func _ready():
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	_apply_interactive_state()

	_backdrop_rect = ColorRect.new()
	_backdrop_rect.show_behind_parent = true
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.color = Color(0.06, 0.08, 0.11, 1.0)
	add_child(_backdrop_rect)

	_map_base_rect = VW.Assets.create_map_base_rect()
	add_child(_map_base_rect)

	resized.connect(_on_resized)

func set_interactive(enabled):
	_interactive = bool(enabled)
	_apply_interactive_state()

func set_preblock_mode(enabled):
	_preblock_mode = bool(enabled)

func set_blocked_cities(blocked_cities):
	_blocked_cities = blocked_cities.duplicate(true) if typeof(blocked_cities) == TYPE_DICTIONARY else {}

func _apply_interactive_state():
	mouse_filter = Control.MOUSE_FILTER_STOP if _interactive else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _interactive else Control.CURSOR_ARROW

func set_map_and_regions(map_definition, chosen_regions):
	_map_definition = map_definition
	_chosen_regions = chosen_regions.duplicate()
	if _map_definition == null or _mask_map_id != _map_definition.id:
		_mask_image = null
		_mask_map_id = ""
	_update_fit_transform()
	queue_redraw()

func _gui_input(event):
	if not _interactive or _map_definition == null:
		return
	var click_position = Vector2(-1.0, -1.0)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_position = event.position
	elif event is InputEventScreenTouch and event.pressed:
		click_position = event.position
	else:
		return
	if _preblock_mode:
		var clicked_city_id = _resolve_city_at_point(click_position)
		if clicked_city_id != "":
			accept_event()
			emit_signal("city_clicked", clicked_city_id)
		return
	var region_id = _resolve_region_at_point(click_position)
	if region_id != "":
		accept_event()
		emit_signal("region_clicked", region_id)

func _ensure_mask_image():
	if _map_definition == null:
		return null
	if _mask_image != null and _mask_map_id == _map_definition.id:
		return _mask_image
	var mask_texture = VW.Assets.get_map_region_mask_texture(_map_definition.id)
	if mask_texture == null:
		return null
	_mask_image = mask_texture.get_image()
	_mask_map_id = _map_definition.id
	return _mask_image

func _resolve_city_at_point(local_position):
	if _map_definition == null or _fit_zoom <= 0.0:
		return ""
	var best_city_id = ""
	var best_distance = 28.0
	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var city_screen_position = city.position * _fit_zoom + _fit_offset
		var screen_distance = local_position.distance_to(city_screen_position)
		if screen_distance < best_distance:
			best_distance = screen_distance
			best_city_id = str(city_id)
	return best_city_id

func _resolve_region_at_point(local_position):
	if _map_definition == null or _fit_zoom <= 0.0:
		return ""
	var map_position = (local_position - _fit_offset) / _fit_zoom
	var base_texture = VW.Assets.get_map_base_texture(_map_definition.id)
	var mask_image = _ensure_mask_image()
	if base_texture != null and mask_image != null:
		var base_size = base_texture.get_size()
		if base_size.x > 0.0 and base_size.y > 0.0:
			var normalized_x = map_position.x / base_size.x
			var normalized_y = map_position.y / base_size.y
			if normalized_x >= 0.0 and normalized_x <= 1.0 and normalized_y >= 0.0 and normalized_y <= 1.0:
				var pixel_x = clampi(int(floor(normalized_x * float(mask_image.get_width()))), 0, mask_image.get_width() - 1)
				var pixel_y = clampi(int(floor(normalized_y * float(mask_image.get_height()))), 0, mask_image.get_height() - 1)
				var pixel_color = mask_image.get_pixel(pixel_x, pixel_y)
				var region_index = int(round(pixel_color.r * 255.0 / 20.0))
				if region_index > 0:
					var region_ids = _map_definition.regions.keys()
					region_ids.sort()
					if region_index - 1 < region_ids.size():
						return str(region_ids[region_index - 1])
	var best_region_id = ""
	var best_distance = 26.0
	for city in _map_definition.cities.values():
		var city_screen_position = city.position * _fit_zoom + _fit_offset
		var screen_distance = local_position.distance_to(city_screen_position)
		if screen_distance < best_distance:
			best_distance = screen_distance
			best_region_id = str(city.region_id)
	return best_region_id

func _on_resized():
	_update_fit_transform()
	queue_redraw()

func _update_fit_transform():
	if _map_definition == null or _map_base_rect == null:
		return
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var base_texture = VW.Assets.get_map_base_texture(_map_definition.id)
	var min_position = Vector2.ZERO
	var max_position = Vector2(800.0, 600.0)
	if base_texture != null:
		max_position = base_texture.get_size()
	elif not _map_definition.cities.is_empty():
		var first_city = _map_definition.cities.values()[0]
		min_position = first_city.position
		max_position = first_city.position
		for city in _map_definition.cities.values():
			min_position.x = min(min_position.x, city.position.x)
			min_position.y = min(min_position.y, city.position.y)
			max_position.x = max(max_position.x, city.position.x)
			max_position.y = max(max_position.y, city.position.y)
		min_position -= Vector2(64.0, 40.0)
		max_position += Vector2(64.0, 40.0)
	var padding = 12.0
	var available_width = max(80.0, size.x - padding * 2.0)
	var available_height = max(80.0, size.y - padding * 2.0)
	var content_size = Vector2(
		max(80.0, max_position.x - min_position.x),
		max(80.0, max_position.y - min_position.y)
	)
	_fit_zoom = clamp(min(available_width / content_size.x, available_height / content_size.y), 0.1, 2.0)
	var content_center = (min_position + max_position) * 0.5
	_fit_offset = size * 0.5 - content_center * _fit_zoom
	VW.Assets.update_map_base_rect(_map_base_rect, _map_definition, _chosen_regions, false, _fit_offset, _fit_zoom)

func _draw():
	if _map_definition == null:
		return
	_update_fit_transform()
	if _preblock_mode:
		_draw_preblock_map()
		return

	for edge in _map_definition.connections:
		var source_city = _map_definition.cities.get(edge.from, null)
		var target_city = _map_definition.cities.get(edge.to, null)
		if source_city == null or target_city == null:
			continue
		var both_active = _chosen_regions.is_empty() or (_chosen_regions.has(source_city.region_id) and _chosen_regions.has(target_city.region_id))
		var start_position = source_city.position * _fit_zoom + _fit_offset
		var end_position = target_city.position * _fit_zoom + _fit_offset
		var line_color = Color(0.84, 0.75, 0.54, 0.78) if both_active else Color(0.28, 0.32, 0.38, 0.25)
		draw_line(start_position, end_position, line_color, 1.8 if both_active else 1.0)

	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var region_active = _chosen_regions.is_empty() or _chosen_regions.has(city.region_id)
		var region_info = _map_definition.regions.get(city.region_id, {})
		var region_color = Color.html(str(region_info.get("color", "#4a6fa5")))
		var dot_color = region_color if region_active else Color(0.28, 0.30, 0.35, 0.45)
		var city_screen_position = city.position * _fit_zoom + _fit_offset
		draw_circle(city_screen_position, 4.5 if region_active else 3.2, Color(0.08, 0.10, 0.14, 0.9))
		draw_circle(city_screen_position, 3.2 if region_active else 2.2, dot_color)

	if GameConstants.SHOW_REGION_LABELS:
		_draw_region_labels()

func _draw_preblock_map():
	for edge in _map_definition.connections:
		var source_city = _map_definition.cities.get(edge.from, null)
		var target_city = _map_definition.cities.get(edge.to, null)
		if source_city == null or target_city == null:
			continue
		var start_position = source_city.position * _fit_zoom + _fit_offset
		var end_position = target_city.position * _fit_zoom + _fit_offset
		draw_line(start_position, end_position, Color(0.84, 0.75, 0.54, 0.42), 1.2)
	var font = ThemeDB.fallback_font
	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var city_screen_position = city.position * _fit_zoom + _fit_offset
		var slot_costs = city.get("slot_costs", [10])
		var printed_cost = int(slot_costs[0]) if slot_costs is Array and not slot_costs.is_empty() else 10
		var blocked_entry = _blocked_cities.get(str(city_id), null)
		var fill_color = Color(0.16, 0.20, 0.27, 0.96)
		var border_color = Color(0.95, 0.82, 0.36, 0.95)
		var blocked = typeof(blocked_entry) == TYPE_DICTIONARY and not blocked_entry.is_empty()
		if blocked:
			var block_color = str(blocked_entry.get("block_color", "neutral_1"))
			if block_color == "neutral_2":
				fill_color = Color(0.38, 0.40, 0.45, 1.0)
			elif block_color == "trust":
				fill_color = Color(0.46, 0.42, 0.72, 1.0)
			else:
				fill_color = Color(0.62, 0.64, 0.68, 1.0)
			border_color = Color(0.10, 0.11, 0.14, 1.0)
		var radius = 11.0
		draw_circle(city_screen_position, radius + 2.0, Color(0.05, 0.06, 0.09, 0.95))
		draw_circle(city_screen_position, radius, fill_color)
		draw_arc(city_screen_position, radius, 0.0, TAU, 20, border_color, 1.6, true)
		var cost_text = str(printed_cost)
		var cost_size = font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var cost_color = Color(0.08, 0.09, 0.12, 1.0) if blocked else Color(0.98, 0.95, 0.82, 1.0)
		draw_string(font, city_screen_position + Vector2(-cost_size.x * 0.5, 3.5), cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, cost_color)
		var name_color = Color(0.80, 0.84, 0.90, 0.82) if blocked else Color(0.96, 0.93, 0.84, 0.95)
		draw_string(font, city_screen_position + Vector2(14.0, 4.0), str(city.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, name_color)

func _draw_region_labels():
	var base_texture = VW.Assets.get_map_base_texture(_map_definition.id)
	var base_size = base_texture.get_size() if base_texture != null else Vector2.ZERO
	var font = ThemeDB.fallback_font
	var font_size = 12
	var region_keys = _map_definition.regions.keys()
	region_keys.sort()
	for region_id in region_keys:
		var region_info = _map_definition.regions[region_id]
		var region_name = str(region_info.get("name", str(region_id).capitalize()))
		var region_color = Color.html(str(region_info.get("color", "#4a6fa5")))
		var is_active = _chosen_regions.has(region_id)
		var is_adjacent = (not _chosen_regions.is_empty()) and (not is_active) and (bool(_map_definition.rule_overrides.get("allow_non_adjacent_regions", false)) or MatchSetupRules.is_region_adjacent_to_any(_map_definition, region_id, _chosen_regions))
		var badge_map_position = _region_badge_map_position(region_id, region_info, base_size)
		var badge_screen_position = badge_map_position * _fit_zoom + _fit_offset
		var text_size = font.get_string_size(region_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pill_size = Vector2(text_size.x + 24.0, 24.0)
		var pill_rect = Rect2(badge_screen_position - pill_size * 0.5, pill_size)
		var fill_color = Color(0.10, 0.13, 0.18, 0.94) if (is_active or _chosen_regions.is_empty()) else Color(0.08, 0.10, 0.14, 0.78)
		var border_color = Color(0.98, 0.80, 0.22, 1.0) if is_active else (region_color if (_chosen_regions.is_empty() or is_adjacent) else Color(0.32, 0.36, 0.44, 0.55))
		var text_color = Color(0.98, 0.94, 0.82, 1.0) if (is_active or _chosen_regions.is_empty()) else (Color(0.84, 0.88, 0.94, 0.90) if is_adjacent else Color(0.55, 0.60, 0.68, 0.72))
		draw_rect(pill_rect, fill_color, true)
		draw_rect(pill_rect, border_color, false, 2.0 if is_active else 1.2)
		var dot_position = Vector2(pill_rect.position.x + 10.0, badge_screen_position.y)
		draw_circle(dot_position, 4.0, region_color if (is_active or _chosen_regions.is_empty() or is_adjacent) else Color(0.35, 0.38, 0.45, 0.6))
		var text_position = Vector2(pill_rect.position.x + 18.0, badge_screen_position.y + font_size * 0.36)
		draw_string(font, text_position, region_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)

func _region_badge_map_position(region_id, region_info, base_size):
	var label_pos = region_info.get("label_pos", [])
	if label_pos is Array and label_pos.size() == 2 and base_size != Vector2.ZERO:
		return Vector2(float(label_pos[0]) * base_size.x, float(label_pos[1]) * base_size.y)
	var sum_position = Vector2.ZERO
	var city_count = 0
	for city in _map_definition.cities.values():
		if str(city.region_id) == str(region_id):
			sum_position += city.position
			city_count += 1
	if city_count > 0:
		return sum_position / float(city_count)
	return Vector2(200.0, 200.0)
