extends Control

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")

signal city_selected(city_id)

var _map_definition = null
var _game_state = null
var _backdrop_rect = null
var _map_base_rect = null
var _canvas = null
var _tooltip_label = null
var _camera_offset = Vector2(40, 40)
var _camera_zoom = 1.0
var _dragging = false
var _last_drag_position = Vector2.ZERO
var _touch_points = {}
var _last_pinch_distance = 0.0
var _city_buttons = {}

func _ready():
	clip_contents = true
	focus_mode = Control.FOCUS_ALL

	_backdrop_rect = ColorRect.new()
	_backdrop_rect.show_behind_parent = true
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.color = Color(0.07, 0.09, 0.12, 1.0)
	add_child(_backdrop_rect)

	_map_base_rect = VW.Assets.create_map_base_rect()
	add_child(_map_base_rect)

	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)

	_tooltip_label = Label.new()
	_tooltip_label.position = Vector2(12, 12)
	_tooltip_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45))
	add_child(_tooltip_label)
	VW.Chrome.connect_layout_listener(self, queue_redraw)

func set_state(map_definition, game_state):
	_map_definition = map_definition
	_game_state = game_state
	_rebuild_nodes()
	queue_redraw()

func _process(delta):
	var pan_speed = 360.0 * delta
	var moved = false
	if Input.is_action_pressed("pan_left"):
		_camera_offset.x += pan_speed
		moved = true
	if Input.is_action_pressed("pan_right"):
		_camera_offset.x -= pan_speed
		moved = true
	if Input.is_action_pressed("pan_up"):
		_camera_offset.y += pan_speed
		moved = true
	if Input.is_action_pressed("pan_down"):
		_camera_offset.y -= pan_speed
		moved = true
	if Input.is_action_just_pressed("zoom_in"):
		_set_zoom(_camera_zoom + 0.12)
	if Input.is_action_just_pressed("zoom_out"):
		_set_zoom(_camera_zoom - 0.12)
	if moved:
		_apply_transform()

func _gui_input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_points[event.index] = event.position
		else:
			_touch_points.erase(event.index)
			_last_pinch_distance = 0.0
	elif event is InputEventScreenDrag:
		_touch_points[event.index] = event.position
		if _touch_points.size() == 1:
			_camera_offset += event.relative
			_apply_transform()
		elif _touch_points.size() >= 2:
			var keys = _touch_points.keys()
			var current_distance = _touch_points[keys[0]].distance_to(_touch_points[keys[1]])
			if _last_pinch_distance > 0.0:
				var ratio = current_distance / _last_pinch_distance
				_set_zoom(_camera_zoom * ratio)
			_last_pinch_distance = current_distance
	elif event is InputEventMagnifyGesture:
		_set_zoom(_camera_zoom * event.factor)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_set_zoom(_camera_zoom + 0.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_set_zoom(_camera_zoom - 0.1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_last_drag_position = event.position
	elif event is InputEventMouseMotion and _dragging:
		_camera_offset += event.position - _last_drag_position
		_last_drag_position = event.position
		_apply_transform()

func _set_zoom(next_zoom):
	_camera_zoom = clamp(next_zoom, 0.5, 2.2)
	_apply_transform()

func _apply_transform():
	if _canvas != null:
		_canvas.position = _camera_offset
		_canvas.scale = Vector2(_camera_zoom, _camera_zoom)
	queue_redraw()

func _rebuild_nodes():
	for child in _canvas.get_children():
		child.queue_free()
	_city_buttons.clear()
	if _map_definition == null or _game_state == null:
		return

	var active_regions = _game_state.get("active_regions", [])
	var occupancy = _game_state.get("city_occupancy", {})
	var players = _game_state.get("players", [])
	var current_phase = int(_game_state.get("phase", 1))
	var step = int(_game_state.get("step", 1))
	var active_seat_index = GameEngine.active_seat(_game_state)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var is_local_build = current_phase == 4 and active_player != null and str(active_player.get("control_mode", "local")) == "local"

	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if not region_active and not show_inactive:
			continue
		var region_info = _map_definition.regions.get(city.region_id, {})
		var region_color = Color.html(str(region_info.get("color", "#4a6fa5")))
		if not region_active:
			region_color = Color(0.25, 0.27, 0.30, 0.5)

		var occupants = occupancy.get(city_id, [])
		var build_cost = MapGraph.city_build_cost(_map_definition, _game_state, active_seat_index, city_id) if is_local_build else -1
		var is_buildable = is_local_build and build_cost >= 0 and int(active_player.get("elektro", 0)) >= build_cost
		var border_color = Color(0.35, 0.92, 0.45) if is_buildable else region_color

		var plaque = PanelContainer.new()
		plaque.custom_minimum_size = Vector2(100, 40)
		plaque.position = city.position - Vector2(50, 20)
		plaque.modulate = Color(1, 1, 1, 1.0 if region_active else 0.45)

		var plaque_style = StyleBoxFlat.new()
		plaque_style.bg_color = Color(0.11, 0.14, 0.19, 0.94)
		plaque_style.border_color = border_color
		plaque_style.set_border_width_all(2)
		plaque_style.set_corner_radius_all(6)
		plaque_style.content_margin_left = 6
		plaque_style.content_margin_right = 6
		plaque_style.content_margin_top = 4
		plaque_style.content_margin_bottom = 4
		plaque.add_theme_stylebox_override("panel", plaque_style)

		var plaque_layout = VBoxContainer.new()
		plaque_layout.add_theme_constant_override("separation", 2)
		plaque_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque.add_child(plaque_layout)

		var name_label = Label.new()
		name_label.text = city.name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85) if not is_buildable else Color(0.55, 0.96, 0.62))
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque_layout.add_child(name_label)

		var slots_row = HBoxContainer.new()
		slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
		slots_row.add_theme_constant_override("separation", 4)
		slots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque_layout.add_child(slots_row)

		for slot_index in range(step):
			if slot_index < occupants.size():
				var seat_index = int(occupants[slot_index])
				if seat_index >= 0 and seat_index < players.size():
					var house = TextureRect.new()
					house.texture = VW.Assets.get_house_texture(players[seat_index].color)
					house.custom_minimum_size = Vector2(20, 20)
					house.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					house.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					house.mouse_filter = Control.MOUSE_FILTER_IGNORE
					slots_row.add_child(house)
			else:
				var empty_slot = ColorRect.new()
				empty_slot.custom_minimum_size = Vector2(14, 14)
				empty_slot.color = Color(0.22, 0.25, 0.30, 0.85)
				empty_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slots_row.add_child(empty_slot)

		var hit_button = VW.Chrome.invisible_button()
		hit_button.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_buildable else Control.CURSOR_ARROW
		if is_buildable:
			hit_button.pressed.connect(func(): city_selected.emit(city_id))
		hit_button.mouse_entered.connect(_on_city_focused.bind(city_id))
		hit_button.focus_entered.connect(_on_city_focused.bind(city_id))
		plaque.add_child(hit_button)

		_canvas.add_child(plaque)
		_city_buttons[city_id] = hit_button

	_apply_transform()

