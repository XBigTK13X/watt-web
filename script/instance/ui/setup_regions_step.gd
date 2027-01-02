extends VBoxContainer

signal validity_changed(is_valid)

const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const RegionPickerMapView = preload("res://script/instance/ui/region_picker_map_view.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")

const DISTINCT_REGION_COLORS = {
	"#3a7ca5": "#2566a8",
	"#8f5d9c": "#7b3fa0",
	"#d97724": "#d96b18",
	"#c94c4c": "#c43535",
	"#4a8f5c": "#298548",
	"#c7a328": "#cfa219"
}

var title_label = null
var status_label = null
var warning_label = null
var auto_select_button = null
var region_buttons_list = null
var region_picker_map = null
var region_buttons = {}
var chosen_regions = []
var required_region_count = 3
var preblock_mode = false
var blocked_cities = {}
var block_color_keys = []
var active_block_color = ""
var clear_blocks_button = null
var _preblock_quota_label = null

var _split_container = null
var _left_column = null
var _map_definition = null
var _configured_map_id = ""
var _configured_seat_count = 0
var _configured_ruleset = ""
var _region_warning_sequence = 0
var _selected_style = null
var _unselected_style = null
var _hover_style = null

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_init_button_styles()
	_build_ui()

func _init_button_styles():
	_selected_style = StyleBoxFlat.new()
	_selected_style.bg_color = Color(0.86, 0.66, 0.18, 1.0)
	_selected_style.border_color = Color(1.0, 0.90, 0.48, 1.0)
	_selected_style.set_border_width_all(2)
	_selected_style.set_corner_radius_all(4)
	_selected_style.set_content_margin_all(8)

	_unselected_style = StyleBoxFlat.new()
	_unselected_style.bg_color = Color(0.13, 0.16, 0.22, 0.92)
	_unselected_style.border_color = Color(0.32, 0.38, 0.48, 0.85)
	_unselected_style.set_border_width_all(1)
	_unselected_style.set_corner_radius_all(4)
	_unselected_style.set_content_margin_all(8)

	_hover_style = StyleBoxFlat.new()
	_hover_style.bg_color = Color(0.20, 0.25, 0.34, 0.96)
	_hover_style.border_color = Color(0.55, 0.62, 0.74, 0.95)
	_hover_style.set_border_width_all(1)
	_hover_style.set_corner_radius_all(4)
	_hover_style.set_content_margin_all(8)

func _build_ui():
	title_label = Label.new()
	title_label.text = "Select Active Regions"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 20)
	add_child(title_label)

	_split_container = BoxContainer.new()
	_split_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split_container.add_theme_constant_override("separation", 16)
	add_child(_split_container)

	_left_column = VBoxContainer.new()
	_left_column.custom_minimum_size = Vector2(250, 0)
	_left_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_column.add_theme_constant_override("separation", 10)
	_split_container.add_child(_left_column)

	auto_select_button = VW.Chrome.styled_button("Auto Select", 16)
	auto_select_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_select_button.custom_minimum_size = Vector2(220, 42)
	auto_select_button.pressed.connect(auto_select_regions)
	_left_column.add_child(auto_select_button)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll, false, true)
	_left_column.add_child(scroll)

	region_buttons_list = VBoxContainer.new()
	region_buttons_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	region_buttons_list.add_theme_constant_override("separation", 8)
	scroll.add_child(region_buttons_list)

	warning_label = Label.new()
	warning_label.text = ""
	warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning_label.custom_minimum_size = Vector2(0, 38)
	warning_label.add_theme_font_size_override("font_size", 14)
	warning_label.add_theme_color_override("font_color", Color(0.98, 0.55, 0.35))
	_left_column.add_child(warning_label)

	var right_column = VBoxContainer.new()
	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.add_theme_constant_override("separation", 8)
	_split_container.add_child(right_column)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 17)
	right_column.add_child(status_label)

	var map_frame = VW.Chrome.panel_container(Vector2(300, 260), Color(0.06, 0.08, 0.11, 0.96), Color(0.32, 0.38, 0.48, 0.85))
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.add_child(map_frame)

	region_picker_map = RegionPickerMapView.new()
	region_picker_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	region_picker_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	region_picker_map.set_interactive(true)
	region_picker_map.region_clicked.connect(_on_map_region_clicked)
	region_picker_map.city_clicked.connect(_on_map_city_clicked)
	map_frame.add_child(region_picker_map)

