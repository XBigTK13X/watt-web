extends VBoxContainer

const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const RegionPickerMapView = preload("res://script/instance/ui/region_picker_map_view.gd")
const SetupRegionsStep = preload("res://script/instance/ui/setup_regions_step.gd")

var map_preview = null
var map_name_label = null
var ruleset_value_label = null
var map_rules_label = null
var deck_value_label = null
var regions_value_label = null
var thresholds_label = null
var seats_heading_label = null
var seats_summary_list = null

var _content_split = null
var _scroll_container = null

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()

func _build_ui():
	var subtitle = Label.new()
	subtitle.text = "Review your match settings before starting."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92, 0.95))
	add_child(subtitle)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(_scroll_container, false, true)
	add_child(_scroll_container)

	_content_split = BoxContainer.new()
	_content_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_split.add_theme_constant_override("separation", 16)
	_scroll_container.add_child(_content_split)

	var map_card = _make_section_panel()
	map_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_split.add_child(map_card)

	var map_column = VBoxContainer.new()
	map_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_column.add_theme_constant_override("separation", 8)
	map_card.add_child(map_column)

	map_name_label = Label.new()
	map_name_label.text = "Map"
	map_name_label.add_theme_font_size_override("font_size", 20)
	map_name_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42, 1.0))
	map_column.add_child(map_name_label)

	ruleset_value_label = Label.new()
	ruleset_value_label.add_theme_font_size_override("font_size", 15)
	ruleset_value_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.96, 0.96))
	map_column.add_child(ruleset_value_label)

	var preview_frame = VW.Chrome.panel_container(Vector2(260, 190), Color(0.06, 0.08, 0.11, 0.96), Color(0.32, 0.38, 0.48, 0.85))
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_column.add_child(preview_frame)

	map_preview = RegionPickerMapView.new()
	map_preview.set_interactive(false)
	map_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_child(map_preview)

	map_rules_label = Label.new()
	map_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_rules_label.add_theme_font_size_override("font_size", 13)
	map_rules_label.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90, 0.95))
	map_column.add_child(map_rules_label)

	deck_value_label = Label.new()
	deck_value_label.add_theme_font_size_override("font_size", 15)
	map_column.add_child(deck_value_label)

	regions_value_label = Label.new()
	regions_value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	regions_value_label.add_theme_font_size_override("font_size", 15)
	map_column.add_child(regions_value_label)

	thresholds_label = Label.new()
	thresholds_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	thresholds_label.add_theme_font_size_override("font_size", 13)
	thresholds_label.add_theme_color_override("font_color", Color(0.74, 0.78, 0.86, 0.92))
	map_column.add_child(thresholds_label)

	var seats_card = _make_section_panel()
	seats_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_split.add_child(seats_card)

	var seats_column = VBoxContainer.new()
	seats_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	seats_column.add_theme_constant_override("separation", 10)
	seats_card.add_child(seats_column)

	seats_heading_label = Label.new()
	seats_heading_label.text = "Seats"
	seats_heading_label.add_theme_font_size_override("font_size", 20)
	seats_heading_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42, 1.0))
	seats_column.add_child(seats_heading_label)

	seats_summary_list = VBoxContainer.new()
	seats_summary_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_summary_list.add_theme_constant_override("separation", 8)
	seats_column.add_child(seats_summary_list)

