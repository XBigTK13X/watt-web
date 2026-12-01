extends "res://script/instance/ui/map_canvas_view.gd"

signal city_build_requested(city_id)

var _selected_city_id = ""
var _inspect_label = null
var _build_button = null
var _can_build_turn = false

func _on_canvas_ready():
	_backdrop_rect.color = Color(0.06, 0.08, 0.11, 1.0)
	_camera_offset = Vector2(24, 24)

	var zoom_controls = HBoxContainer.new()
	zoom_controls.position = Vector2(12, 12)
	zoom_controls.add_theme_constant_override("separation", 8)
	add_child(zoom_controls)

	var zoom_in_button = VW.Chrome.styled_button("+", 18)
	zoom_in_button.custom_minimum_size = Vector2(48, 44)
	zoom_in_button.pressed.connect(func(): _set_zoom(_camera_zoom + 0.2))
	zoom_controls.add_child(zoom_in_button)

	var zoom_out_button = VW.Chrome.styled_button("-", 18)
	zoom_out_button.custom_minimum_size = Vector2(48, 44)
	zoom_out_button.pressed.connect(func(): _set_zoom(_camera_zoom - 0.2))
	zoom_controls.add_child(zoom_out_button)

	var reset_button = VW.Chrome.styled_button("Reset", 14)
	reset_button.custom_minimum_size = Vector2(76, 44)
	reset_button.pressed.connect(_reset_camera)
	zoom_controls.add_child(reset_button)

	var bottom_bar = VW.Chrome.panel_container(Vector2(0, 74), Color(0.10, 0.12, 0.17, 0.95), Color(0.85, 0.68, 0.25, 0.9))
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_bar.offset_top = 0
	add_child(bottom_bar)

	var bottom_row = HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(bottom_row)

	_inspect_label = Label.new()
	_inspect_label.text = "Drag to pan, pinch or +/- to zoom. Tap any city to inspect."
	_inspect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom_row.add_child(_inspect_label)

	_build_button = VW.Chrome.styled_button("Build Here", 15)
	_build_button.custom_minimum_size = Vector2(120, 42)
	_build_button.visible = false
	_build_button.pressed.connect(func():
		if _selected_city_id != "":
			city_build_requested.emit(_selected_city_id)
	)
	bottom_row.add_child(_build_button)

func update_state(public_state, private_state = {}):
	_state_data = public_state
	var phase = int(public_state.get("phase", 1))
	var active_seat = int(public_state.get("active_seat", -1))
	var client_seat = int(private_state.get("seat_index", -1))
	_can_build_turn = (phase == 4 and client_seat >= 0 and client_seat == active_seat)
	var map_id = str(public_state.get("map_id", "sample_map"))
	_map_definition = VW.Database.get_map(map_id)
	_rebuild_cities()
	if not _can_build_turn and _build_button != null:
		_build_button.visible = false
	queue_redraw()

func _reset_camera():
	_camera_offset = Vector2(24, 24)
	_camera_zoom = 1.0
	_apply_transform()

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
		var name_color = Color(0.95, 0.92, 0.85) if region_active else Color(0.55, 0.58, 0.62)
		var occupants = occupancy.get(city_id, [])
		var hit_button = _create_city_plaque(city, city_id, region_active, occupants, players, Vector2(120, 50), region_color, name_color)
		hit_button.pressed.connect(_on_city_tapped.bind(city_id))

	_apply_transform()

func _on_city_tapped(city_id):
	_selected_city_id = city_id
	if _map_definition == null:
		return
	var city = _map_definition.cities.get(city_id, null)
	if city == null:
		return
	var occupancy = _state_data.get("city_occupancy", {}).get(city_id, [])
	var step = int(_state_data.get("step", 1))
	var next_cost = "Full" if occupancy.size() >= step else (str(10 + occupancy.size() * 5) + " Elektro")
	_inspect_label.text = city.name + " (" + str(city.region_id).capitalize() + ") | Next Slot: " + next_cost + " | Built: " + str(occupancy.size()) + "/" + str(step)
	var phase = int(_state_data.get("phase", 1))
	_build_button.visible = (_can_build_turn and phase == 4 and occupancy.size() < step)
