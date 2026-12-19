extends Control

const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

const ACTION_CIRCLE_PADDING = 4.0
const MINIMUM_ARROW_LENGTH = 26.0
const ARROW_HEAD_LENGTH = 14.0
const ARROW_HEAD_WIDTH = 9.0
const BOB_AMPLITUDE = 3.0
const BOB_SPEED = 5.0
const TURN_ARROW_HEIGHT = 11.0
const TURN_ARROW_HALF_WIDTH = 7.0
const TURN_ARROW_BASE_GAP = 4.0

var _active_arrows = []
var _bob_elapsed = 0.0
var _active_turn_indicator = {
	active = false,
	seat_index = -1,
	color = Color(0.98, 0.85, 0.25, 1.0),
	rect_provider = Callable(),
	fallback_rect = Rect2()
}

func _ready():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30

func _process(delta):
	var needs_redraw = false
	if bool(_active_turn_indicator.get("active", false)):
		_bob_elapsed += delta
		needs_redraw = true
	if not _active_arrows.is_empty():
		var remaining = []
		for arrow in _active_arrows:
			arrow.elapsed = float(arrow.elapsed) + delta
			if arrow.elapsed < float(arrow.duration):
				remaining.append(arrow)
		_active_arrows = remaining
		needs_redraw = true
	if needs_redraw:
		queue_redraw()

func show_action_arrow(source_rect, target_rect, player_color_name, item_texture = null, item_size = Vector2(44, 44), target_rect_provider = Callable(), source_rect_provider = Callable()):
	if source_rect.size.x <= 0.0 or target_rect.size.x <= 0.0:
		return
	_active_arrows.clear()
	_active_arrows.append({
		source_rect = source_rect,
		target_rect = target_rect,
		target_rect_provider = target_rect_provider,
		source_rect_provider = source_rect_provider,
		color = VisualFeedbackHelpers.player_color(player_color_name, true),
		texture = item_texture,
		item_size = item_size,
		elapsed = 0.0,
		duration = max(1.9, (VW.Settings.action_transition_delay_seconds() + 0.8) if VW.Settings != null else 2.0)
	})
	queue_redraw()

func set_active_turn_indicator(seat_index, player_color_name, rect_provider = Callable(), fallback_rect = Rect2()):
	var numeric_seat = int(seat_index)
	if numeric_seat < 0:
		clear_active_turn_indicator()
		return
	_active_turn_indicator = {
		active = true,
		seat_index = numeric_seat,
		color = VisualFeedbackHelpers.player_color(player_color_name, true),
		rect_provider = rect_provider,
		fallback_rect = fallback_rect
	}
	queue_redraw()

func clear_active_turn_indicator():
	_active_turn_indicator = {
		active = false,
		seat_index = -1,
		color = Color(0.98, 0.85, 0.25, 1.0),
		rect_provider = Callable(),
		fallback_rect = Rect2()
	}
	queue_redraw()

func get_bob_offset():
	return sin(_bob_elapsed * BOB_SPEED) * BOB_AMPLITUDE

func _resolve_rect(provider, fallback_rect):
	if provider is Callable and provider.is_valid():
		var resolved = provider.call()
		if resolved is Rect2 and resolved.size.x > 0.0 and resolved.size.y > 0.0:
			return resolved
	return fallback_rect

func _circle_geometry_for_rect(target_rect):
	var center = target_rect.get_center()
	var radius = target_rect.size.length() * 0.5 + ACTION_CIRCLE_PADDING
	return { center = center, radius = radius }