func _make_section_panel():
	var panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.12, 0.17, 0.92)
	style.border_color = Color(0.32, 0.38, 0.48, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	return panel

func update_responsive_layout():
	if _content_split != null and is_instance_valid(_content_split):
		_content_split.vertical = VW.is_portrait()

func scroll_by_direction(direction):
	return VW.Chrome.scroll_container_by(_scroll_container, direction)

func _ruleset_display_name(ruleset_id):
	return "Recharged" if str(ruleset_id).strip_edges().to_lower() == "recharged" else "Original"

func populate(match_config, map_definition, deck_label):
	var map_id = str(match_config.get("map_id", ""))
	var ruleset_id = str(match_config.get("ruleset", "original")).strip_edges().to_lower()
	if ruleset_id != "original" and ruleset_id != "recharged":
		ruleset_id = "original"
	var seats = match_config.get("seats", [])
	var active_regions = match_config.get("active_regions", [])

	var map_name = map_definition.display_name if map_definition != null and str(map_definition.display_name) != "" else map_id.replace("_", " ").capitalize()
	map_name_label.text = "Map: " + map_name
	ruleset_value_label.text = "Ruleset: " + _ruleset_display_name(ruleset_id)
	var summary_text = map_definition.get_rules_summary_for_ruleset(ruleset_id).strip_edges() if map_definition != null else ""
	map_rules_label.text = summary_text if summary_text != "" else "Standard base game rules."
	deck_value_label.text = "Plant Deck: " + str(deck_label)

	var region_names = []
	var sorted_regions = active_regions.duplicate()
	sorted_regions.sort()
	for region_id in sorted_regions:
		region_names.append(SetupRegionsStep.region_display_name(map_definition, region_id))
	var blocked_spaces = match_config.get("blocked_spaces", {})
	var blocked_count = 0
	if typeof(blocked_spaces) == TYPE_DICTIONARY:
		for color_key in blocked_spaces.keys():
			var color_spaces = blocked_spaces[color_key]
			if typeof(color_spaces) == TYPE_ARRAY:
				blocked_count += color_spaces.size()
	elif typeof(blocked_spaces) == TYPE_ARRAY:
		blocked_count = blocked_spaces.size()
	if blocked_count > 0:
		regions_value_label.text = "Active Regions (" + str(region_names.size()) + "): " + ", ".join(region_names) + " | Pre-blocked Spaces: " + str(blocked_count)
	else:
		regions_value_label.text = "Active Regions (" + str(region_names.size()) + "): " + ", ".join(region_names)

	var count_info = MatchSetupRules._player_count_info(map_definition, seats.size(), ruleset_id)
	var threshold_state = {
		active_regions = active_regions,
		ruleset = ruleset_id,
		players = seats
	}
	var end_game_threshold = GameEngine.end_game_city_threshold(threshold_state, map_definition)
	var step_two_text = "Step 2: " + str(int(count_info.get("step_two_cities", 7))) + " cities"
	if map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY and bool(map_definition.rule_overrides.get("step_two_on_first_step_three_draw", false)):
		step_two_text = "Step 2: 1st Step 3 card draw"
	elif map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY and bool(map_definition.rule_overrides.get("permanent_step_one", false)):
		step_two_text = "Step 2: disabled (permanent Step 1)"
	elif map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY and bool(map_definition.rule_overrides.get("step_two_when_all_cities_occupied", false)):
		step_two_text += " (or all cities occupied)"
	thresholds_label.text = (
		step_two_text
		+ " | End Game: " + str(end_game_threshold) + " cities"
		+ " | Max Plants: " + str(int(count_info.get("max_plants", 3)))
	)

	if map_preview != null:
		map_preview.set_map_and_regions(map_definition, active_regions)

	seats_heading_label.text = "Seats (" + str(seats.size()) + " Players)"
	for child in seats_summary_list.get_children():
		seats_summary_list.remove_child(child)
		child.queue_free()

	for seat_index in range(seats.size()):
		var seat = seats[seat_index]
		seats_summary_list.add_child(_build_seat_summary_row(seat_index, seat))

func _build_seat_summary_row(seat_index, seat):
	var row_panel = PanelContainer.new()
	var row_style = StyleBoxFlat.new()
	row_style.bg_color = Color(0.13, 0.16, 0.22, 0.90)
	row_style.border_color = Color(0.28, 0.34, 0.44, 0.80)
	row_style.set_border_width_all(1)
	row_style.set_corner_radius_all(5)
	row_style.set_content_margin_all(8)
	row_panel.add_theme_stylebox_override("panel", row_style)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row_panel.add_child(row)

	var index_label = Label.new()
	index_label.text = "#" + str(seat_index + 1)
	index_label.custom_minimum_size = Vector2(28, 0)
	index_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.84, 0.9))
	row.add_child(index_label)

	var swatch = ColorRect.new()
	swatch.custom_minimum_size = Vector2(18, 18)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.color = VW.Assets.get_player_color(str(seat.get("color", "red")))
	row.add_child(swatch)

	var name_label = Label.new()
	name_label.text = str(seat.get("player_name", "Player " + str(seat_index + 1)))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 16)
	row.add_child(name_label)

	var color_label = Label.new()
	color_label.text = str(seat.get("color", "")).capitalize()
	color_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86, 0.9))
	row.add_child(color_label)

	var role_label = Label.new()
	role_label.text = _role_label_for_mode(str(seat.get("control_mode", SeatRegistry.CONTROL_HUMAN)))
	role_label.custom_minimum_size = Vector2(68, 0)
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	role_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.36, 1.0))
	row.add_child(role_label)

	return row_panel

func _role_label_for_mode(control_mode):
	if control_mode == SeatRegistry.CONTROL_AUTOMA_FRIDA:
		return "Frida"
	if control_mode == SeatRegistry.CONTROL_AUTOMA_ROBOTS:
		return "Robot"
	return "Human"
