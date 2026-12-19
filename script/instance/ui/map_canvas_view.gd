extends Control

const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

const CONNECTION_BADGE_BASE_RADIUS = 24.0
const CONNECTION_BADGE_MIN_RADIUS = 14.0
const CITY_PLAQUE_HALF_EXTENT = Vector2(54.0, 25.0)

var _map_definition = null
var _state_data = null
var _camera_offset = Vector2(20, 20)
var _camera_zoom = 1.0
var _dragging = false
var _last_drag_position = Vector2.ZERO
var _touch_points = {}
var _last_pinch_distance = 0.0

var _backdrop_rect = null
var _map_base_rect = null
var _canvas = null
var _city_buttons = {}
var _city_plaques = {}
var _city_list_panel = null
var _city_list_box = null
var _active_map_effects = []
var _last_feedback_seq = -1
var _reticle_overlay = null

class MapReticleOverlay extends Control:
	const TARGET_RING_COLOR = Color(1.0, 0.94, 0.18, 1.0)
	const TARGET_GLOW_COLOR = Color(1.0, 0.96, 0.42, 0.45)
	const TARGET_SPECULAR_COLOR = Color(1.0, 1.0, 0.84, 0.95)

	var reticle_position = Vector2.ZERO
	var reticle_visible = false
	var is_buildable = false
	var is_hovered = false

	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		z_index = 20

	func get_ring_color():
		return TARGET_RING_COLOR

	func _draw():
		if not reticle_visible:
			return
		var draw_position = (reticle_position - position).round()
		var outline_color = Color(0.05, 0.06, 0.09, 0.92)
		var main_color = get_ring_color()
		var radius = 28.0
		draw_arc(draw_position, radius + 3.0, 0.0, TAU, 36, TARGET_GLOW_COLOR, 6.5, true)
		draw_arc(draw_position, radius, 0.0, TAU, 36, outline_color, 5.8, true)
		draw_arc(draw_position, radius, 0.0, TAU, 36, main_color, 3.2, true)
		draw_arc(draw_position, radius - 1.5, -PI * 0.85, -PI * 0.15, 16, TARGET_SPECULAR_COLOR, 1.6, true)
		var inner_gap = 12.0
		var outer_arm = 36.0
		var arms = [
			[Vector2(-outer_arm, 0), Vector2(-inner_gap, 0)],
			[Vector2(inner_gap, 0), Vector2(outer_arm, 0)],
			[Vector2(0, -outer_arm), Vector2(0, -inner_gap)],
			[Vector2(0, inner_gap), Vector2(0, outer_arm)]
		]
		for arm in arms:
			draw_line(draw_position + arm[0], draw_position + arm[1], outline_color, 4.8, true)
			draw_line(draw_position + arm[0], draw_position + arm[1], main_color, 2.4, true)

func _ready():
	clip_contents = true
	focus_mode = Control.FOCUS_NONE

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

	VW.Chrome.connect_layout_listener(self, queue_redraw)
	_on_canvas_ready()

func _on_canvas_ready():
	pass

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
	_camera_zoom = clamp(next_zoom, 0.25, 2.5)
	_apply_transform()

func _set_zoom_around_screen_point(next_zoom, anchor_screen):
	var clamped_zoom = clamp(next_zoom, 0.25, 2.5)
	if is_equal_approx(clamped_zoom, _camera_zoom):
		return
	var world_anchor = (anchor_screen - _camera_offset) / max(0.01, _camera_zoom)
	_camera_zoom = clamped_zoom
	_camera_offset = anchor_screen - world_anchor * _camera_zoom
	_apply_transform()

func get_render_camera_offset():
	return _camera_offset.round()

func world_to_screen(world_position):
	return (world_position * _camera_zoom).round() + get_render_camera_offset()

func _apply_transform():
	if _canvas != null:
		_canvas.position = get_render_camera_offset()
		_canvas.scale = Vector2(_camera_zoom, _camera_zoom)
	queue_redraw()

func _sync_map_base_rect():
	var active_regions = _state_data.get("active_regions", []) if _state_data != null else []
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	VW.Assets.update_map_base_rect(_map_base_rect, _map_definition, active_regions, show_inactive, get_render_camera_offset(), _camera_zoom)

func _clear_city_nodes():
	for child in _canvas.get_children():
		child.queue_free()
	_city_buttons.clear()
	_city_plaques.clear()

