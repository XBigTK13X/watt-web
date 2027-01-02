extends VBoxContainer

signal map_selected(map_id)
signal map_activated(map_id)

const DEFAULT_RULES_SUMMARY = "Standard base game rules."
const DEFAULT_RULESET = "original"

var map_grid = null
var map_cards = {}
var selected_map_id = ""
var active_ruleset = DEFAULT_RULESET

var _selected_card_style = null
var _unselected_card_style = null
var _hover_card_style = null
var _hovered_map_id = ""
var _instruction_label = null

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_init_card_styles()
	_build_ui()
	configure_for_ruleset(str(VW.Settings.get_value("match_setup", "ruleset", DEFAULT_RULESET)))

func _init_card_styles():
	_selected_card_style = StyleBoxFlat.new()
	_selected_card_style.bg_color = Color(0.22, 0.19, 0.11, 0.96)
	_selected_card_style.border_color = Color(0.98, 0.80, 0.28, 1.0)
	_selected_card_style.set_border_width_all(3)
	_selected_card_style.set_corner_radius_all(8)
	_selected_card_style.set_content_margin_all(10)

	_unselected_card_style = StyleBoxFlat.new()
	_unselected_card_style.bg_color = Color(0.10, 0.13, 0.18, 0.92)
	_unselected_card_style.border_color = Color(0.28, 0.34, 0.44, 0.85)
	_unselected_card_style.set_border_width_all(1)
	_unselected_card_style.set_corner_radius_all(8)
	_unselected_card_style.set_content_margin_all(10)

	_hover_card_style = StyleBoxFlat.new()
	_hover_card_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
	_hover_card_style.border_color = Color(0.62, 0.70, 0.82, 0.95)
	_hover_card_style.set_border_width_all(2)
	_hover_card_style.set_corner_radius_all(8)
	_hover_card_style.set_content_margin_all(10)

func _build_ui():
	_instruction_label = Label.new()
	_instruction_label.text = "Select a map:"
	_instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction_label.add_theme_font_size_override("font_size", 17)
	add_child(_instruction_label)

	var grid_scroll = ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(grid_scroll, false, true)
	add_child(grid_scroll)

	map_grid = GridContainer.new()
	map_grid.columns = 3
	map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_grid.add_theme_constant_override("h_separation", 14)
	map_grid.add_theme_constant_override("v_separation", 14)
	grid_scroll.add_child(map_grid)

func _normalize_ruleset(ruleset_id):
	var normalized = str(ruleset_id).strip_edges().to_lower()
	if normalized == "original" or normalized == "recharged":
		return normalized
	return DEFAULT_RULESET

func configure_for_ruleset(ruleset_id):
	if map_grid == null or not is_instance_valid(map_grid):
		return
	var previous_map_id = selected_map_id
	active_ruleset = _normalize_ruleset(ruleset_id)
	if _instruction_label != null and is_instance_valid(_instruction_label):
		var ruleset_label = "Recharged" if active_ruleset == "recharged" else "Original"
		_instruction_label.text = "Select a map (" + ruleset_label + " ruleset):"

	for child in map_grid.get_children():
		map_grid.remove_child(child)
		child.queue_free()
	map_cards.clear()
	_hovered_map_id = ""
	selected_map_id = ""

	var available_maps = VW.Database.list_maps(false, false, active_ruleset)
	for map_id in available_maps:
		var map_definition = VW.Database.get_map(map_id)
		var card_entry = _create_map_card(map_id, map_definition)
		map_grid.add_child(card_entry.panel)
		map_cards[map_id] = card_entry

	var saved_map_id = str(VW.Settings.get_value("match_setup", "map_id", "united_states"))
	var target_map_id = ""
	if available_maps.has(previous_map_id):
		target_map_id = previous_map_id
	elif available_maps.has(saved_map_id):
		target_map_id = saved_map_id
	elif available_maps.has("united_states"):
		target_map_id = "united_states"
	elif not available_maps.is_empty():
		target_map_id = str(available_maps[0])

	if target_map_id != "":
		select_map(target_map_id, false)
	_refresh_card_styles()