func update_responsive_layout():
	if _split_container == null or not is_instance_valid(_split_container):
		return
	var is_portrait = VW.is_portrait()
	_split_container.vertical = is_portrait
	if _left_column != null and is_instance_valid(_left_column):
		_left_column.custom_minimum_size = Vector2(0, 210) if is_portrait else Vector2(250, 0)
		_left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL

func focus_default_control():
	if auto_select_button != null and is_instance_valid(auto_select_button):
		auto_select_button.call_deferred("grab_focus")

func configure(map_definition, seat_count, preserve_if_matching = true, ruleset_id = "original"):
	var next_map_id = map_definition.id if map_definition != null else ""
	var normalized_ruleset = str(ruleset_id).strip_edges().to_lower()
	var count_info = MatchSetupRules._player_count_info(map_definition, seat_count, ruleset_id)
	var next_required_count = min(int(count_info.get("regions", 3)), map_definition.regions.size() if map_definition != null else 3)
	var next_preblock_mode = MatchSetupRules.preblock_enabled_for_map(map_definition, seat_count, ruleset_id)
	var should_preserve = (
		preserve_if_matching
		and next_map_id == _configured_map_id
		and int(seat_count) == _configured_seat_count
		and next_required_count == required_region_count
		and next_preblock_mode == preblock_mode
		and _are_regions_all_in_map(map_definition, chosen_regions)
	)
	var same_preblock_identity = (
		next_map_id == _configured_map_id
		and int(seat_count) == _configured_seat_count
		and normalized_ruleset == _configured_ruleset
	)
	_map_definition = map_definition
	_configured_map_id = next_map_id
	_configured_seat_count = int(seat_count)
	_configured_ruleset = normalized_ruleset
	required_region_count = next_required_count
	preblock_mode = next_preblock_mode

	if not should_preserve:
		chosen_regions.clear()
	if not preblock_mode or not same_preblock_identity:
		blocked_cities.clear()
	block_color_keys = ManhattanRules.neutral_color_keys(seat_count) if preblock_mode else []
	if preblock_mode and (active_block_color == "" or not block_color_keys.has(active_block_color)):
		active_block_color = str(block_color_keys[0]) if not block_color_keys.is_empty() else ""

	region_buttons.clear()
	_preblock_quota_label = null
	_show_warning("")
	var map_name = map_definition.display_name if map_definition != null else next_map_id
	if preblock_mode:
		var block_total = ManhattanRules.expected_neutral_block_count(seat_count)
		title_label.text = "Block " + str(block_total) + " Spaces (" + map_name + ") - " + str(block_color_keys.size()) + " neutral color(s)"
		auto_select_button.text = "Auto-Block"
	else:
		auto_select_button.text = "Auto Select"
		if AustraliaRules.allow_non_adjacent_regions_for_map(map_definition):
			title_label.text = "Select " + str(required_region_count) + " Regions (" + map_name + ") - non-adjacent allowed"
		else:
			title_label.text = "Select " + str(required_region_count) + " Contiguous Regions (" + map_name + ")"

	for child in region_buttons_list.get_children():
		region_buttons_list.remove_child(child)
		child.queue_free()

	if map_definition != null:
		var region_keys = map_definition.regions.keys()
		region_keys.sort()
		if preblock_mode:
			if chosen_regions.is_empty() and not region_keys.is_empty():
				chosen_regions.append(str(region_keys[0]))
			for color_index in range(block_color_keys.size()):
				var color_key = str(block_color_keys[color_index])
				var color_button = Button.new()
				color_button.toggle_mode = true
				color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				color_button.custom_minimum_size = Vector2(210, 40)
				color_button.text = "Neutral Color " + str(color_index + 1)
				color_button.set_pressed_no_signal(color_key == active_block_color)
				VW.Chrome.attach_focus_ring(color_button)
				color_button.toggled.connect(_on_block_color_toggled.bind(color_key, color_button))
				_apply_button_visual(color_button, color_key == active_block_color)
				region_buttons_list.add_child(color_button)
				region_buttons[color_key] = color_button
			_preblock_quota_label = Label.new()
			_preblock_quota_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_preblock_quota_label.add_theme_font_size_override("font_size", 13)
			_preblock_quota_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 0.95))
			region_buttons_list.add_child(_preblock_quota_label)
			clear_blocks_button = VW.Chrome.styled_button("Clear Blocks", 14)
			clear_blocks_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clear_blocks_button.pressed.connect(clear_preblock)
			region_buttons_list.add_child(clear_blocks_button)
		else:
			clear_blocks_button = null
			for region_id in region_keys:
				var region_name = region_display_name(map_definition, region_id)
				var is_selected = chosen_regions.has(region_id)
				var region_button = Button.new()
				region_button.toggle_mode = true
				region_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				region_button.custom_minimum_size = Vector2(210, 44)
				region_button.text = region_name
				region_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
				region_button.icon = _make_region_swatch_texture(map_definition, region_id)
				region_button.add_theme_constant_override("h_separation", 10)
				region_button.set_pressed_no_signal(is_selected)
				VW.Chrome.pass_drag_to_scroll(region_button)
				VW.Chrome.attach_focus_ring(region_button)
				region_button.toggled.connect(_on_region_button_toggled.bind(region_id, region_button))
				_apply_button_visual(region_button, is_selected)
				region_buttons_list.add_child(region_button)
				region_buttons[region_id] = region_button

	if preblock_mode:
		_refresh_preblock_controls()
	else:
		_refresh_status()
	if region_picker_map != null:
		region_picker_map.set_preblock_mode(preblock_mode)
		region_picker_map.set_blocked_cities(blocked_cities)
		region_picker_map.set_map_and_regions(_map_definition, chosen_regions)

