extends "res://script/instance/ui/map_canvas_view.gd"

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const RIGHT_STICK_PAN_DEADZONE = 0.2
const RIGHT_STICK_PAN_SPEED = 420.0
const LEFT_STICK_ZOOM_DEADZONE = 0.25
const LEFT_STICK_ZOOM_SPEED = 1.25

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
var _map_reticle_active = false

func _on_canvas_ready():
	_create_city_list_column(240.0, 10.0, 10.0, 10.0)

	_tooltip_label = Label.new()
	_tooltip_label.position = Vector2(262, 12)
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

	_reset_cart_button = VW.Chrome.styled_button("Reset", 14)
	_reset_cart_button.custom_minimum_size = Vector2(116, 40)
	VW.Chrome.bind_action_hotkey_label(_reset_cart_button, "Reset", "reset_action")
	_reset_cart_button.pressed.connect(reset_cart)
	cart_row.add_child(_reset_cart_button)

	_purchase_button = VW.Chrome.styled_button("Purchase", 14)
	_purchase_button.custom_minimum_size = Vector2(152, 40)
	VW.Chrome.bind_action_hotkey_label(_purchase_button, "Purchase", "quick_bid")
	_purchase_button.pressed.connect(_on_purchase_pressed)
	cart_row.add_child(_purchase_button)

	_done_button = VW.Chrome.styled_button("Pass", 14)
	_done_button.custom_minimum_size = Vector2(116, 40)
	VW.Chrome.bind_action_hotkey_label(_done_button, "Pass", "pass_action")
	_done_button.pressed.connect(func():
		reset_cart()
		pass_phase_requested.emit()
	)
	cart_row.add_child(_done_button)

	_reticle_overlay = MapReticleOverlay.new()
	add_child(_reticle_overlay)
	resized.connect(_sync_reticle_overlay)
	var viewport = get_viewport()
	if viewport != null and not viewport.gui_focus_changed.is_connected(_on_viewport_focus_changed):
		viewport.gui_focus_changed.connect(_on_viewport_focus_changed)
	var focus_manager = VW.Chrome.get_focus_manager() if VW != null and VW.Chrome != null else null
	if focus_manager != null and focus_manager.has_method("register_left_stick_zoom_consumer"):
		focus_manager.register_left_stick_zoom_consumer(self)

func _exit_tree():
	var focus_manager = VW.Chrome.get_focus_manager() if VW != null and VW.Chrome != null else null
	if focus_manager != null and focus_manager.has_method("unregister_left_stick_zoom_consumer"):
		focus_manager.unregister_left_stick_zoom_consumer(self)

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
	_sync_reticle_overlay()
	queue_redraw()

func clear_staged_selection():
	reset_cart()

func reset_cart():
	_staged_cities.clear()
	_rebuild_nodes()
	_rebuild_city_list()
	_refresh_cart_bar()

func _on_purchase_pressed():
	if _staged_cities.is_empty():
		return
	var cities_to_build = _staged_cities.duplicate()
	if _map_definition != null and _state_data != null:
		var players = _state_data.get("players", [])
		var active_seat_index = GameEngine.active_seat(_state_data)
		var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
		if active_player != null:
			var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, active_seat_index, active_player.get("built_cities", []), _staged_cities)
			if bool(cart.valid) and not cart.ordered_cities.is_empty():
				cities_to_build = cart.ordered_cities.duplicate()
	_staged_cities.clear()
	_rebuild_nodes()
	_rebuild_city_list()
	_refresh_cart_bar()
	purchase_cities_requested.emit(cities_to_build)

func _toggle_stage_city(city_id):
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var was_in_city_list = current_focus != null and is_instance_valid(current_focus) and _city_list_panel != null and _city_list_panel.is_ancestor_of(current_focus)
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
			VW.Chrome.ensure_valid_focus(_city_list_panel, _done_button)
	_sync_reticle_overlay()
	city_selected.emit(city_id)

