extends VBoxContainer

signal deck_selected(deck_id)
signal deck_activated(deck_id)

const DEFAULT_DECK_SUMMARY = "Standard base game plant deck."

var deck_grid = null
var deck_cards = {}
var selected_deck_id = ""

var _selected_card_style = null
var _unselected_card_style = null
var _hover_card_style = null
var _hovered_deck_id = ""

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_init_card_styles()
	_build_ui()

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
	var instruction_label = Label.new()
	instruction_label.text = "Select a plant deck:"
	instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction_label.add_theme_font_size_override("font_size", 17)
	add_child(instruction_label)

	var grid_scroll = ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(grid_scroll, false, true)
	add_child(grid_scroll)

	deck_grid = GridContainer.new()
	deck_grid.columns = 3
	deck_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_grid.add_theme_constant_override("h_separation", 14)
	deck_grid.add_theme_constant_override("v_separation", 14)
	grid_scroll.add_child(deck_grid)

	var available_decks = VW.Database.list_decks()
	var saved_deck_id = str(VW.Settings.get_value("match_setup", "deck_id", "base_game"))
	var initial_deck_id = ""
	if available_decks.has(saved_deck_id):
		initial_deck_id = saved_deck_id
	elif available_decks.has("base_game"):
		initial_deck_id = "base_game"
	elif not available_decks.is_empty():
		initial_deck_id = str(available_decks[0])

	for deck_id in available_decks:
		var deck_data = VW.Database.get_deck(deck_id)
		var card_entry = _create_deck_card(deck_id, deck_data)
		deck_grid.add_child(card_entry.panel)
		deck_cards[deck_id] = card_entry

	if initial_deck_id != "":
		select_deck(initial_deck_id, false)

func _pick_sample_plants(deck_data):
	if deck_data == null:
		return []
	var numbered_plants = []
	var first_hybrid = null
	for plant in deck_data.get("cards", []):
		if plant.is_step_three:
			continue
		numbered_plants.append(plant)
		if first_hybrid == null and str(plant.fuel_type).begins_with("hybrid"):
			first_hybrid = plant
	numbered_plants.sort_custom(func(left_plant, right_plant): return left_plant.number < right_plant.number)
	if numbered_plants.size() <= 3:
		return numbered_plants
	var first_plant = numbered_plants[0]
	var last_plant = numbered_plants[numbered_plants.size() - 1]
	var middle_plant = first_hybrid
	if middle_plant == null or middle_plant == first_plant or middle_plant == last_plant:
		middle_plant = numbered_plants[numbered_plants.size() / 2]
	return [first_plant, middle_plant, last_plant]

func _create_deck_card(deck_id, deck_data):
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
	preview_frame.custom_minimum_size = Vector2(180, 138)
	preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style = StyleBoxFlat.new()
	frame_style.bg_color = Color(0.05, 0.07, 0.10, 1.0)
	frame_style.border_color = Color(0.24, 0.28, 0.36, 0.9)
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(5)
	frame_style.set_content_margin_all(8)
	preview_frame.add_theme_stylebox_override("panel", frame_style)
	card_layout.add_child(preview_frame)

	var preview_row = HBoxContainer.new()
	preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_row.add_theme_constant_override("separation", 8)
	preview_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(preview_row)

	var preview_nodes = []
	for sample_plant in _pick_sample_plants(deck_data):
		var plant_card_visual = VW.Assets.build_plant_card(sample_plant, deck_id, Vector2(72, 100))
		plant_card_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plant_card_visual.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		preview_row.add_child(plant_card_visual)
		preview_nodes.append(plant_card_visual)

	var deck_name = str(deck_data.get("display_name", "")) if deck_data != null else ""
	if deck_name == "":
		deck_name = str(deck_id).replace("_", " ").capitalize()
	var name_label = Label.new()
	name_label.text = deck_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(name_label)

	var summary_text = str(deck_data.get("rules_summary", "")).strip_edges() if deck_data != null else ""
	if summary_text == "":
		summary_text = DEFAULT_DECK_SUMMARY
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
		select_deck(deck_id, true)
	)
	card_button.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			select_deck(deck_id, true)
			emit_signal("deck_activated", deck_id)
	)
	card_button.mouse_entered.connect(func():
		_hovered_deck_id = deck_id
		_refresh_card_styles()
	)
	card_button.mouse_exited.connect(func():
		if _hovered_deck_id == deck_id:
			_hovered_deck_id = ""
			_refresh_card_styles()
	)
	card_panel.add_child(card_button)

	return {
		deck_id = deck_id,
		panel = card_panel,
		button = card_button,
		preview_nodes = preview_nodes,
		name_label = name_label,
		summary_label = summary_label
	}

func select_deck(deck_id, notify = true):
	var cleaned_deck_id = str(deck_id)
	if not deck_cards.has(cleaned_deck_id):
		return
	selected_deck_id = cleaned_deck_id
	_refresh_card_styles()
	if notify:
		emit_signal("deck_selected", selected_deck_id)

func _refresh_card_styles():
	for deck_id in deck_cards.keys():
		var card_entry = deck_cards[deck_id]
		var is_selected = (deck_id == selected_deck_id)
		var is_hovered = (deck_id == _hovered_deck_id)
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

func get_selected_deck_id():
	if selected_deck_id != "":
		return selected_deck_id
	return "base_game"

func get_selected_deck_label():
	if deck_cards.has(selected_deck_id):
		return str(deck_cards[selected_deck_id].name_label.text)
	return "Base Game"

func save_settings():
	if selected_deck_id != "":
		VW.Settings.change("match_setup", "deck_id", selected_deck_id)

func update_responsive_layout():
	if deck_grid == null or not is_instance_valid(deck_grid):
		return
	var is_portrait = VW.is_portrait()
	var viewport_width = VW.get_viewport_size().x
	if is_portrait or viewport_width < 620.0:
		deck_grid.columns = 1
	elif viewport_width < 880.0:
		deck_grid.columns = 2
	else:
		deck_grid.columns = 3

func focus_default_control():
	if deck_cards.has(selected_deck_id):
		var selected_button = deck_cards[selected_deck_id].button
		if is_instance_valid(selected_button):
			selected_button.call_deferred("grab_focus")
			return
	for deck_id in deck_cards.keys():
		var first_button = deck_cards[deck_id].button
		if is_instance_valid(first_button):
			first_button.call_deferred("grab_focus")
			return