func _are_regions_all_in_map(map_definition, region_ids):
	if map_definition == null:
		return false
	for region_id in region_ids:
		if not map_definition.regions.has(region_id):
			return false
	return true

func auto_select_regions():
	if _map_definition == null:
		return
	if preblock_mode:
		auto_select_preblock()
		return
	var previous_sorted = chosen_regions.duplicate()
	previous_sorted.sort()
	var selected = []
	var fallback_selected = []
	for attempt_index in range(12):
		var candidate = MatchSetupRules._select_active_regions(_map_definition, required_region_count)
		if not MatchSetupRules.are_regions_connected(_map_definition, candidate):
			continue
		if fallback_selected.is_empty():
			fallback_selected = candidate.duplicate()
		selected = candidate
		var candidate_sorted = candidate.duplicate()
		candidate_sorted.sort()
		if candidate_sorted != previous_sorted:
			break
	if selected.is_empty():
		selected = fallback_selected
	chosen_regions = selected.duplicate()
	_show_warning("")
	for region_id in region_buttons.keys():
		var region_button = region_buttons[region_id]
		var is_active = chosen_regions.has(region_id)
		region_button.set_pressed_no_signal(is_active)
		_apply_button_visual(region_button, is_active)
	_refresh_status()
	if region_picker_map != null:
		region_picker_map.set_map_and_regions(_map_definition, chosen_regions)

func _blocked_group_lookup():
	var groups = {}
	for color_key in block_color_keys:
		groups[color_key] = []
	for city_id in blocked_cities.keys():
		var blocked_entry = blocked_cities[city_id]
		if typeof(blocked_entry) != TYPE_DICTIONARY:
			continue
		var block_color = str(blocked_entry.get("block_color", ""))
		if not groups.has(block_color):
			groups[block_color] = []
		groups[block_color].append(str(city_id))
	return groups

func _blocked_color_count(color_key):
	var count_value = 0
	for city_id in blocked_cities.keys():
		var blocked_entry = blocked_cities[city_id]
		if typeof(blocked_entry) == TYPE_DICTIONARY and str(blocked_entry.get("block_color", "")) == str(color_key):
			count_value += 1
	return count_value

func _refresh_preblock_controls():
	if _preblock_quota_label != null and is_instance_valid(_preblock_quota_label):
		var quota_parts = ["10E 3", "15E 3", "20E 2", "25E 2", "30E 2", "35E 2"]
		_preblock_quota_label.text = "Quota per color: " + ", ".join(quota_parts) + "\nActive: " + active_block_color.capitalize() + "\nClick a space to toggle a neutral house."
	for color_key in block_color_keys:
		if region_buttons.has(color_key):
			var color_button = region_buttons[color_key]
			if is_instance_valid(color_button):
				color_button.text = str(color_key).replace("_", " ").capitalize() + " (" + str(_blocked_color_count(color_key)) + "/14)"
				color_button.set_pressed_no_signal(color_key == active_block_color)
				_apply_button_visual(color_button, color_key == active_block_color)
	_refresh_status()
	if region_picker_map != null:
		region_picker_map.set_blocked_cities(blocked_cities)
		region_picker_map.queue_redraw()

func auto_select_preblock():
	if _map_definition == null:
		return
	var groups = ManhattanRules.auto_select_blocked_space_groups(_map_definition, _configured_seat_count)
	blocked_cities.clear()
	for color_key in groups.keys():
		for raw_city_id in groups[color_key]:
			var city_id = str(raw_city_id)
			blocked_cities[city_id] = {
				block_color = str(color_key),
				block_cost = ManhattanRules.city_building_cost(_map_definition, city_id)
			}
	active_block_color = str(block_color_keys[0]) if not block_color_keys.is_empty() else ""
	_show_warning("")
	_refresh_preblock_controls()

