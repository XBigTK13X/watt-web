extends "res://script/instance/ui/map_canvas_view.gd"

signal city_build_requested(city_id)
signal cities_purchase_requested(city_ids)
signal pass_phase_requested()

var _selected_city_id = ""
var _inspect_label = null
var _build_button = null
var _bottom_row = null
var _cart_row = null
var _cart_buttons_row = null
var _cart_label = null
var _purchase_button = null
var _reset_cart_button = null
var _done_button = null
var _staged_cities = []
var _last_cart_phase = -1
var _last_cart_seat = -1
var _zoom_controls = null
var _zoom_in_button = null
var _zoom_out_button = null
var _reset_zoom_button = null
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
	_zoom_controls.position = Vector2(10, 10)
	_zoom_controls.add_theme_constant_override("separation", 8)
	add_child(_zoom_controls)

	_zoom_in_button = VW.Chrome.styled_button("+", 18)
	_zoom_in_button.custom_minimum_size = Vector2(48, 44)
	_zoom_in_button.pressed.connect(func(): _set_zoom_around_screen_point(_camera_zoom + 0.2, _get_zoom_focal_point()))
	_zoom_controls.add_child(_zoom_in_button)

	_zoom_out_button = VW.Chrome.styled_button("-", 18)
	_zoom_out_button.custom_minimum_size = Vector2(48, 44)
	_zoom_out_button.pressed.connect(func(): _set_zoom_around_screen_point(_camera_zoom - 0.2, _get_zoom_focal_point()))
	_zoom_controls.add_child(_zoom_out_button)

	_reset_zoom_button = VW.Chrome.styled_button("Fit View", 14)
	_reset_zoom_button.custom_minimum_size = Vector2(88, 44)
	_reset_zoom_button.clip_text = true
	_reset_zoom_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_reset_zoom_button.pressed.connect(_reset_camera)
	_zoom_controls.add_child(_reset_zoom_button)

	_bottom_bar = VW.Chrome.panel_container(Vector2(0, 74), Color(0.10, 0.12, 0.17, 0.95), Color(0.85, 0.68, 0.25, 0.9))
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_bar.offset_top = 0
	add_child(_bottom_bar)

	var bottom_vbox = VBoxContainer.new()
	bottom_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_vbox.add_theme_constant_override("separation", 6)
	_bottom_bar.add_child(bottom_vbox)

	_bottom_row = BoxContainer.new()
	_bottom_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_row.add_theme_constant_override("separation", 8)
	bottom_vbox.add_child(_bottom_row)

	_inspect_label = Label.new()
	_inspect_label.text = "Drag to pan, pinch or +/- to zoom. Tap any city to inspect."
	_inspect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bottom_row.add_child(_inspect_label)

	_build_button = VW.Chrome.styled_button("Stage City", 15)
	_build_button.custom_minimum_size = Vector2(132, 44)
	_build_button.clip_text = true
	_build_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_build_button.visible = false
	_build_button.pressed.connect(func():
		if _selected_city_id != "":
			_toggle_stage_city(_selected_city_id)
	)
	_bottom_row.add_child(_build_button)

	_cart_row = BoxContainer.new()
	_cart_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_row.add_theme_constant_override("separation", 6)
	_cart_row.visible = false
	bottom_vbox.add_child(_cart_row)

	_cart_label = Label.new()
	_cart_label.text = "Cart: Empty"
	_cart_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_label.clip_text = true
	_cart_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_cart_row.add_child(_cart_label)

	_cart_buttons_row = HBoxContainer.new()
	_cart_buttons_row.add_theme_constant_override("separation", 6)
	_cart_row.add_child(_cart_buttons_row)

	_reset_cart_button = VW.Chrome.styled_button("Reset", 14)
	_reset_cart_button.custom_minimum_size = Vector2(82, 40)
	_reset_cart_button.clip_text = true
	_reset_cart_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_reset_cart_button.pressed.connect(reset_cart)
	_cart_buttons_row.add_child(_reset_cart_button)

	_purchase_button = VW.Chrome.styled_button("Purchase", 14)
	_purchase_button.custom_minimum_size = Vector2(106, 40)
	_purchase_button.clip_text = true
	_purchase_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_purchase_button.pressed.connect(_on_purchase_pressed)
	_cart_buttons_row.add_child(_purchase_button)

	_done_button = VW.Chrome.styled_button("Pass", 14)
	_done_button.custom_minimum_size = Vector2(96, 40)
	_done_button.clip_text = true
	_done_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_done_button.pressed.connect(func():
		reset_cart()
		pass_phase_requested.emit()
	)
	_cart_buttons_row.add_child(_done_button)

	resized.connect(_on_view_resized)
	resized.connect(_sync_reticle_overlay)
	VW.Chrome.connect_layout_listener(self, _on_layout_changed)
	_sync_responsive_layout()

	_reticle_overlay = MapReticleOverlay.new()
	add_child(_reticle_overlay)
	if VW != null and VW.Chrome != null and not VW.Chrome.input_mode_changed.is_connected(_on_input_mode_changed):
		VW.Chrome.input_mode_changed.connect(_on_input_mode_changed)