func _resolve_arrow_geometry(arrow):
	var source_rect = _resolve_rect(arrow.get("source_rect_provider", Callable()), arrow.get("source_rect", Rect2()))
	var target_rect = _resolve_rect(arrow.get("target_rect_provider", Callable()), arrow.get("target_rect", Rect2()))
	if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0 or target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
		return { valid = false }
	var geometry = _circle_geometry_for_rect(target_rect)
	var target_center = geometry.center
	var target_radius = float(geometry.radius)
	var source_center = source_rect.get_center()
	var item_size = arrow.item_size
	var has_texture = arrow.texture != null
	var end_offset = target_radius + 4.0
	var is_aligned_below = abs(source_center.x - target_center.x) <= 1.0 and source_center.y >= target_center.y
	var start_offset = (item_size.y * 0.5 + 7.0) if (is_aligned_below and has_texture) else (max(item_size.x, item_size.y) * 0.45 + 6.0 if has_texture else 14.0)
	if is_aligned_below:
		var minimum_source_y = target_center.y + end_offset + MINIMUM_ARROW_LENGTH + start_offset
		if source_center.y < minimum_source_y:
			source_center.y = minimum_source_y
	var direction = target_center - source_center
	var distance = direction.length()
	var has_arrow = false
	var line_start = Vector2.ZERO
	var tip_position = Vector2.ZERO
	var shaft_end = Vector2.ZERO
	var unit_direction = Vector2.ZERO
	if distance > 8.0 and distance >= start_offset + end_offset + 10.0:
		unit_direction = direction / distance
		line_start = source_center + unit_direction * start_offset
		tip_position = target_center - unit_direction * end_offset
		shaft_end = tip_position - unit_direction * (ARROW_HEAD_LENGTH * 0.75)
		has_arrow = true
	return {
		valid = true,
		source_rect = source_rect,
		target_rect = target_rect,
		source_center = source_center,
		target_center = target_center,
		target_radius = target_radius,
		has_arrow = has_arrow,
		line_start = line_start,
		tip_position = tip_position,
		shaft_end = shaft_end,
		unit_direction = unit_direction,
		icon_rect = Rect2(source_center - item_size * 0.5, item_size)
	}

func get_active_action_circle_info():
	if _active_arrows.is_empty():
		return {
			active = false,
			center = Vector2.ZERO,
			radius = 0.0,
			target_rect = Rect2(),
			source_center = Vector2.ZERO,
			has_arrow = false,
			line_start = Vector2.ZERO,
			tip_position = Vector2.ZERO
		}
	var arrow = _active_arrows[_active_arrows.size() - 1]
	var resolved = _resolve_arrow_geometry(arrow)
	if not bool(resolved.get("valid", false)):
		return {
			active = false,
			center = Vector2.ZERO,
			radius = 0.0,
			target_rect = Rect2(),
			source_center = Vector2.ZERO,
			has_arrow = false,
			line_start = Vector2.ZERO,
			tip_position = Vector2.ZERO
		}
	return {
		active = true,
		center = resolved.target_center,
		radius = resolved.target_radius,
		target_rect = resolved.target_rect,
		source_center = resolved.source_center,
		has_arrow = resolved.has_arrow,
		line_start = resolved.line_start,
		tip_position = resolved.tip_position
	}

func get_active_turn_indicator_state():
	var bob_offset = get_bob_offset()
	if not bool(_active_turn_indicator.get("active", false)):
		return {
			visible = false,
			seat_index = -1,
			target_rect = Rect2(),
			tip_position = Vector2.ZERO,
			arrow_rect = Rect2(),
			bob_offset = bob_offset
		}
	var target_rect = _resolve_rect(_active_turn_indicator.get("rect_provider", Callable()), _active_turn_indicator.get("fallback_rect", Rect2()))
	if target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
		return {
			visible = false,
			seat_index = int(_active_turn_indicator.get("seat_index", -1)),
			target_rect = Rect2(),
			tip_position = Vector2.ZERO,
			arrow_rect = Rect2(),
			bob_offset = bob_offset
		}
	var tip_x = target_rect.get_center().x
	var tip_y = max(TURN_ARROW_HEIGHT + 2.0, target_rect.position.y - TURN_ARROW_BASE_GAP + bob_offset)
	var tip_position = Vector2(tip_x, tip_y)
	var arrow_rect = Rect2(Vector2(tip_x - TURN_ARROW_HALF_WIDTH, tip_y - TURN_ARROW_HEIGHT), Vector2(TURN_ARROW_HALF_WIDTH * 2.0, TURN_ARROW_HEIGHT))
	return {
		visible = true,
		seat_index = int(_active_turn_indicator.get("seat_index", -1)),
		target_rect = target_rect,
		tip_position = tip_position,
		arrow_rect = arrow_rect,
		bob_offset = bob_offset
	}