func clear_preblock():
	blocked_cities.clear()
	active_block_color = str(block_color_keys[0]) if not block_color_keys.is_empty() else ""
	_show_warning("")
	_refresh_preblock_controls()

func _on_block_color_toggled(pressed, color_key, color_button):
	if not pressed:
		if active_block_color == str(color_key):
			color_button.set_pressed_no_signal(true)
		return
	active_block_color = str(color_key)
	_refresh_preblock_controls()

func _on_map_city_clicked(city_id):
	if not preblock_mode or _map_definition == null:
		return
	var normalized_city_id = str(city_id)
	if blocked_cities.has(normalized_city_id):
		blocked_cities.erase(normalized_city_id)
		_refresh_preblock_controls()
		return
	if active_block_color == "":
		active_block_color = str(block_color_keys[0]) if not block_color_keys.is_empty() else ""
	if active_block_color == "":
		return
	var cost_value = ManhattanRules.city_building_cost(_map_definition, normalized_city_id)
	if not ManhattanRules.PREBLOCK_QUOTA.has(cost_value):
		_show_warning("Cost " + str(cost_value) + " Elektro cannot be blocked.")
		return
	var current_count = _blocked_color_count(active_block_color)
	if current_count >= 14:
		_show_warning("Neutral color already has 14 blocked spaces.")
		return
	var cost_count = 0
	for existing_city_id in blocked_cities.keys():
		var blocked_entry = blocked_cities[existing_city_id]
		if typeof(blocked_entry) != TYPE_DICTIONARY:
			continue
		if str(blocked_entry.get("block_color", "")) == active_block_color and int(blocked_entry.get("block_cost", 0)) == cost_value:
			cost_count += 1
	if cost_count >= ManhattanRules.quota_remaining(cost_value):
		_show_warning("Quota reached: " + str(cost_value) + " Elektro allows " + str(ManhattanRules.quota_remaining(cost_value)) + " blocked spaces per color.")
		return
	blocked_cities[normalized_city_id] = {
		block_color = active_block_color,
		block_cost = cost_value
	}
	if _blocked_color_count(active_block_color) >= 14 and block_color_keys.size() > 1:
		for color_key in block_color_keys:
			if _blocked_color_count(color_key) < 14:
				active_block_color = str(color_key)
				break
	_show_warning("")
	_refresh_preblock_controls()

func get_blocked_spaces():
	if not preblock_mode:
		return {}
	var groups = _blocked_group_lookup()
	var sorted_groups = {}
	for color_key in groups.keys():
		var sorted_city_ids = groups[color_key].duplicate()
		sorted_city_ids.sort()
		sorted_groups[color_key] = sorted_city_ids
	return sorted_groups

func _on_map_region_clicked(region_id):
	if not region_buttons.has(region_id):
		return
	var region_button = region_buttons[region_id]
	if VW.Audio != null:
		VW.Audio.play_sound_effect("ui_click")
	region_button.button_pressed = not region_button.button_pressed

func _on_region_button_toggled(pressed, region_id, region_button):
	var region_name = region_display_name(_map_definition, region_id)
	if pressed:
		if chosen_regions.is_empty():
			chosen_regions.append(region_id)
			_show_warning("")
		elif chosen_regions.size() >= required_region_count:
			region_button.set_pressed_no_signal(false)
			_apply_button_visual(region_button, false)
			_show_warning("Already selected " + str(chosen_regions.size()) + " / " + str(required_region_count) + " regions.")
			return
		elif AustraliaRules.allow_non_adjacent_regions_for_map(_map_definition) or MatchSetupRules.is_region_adjacent_to_any(_map_definition, region_id, chosen_regions):
			if not chosen_regions.has(region_id):
				chosen_regions.append(region_id)
			_show_warning("")
		else:
			region_button.set_pressed_no_signal(false)
			_apply_button_visual(region_button, false)
			_show_warning(region_name + " is not adjacent to an active region.")
			return
	else:
		var remaining = []
		for active_id in chosen_regions:
			if str(active_id) != str(region_id):
				remaining.append(active_id)
		if remaining.size() <= 1 or MatchSetupRules.are_regions_connected(_map_definition, remaining):
			chosen_regions.erase(region_id)
			_show_warning("")
		else:
			region_button.set_pressed_no_signal(true)
			_apply_button_visual(region_button, true)
			_show_warning("Cannot disable " + region_name + ": remaining regions must stay connected.")
			return
	_apply_button_visual(region_button, pressed)
	_refresh_status()
	if region_picker_map != null:
		region_picker_map.set_map_and_regions(_map_definition, chosen_regions)