func _on_city_focused(city_id):
	if _map_definition == null or _game_state == null:
		return
	var city = _map_definition.cities.get(city_id, null)
	if city == null:
		return
	var occupancy = _game_state.get("city_occupancy", {}).get(city_id, [])
	var step = int(_game_state.get("step", 1))
	var slot_cost_text = "Full"
	if occupancy.size() < step:
		slot_cost_text = str(10 + occupancy.size() * 5) + " Elektro"
	_tooltip_label.text = city.name + " (" + str(city.region_id).capitalize() + ") | Next slot: " + slot_cost_text

func _sync_map_base_rect():
	var active_regions = _game_state.get("active_regions", []) if _game_state != null else []
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	VW.Assets.update_map_base_rect(_map_base_rect, _map_definition, active_regions, show_inactive, _camera_offset, _camera_zoom)

func _draw():
	_sync_map_base_rect()
	if _map_definition == null:
		return
	var badge_texture = VW.Assets.get_token_texture("connection_badge")
	var elektro_texture = VW.Assets.get_ui_texture("elektro_badge")
	var active_regions = _game_state.get("active_regions", []) if _game_state != null else []
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	for edge in _map_definition.connections:
		var source_city = _map_definition.cities.get(edge.from, null)
		var target_city = _map_definition.cities.get(edge.to, null)
		if source_city == null or target_city == null:
			continue
		var both_active = active_regions.is_empty() or (active_regions.has(source_city.region_id) and active_regions.has(target_city.region_id))
		if not both_active and not show_inactive:
			continue
		var start_pos = source_city.position * _camera_zoom + _camera_offset
		var end_pos = target_city.position * _camera_zoom + _camera_offset
		var line_color = Color(0.84, 0.75, 0.54, 0.90) if both_active else Color(0.28, 0.32, 0.38, 0.35)
		var curve_points = _connection_curve_points(source_city.position, target_city.position, edge.from, edge.to)
		if curve_points.size() > 2:
			var screen_points = PackedVector2Array()
			for point in curve_points:
				screen_points.append(point * _camera_zoom + _camera_offset)
			if both_active:
				draw_polyline(screen_points, Color(0.10, 0.08, 0.06, 0.75), 6.0, true)
			draw_polyline(screen_points, line_color, 2.6, true)
		else:
			if both_active:
				draw_line(start_pos, end_pos, Color(0.10, 0.08, 0.06, 0.75), 6.0)
			draw_line(start_pos, end_pos, line_color, 2.6)
		var map_midpoint = curve_points[curve_points.size() / 2] if curve_points.size() > 2 else _clear_city_plaques_position((source_city.position + target_city.position) * 0.5, source_city.position, target_city.position, 20.0)
		var midpoint = map_midpoint * _camera_zoom + _camera_offset
		var badge_radius = 18.0 * _camera_zoom
		var cost_font_size = max(10, int(round(12.0 * _camera_zoom)))
		if badge_texture != null:
			draw_texture_rect(badge_texture, Rect2(midpoint - Vector2(badge_radius, badge_radius), Vector2(badge_radius * 2.0, badge_radius * 2.0)), false)
		else:
			draw_circle(midpoint, badge_radius, Color(0.12, 0.15, 0.21, 0.95))
		var cost_text = str(edge.cost)
		if elektro_texture != null:
			var icon_size = max(10.0, 13.0 * _camera_zoom)
			var text_width = ThemeDB.fallback_font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_font_size).x
			var total_width = text_width + 2.0 * _camera_zoom + icon_size
			var text_pos = midpoint + Vector2(-total_width * 0.5, cost_font_size * 0.36)
			draw_string(ThemeDB.fallback_font, text_pos, cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_font_size, Color(0.96, 0.82, 0.35))
			var icon_pos = midpoint + Vector2(-total_width * 0.5 + text_width + 2.0 * _camera_zoom, -icon_size * 0.5)
			draw_texture_rect(elektro_texture, Rect2(icon_pos, Vector2(icon_size, icon_size)), false)
		else:
			draw_string(ThemeDB.fallback_font, midpoint + Vector2(-badge_radius, cost_font_size * 0.38), cost_text, HORIZONTAL_ALIGNMENT_CENTER, badge_radius * 2.0, cost_font_size, Color(0.96, 0.82, 0.35))

