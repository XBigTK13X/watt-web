extends "res://script/instance/ui/map_canvas_view.gd"

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")

signal city_selected(city_id)

var _tooltip_label = null

func _on_canvas_ready():
	_tooltip_label = Label.new()
	_tooltip_label.position = Vector2(12, 12)
	_tooltip_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45))
	add_child(_tooltip_label)

func set_state(map_definition, game_state):
	_map_definition = map_definition
	_state_data = game_state
	_rebuild_nodes()
	_process_unseen_build_feedback(game_state)
	queue_redraw()

func _process(delta):
	_tick_map_effects(delta)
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

func _rebuild_nodes():
	_clear_city_nodes()
	if _map_definition == null or _state_data == null:
		return

	var active_regions = _state_data.get("active_regions", [])
	var occupancy = _state_data.get("city_occupancy", {})
	var players = _state_data.get("players", [])
	var current_phase = int(_state_data.get("phase", 1))
	var step = int(_state_data.get("step", 1))
	var active_seat_index = GameEngine.active_seat(_state_data)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_human_build = current_phase == 4 and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots"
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
		var build_cost = MapGraph.city_build_cost(_map_definition, _state_data, active_seat_index, city_id) if is_human_build else -1
		var is_buildable = is_human_build and build_cost >= 0 and int(active_player.get("elektro", 0)) >= build_cost
		var border_color = Color(0.35, 0.92, 0.45) if is_buildable else region_color
		var name_color = Color(0.95, 0.92, 0.85) if not is_buildable else Color(0.55, 0.96, 0.62)

		var hit_button = _create_city_plaque(city, city_id, region_active, occupants, players, Vector2(100, 40), border_color, name_color, step)
		hit_button.disabled = not is_buildable
		hit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_buildable else Control.CURSOR_ARROW
		if is_buildable:
			hit_button.pressed.connect(func(): city_selected.emit(city_id))
		hit_button.mouse_entered.connect(_on_city_focused.bind(city_id))
		hit_button.focus_entered.connect(_on_city_focus_entered.bind(city_id))

	_apply_transform()

func _on_city_focus_entered(city_id):
	_on_city_focused(city_id)
	if _map_definition == null:
		return
	var city = _map_definition.cities.get(city_id, null)
	if city == null or size.x <= 0 or size.y <= 0:
		return
	var screen_pos = city.position * _camera_zoom + _camera_offset
	if screen_pos.x < 40.0 or screen_pos.x > size.x - 40.0 or screen_pos.y < 40.0 or screen_pos.y > size.y - 40.0:
		_camera_offset = size * 0.5 - city.position * _camera_zoom
		_apply_transform()

func _on_city_focused(city_id):
	if _map_definition == null or _state_data == null:
		return
	var city = _map_definition.cities.get(city_id, null)
	if city == null:
		return
	var occupancy = _state_data.get("city_occupancy", {}).get(city_id, [])
	var step = int(_state_data.get("step", 1))
	var slot_cost_text = "Full"
	if occupancy.size() < step:
		slot_cost_text = str(10 + occupancy.size() * 5) + " Elektro"
	_tooltip_label.text = city.name + " (" + str(city.region_id).capitalize() + ") | Next slot: " + slot_cost_text