func _exit_tree():
	if VW != null and VW.Chrome != null and VW.Chrome.input_mode_changed.is_connected(_on_input_mode_changed):
		VW.Chrome.input_mode_changed.disconnect(_on_input_mode_changed)

static func compute_fit_transform(viewport_size, map_definition, active_regions = [], show_inactive = false, top_inset = 68.0, bottom_inset = 90.0, side_inset = 24.0, left_inset = -1.0):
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
	var actual_left_inset = left_inset if left_inset >= 0.0 else side_inset
	var safe_width = max(120.0, viewport_size.x - actual_left_inset - side_inset)
	var safe_height = max(120.0, viewport_size.y - top_inset - bottom_inset)
	var safe_center = Vector2(actual_left_inset + safe_width * 0.5, top_inset + safe_height * 0.5)
	var fit_zoom = clamp(min(safe_width / content_size.x, safe_height / content_size.y), 0.25, 2.2)
	var fit_offset = safe_center - content_center * fit_zoom
	return { zoom = fit_zoom, offset = fit_offset }

func _sync_responsive_layout():
	var is_portrait = VW.is_portrait()
	var available_width = size.x if size.x > 0.0 else VW.get_viewport_size().x
	var left_margin = 8.0 if is_portrait else 10.0
	if _bottom_row != null and is_instance_valid(_bottom_row):
		_bottom_row.vertical = is_portrait
	if _cart_row != null and is_instance_valid(_cart_row):
		_cart_row.vertical = is_portrait
	if _cart_buttons_row != null and is_instance_valid(_cart_buttons_row):
		_cart_buttons_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_SHRINK_END
	if _build_button != null and is_instance_valid(_build_button):
		_build_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_SHRINK_END
		_build_button.custom_minimum_size = Vector2(0 if is_portrait else 132, 40 if is_portrait else 44)
	if _reset_cart_button != null and is_instance_valid(_reset_cart_button):
		_reset_cart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_SHRINK_CENTER
		_reset_cart_button.custom_minimum_size = Vector2(0 if is_portrait else 82, 38 if is_portrait else 40)
	if _purchase_button != null and is_instance_valid(_purchase_button):
		_purchase_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_SHRINK_CENTER
		_purchase_button.custom_minimum_size = Vector2(0 if is_portrait else 106, 38 if is_portrait else 40)
	if _done_button != null and is_instance_valid(_done_button):
		_done_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_SHRINK_CENTER
		_done_button.custom_minimum_size = Vector2(0 if is_portrait else 96, 38 if is_portrait else 40)
	if _zoom_controls != null and is_instance_valid(_zoom_controls):
		_zoom_controls.add_theme_constant_override("separation", 6 if is_portrait else 8)
		if _zoom_in_button != null and is_instance_valid(_zoom_in_button):
			_zoom_in_button.custom_minimum_size = Vector2(36 if is_portrait else 48, 38 if is_portrait else 44)
		if _zoom_out_button != null and is_instance_valid(_zoom_out_button):
			_zoom_out_button.custom_minimum_size = Vector2(36 if is_portrait else 48, 38 if is_portrait else 44)
		if _reset_zoom_button != null and is_instance_valid(_reset_zoom_button):
			_reset_zoom_button.text = "Fit" if is_portrait else "Fit View"
			_reset_zoom_button.custom_minimum_size = Vector2(54 if is_portrait else 88, 38 if is_portrait else 44)
		var zoom_min_size = _zoom_controls.get_combined_minimum_size()
		_zoom_controls.size = zoom_min_size
		var max_zoom_x = max(left_margin, available_width - zoom_min_size.x - left_margin)
		_zoom_controls.position = Vector2(min(left_margin, max_zoom_x), left_margin)