func _connection_curve_points(source_pos, target_pos, from_id, to_id):
	if not _segment_hits_intermediate_city(source_pos, target_pos, from_id, to_id):
		return [source_pos, target_pos]
	var direction = target_pos - source_pos
	if direction.length_squared() < 0.001:
		return [source_pos, target_pos]
	var perpendicular = Vector2(-direction.y, direction.x).normalized()
	var mid = (source_pos + target_pos) * 0.5
	for dist in [90.0, 140.0, 190.0, 240.0]:
		for sign_val in [-1.0, 1.0]:
			var ctrl = mid + perpendicular * (dist * sign_val)
			var pts = _sample_quadratic_bezier(source_pos, ctrl, target_pos, 18)
			if not _polyline_hits_intermediate_city(pts, from_id, to_id):
				return pts
	return [source_pos, target_pos]

func _sample_quadratic_bezier(p0, p1, p2, steps):
	var pts = []
	for ii in range(steps + 1):
		var tt = float(ii) / float(steps)
		var inv = 1.0 - tt
		pts.append(inv * inv * p0 + 2.0 * inv * tt * p1 + tt * tt * p2)
	return pts

func _segment_hits_intermediate_city(source_pos, target_pos, from_id, to_id):
	for ii in range(1, 10):
		var pt = source_pos.lerp(target_pos, float(ii) / 10.0)
		if _point_hits_intermediate_city(pt, from_id, to_id):
			return true
	return false

func _polyline_hits_intermediate_city(pts, from_id, to_id):
	for ii in range(1, pts.size() - 1):
		if _point_hits_intermediate_city(pts[ii], from_id, to_id):
			return true
	return false

func _point_hits_intermediate_city(point, from_id, to_id):
	for city_id in _map_definition.cities.keys():
		if city_id == from_id or city_id == to_id:
			continue
		var city = _map_definition.cities[city_id]
		var plaque_rect = Rect2(city.position - Vector2(54, 24), Vector2(108, 48))
		if plaque_rect.has_point(point):
			return true
	return false

func _clear_city_plaques_position(map_midpoint, source_pos, target_pos, badge_margin):
	if not _overlaps_any_city(map_midpoint, badge_margin):
		return map_midpoint
	var candidate_fractions = [0.4, 0.6, 0.3, 0.7, 0.22, 0.78]
	for fraction in candidate_fractions:
		var candidate = source_pos.lerp(target_pos, fraction)
		if not _overlaps_any_city(candidate, badge_margin):
			return candidate
	return map_midpoint

func _overlaps_any_city(point, badge_margin):
	var badge_rect = Rect2(point - Vector2(badge_margin, badge_margin), Vector2(badge_margin * 2.0, badge_margin * 2.0))
	for city in _map_definition.cities.values():
		var plaque_rect = Rect2(city.position - Vector2(50, 20), Vector2(100, 40))
		if plaque_rect.intersects(badge_rect):
			return true
	return false