func _tick_map_effects(delta):
	if _active_map_effects.is_empty():
		return
	var remaining = []
	for effect in _active_map_effects:
		effect.elapsed = float(effect.elapsed) + delta
		if effect.elapsed < float(effect.duration):
			remaining.append(effect)
	_active_map_effects = remaining
	queue_redraw()

func trigger_city_build_feedback(city_id, connection_path, color_name, _elektro_delta = 0):
	if _map_definition == null or city_id == "" or not _map_definition.cities.has(city_id):
		return
	var accent = VisualFeedbackHelpers.player_color(color_name)
	_active_map_effects.append({
		city_id = city_id,
		connection_path = connection_path.duplicate() if connection_path is Array else [],
		color = accent,
		elapsed = 0.0,
		duration = 1.45
	})
	var plaque = _city_plaques.get(city_id, null)
	if plaque != null and is_instance_valid(plaque):
		plaque.pivot_offset = plaque.custom_minimum_size * 0.5
		plaque.scale = Vector2(1.28, 1.28)
		var tween = plaque.create_tween()
		tween.tween_property(plaque, "scale", Vector2(1.0, 1.0), 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	queue_redraw()

func _process_unseen_build_feedback(game_state):
	if game_state == null:
		return
	var current_seq = int(game_state.get("action_seq", 0))
	if _last_feedback_seq < 0:
		_last_feedback_seq = current_seq
		return
	var unseen = VisualFeedbackHelpers.collect_unseen_events(game_state, _last_feedback_seq)
	_last_feedback_seq = int(unseen.next_seq)
	for event_data in unseen.events:
		if str(event_data.get("action_type", "")) == "build_city":
			trigger_city_build_feedback(
				str(event_data.get("city_id", "")),
				event_data.get("connection_path", []),
				str(event_data.get("player_color", "")),
				int(event_data.get("elektro_delta", 0))
			)

func _create_city_plaque(city, city_id, is_active, occupants, players, plaque_size, border_color, name_color, step_slots = -1, border_width = 2):
	var plaque = PanelContainer.new()
	plaque.custom_minimum_size = plaque_size
	plaque.position = city.position - plaque_size * 0.5
	plaque.modulate = Color(1, 1, 1, 1.0 if is_active else 0.45)

	var plaque_style = StyleBoxFlat.new()
	plaque_style.bg_color = Color(0.11, 0.14, 0.19, 0.94)
	plaque_style.border_color = border_color
	plaque_style.set_border_width_all(border_width)
	plaque_style.set_corner_radius_all(6)
	plaque_style.content_margin_left = 6
	plaque_style.content_margin_right = 6
	plaque_style.content_margin_top = 4
	plaque_style.content_margin_bottom = 4
	plaque.add_theme_stylebox_override("panel", plaque_style)
	plaque.set_meta("border_color", border_color)

	var plaque_layout = VBoxContainer.new()
	plaque_layout.add_theme_constant_override("separation", 2)
	plaque_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(plaque_layout)

	var name_label = Label.new()
	name_label.text = city.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.add_theme_color_override("font_color", name_color)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque_layout.add_child(name_label)

	var slots_row = HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 4)
	slots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque_layout.add_child(slots_row)

	var slot_count = step_slots if step_slots >= 0 else max(1, occupants.size())
	var displayed_slot_costs = []
	for slot_index in range(slot_count):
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
			var slot_cost = 10 + slot_index * 5
			displayed_slot_costs.append(slot_cost)
			var is_next_slot = slot_index == occupants.size()
			var slot_badge = PanelContainer.new()
			slot_badge.custom_minimum_size = Vector2(22, 18)
			slot_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var badge_style = StyleBoxFlat.new()
			badge_style.bg_color = Color(0.18, 0.22, 0.30, 0.96) if is_next_slot else Color(0.14, 0.17, 0.22, 0.86)
			badge_style.border_color = Color(0.95, 0.82, 0.36, 0.92) if is_next_slot else Color(0.45, 0.50, 0.58, 0.72)
			badge_style.set_border_width_all(1)
			badge_style.set_corner_radius_all(4)
			badge_style.content_margin_left = 3
			badge_style.content_margin_right = 3
			badge_style.content_margin_top = 0
			badge_style.content_margin_bottom = 0
			slot_badge.add_theme_stylebox_override("panel", badge_style)
			var cost_label = Label.new()
			cost_label.name = "SlotCostLabel_" + str(slot_cost)
			cost_label.text = str(slot_cost)
			cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cost_label.add_theme_font_size_override("font_size", 11)
			cost_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.45) if is_next_slot else Color(0.76, 0.80, 0.86))
			cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_badge.add_child(cost_label)
			slots_row.add_child(slot_badge)
	plaque.set_meta("slot_costs", displayed_slot_costs)
	plaque.set_meta("next_slot_cost", displayed_slot_costs[0] if not displayed_slot_costs.is_empty() else -1)

	var hit_button = VW.Chrome.invisible_button()
	hit_button.focus_mode = Control.FOCUS_NONE
	hit_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	plaque.add_child(hit_button)

	_canvas.add_child(plaque)
	_city_buttons[city_id] = hit_button
	_city_plaques[city_id] = plaque
	return hit_button