func _on_view_resized():
	_sync_responsive_layout()
	if _map_definition != null:
		_fit_camera_to_map()

func _on_layout_changed():
	_sync_responsive_layout()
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
	var fit = compute_fit_transform(viewport_size, _map_definition, active_regions, show_inactive, top_inset, bottom_inset, 24.0, 24.0)
	_camera_zoom = float(fit.zoom)
	_camera_offset = fit.offset
	_apply_transform()

func update_state(public_state, private_state = {}):
	_state_data = public_state
	var phase = int(public_state.get("phase", 1))
	var active_seat = int(public_state.get("active_seat", -1))
	_client_seat = int(private_state.get("seat_index", -1))
	_client_elektro = int(private_state.get("elektro", 0))
	_client_built_cities = private_state.get("built_cities", []).duplicate()
	_can_build_turn = (phase == 4 and _client_seat >= 0 and _client_seat == active_seat)
	if phase != 4 or phase != _last_cart_phase or _client_seat != _last_cart_seat:
		_staged_cities.clear()
	_last_cart_phase = phase
	_last_cart_seat = _client_seat
	var map_id = str(public_state.get("map_id", "sample_map"))
	var regions_key = ",".join(public_state.get("active_regions", []))
	_map_definition = VW.Database.get_map(map_id)
	_rebuild_cities()
	_refresh_cart_bar()
	_sync_responsive_layout()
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

func reset_cart():
	_staged_cities.clear()
	_rebuild_cities()
	_refresh_cart_bar()
	if _selected_city_id != "":
		_refresh_selected_city_ui()

func _toggle_stage_city(city_id):
	if not _can_build_turn:
		return
	if _staged_cities.has(city_id):
		_staged_cities.erase(city_id)
	else:
		var next_cost = _client_city_build_cost(city_id)
		var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, _client_seat, _client_built_cities, _staged_cities)
		if next_cost >= 0 and (_client_elektro - int(cart.total_cost)) >= next_cost:
			_staged_cities.append(city_id)
	_rebuild_cities()
	_refresh_cart_bar()
	_refresh_selected_city_ui()

func _on_purchase_pressed():
	if _staged_cities.is_empty():
		return
	var cities_to_build = _staged_cities.duplicate()
	if _map_definition != null and _state_data != null:
		var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, _client_seat, _client_built_cities, _staged_cities)
		if bool(cart.valid) and not cart.ordered_cities.is_empty():
			cities_to_build = cart.ordered_cities.duplicate()
	_staged_cities.clear()
	_rebuild_cities()
	_refresh_cart_bar()
	if _selected_city_id != "":
		_refresh_selected_city_ui()
	cities_purchase_requested.emit(cities_to_build)

func focus_default_control():
	if not is_visible_in_tree():
		return false
	if _done_button != null and is_instance_valid(_done_button) and _cart_row != null and _cart_row.visible and _done_button.focus_mode != Control.FOCUS_NONE:
		_done_button.grab_focus()
		return true
	if _zoom_in_button != null and is_instance_valid(_zoom_in_button) and _zoom_in_button.focus_mode != Control.FOCUS_NONE:
		_zoom_in_button.grab_focus()
		return true
	return false

func _get_visible_map_rect():
	var map_bottom = size.y
	if _bottom_bar != null and is_instance_valid(_bottom_bar) and _bottom_bar.visible and _bottom_bar.position.y > 0.0:
		map_bottom = _bottom_bar.position.y
	return Rect2(0.0, 0.0, max(1.0, size.x), max(1.0, map_bottom))

func _is_gamepad_reticle_enabled():
	return VW != null and VW.Chrome != null and VW.Chrome.is_gamepad_active()

func _on_input_mode_changed(_gamepad_active):
	_sync_reticle_overlay()

func _get_zoom_focal_point():
	if _is_gamepad_reticle_enabled() and _map_definition != null and _selected_city_id != "":
		var selected_city = _map_definition.cities.get(_selected_city_id, null)
		if selected_city != null:
			return world_to_screen(selected_city.position)
	return _get_visible_map_rect().get_center()

