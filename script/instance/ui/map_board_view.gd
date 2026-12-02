extends "res://script/instance/ui/map_canvas_view.gd"

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")

signal city_selected(city_id)
signal purchase_cities_requested(city_ids)
signal pass_phase_requested()

var _tooltip_label = null
var _cart_bar = null
var _cart_label = null
var _purchase_button = null
var _reset_cart_button = null
var _done_button = null
var _staged_cities = []
var _last_cart_seat = -1
var _last_cart_phase = -1
var _cursor_world_pos = Vector2.ZERO
var _hovered_city_id = ""
var _city_list_panel = null
var _city_list_box = null
var _city_list_toggle = null
var _city_list_sort_button = null
var _city_list_visible = false
var _city_list_sort_by_cost = false

func _on_canvas_ready():
	_tooltip_label = Label.new()
	_tooltip_label.position = Vector2(12, 12)
	_tooltip_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45))
	add_child(_tooltip_label)

	_cart_bar = VW.Chrome.panel_container(Vector2(0, 62), Color(0.09, 0.12, 0.17, 0.94), Color(0.85, 0.68, 0.25, 0.9))
	_cart_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cart_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cart_bar.offset_top = 0
	_cart_bar.visible = false
	add_child(_cart_bar)

	var cart_row = HBoxContainer.new()
	cart_row.add_theme_constant_override("separation", 10)
	_cart_bar.add_child(cart_row)

	_cart_label = Label.new()
	_cart_label.text = "Tap buildable cities to stage"
	_cart_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cart_label.clip_text = true
	_cart_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cart_row.add_child(_cart_label)

	_purchase_button = VW.Chrome.styled_button("Purchase", 14)
	_purchase_button.custom_minimum_size = Vector2(120, 40)
	_purchase_button.pressed.connect(_on_purchase_pressed)
	cart_row.add_child(_purchase_button)

	_reset_cart_button = VW.Chrome.styled_button("Reset", 14)
	_reset_cart_button.custom_minimum_size = Vector2(96, 40)
	_reset_cart_button.pressed.connect(reset_cart)
	cart_row.add_child(_reset_cart_button)

	_done_button = VW.Chrome.styled_button("Done Building", 14)
	_done_button.custom_minimum_size = Vector2(140, 40)
	_done_button.pressed.connect(func():
		reset_cart()
		pass_phase_requested.emit()
	)
	cart_row.add_child(_done_button)

	_city_list_toggle = VW.Chrome.styled_button("City List", 14)
	_city_list_toggle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_city_list_toggle.offset_left = -126
	_city_list_toggle.offset_top = 10
	_city_list_toggle.offset_right = -12
	_city_list_toggle.offset_bottom = 48
	_city_list_toggle.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_city_list_toggle)
	_city_list_toggle.pressed.connect(_toggle_city_list_panel)
	add_child(_city_list_toggle)

	_city_list_panel = VW.Chrome.panel_container(Vector2(260, 0), Color(0.08, 0.10, 0.15, 0.94), Color(0.45, 0.56, 0.72, 0.85))
	_city_list_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_city_list_panel.offset_left = -272
	_city_list_panel.offset_top = 56
	_city_list_panel.offset_right = -12
	_city_list_panel.offset_bottom = -74
	_city_list_panel.visible = false
	add_child(_city_list_panel)

	var list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	_city_list_panel.add_child(list_vbox)

	var list_header = HBoxContainer.new()
	list_header.add_theme_constant_override("separation", 6)
	list_vbox.add_child(list_header)

	var list_title = Label.new()
	list_title.text = "Cities"
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_title.add_theme_font_size_override("font_size", 15)
	list_header.add_child(list_title)

	_city_list_sort_button = VW.Chrome.styled_button("Sort: A-Z", 12)
	_city_list_sort_button.custom_minimum_size = Vector2(92, 30)
	_city_list_sort_button.pressed.connect(func():
		_city_list_sort_by_cost = not _city_list_sort_by_cost
		_city_list_sort_button.text = "Sort: Cost" if _city_list_sort_by_cost else "Sort: A-Z"
		_rebuild_city_list()
	)
	list_header.add_child(_city_list_sort_button)

	var list_scroll = ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(list_scroll, false, true)
	list_vbox.add_child(list_scroll)

	_city_list_box = VBoxContainer.new()
	_city_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_city_list_box.add_theme_constant_override("separation", 4)
	list_scroll.add_child(_city_list_box)