func _refresh_cart_bar():
	if _cart_bar == null or not is_instance_valid(_cart_bar):
		return
	if _map_definition == null or _state_data == null:
		_cart_bar.visible = false
		if _city_list_panel != null and is_instance_valid(_city_list_panel):
			_city_list_panel.offset_bottom = -10
		return
	var players = _state_data.get("players", [])
	var current_phase = int(_state_data.get("phase", 1))
	var active_seat_index = GameEngine.active_seat(_state_data)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_human_build = current_phase == 4 and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots"
	_cart_bar.visible = is_human_build
	if _city_list_panel != null and is_instance_valid(_city_list_panel):
		_city_list_panel.offset_bottom = -74 if is_human_build else -10
	if not is_human_build:
		return
	var existing_cities = active_player.get("built_cities", [])
	var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities)
	var elektro = int(active_player.get("elektro", 0))
	var remaining_elektro = elektro - int(cart.total_cost)
	var can_purchase = not _staged_cities.is_empty() and bool(cart.valid) and int(cart.total_cost) <= elektro
	if _staged_cities.is_empty():
		_cart_label.text = "Build Cart: Click green cities to stage (Available: " + str(elektro) + " elektro)"
	else:
		var names = []
		for item in cart.items:
			var city_entry = _map_definition.cities.get(item.city_id, null)
			var city_label = city_entry.name if city_entry != null else str(item.city_id).capitalize()
			names.append(city_label + " (" + str(item.cost) + " elektro)")
		_cart_label.text = "Staged (" + str(cart.items.size()) + "): " + ", ".join(names) + " | Total: " + str(cart.total_cost) + " elektro | Remaining: " + str(remaining_elektro) + " elektro"
	_purchase_button.disabled = not can_purchase
	_purchase_button.focus_mode = Control.FOCUS_NONE if _purchase_button.disabled else Control.FOCUS_ALL
	_reset_cart_button.disabled = _staged_cities.is_empty()
	_reset_cart_button.focus_mode = Control.FOCUS_NONE if _reset_cart_button.disabled else Control.FOCUS_ALL

func _get_visible_map_rect():
	var map_left = 0.0
	if _city_list_panel != null and is_instance_valid(_city_list_panel) and _city_list_panel.visible:
		map_left = _city_list_panel.position.x + _city_list_panel.size.x
	var map_bottom = size.y
	if _cart_bar != null and is_instance_valid(_cart_bar) and _cart_bar.visible and _cart_bar.position.y > 0.0:
		map_bottom = _cart_bar.position.y
	return Rect2(map_left, 0.0, max(1.0, size.x - map_left), max(1.0, map_bottom))

func _get_visible_map_center():
	return _get_visible_map_rect().get_center()

func _get_reticle_screen_position():
	if _map_reticle_active:
		return _get_visible_map_center()
	return world_to_screen(_cursor_world_pos)

func _sync_reticle_overlay():
	if _reticle_overlay == null or not is_instance_valid(_reticle_overlay):
		return
	var map_rect = _get_visible_map_rect()
	_reticle_overlay.position = map_rect.position
	_reticle_overlay.size = map_rect.size
	var has_target = _map_definition != null and (_map_reticle_active or _cursor_world_pos != Vector2.ZERO)
	_reticle_overlay.reticle_visible = has_target
	if has_target:
		_reticle_overlay.reticle_position = _get_reticle_screen_position()
		var city_button = _city_buttons.get(_hovered_city_id, null)
		_reticle_overlay.is_hovered = _hovered_city_id != ""
		_reticle_overlay.is_buildable = city_button != null and is_instance_valid(city_button) and not city_button.disabled
	_reticle_overlay.queue_redraw()

func _on_viewport_focus_changed(node):
	if node != null and is_instance_valid(node):
		_map_reticle_active = false
		_sync_reticle_overlay()

func _apply_transform():
	super._apply_transform()
	_sync_reticle_overlay()

func is_map_zoom_input_active():
	if not is_visible_in_tree():
		return false
	return _map_reticle_active