func _sync_reticle_overlay():
	if _reticle_overlay == null or not is_instance_valid(_reticle_overlay):
		return
	var map_rect = _get_visible_map_rect()
	_reticle_overlay.position = map_rect.position
	_reticle_overlay.size = map_rect.size
	var selected_city = _map_definition.cities.get(_selected_city_id, null) if (_map_definition != null and _selected_city_id != "") else null
	if selected_city == null or not _is_gamepad_reticle_enabled():
		_reticle_overlay.reticle_visible = false
	else:
		_reticle_overlay.reticle_visible = true
		_reticle_overlay.reticle_position = world_to_screen(selected_city.position)
		_reticle_overlay.is_hovered = true
		var city_button = _city_buttons.get(_selected_city_id, null)
		var buildable_now = _can_build_turn and (_staged_cities.has(_selected_city_id) or (_client_city_build_cost(_selected_city_id) >= 0))
		_reticle_overlay.is_buildable = city_button != null and is_instance_valid(city_button) and buildable_now
	_reticle_overlay.queue_redraw()

func _apply_transform():
	super._apply_transform()
	_sync_reticle_overlay()

func _refresh_cart_bar():
	if _cart_row == null or not is_instance_valid(_cart_row):
		return
	_cart_row.visible = _can_build_turn
	if not _can_build_turn:
		return
	var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, _client_seat, _client_built_cities, _staged_cities)
	var remaining_elektro = _client_elektro - int(cart.total_cost)
	var can_purchase = not _staged_cities.is_empty() and bool(cart.valid) and int(cart.total_cost) <= _client_elektro
	if _staged_cities.is_empty():
		_cart_label.text = "Cart: Tap green city + Stage (" + str(_client_elektro) + " elektro)"
	else:
		_cart_label.text = "Staged (" + str(cart.items.size()) + "): " + str(cart.total_cost) + " elektro | Remaining: " + str(remaining_elektro) + " elektro"
	_purchase_button.disabled = not can_purchase
	_reset_cart_button.disabled = _staged_cities.is_empty()

func _reset_camera():
	_fit_camera_to_map()

func _client_city_build_cost(city_id):
	return MapGraph.next_staged_city_cost(_map_definition, _state_data, _client_seat, _client_built_cities, _staged_cities, city_id)

func _rebuild_cities():
	_clear_city_nodes()
	if _map_definition == null or _state_data == null:
		return

	var active_regions = _state_data.get("active_regions", [])
	var occupancy = _state_data.get("city_occupancy", {})
	var players = _state_data.get("players", [])
	var step = int(_state_data.get("step", 1))
	var active_seat_index = int(_state_data.get("active_seat", -1))
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var show_inactive = VW.Settings != null and VW.Settings.show_inactive_regions()

	for city_id in _map_definition.cities.keys():
		var city = _map_definition.cities[city_id]
		var region_active = active_regions.is_empty() or active_regions.has(city.region_id)
		if not region_active and not show_inactive:
			continue
		var region_info = _map_definition.regions.get(city.region_id, {})
		var region_color = Color.html(str(region_info.get("color", "#4a6fa5")))
		var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, _client_seat, _client_built_cities, _staged_cities) if _can_build_turn else { total_cost = 0 }
		var remaining_elektro = _client_elektro - int(cart.total_cost)
		var is_staged = _staged_cities.has(city_id)
		var occupants = occupancy.get(city_id, [])
		var is_owned_by_active = active_player != null and occupants.has(active_seat_index)
		var build_cost = _client_city_build_cost(city_id) if (_can_build_turn and not is_staged) else -1
		var is_buildable = _can_build_turn and (is_staged or (build_cost >= 0 and remaining_elektro >= build_cost))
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
		var name_color = Color(0.98, 0.86, 0.35) if is_staged else (Color(0.55, 0.96, 0.62) if is_buildable else (Color(0.95, 0.92, 0.85) if region_active else Color(0.55, 0.58, 0.62)))
		var hit_button = _create_city_plaque(city, city_id, region_active, occupants, players, Vector2(120, 50), border_color, name_color, step, border_width)
		hit_button.focus_mode = Control.FOCUS_NONE
		hit_button.pressed.connect(_on_city_tapped.bind(city_id))

	_apply_transform()

func _on_city_tapped(city_id):
	_selected_city_id = city_id
	_refresh_selected_city_ui()
	_sync_reticle_overlay()