func get_connection_badge_radius():
	return max(CONNECTION_BADGE_MIN_RADIUS, CONNECTION_BADGE_BASE_RADIUS * _camera_zoom)

func get_connection_layout(source_city, target_city, from_id, to_id):
	var curve_points = _connection_curve_points(source_city.position, target_city.position, from_id, to_id)
	var raw_midpoint = curve_points[curve_points.size() / 2] if curve_points.size() > 2 else (source_city.position + target_city.position) * 0.5
	var badge_position = raw_midpoint
	if _overlaps_any_city(badge_position, CONNECTION_BADGE_BASE_RADIUS):
		badge_position = _clear_city_plaques_position(raw_midpoint, source_city.position, target_city.position, CONNECTION_BADGE_BASE_RADIUS)
	if curve_points.size() == 2:
		var segment_vector = target_city.position - source_city.position
		var segment_length = segment_vector.length()
		if segment_length > 0.001:
			var perpendicular_distance = abs((badge_position - source_city.position).cross(segment_vector)) / segment_length
			if perpendicular_distance > 4.0:
				var control_point = badge_position * 2.0 - raw_midpoint
				curve_points = _sample_quadratic_bezier(source_city.position, control_point, target_city.position, 18)
	return {
		curve_points = curve_points,
		badge_position = badge_position
	}

func _draw():
	_sync_map_base_rect()
	if _map_definition == null:
		return
	var badge_texture = VW.Assets.get_token_texture("connection_badge")
	var elektro_texture = VW.Assets.get_ui_texture("elektro_badge")
	var active_regions = _state_data.get("active_regions", []) if _state_data != null else []
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	var badge_radius = get_connection_badge_radius()
	var cost_font_size = max(12, int(round(15.0 * _camera_zoom)))
	for edge in _map_definition.connections:
		var source_city = _map_definition.cities.get(edge.from, null)
		var target_city = _map_definition.cities.get(edge.to, null)
		if source_city == null or target_city == null:
			continue
		var both_active = active_regions.is_empty() or (active_regions.has(source_city.region_id) and active_regions.has(target_city.region_id))
		if not both_active and not show_inactive:
			continue
		var start_position = world_to_screen(source_city.position)
		var end_position = world_to_screen(target_city.position)
		var line_color = Color(0.84, 0.75, 0.54, 0.90) if both_active else Color(0.28, 0.32, 0.38, 0.35)
		var connection_layout = get_connection_layout(source_city, target_city, edge.from, edge.to)
		var curve_points = connection_layout.curve_points
		if curve_points.size() > 2:
			var screen_points = PackedVector2Array()
			for point in curve_points:
				screen_points.append(world_to_screen(point))
			if both_active:
				draw_polyline(screen_points, Color(0.10, 0.08, 0.06, 0.75), 6.0, true)
			draw_polyline(screen_points, line_color, 2.6, true)
		else:
			if both_active:
				draw_line(start_position, end_position, Color(0.10, 0.08, 0.06, 0.75), 6.0, true)
			draw_line(start_position, end_position, line_color, 2.6, true)
		var map_midpoint = connection_layout.badge_position
		var midpoint = world_to_screen(map_midpoint)
		var badge_diameter = round(badge_radius * 2.0)
		var badge_origin = (midpoint - Vector2(badge_diameter * 0.5, badge_diameter * 0.5)).round()
		if badge_texture != null:
			draw_texture_rect(badge_texture, Rect2(badge_origin, Vector2(badge_diameter, badge_diameter)), false)
		else:
			draw_circle(midpoint, badge_radius, Color(0.12, 0.15, 0.21, 0.95), true, -1.0, true)
		var cost_text = str(edge.cost)
		if elektro_texture != null:
			var icon_size = round(max(12.0, 15.0 * _camera_zoom))
			var text_width = ThemeDB.fallback_font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_font_size).x
			var icon_gap = round(2.0 * _camera_zoom)
			var total_width = text_width + icon_gap + icon_size
			var text_position = (midpoint + Vector2(-total_width * 0.5, cost_font_size * 0.36)).round()
			draw_string(ThemeDB.fallback_font, text_position, cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_font_size, Color(0.96, 0.82, 0.35))
			var icon_position = (midpoint + Vector2(-total_width * 0.5 + text_width + icon_gap, -icon_size * 0.5)).round()
			draw_texture_rect(elektro_texture, Rect2(icon_position, Vector2(icon_size, icon_size)), false)
		else:
			var fallback_text_position = (midpoint + Vector2(-badge_radius, cost_font_size * 0.38)).round()
			draw_string(ThemeDB.fallback_font, fallback_text_position, cost_text, HORIZONTAL_ALIGNMENT_CENTER, badge_radius * 2.0, cost_font_size, Color(0.96, 0.82, 0.35))
	_draw_active_map_effects()