func _create_map_card(map_id, map_definition):
	var card_panel = PanelContainer.new()
	card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_panel.size_flags_vertical = Control.SIZE_FILL
	card_panel.add_theme_stylebox_override("panel", _unselected_card_style)

	var card_layout = VBoxContainer.new()
	card_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_layout.add_theme_constant_override("separation", 8)
	card_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.add_child(card_layout)

	var preview_frame = PanelContainer.new()
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style = StyleBoxFlat.new()
	frame_style.bg_color = Color(0.05, 0.07, 0.10, 1.0)
	frame_style.border_color = Color(0.24, 0.28, 0.36, 0.9)
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(5)
	frame_style.set_content_margin_all(4)
	preview_frame.add_theme_stylebox_override("panel", frame_style)
	card_layout.add_child(preview_frame)

	var preview_rect = TextureRect.new()
	preview_rect.texture = VW.Assets.get_map_preview_texture(map_id)
	preview_rect.custom_minimum_size = Vector2(180, 138)
	preview_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(preview_rect)

	var map_name = str(map_definition.display_name) if map_definition != null and str(map_definition.display_name) != "" else str(map_id).replace("_", " ").capitalize()
	var name_label = Label.new()
	name_label.text = map_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(name_label)

	var summary_text = map_definition.get_rules_summary_for_ruleset(active_ruleset) if map_definition != null else ""
	if summary_text.strip_edges() == "":
		summary_text = DEFAULT_RULES_SUMMARY
	var summary_label = Label.new()
	summary_label.text = summary_text
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summary_label.add_theme_font_size_override("font_size", 13)
	summary_label.add_theme_color_override("font_color", Color(0.80, 0.83, 0.88, 0.94))
	summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(summary_label)

	var card_button = VW.Chrome.invisible_button()
	card_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.pass_drag_to_scroll(card_button)
	card_button.pressed.connect(func():
		if VW.Audio != null:
			VW.Audio.play_sound_effect("ui_click")
		select_map(map_id, true)
	)
	card_button.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			select_map(map_id, true)
			emit_signal("map_activated", map_id)
	)
	card_button.mouse_entered.connect(func():
		_hovered_map_id = map_id
		_refresh_card_styles()
	)
	card_button.mouse_exited.connect(func():
		if _hovered_map_id == map_id:
			_hovered_map_id = ""
			_refresh_card_styles()
	)
	card_panel.add_child(card_button)

	return {
		map_id = map_id,
		panel = card_panel,
		button = card_button,
		preview_rect = preview_rect,
		name_label = name_label,
		summary_label = summary_label
	}

func select_map(map_id, notify = true):
	var cleaned_map_id = str(map_id)
	if not map_cards.has(cleaned_map_id):
		return
	selected_map_id = cleaned_map_id
	_refresh_card_styles()
	if notify:
		emit_signal("map_selected", selected_map_id)

func _refresh_card_styles():
	for map_id in map_cards.keys():
		var card_entry = map_cards[map_id]
		var is_selected = (map_id == selected_map_id)
		var is_hovered = (map_id == _hovered_map_id)
		if is_selected:
			card_entry.panel.add_theme_stylebox_override("panel", _selected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
			card_entry.summary_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84, 1.0))
		elif is_hovered:
			card_entry.panel.add_theme_stylebox_override("panel", _hover_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92, 1.0))
			card_entry.summary_label.add_theme_color_override("font_color", Color(0.86, 0.89, 0.94, 0.96))
		else:
			card_entry.panel.add_theme_stylebox_override("panel", _unselected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84, 1.0))
			card_entry.summary_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86, 0.92))

func get_selected_map_id():
	return selected_map_id

func get_active_ruleset():
	return active_ruleset

func save_settings():
	if selected_map_id != "" and map_cards.has(selected_map_id):
		VW.Settings.change("match_setup", "map_id", selected_map_id)

func update_responsive_layout():
	if map_grid == null or not is_instance_valid(map_grid):
		return
	var is_portrait = VW.is_portrait()
	var viewport_width = VW.get_viewport_size().x
	if is_portrait or viewport_width < 620.0:
		map_grid.columns = 1
	elif viewport_width < 880.0:
		map_grid.columns = 2
	else:
		map_grid.columns = 3

func focus_default_control():
	if map_cards.has(selected_map_id):
		var selected_button = map_cards[selected_map_id].button
		if is_instance_valid(selected_button):
			selected_button.call_deferred("grab_focus")
			return
	for map_id in map_cards.keys():
		var first_button = map_cards[map_id].button
		if is_instance_valid(first_button):
			first_button.call_deferred("grab_focus")
			return