func _refresh_selected_city_ui():
	if _map_definition == null or _state_data == null or _selected_city_id == "":
		return
	var city = _map_definition.cities.get(_selected_city_id, null)
	if city == null:
		return
	var occupancy = _state_data.get("city_occupancy", {}).get(_selected_city_id, [])
	var step = int(_state_data.get("step", 1))
	var full_slot_costs = MapGraph.get_city_slot_costs(_map_definition, _selected_city_id)
	var slot_min_steps = MapGraph.get_city_slot_min_steps(_map_definition, _selected_city_id)
	var total_slots = full_slot_costs.size()
	var next_open_cost = MapGraph.get_next_open_slot_cost(_map_definition, _selected_city_id, occupancy.size(), step)
	var next_cost = "Full"
	if occupancy.size() < total_slots:
		if next_open_cost >= 0:
			next_cost = str(next_open_cost) + " Elektro"
		else:
			var next_slot_index = occupancy.size()
			var next_min_step = int(slot_min_steps[next_slot_index]) if next_slot_index < slot_min_steps.size() else next_slot_index + 1
			next_cost = "Locked until Step " + str(next_min_step)
	var inspect_text = city.name + " (" + str(city.region_id).capitalize() + ") | Next Slot: " + next_cost + " | Built: " + str(occupancy.size()) + "/" + str(total_slots)
	var district_cost_value = MapGraph.get_city_district_cost(_map_definition, _selected_city_id)
	if district_cost_value > 0:
		inspect_text += " | District Cost: " + str(district_cost_value) + " Elektro"
	if MapGraph.is_small_district(_map_definition, _selected_city_id):
		inspect_text += " | Small District"
	if MapGraph.is_starting_city(_map_definition, _selected_city_id):
		inspect_text += " | Starting City"
	var blocked_cities = _state_data.get("blocked_cities", {}) if _state_data != null else {}
	var blocked_entry = blocked_cities.get(str(_selected_city_id), null)
	if typeof(blocked_entry) == TYPE_DICTIONARY and not blocked_entry.is_empty():
		inspect_text += " | Blocked (" + str(blocked_entry.get("block_group", "neutral")) + " house)"
	if MapGraph.uses_transit_cost(_map_definition) and occupancy.is_empty():
		var printed_building_cost = MapGraph.get_next_open_slot_cost(_map_definition, _selected_city_id, occupancy.size(), step)
		if printed_building_cost >= 0:
			if _client_built_cities.is_empty():
				inspect_text += " | First house: building cost " + str(printed_building_cost) + "E"
			else:
				var path_result = MapGraph.shortest_connection_path(_map_definition, _client_built_cities, _selected_city_id, _state_data.get("active_regions", []))
				if int(path_result.cost) < MapGraph.INFINITY_COST:
					var resolved_path = path_result.path
					var transit_spaces = int(path_result.get("transit_spaces", max(0, resolved_path.size() - 2)))
					var transit_total = transit_spaces * MapGraph.transit_space_cost() + printed_building_cost
					inspect_text += " | Transit " + str(transit_spaces) + " space(s) (" + str(transit_spaces * MapGraph.transit_space_cost()) + "E) + building " + str(printed_building_cost) + "E = " + str(transit_total) + "E"
	_inspect_label.text = inspect_text
	var phase = int(_state_data.get("phase", 1))
	var is_staged = _staged_cities.has(_selected_city_id)
	var cart = MapGraph.calculate_staged_cart(_map_definition, _state_data, _client_seat, _client_built_cities, _staged_cities) if _can_build_turn else { total_cost = 0 }
	var remaining_elektro = _client_elektro - int(cart.total_cost)
	var build_cost = _client_city_build_cost(_selected_city_id) if (_can_build_turn and not is_staged) else -1
	var can_build_city = _can_build_turn and phase == 4 and (is_staged or (build_cost >= 0 and remaining_elektro >= build_cost))
	_build_button.visible = (_can_build_turn and phase == 4 and (is_staged or occupancy.size() < total_slots))
	_build_button.disabled = not can_build_city
	if is_staged:
		_build_button.text = "Unstage"
	elif build_cost >= 0:
		_build_button.text = "Stage (" + str(build_cost) + " elektro)"
	else:
		_build_button.text = "Stage City"