func _apply_button_visual(button, is_selected):
	if is_selected:
		button.add_theme_stylebox_override("normal", _selected_style)
		button.add_theme_stylebox_override("hover", _selected_style)
		button.add_theme_stylebox_override("pressed", _selected_style)
		button.add_theme_stylebox_override("focus", _selected_style)
		button.add_theme_color_override("font_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_hover_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_focus_color", Color(0.08, 0.09, 0.12, 1.0))
	else:
		button.add_theme_stylebox_override("normal", _unselected_style)
		button.add_theme_stylebox_override("hover", _hover_style)
		button.add_theme_stylebox_override("pressed", _selected_style)
		button.add_theme_stylebox_override("focus", _unselected_style)
		button.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 0.96))
		button.add_theme_color_override("font_hover_color", Color(0.98, 0.99, 1.0, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(0.08, 0.09, 0.12, 1.0))
		button.add_theme_color_override("font_focus_color", Color(0.84, 0.88, 0.94, 0.96))

func _show_warning(message):
	_region_warning_sequence += 1
	var warning_token = _region_warning_sequence
	warning_label.text = message
	if message != "" and is_inside_tree():
		get_tree().create_timer(3.5).timeout.connect(func():
			if _region_warning_sequence == warning_token and is_instance_valid(warning_label):
				warning_label.text = ""
		)

func _refresh_status():
	var valid = is_selection_valid()
	if preblock_mode:
		var expected_total = ManhattanRules.expected_neutral_block_count(_configured_seat_count)
		var parts = []
		for color_key in block_color_keys:
			parts.append(str(color_key).replace("_", " ").capitalize() + " " + str(_blocked_color_count(color_key)) + "/14")
		status_label.text = "Blocked " + str(blocked_cities.size()) + " / " + str(expected_total) + " (" + ", ".join(parts) + ")"
	else:
		status_label.text = str(chosen_regions.size()) + " / " + str(required_region_count) + " Regions Enabled"
	if valid:
		status_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
	else:
		status_label.add_theme_color_override("font_color", Color(0.88, 0.90, 0.96))
	emit_signal("validity_changed", valid)

func is_selection_valid():
	if _map_definition == null:
		return false
	if preblock_mode:
		if blocked_cities.size() != ManhattanRules.expected_neutral_block_count(_configured_seat_count):
			return false
		var validation = ManhattanRules.validate_blocked_spaces(_map_definition, _configured_seat_count, _blocked_group_lookup())
		return bool(validation.valid)
	var count_ok = chosen_regions.size() == required_region_count
	var connected_ok = not chosen_regions.is_empty() and MatchSetupRules.are_regions_connected(_map_definition, chosen_regions)
	return count_ok and connected_ok

func get_chosen_regions():
	return chosen_regions.duplicate()

static func region_display_name(map_definition, region_id):
	if map_definition != null and map_definition.regions.has(region_id):
		var region_info = map_definition.regions[region_id]
		var display_name = str(region_info.get("display_name", "")).strip_edges()
		if display_name != "":
			return display_name
		return str(region_info.get("name", str(region_id).capitalize()))
	return str(region_id).capitalize()

static func region_swatch_color(map_definition, region_id):
	if map_definition == null or not map_definition.regions.has(region_id):
		return Color(0.45, 0.55, 0.72, 1.0)
	var raw_hex = str(map_definition.regions[region_id].get("color", "#4a6fa5"))
	var resolved_hex = DISTINCT_REGION_COLORS.get(raw_hex.to_lower(), raw_hex) if str(region_id).begins_with("region_") else raw_hex
	return Color.html(resolved_hex)

func _make_region_swatch_texture(map_definition, region_id):
	var swatch_color = region_swatch_color(map_definition, region_id)
	var border_color = Color(0.08, 0.10, 0.14, 0.95)
	var image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for row_index in range(16):
		for column_index in range(16):
			var delta_x = float(column_index) - 7.5
			var delta_y = float(row_index) - 7.5
			var distance_sq = delta_x * delta_x + delta_y * delta_y
			if distance_sq <= 56.0:
				image.set_pixel(column_index, row_index, border_color if distance_sq >= 36.0 else swatch_color)
	return ImageTexture.create_from_image(image)