func _draw_active_map_effects():
	if _map_definition == null or _active_map_effects.is_empty():
		return
	for effect in _active_map_effects:
		var progress = clamp(float(effect.elapsed) / max(0.01, float(effect.duration)), 0.0, 1.0)
		var alpha = 1.0 - progress
		var accent = effect.color
		var path = effect.get("connection_path", [])
		if path is Array and path.size() >= 2:
			var glow_color = Color(accent.r, accent.g, accent.b, alpha * 0.88)
			for idx in range(path.size() - 1):
				var from_city = _map_definition.cities.get(str(path[idx]), null)
				var to_city = _map_definition.cities.get(str(path[idx + 1]), null)
				if from_city != null and to_city != null:
					var curve = _connection_curve_points(from_city.position, to_city.position, str(path[idx]), str(path[idx + 1]))
					var screen_points = PackedVector2Array()
					for curve_point in curve:
						screen_points.append(world_to_screen(curve_point))
					if screen_points.size() >= 2:
						draw_polyline(screen_points, glow_color, 7.0 * _camera_zoom, true)
		var target_city = _map_definition.cities.get(str(effect.get("city_id", "")), null)
		if target_city != null:
			var center = world_to_screen(target_city.position)
			var ring_radius = (22.0 + progress * 44.0) * _camera_zoom
			draw_arc(center, ring_radius, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, alpha * 0.95), 4.0, true)
			if progress < 0.7:
				var inner_radius = (14.0 + progress * 26.0) * _camera_zoom
				draw_arc(center, inner_radius, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, (0.7 - progress) * 0.85), 2.5, true)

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
			var points = _sample_quadratic_bezier(source_pos, ctrl, target_pos, 18)
			if not _polyline_hits_intermediate_city(points, from_id, to_id):
				return points
	return [source_pos, target_pos]

func _sample_quadratic_bezier(point_start, point_ctrl, point_end, steps):
	var points = []
	for ii in range(steps + 1):
		var step_t = float(ii) / float(steps)
		var inv_t = 1.0 - step_t
		points.append(inv_t * inv_t * point_start + 2.0 * inv_t * step_t * point_ctrl + step_t * step_t * point_end)
	return points

func _segment_hits_intermediate_city(source_pos, target_pos, from_id, to_id):
	for ii in range(1, 10):
		var point = source_pos.lerp(target_pos, float(ii) / 10.0)
		if _point_hits_intermediate_city(point, from_id, to_id):
			return true
	return false

func _polyline_hits_intermediate_city(points, from_id, to_id):
	for ii in range(1, points.size() - 1):
		if _point_hits_intermediate_city(points[ii], from_id, to_id):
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
	var direction = target_pos - source_pos
	if direction.length_squared() >= 0.001:
		var perpendicular = Vector2(-direction.y, direction.x).normalized()
		for offset_distance in [36.0, 52.0, 68.0, 84.0, 100.0, 116.0]:
			for side_sign in [1.0, -1.0]:
				var candidate = map_midpoint + perpendicular * (offset_distance * side_sign)
				if not _overlaps_any_city(candidate, badge_margin):
					return candidate
	return map_midpoint