func apply_right_stick_pan(right_stick_axes, delta):
	if not is_visible_in_tree():
		return false
	var pan_speed = RIGHT_STICK_PAN_SPEED * delta
	var right_stick_moved = false
	if abs(right_stick_axes.x) > RIGHT_STICK_PAN_DEADZONE:
		_camera_offset.x -= right_stick_axes.x * pan_speed
		right_stick_moved = true
	if abs(right_stick_axes.y) > RIGHT_STICK_PAN_DEADZONE:
		_camera_offset.y -= right_stick_axes.y * pan_speed
		right_stick_moved = true
	if right_stick_moved:
		var viewport = get_viewport()
		var focus_owner = viewport.gui_get_focus_owner() if viewport != null else null
		_map_reticle_active = true
		if focus_owner != null and is_instance_valid(focus_owner):
			focus_owner.release_focus()
		_apply_transform()
		_cursor_world_pos = (_get_visible_map_center() - _camera_offset) / max(0.01, _camera_zoom)
		_update_hovered_city_from_cursor()
		_sync_reticle_overlay()
	return right_stick_moved

func apply_left_stick_zoom(left_stick_y, delta):
	if not is_map_zoom_input_active():
		return false
	if abs(left_stick_y) <= LEFT_STICK_ZOOM_DEADZONE:
		return false
	var previous_zoom = _camera_zoom
	var zoom_delta = -left_stick_y * LEFT_STICK_ZOOM_SPEED * delta
	_set_zoom_around_screen_point(_camera_zoom + zoom_delta, _get_visible_map_center())
	if not is_equal_approx(_camera_zoom, previous_zoom):
		_cursor_world_pos = (_get_visible_map_center() - _camera_offset) / max(0.01, _camera_zoom)
		_update_hovered_city_from_cursor()
		_sync_reticle_overlay()
		return true
	return false

func _process(delta):
	_tick_map_effects(delta)
	if not is_visible_in_tree():
		return
	var right_stick_axes = Vector2.ZERO
	var left_stick_y = 0.0
	for device_id in Input.get_connected_joypads():
		var right_x = Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_X)
		var right_y = Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_Y)
		var device_left_y = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
		if abs(right_x) > abs(right_stick_axes.x):
			right_stick_axes.x = right_x
		if abs(right_y) > abs(right_stick_axes.y):
			right_stick_axes.y = right_y
		if abs(device_left_y) > abs(left_stick_y):
			left_stick_y = device_left_y
	if abs(left_stick_y) <= 0.001 and VW != null and VW.Chrome != null:
		var focus_manager = VW.Chrome.get_focus_manager()
		if focus_manager != null and focus_manager.has_method("get_left_stick_axis_y"):
			left_stick_y = focus_manager.get_left_stick_axis_y()
	apply_right_stick_pan(right_stick_axes, delta)
	apply_left_stick_zoom(left_stick_y, delta)
	if Input.is_action_just_pressed("zoom_in"):
		_set_zoom(_camera_zoom + 0.12)
	if Input.is_action_just_pressed("zoom_out"):
		_set_zoom(_camera_zoom - 0.12)

func _unhandled_input(event):
	if not is_visible_in_tree() or event.is_echo():
		return
	if VW.Chrome.is_text_input_focused():
		return
	var viewport = get_viewport()
	var focus_owner = viewport.gui_get_focus_owner() if viewport != null else null
	if _map_reticle_active and focus_owner == null:
		if event.is_action_pressed("confirm_action") or event.is_action_pressed("ui_accept"):
			if _hovered_city_id != "" and _city_buttons.has(_hovered_city_id) and not _city_buttons[_hovered_city_id].disabled:
				_toggle_stage_city(_hovered_city_id)
			if viewport != null:
				viewport.set_input_as_handled()
			return
	if _cart_bar != null and _cart_bar.visible:
		if event.is_action_pressed("quick_bid") and _purchase_button != null and not _purchase_button.disabled:
			_on_purchase_pressed()
			if viewport != null:
				viewport.set_input_as_handled()
			return
		elif event.is_action_pressed("reset_action") and _reset_cart_button != null and not _reset_cart_button.disabled:
			reset_cart()
			if viewport != null:
				viewport.set_input_as_handled()
			return
		elif event.is_action_pressed("pass_action") and _done_button != null and not _done_button.disabled:
			reset_cart()
			pass_phase_requested.emit()
			if viewport != null:
				viewport.set_input_as_handled()
			return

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