func set_state(map_definition, game_state):
	_map_definition = map_definition
	_state_data = game_state
	var current_phase = int(_state_data.get("phase", 1)) if _state_data != null else 1
	var active_seat = GameEngine.active_seat(_state_data) if _state_data != null else -1
	if current_phase != 4 or current_phase != _last_cart_phase or active_seat != _last_cart_seat:
		_staged_cities.clear()
	_last_cart_phase = current_phase
	_last_cart_seat = active_seat
	_rebuild_nodes()
	_rebuild_city_list()
	_refresh_cart_bar()
	if _cursor_world_pos == Vector2.ZERO and _map_definition != null and not _map_definition.cities.is_empty():
		var sum_pos = Vector2.ZERO
		for city in _map_definition.cities.values():
			sum_pos += city.position
		_cursor_world_pos = sum_pos / float(_map_definition.cities.size())
	_process_unseen_build_feedback(game_state)
	queue_redraw()

func reset_cart():
	_staged_cities.clear()
	_rebuild_nodes()
	_rebuild_city_list()
	_refresh_cart_bar()

func _on_purchase_pressed():
	if _staged_cities.is_empty():
		return
	var cities_to_build = _staged_cities.duplicate()
	_staged_cities.clear()
	_rebuild_nodes()
	_rebuild_city_list()
	_refresh_cart_bar()
	purchase_cities_requested.emit(cities_to_build)

func _toggle_stage_city(city_id):
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var was_in_city_list = current_focus != null and is_instance_valid(current_focus) and _city_list_panel != null and _city_list_panel.is_ancestor_of(current_focus)
	var was_on_plaque = current_focus != null and is_instance_valid(current_focus) and _canvas != null and _canvas.is_ancestor_of(current_focus)
	if _staged_cities.has(city_id):
		_staged_cities.erase(city_id)
	else:
		_staged_cities.append(city_id)
	_rebuild_nodes()
	_rebuild_city_list()
	_refresh_cart_bar()
	if was_in_city_list:
		var restored_btn = null
		if _city_list_box != null and is_instance_valid(_city_list_box):
			for child in _city_list_box.get_children():
				if child.has_meta("city_id") and str(child.get_meta("city_id")) == str(city_id):
					restored_btn = child
					break
		if restored_btn != null and is_instance_valid(restored_btn):
			restored_btn.call_deferred("grab_focus")
		else:
			VW.Chrome.ensure_valid_focus(_city_list_panel, _city_list_toggle)
	elif was_on_plaque:
		var plaque_btn = _city_buttons.get(city_id, null)
		if VW.Chrome.is_control_focusable(plaque_btn):
			plaque_btn.call_deferred("grab_focus")
		else:
			VW.Chrome.ensure_valid_focus(self, _city_list_toggle)
	city_selected.emit(city_id)

func _refresh_cart_bar():
	if _cart_bar == null or not is_instance_valid(_cart_bar):
		return
	if _map_definition == null or _state_data == null:
		_cart_bar.visible = false
		return
	var players = _state_data.get("players", [])
	var current_phase = int(_state_data.get("phase", 1))
	var active_seat_index = GameEngine.active_seat(_state_data)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_human_build = current_phase == 4 and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots"
	_cart_bar.visible = is_human_build
	if not is_human_build:
		return
	var existing_cities = active_player.get("built_cities", [])
	var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities)
	var elektro = int(active_player.get("elektro", 0))
	var can_purchase = not _staged_cities.is_empty() and bool(cart.valid) and int(cart.total_cost) <= elektro
	if _staged_cities.is_empty():
		_cart_label.text = "Build Cart: Click green cities to stage (Available: " + str(elektro) + " elektro)"
	else:
		var names = []
		for item in cart.items:
			var city_obj = _map_definition.cities.get(item.city_id, null)
			var city_label = city_obj.name if city_obj != null else str(item.city_id).capitalize()
			names.append(city_label + " (" + str(item.cost) + " elektro)")
		_cart_label.text = "Staged (" + str(cart.items.size()) + "): " + ", ".join(names) + " | Total: " + str(cart.total_cost) + " elektro"
	_purchase_button.disabled = not can_purchase
	_purchase_button.focus_mode = Control.FOCUS_NONE if _purchase_button.disabled else Control.FOCUS_ALL
	_reset_cart_button.disabled = _staged_cities.is_empty()
	_reset_cart_button.focus_mode = Control.FOCUS_NONE if _reset_cart_button.disabled else Control.FOCUS_ALL