func _overlaps_any_city(point, badge_margin):
	var badge_rect = Rect2(point - Vector2(badge_margin, badge_margin), Vector2(badge_margin * 2.0, badge_margin * 2.0))
	for city in _map_definition.cities.values():
		var plaque_rect = Rect2(city.position - CITY_PLAQUE_HALF_EXTENT, CITY_PLAQUE_HALF_EXTENT * 2.0)
		if plaque_rect.intersects(badge_rect):
			return true
	return false

func _create_city_list_column(width = 240.0, left_margin = 10.0, top_margin = 10.0, bottom_margin = 10.0):
	_city_list_panel = VW.Chrome.panel_container(Vector2(width, 0), Color(0.08, 0.10, 0.15, 0.94), Color(0.45, 0.56, 0.72, 0.85))
	_city_list_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_city_list_panel.offset_left = left_margin
	_city_list_panel.offset_top = top_margin
	_city_list_panel.offset_right = left_margin + width
	_city_list_panel.offset_bottom = -bottom_margin
	_city_list_panel.visible = true
	add_child(_city_list_panel)

	var list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	_city_list_panel.add_child(list_vbox)

	var list_title = Label.new()
	list_title.text = "Cities"
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_title.add_theme_font_size_override("font_size", 15)
	list_vbox.add_child(list_title)

	var list_scroll = ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(list_scroll, false, true)
	list_vbox.add_child(list_scroll)

	_city_list_box = VBoxContainer.new()
	_city_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_city_list_box.add_theme_constant_override("separation", 4)
	list_scroll.add_child(_city_list_box)

func _populate_city_list(built_cities, staged_cities, seat_index, include_cost, on_focus_callable, on_press_callable):
	if _city_list_box == null or not is_instance_valid(_city_list_box):
		return
	for child in _city_list_box.get_children():
		_city_list_box.remove_child(child)
		child.queue_free()
	if _map_definition == null or _state_data == null:
		return
	var active_regions = _state_data.get("active_regions", [])
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	var entries = []
	for city_id in _map_definition.cities.keys():
		if built_cities.has(city_id):
			continue
		var city = _map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if not region_active and not show_inactive:
			continue
		var cost = MapGraph.next_staged_city_cost(_map_definition, _state_data, seat_index, built_cities, staged_cities, city_id) if include_cost else -1
		entries.append({
			city_id = city_id,
			name = str(city.name),
			cost = cost,
			staged = staged_cities.has(city_id)
		})
	entries.sort_custom(func(first_entry, second_entry):
		return str(first_entry.name).naturalnocasecmp_to(str(second_entry.name)) < 0
	)
	for entry in entries:
		var current_city_id = str(entry.city_id)
		var suffix = " [Staged]" if bool(entry.staged) else (" (" + str(entry.cost) + " elektro)" if int(entry.cost) >= 0 else "")
		var city_button = VW.Chrome.styled_button(str(entry.name) + suffix, 13)
		city_button.set_meta("city_id", current_city_id)
		city_button.custom_minimum_size = Vector2(0, 32)
		city_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		city_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		VW.Chrome.pass_drag_to_scroll(city_button)
		if on_focus_callable.is_valid():
			city_button.focus_entered.connect(on_focus_callable.bind(current_city_id))
		if on_press_callable.is_valid():
			city_button.pressed.connect(on_press_callable.bind(current_city_id))
		_city_list_box.add_child(city_button)

func _pan_to_city_if_outside(city_id, left_margin = 260.0):
	if _map_definition == null:
		return
	var city = _map_definition.cities.get(city_id, null)
	if city == null or size.x <= 0 or size.y <= 0:
		return
	var screen_pos = city.position * _camera_zoom + _camera_offset
	if screen_pos.x < left_margin or screen_pos.x > size.x - 40.0 or screen_pos.y < 40.0 or screen_pos.y > size.y - 40.0:
		var visible_center_x = left_margin + max(40.0, size.x - left_margin - 40.0) * 0.5
		_camera_offset = Vector2(visible_center_x, size.y * 0.5) - city.position * _camera_zoom
		_apply_transform()