func _draw():
	for arrow in _active_arrows:
		var elapsed = float(arrow.elapsed)
		var duration = float(arrow.duration)
		var fade_in = clamp(elapsed / 0.16, 0.0, 1.0)
		var fade_out = clamp((duration - elapsed) / 0.35, 0.0, 1.0)
		var alpha = min(fade_in, fade_out)
		if alpha <= 0.01:
			continue

		var resolved = _resolve_arrow_geometry(arrow)
		if not bool(resolved.get("valid", false)):
			continue

		var base_color = arrow.color
		var draw_color = Color(base_color.r, base_color.g, base_color.b, alpha)
		var outline_color = Color(0.05, 0.06, 0.09, alpha * 0.9)
		var target_center = resolved.target_center
		var target_radius = float(resolved.target_radius)

		if bool(resolved.has_arrow):
			var line_start = resolved.line_start
			var tip_position = resolved.tip_position
			var shaft_end = resolved.shaft_end
			var unit_direction = resolved.unit_direction

			draw_line(line_start, shaft_end, outline_color, 7.0, true)
			draw_line(line_start, shaft_end, draw_color, 4.0, true)

			var perpendicular = Vector2(-unit_direction.y, unit_direction.x)
			var head_points = PackedVector2Array([
				tip_position,
				tip_position - unit_direction * ARROW_HEAD_LENGTH + perpendicular * ARROW_HEAD_WIDTH,
				tip_position - unit_direction * ARROW_HEAD_LENGTH - perpendicular * ARROW_HEAD_WIDTH
			])
			draw_colored_polygon(head_points, draw_color)
			draw_polyline(PackedVector2Array([head_points[0], head_points[1], head_points[2], head_points[0]]), outline_color, 2.0, true)

		draw_arc(target_center, target_radius, 0.0, TAU, 36, outline_color, 6.0, true)
		draw_arc(target_center, target_radius, 0.0, TAU, 36, draw_color, 3.5, true)

		if arrow.texture != null:
			var icon_rect = resolved.icon_rect
			draw_rect(icon_rect.grow(3.0), outline_color, true)
			draw_rect(icon_rect.grow(2.0), draw_color, false, 2.0)
			draw_texture_rect(arrow.texture, icon_rect, false, Color(1, 1, 1, alpha))

	_draw_active_turn_indicator()

func _draw_active_turn_indicator():
	var indicator_state = get_active_turn_indicator_state()
	if not bool(indicator_state.get("visible", false)):
		return
	var tip_position = indicator_state.tip_position
	var top_y = tip_position.y - TURN_ARROW_HEIGHT
	var left_point = Vector2(tip_position.x - TURN_ARROW_HALF_WIDTH, top_y)
	var right_point = Vector2(tip_position.x + TURN_ARROW_HALF_WIDTH, top_y)
	var notch_point = Vector2(tip_position.x, top_y + TURN_ARROW_HEIGHT * 0.25)
	var arrow_polygon = PackedVector2Array([tip_position, left_point, notch_point, right_point])
	var arrow_outline = PackedVector2Array([tip_position, left_point, notch_point, right_point, tip_position])
	var fill_color = _active_turn_indicator.color
	var outline_color = Color(0.05, 0.06, 0.09, 0.95)
	draw_colored_polygon(arrow_polygon, fill_color)
	draw_polyline(arrow_outline, outline_color, 2.2, true)