func _process(delta):
	_tick_map_effects(delta)
	if not is_visible_in_tree():
		return
	var viewport = get_viewport()
	var focus_owner = viewport.gui_get_focus_owner() if viewport != null else null
	var reticle_mode = not _city_list_visible and (
		focus_owner == null or not is_instance_valid(focus_owner) or (
			focus_owner != _city_list_toggle
			and not (_city_list_panel != null and _city_list_panel.is_ancestor_of(focus_owner))
			and not (_cart_bar != null and _cart_bar.is_ancestor_of(focus_owner))
			and not (focus_owner is TabBar)
			and is_ancestor_of(focus_owner)
		)
	)
	var pan_speed = 420.0 * delta
	var cursor_speed = 380.0 * delta
	var moved = false
	var cursor_moved = false
	if reticle_mode:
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
	for device_id in Input.get_connected_joypads():
		var right_x = Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_X)
		var right_y = Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_Y)
		if abs(right_x) > 0.2:
			_camera_offset.x -= right_x * pan_speed
			moved = true
		if abs(right_y) > 0.2:
			_camera_offset.y -= right_y * pan_speed
			moved = true
		if reticle_mode:
			var left_x = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X)
			var left_y = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
			if abs(left_x) > 0.22:
				_cursor_world_pos.x += left_x * cursor_speed
				cursor_moved = true
			if abs(left_y) > 0.22:
				_cursor_world_pos.y += left_y * cursor_speed
				cursor_moved = true
	if Input.is_action_just_pressed("zoom_in"):
		_set_zoom(_camera_zoom + 0.12)
	if Input.is_action_just_pressed("zoom_out"):
		_set_zoom(_camera_zoom - 0.12)
	if moved:
		_apply_transform()
	if cursor_moved:
		_update_hovered_city_from_cursor()
		queue_redraw()

func _draw():
	super._draw()
	if _map_definition == null or _cursor_world_pos == Vector2.ZERO:
		return
	var screen_pos = _cursor_world_pos * _camera_zoom + _camera_offset
	var reticle_color = Color(0.98, 0.84, 0.30, 0.92) if _hovered_city_id == "" else Color(0.35, 0.96, 0.50, 0.98)
	draw_arc(screen_pos, 18.0, 0.0, TAU, 24, reticle_color, 2.2, true)
	draw_line(screen_pos + Vector2(-24, 0), screen_pos + Vector2(-10, 0), reticle_color, 2.0)
	draw_line(screen_pos + Vector2(10, 0), screen_pos + Vector2(24, 0), reticle_color, 2.0)
	draw_line(screen_pos + Vector2(0, -24), screen_pos + Vector2(0, -10), reticle_color, 2.0)
	draw_line(screen_pos + Vector2(0, 10), screen_pos + Vector2(0, 24), reticle_color, 2.0)

func _unhandled_input(event):
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("confirm_action") and _hovered_city_id != "":
		if _city_buttons.has(_hovered_city_id) and not _city_buttons[_hovered_city_id].disabled:
			_toggle_stage_city(_hovered_city_id)
			get_viewport().set_input_as_handled()

func _update_hovered_city_from_cursor():
	if _map_definition == null:
		_hovered_city_id = ""
		return
	var best_id = ""
	var best_dist = 56.0
	for city_id in _city_buttons.keys():
		var city = _map_definition.cities.get(city_id, null)
		if city == null:
			continue
		var dist = city.position.distance_to(_cursor_world_pos)
		if dist < best_dist:
			best_dist = dist
			best_id = city_id
	_hovered_city_id = best_id
	if _hovered_city_id != "":
		_on_city_focused(_hovered_city_id)

func is_city_list_open():
	return _city_list_visible

func close_city_list():
	if not _city_list_visible:
		return
	_city_list_visible = false
	if _city_list_panel != null and is_instance_valid(_city_list_panel):
		_city_list_panel.visible = false
	if _city_list_toggle != null and is_instance_valid(_city_list_toggle):
		_city_list_toggle.call_deferred("grab_focus")

