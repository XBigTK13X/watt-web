extends Control

const DEFAULT_MAX_STARS = 5

var rating = 1
var max_stars = DEFAULT_MAX_STARS
var star_size = 16.0
var star_spacing = 4.0
var filled_color = Color(0.98, 0.80, 0.28, 1.0)
var filled_outline_color = Color(0.60, 0.43, 0.08, 1.0)
var empty_color = Color(0.16, 0.20, 0.28, 0.90)
var empty_outline_color = Color(0.40, 0.46, 0.56, 0.92)
var align_left = false

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_minimum_size()

func configure(new_rating, new_star_size = 16.0, new_star_spacing = 4.0, should_align_left = false):
	rating = clampi(int(new_rating), 1, max_stars)
	star_size = max(8.0, float(new_star_size))
	star_spacing = max(1.0, float(new_star_spacing))
	align_left = bool(should_align_left)
	_refresh_minimum_size()
	queue_redraw()

func set_rating(new_rating):
	rating = clampi(int(new_rating), 1, max_stars)
	queue_redraw()

func _refresh_minimum_size():
	var total_width = float(max_stars) * star_size + float(max(0, max_stars - 1)) * star_spacing
	custom_minimum_size = Vector2(total_width, star_size + 2.0)

func _build_star_polygon(center_position, outer_radius, inner_radius):
	var points = PackedVector2Array()
	for vertex_index in range(10):
		var angle = -PI * 0.5 + float(vertex_index) * (PI / 5.0)
		var radius = outer_radius if (vertex_index % 2 == 0) else inner_radius
		points.append(center_position + Vector2(cos(angle) * radius, sin(angle) * radius))
	return points

func _draw():
	var total_width = float(max_stars) * star_size + float(max(0, max_stars - 1)) * star_spacing
	var start_x = 0.0 if align_left else max(0.0, (size.x - total_width) * 0.5)
	var center_y = size.y * 0.5
	var outer_radius = star_size * 0.48
	var inner_radius = outer_radius * 0.43
	for star_index in range(max_stars):
		var center_x = start_x + float(star_index) * (star_size + star_spacing) + star_size * 0.5
		var star_points = _build_star_polygon(Vector2(center_x, center_y), outer_radius, inner_radius)
		var is_filled = (star_index < rating)
		draw_colored_polygon(star_points, filled_color if is_filled else empty_color)
		var outline_points = PackedVector2Array(star_points)
		outline_points.append(star_points[0])
		draw_polyline(outline_points, filled_outline_color if is_filled else empty_outline_color, 1.2, true)