func focus_default_control():
	if not is_visible_in_tree():
		return false
	if _city_list_box != null and is_instance_valid(_city_list_box) and _city_list_box.get_child_count() > 0:
		var first_city = _city_list_box.get_child(0)
		if first_city is Control and first_city.focus_mode != Control.FOCUS_NONE:
			first_city.grab_focus()
			return true
	if _done_button != null and is_instance_valid(_done_button) and _cart_bar != null and _cart_bar.visible:
		_done_button.grab_focus()
		return true
	return false

func _on_city_list_button_focused(city_id):
	_map_reticle_active = false
	_on_city_focus_entered(city_id)
	if _map_definition == null:
		return
	var city_object = _map_definition.cities.get(city_id, null)
	if city_object != null:
		_cursor_world_pos = city_object.position
		_hovered_city_id = city_id
		_sync_reticle_overlay()

func _on_city_list_button_pressed(city_id):
	if _city_buttons.has(city_id) and not _city_buttons[city_id].disabled:
		_toggle_stage_city(city_id)
	else:
		_on_city_focus_entered(city_id)

func _rebuild_city_list():
	if _map_definition == null or _state_data == null:
		_populate_city_list([], _staged_cities, -1, false, Callable(), Callable())
		return
	var players = _state_data.get("players", [])
	var active_seat_index = GameEngine.active_seat(_state_data)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var existing_cities = active_player.get("built_cities", []) if active_player != null else []
	_populate_city_list(
		existing_cities,
		_staged_cities,
		active_seat_index,
		true,
		Callable(self, "_on_city_list_button_focused"),
		Callable(self, "_on_city_list_button_pressed")
	)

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

	var existing_cities = active_player.get("built_cities", []) if active_player != null else []
	var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities) if is_human_build else { total_cost = 0 }
	var remaining_elektro = int(active_player.get("elektro", 0)) - int(cart.total_cost) if active_player != null else 0

	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if not region_active and not show_inactive:
			continue
		var region_info = _map_definition.regions.get(city.region_id, {})
		var region_color = Color.html(str(region_info.get("color", "#4a6fa5")))
		if not region_active:
			region_color = Color(0.25, 0.27, 0.30, 0.5)

		var is_staged = _staged_cities.has(city_id)
		var occupants = occupancy.get(city_id, [])
		var is_owned_by_active = active_player != null and (existing_cities.has(city_id) or occupants.has(active_seat_index))
		var build_cost = MapGraph.next_staged_city_cost(_map_definition, _state_data, active_seat_index, existing_cities, _staged_cities, city_id) if (is_human_build and not is_staged) else -1
		var is_buildable = is_human_build and (is_staged or (build_cost >= 0 and remaining_elektro >= build_cost))
		var border_color = region_color
		var border_width = 2
		if is_owned_by_active:
			border_color = VisualFeedbackHelpers.player_color(active_player.get("color", ""))
			border_width = 3
		elif is_staged:
			border_color = Color(0.98, 0.80, 0.22)
			border_width = 3
		elif is_buildable:
			border_color = Color(0.35, 0.92, 0.45)
		var name_color = Color(0.98, 0.86, 0.35) if is_staged else (Color(0.55, 0.96, 0.62) if is_buildable else Color(0.95, 0.92, 0.85))

		var hit_button = _create_city_plaque(city, city_id, region_active, occupants, players, Vector2(104, 46), border_color, name_color, step, border_width)
		hit_button.disabled = not is_buildable
		hit_button.focus_mode = Control.FOCUS_NONE
		hit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_buildable else Control.CURSOR_ARROW
		if is_buildable:
			hit_button.pressed.connect(func(): _toggle_stage_city(city_id))
		hit_button.mouse_entered.connect(_on_city_focused.bind(city_id))

	_apply_transform()

func _on_city_focus_entered(city_id):
	_on_city_focused(city_id)
	_pan_to_city_if_outside(city_id, 268.0)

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
