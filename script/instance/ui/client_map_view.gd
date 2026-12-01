extends "res://script/instance/ui/map_canvas_view.gd"

const MapGraph = preload("res://script/instance/rules/map_graph.gd")

signal city_build_requested(city_id)

var _selected_city_id = ""
var _inspect_label = null
var _build_button = null
var _zoom_controls = null
var _bottom_bar = null
var _can_build_turn = false
var _client_seat = -1
var _client_elektro = 0
var _client_built_cities = []
var _last_fitted_map_id = ""
var _last_fitted_regions_key = ""

func _on_canvas_ready():
	_backdrop_rect.color = Color(0.06, 0.08, 0.11, 1.0)

	_zoom_controls = HBoxContainer.new()
	_zoom_controls.position = Vector2(12, 12)
	_zoom_controls.add_theme_constant_override("separation", 8)
	add_child(_zoom_controls)

	var zoom_in_button = VW.Chrome.styled_button("+", 18)
	zoom_in_button.custom_minimum_size = Vector2(48, 44)
	zoom_in_button.pressed.connect(func(): _set_zoom(_camera_zoom + 0.2))
	_zoom_controls.add_child(zoom_in_button)

	var zoom_out_button = VW.Chrome.styled_button("-", 18)
	zoom_out_button.custom_minimum_size = Vector2(48, 44)
	zoom_out_button.pressed.connect(func(): _set_zoom(_camera_zoom - 0.2))
	_zoom_controls.add_child(zoom_out_button)

	var reset_button = VW.Chrome.styled_button("Reset", 14)
	reset_button.custom_minimum_size = Vector2(76, 44)
	reset_button.pressed.connect(_reset_camera)
	_zoom_controls.add_child(reset_button)

	_bottom_bar = VW.Chrome.panel_container(Vector2(0, 74), Color(0.10, 0.12, 0.17, 0.95), Color(0.85, 0.68, 0.25, 0.9))
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_bar.offset_top = 0
	add_child(_bottom_bar)

	var bottom_row = HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	_bottom_bar.add_child(bottom_row)

	_inspect_label = Label.new()
	_inspect_label.text = "Drag to pan, pinch or +/- to zoom. Tap any city to inspect."
	_inspect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom_row.add_child(_inspect_label)

	_build_button = VW.Chrome.styled_button("Build Here", 15)
	_build_button.custom_minimum_size = Vector2(132, 46)
	_build_button.visible = false
	_build_button.pressed.connect(func():
		if _selected_city_id != "":
			city_build_requested.emit(_selected_city_id)
	)
	bottom_row.add_child(_build_button)

	resized.connect(_on_view_resized)
	VW.Chrome.connect_layout_listener(self, _on_layout_changed)

static func compute_fit_transform(viewport_size, map_definition, active_regions = [], show_inactive = false, top_inset = 68.0, bottom_inset = 90.0, side_inset = 24.0):
	if map_definition == null or map_definition.cities.is_empty():
		return { zoom = 1.0, offset = Vector2(24, 24) }
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return { zoom = 1.0, offset = Vector2(24, 24) }

	var points = []
	for city_id in map_definition.cities.keys():
		var city = map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if region_active or show_inactive:
			points.append(city.position)
	if points.is_empty():
		for city_id in map_definition.cities.keys():
			points.append(map_definition.cities[city_id].position)

	var min_pos = points[0]
	var max_pos = points[0]
	for point in points:
		min_pos.x = min(min_pos.x, point.x)
		min_pos.y = min(min_pos.y, point.y)
		max_pos.x = max(max_pos.x, point.x)
		max_pos.y = max(max_pos.y, point.y)

	var plaque_half = Vector2(64.0, 28.0)
	min_pos -= plaque_half
	max_pos += plaque_half

	var content_size = Vector2(max(120.0, max_pos.x - min_pos.x), max(60.0, max_pos.y - min_pos.y))
	var content_center = (min_pos + max_pos) * 0.5
	var safe_width = max(120.0, viewport_size.x - side_inset * 2.0)
	var safe_height = max(120.0, viewport_size.y - top_inset - bottom_inset)
	var safe_center = Vector2(viewport_size.x * 0.5, top_inset + safe_height * 0.5)
	var fit_zoom = clamp(min(safe_width / content_size.x, safe_height / content_size.y), 0.25, 2.2)
	var fit_offset = safe_center - content_center * fit_zoom
	return { zoom = fit_zoom, offset = fit_offset }

func _on_view_resized():
	if _map_definition != null:
		_fit_camera_to_map()

func _on_layout_changed():
	if _inspect_label != null and is_instance_valid(_inspect_label):
		_inspect_label.add_theme_font_size_override("font_size", 14 if VW.is_portrait() else 16)
	if _map_definition != null:
		call_deferred("_fit_camera_to_map")

