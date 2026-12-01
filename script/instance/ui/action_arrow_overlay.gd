extends Control

const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

var _active_arrows = []

func _ready():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30

func _process(delta):
	if _active_arrows.is_empty():
		return
	var remaining = []
	for arrow in _active_arrows:
		arrow.elapsed = float(arrow.elapsed) + delta
		if arrow.elapsed < float(arrow.duration):
			remaining.append(arrow)
	_active_arrows = remaining
	queue_redraw()

func show_action_arrow(source_rect, target_rect, player_color_name, item_texture = null, item_size = Vector2(44, 44)):
	if source_rect.size.x <= 0.0 or target_rect.size.x <= 0.0:
		return
	_active_arrows.clear()
	_active_arrows.append({
		source_center = source_rect.get_center(),
		target_center = target_rect.get_center(),
		target_radius = max(target_rect.size.x, target_rect.size.y) * 0.72,
		color = VisualFeedbackHelpers.player_color(player_color_name, true),
		texture = item_texture,
		item_size = item_size,
		elapsed = 0.0,
		duration = max(1.9, (VW.Settings.action_transition_delay_seconds() + 0.8) if VW.Settings != null else 2.0)
	})
	queue_redraw()

func _draw():
	for arrow in _active_arrows:
		var elapsed = float(arrow.elapsed)
		var duration = float(arrow.duration)
		var fade_in = clamp(elapsed / 0.16, 0.0, 1.0)
		var fade_out = clamp((duration - elapsed) / 0.35, 0.0, 1.0)
		var alpha = min(fade_in, fade_out)
		if alpha <= 0.01:
			continue

		var base_color = arrow.color
		var draw_color = Color(base_color.r, base_color.g, base_color.b, alpha)
		var outline_color = Color(0.05, 0.06, 0.09, alpha * 0.9)
		var source_center = arrow.source_center
		var target_center = arrow.target_center
		var target_radius = float(arrow.target_radius)

		var direction = target_center - source_center
		var distance = direction.length()
		if distance > 8.0:
			var unit_dir = direction / distance
			var item_size = arrow.item_size
			var start_offset = max(item_size.x, item_size.y) * 0.45 + 6.0 if arrow.texture != null else 14.0
			var end_offset = target_radius + 4.0
			if distance > start_offset + end_offset + 10.0:
				var line_start = source_center + unit_dir * start_offset
				var tip_pos = target_center - unit_dir * end_offset
				var head_length = 16.0
				var head_width = 10.0
				var shaft_end = tip_pos - unit_dir * (head_length * 0.75)

				draw_line(line_start, shaft_end, outline_color, 7.0, true)
				draw_line(line_start, shaft_end, draw_color, 4.0, true)

				var perp = Vector2(-unit_dir.y, unit_dir.x)
				var head_points = PackedVector2Array([
					tip_pos,
					tip_pos - unit_dir * head_length + perp * head_width,
					tip_pos - unit_dir * head_length - perp * head_width
				])
				draw_colored_polygon(head_points, draw_color)
				draw_polyline(PackedVector2Array([head_points[0], head_points[1], head_points[2], head_points[0]]), outline_color, 2.0, true)

		draw_arc(target_center, target_radius + 2.0, 0.0, TAU, 36, outline_color, 6.0, true)
		draw_arc(target_center, target_radius + 2.0, 0.0, TAU, 36, draw_color, 3.5, true)

		if arrow.texture != null:
			var rect_size = arrow.item_size
			var icon_rect = Rect2(source_center - rect_size * 0.5, rect_size)
			draw_rect(icon_rect.grow(3.0), outline_color, true)
			draw_rect(icon_rect.grow(2.0), draw_color, false, 2.0)
			draw_texture_rect(arrow.texture, icon_rect, false, Color(1, 1, 1, alpha))