func _toggle_city_list_panel():
	_city_list_visible = not _city_list_visible
	if _city_list_panel != null and is_instance_valid(_city_list_panel):
		_city_list_panel.visible = _city_list_visible
	if _city_list_visible:
		_rebuild_city_list()
		if _city_list_box != null and _city_list_box.get_child_count() > 0:
			var first = _city_list_box.get_child(0)
			if first is Control and first.focus_mode != Control.FOCUS_NONE:
				first.call_deferred("grab_focus")

func focus_default_control():
	if not is_visible_in_tree():
		return false
	if _city_list_toggle != null and is_instance_valid(_city_list_toggle):
		_city_list_toggle.grab_focus()
		return true
	return false

func _rebuild_city_list():
	if _city_list_box == null or not is_instance_valid(_city_list_box):
		return
	for child in _city_list_box.get_children():
		_city_list_box.remove_child(child)
		child.queue_free()
	if _map_definition == null or _state_data == null:
		return
	var active_regions = _state_data.get("active_regions", [])
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()
	var players = _state_data.get("players", [])
	var active_seat_index = GameEngine.active_seat(_state_data)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var existing_cities = active_player.get("built_cities", []) if active_player != null else []
	var entries = []
	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if not region_active and not show_inactive:
			continue
		var cost = MapGraph.next_staged_city_cost(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities, city_id)
		entries.append({
			city_id = city_id,
			name = str(city.name),
			cost = cost,
			staged = _staged_cities.has(city_id)
		})
	entries.sort_custom(func(a, b):
		if _city_list_sort_by_cost:
			var cost_a = int(a.cost) if int(a.cost) >= 0 else 99999
			var cost_b = int(b.cost) if int(b.cost) >= 0 else 99999
			if cost_a != cost_b:
				return cost_a < cost_b
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0
	)
	for entry in entries:
		var cid = str(entry.city_id)
		var suffix = " [Staged]" if bool(entry.staged) else (" (" + str(entry.cost) + " elektro)" if int(entry.cost) >= 0 else "")
		var btn = VW.Chrome.styled_button(str(entry.name) + suffix, 13)
		btn.set_meta("city_id", cid)
		btn.custom_minimum_size = Vector2(0, 32)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		VW.Chrome.pass_drag_to_scroll(btn)
		btn.focus_entered.connect(func():
			_on_city_focus_entered(cid)
			var city_obj = _map_definition.cities.get(cid, null)
			if city_obj != null:
				_cursor_world_pos = city_obj.position
				_hovered_city_id = cid
				queue_redraw()
		)
		btn.pressed.connect(func():
			if _city_buttons.has(cid) and not _city_buttons[cid].disabled:
				_toggle_stage_city(cid)
			else:
				_on_city_focus_entered(cid)
		)
		_city_list_box.add_child(btn)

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

		var existing_cities = active_player.get("built_cities", []) if active_player != null else []
		var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities) if is_human_build else { total_cost = 0 }
		var remaining_elektro = int(active_player.get("elektro", 0)) - int(cart.total_cost) if active_player != null else 0
		var is_staged = _staged_cities.has(city_id)
		var occupants = occupancy.get(city_id, [])
		var build_cost = MapGraph.next_staged_city_cost(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities, city_id) if (is_human_build and not is_staged) else -1
		var is_buildable = is_human_build and (is_staged or (build_cost >= 0 and remaining_elektro >= build_cost))
		var border_color = Color(0.98, 0.80, 0.22) if is_staged else (Color(0.35, 0.92, 0.45) if is_buildable else region_color)
		var name_color = Color(0.98, 0.86, 0.35) if is_staged else (Color(0.95, 0.92, 0.85) if not is_buildable else Color(0.55, 0.96, 0.62))

		var hit_button = _create_city_plaque(city, city_id, region_active, occupants, players, Vector2(100, 40), border_color, name_color, step)
		hit_button.disabled = not is_buildable
		hit_button.focus_mode = Control.FOCUS_ALL if is_buildable else Control.FOCUS_NONE
		hit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_buildable else Control.CURSOR_ARROW
		if is_buildable:
			hit_button.pressed.connect(func(): _toggle_stage_city(city_id))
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