func _fit_camera_to_map():
	if _map_definition == null:
		return
	var viewport_size = size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = VW.get_viewport_size()
	var active_regions = _state_data.get("active_regions", []) if _state_data != null else []
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	var top_inset = (_zoom_controls.size.y + 20.0) if _zoom_controls != null and _zoom_controls.size.y > 0.0 else 68.0
	var bottom_inset = (_bottom_bar.size.y + 16.0) if _bottom_bar != null and _bottom_bar.size.y > 0.0 else 90.0
	var fit = compute_fit_transform(viewport_size, _map_definition, active_regions, show_inactive, top_inset, bottom_inset)
	_camera_zoom = float(fit.zoom)
	_camera_offset = fit.offset
	_apply_transform()

func _process(delta):
	_tick_map_effects(delta)

func update_state(public_state, private_state = {}):
	_state_data = public_state
	var phase = int(public_state.get("phase", 1))
	var active_seat = int(public_state.get("active_seat", -1))
	_client_seat = int(private_state.get("seat_index", -1))
	_client_elektro = int(private_state.get("elektro", 0))
	_client_built_cities = private_state.get("built_cities", []).duplicate()
	_can_build_turn = (phase == 4 and _client_seat >= 0 and _client_seat == active_seat)
	var map_id = str(public_state.get("map_id", "sample_map"))
	var regions_key = ",".join(public_state.get("active_regions", []))
	_map_definition = VW.Database.get_map(map_id)
	_rebuild_cities()
	_process_unseen_build_feedback(public_state)
	if _last_fitted_map_id != map_id or _last_fitted_regions_key != regions_key:
		_last_fitted_map_id = map_id
		_last_fitted_regions_key = regions_key
		call_deferred("_fit_camera_to_map")
	if _selected_city_id != "":
		_refresh_selected_city_ui()
	elif not _can_build_turn and _build_button != null:
		_build_button.visible = false
	queue_redraw()

func _reset_camera():
	_fit_camera_to_map()

func _client_city_build_cost(city_id):
	if _map_definition == null or _state_data == null or _client_seat < 0:
		return -1
	var occupants = _state_data.get("city_occupancy", {}).get(city_id, [])
	var step = int(_state_data.get("step", 1))
	if occupants.has(_client_seat) or occupants.size() >= step:
		return -1
	var active_regions = _state_data.get("active_regions", [])
	var connection_cost = MapGraph.shortest_connection_cost(_map_definition, _client_built_cities, city_id, active_regions)
	if connection_cost >= MapGraph.INFINITY_COST:
		return -1
	var slot_cost = 10 + occupants.size() * 5
	return connection_cost + slot_cost

func _rebuild_cities():
	_clear_city_nodes()
	if _map_definition == null or _state_data == null:
		return

	var active_regions = _state_data.get("active_regions", [])
	var occupancy = _state_data.get("city_occupancy", {})
	var players = _state_data.get("players", [])
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()

	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if not region_active and not show_inactive:
			continue
		var region_info = _map_definition.regions.get(city.region_id, {})
		var region_color = Color.html(str(region_info.get("color", "#4a6fa5")))
		var occupants = occupancy.get(city_id, [])
		var build_cost = _client_city_build_cost(city_id) if _can_build_turn else -1
		var is_buildable = _can_build_turn and build_cost >= 0 and _client_elektro >= build_cost
		var border_color = Color(0.35, 0.92, 0.45) if is_buildable else region_color
		var name_color = Color(0.55, 0.96, 0.62) if is_buildable else (Color(0.95, 0.92, 0.85) if region_active else Color(0.55, 0.58, 0.62))
		var hit_button = _create_city_plaque(city, city_id, region_active, occupants, players, Vector2(120, 50), border_color, name_color)
		hit_button.pressed.connect(_on_city_tapped.bind(city_id))

	_apply_transform()

func _on_city_tapped(city_id):
	_selected_city_id = city_id
	_refresh_selected_city_ui()

func _refresh_selected_city_ui():
	if _map_definition == null or _state_data == null or _selected_city_id == "":
		return
	var city = _map_definition.cities.get(_selected_city_id, null)
	if city == null:
		return
	var occupancy = _state_data.get("city_occupancy", {}).get(_selected_city_id, [])
	var step = int(_state_data.get("step", 1))
	var next_cost = "Full" if occupancy.size() >= step else (str(10 + occupancy.size() * 5) + " Elektro")
	_inspect_label.text = city.name + " (" + str(city.region_id).capitalize() + ") | Next Slot: " + next_cost + " | Built: " + str(occupancy.size()) + "/" + str(step)
	var phase = int(_state_data.get("phase", 1))
	var build_cost = _client_city_build_cost(_selected_city_id) if _can_build_turn else -1
	var can_build_city = _can_build_turn and phase == 4 and build_cost >= 0 and _client_elektro >= build_cost
	_build_button.visible = (_can_build_turn and phase == 4 and occupancy.size() < step)
	_build_button.disabled = not can_build_city
	_build_button.text = ("Build (" + str(build_cost) + "E)") if build_cost >= 0 else "Build Here"
