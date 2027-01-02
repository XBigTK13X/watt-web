extends VBoxContainer

signal ruleset_selected(ruleset_id)
signal ruleset_activated(ruleset_id)

const DEFAULT_RULESET = "original"
const RULESET_OPTIONS = [
	{
		id = "original",
		label = "Original",
		subtitle = "First Edition (2004)"
	},
	{
		id = "recharged",
		label = "Recharged",
		subtitle = "Recharged Edition (2019)"
	}
]

const RULESET_COMPARISON_ROWS = [
	{
		element = "Plant Deck Setup",
		original = "Fixed #03-#10 opening market",
		recharged = "Market splits 13 plug cards (#03-#15) from 29 socket cards (#16-#50) and opens with 8 plug cards."
	},
	{
		element = "Starting Garbage",
		original = "Starts at 7 Elektro (6 spaces).",
		recharged = "Starts at 6 Elektro (9 spaces)."
	},
	{
		element = "Market & Discount",
		original = "City-count and stagnant plant market removal.",
		recharged = "Discount token marks the lowest market plant, unbought discounted plant is removed at end of Phase 2."
	},
	{
		element = "Map Rules",
		original = "USA/Germany have the same base rules.",
		recharged = "Per map changes."
	}
]

var ruleset_grid = null
var ruleset_cards = {}
var comparison_table = null
var comparison_rows = []
var selected_ruleset = DEFAULT_RULESET

var _selected_card_style = null
var _unselected_card_style = null
var _hover_card_style = null
var _table_frame_style = null
var _header_cell_style = null
var _header_selected_cell_style = null
var _row_even_cell_style = null
var _row_odd_cell_style = null
var _row_even_selected_cell_style = null
var _row_odd_selected_cell_style = null
var _hovered_ruleset_id = ""
var _instruction_label = null
var _table_scroll = null
var _header_row_entry = null

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_init_styles()
	_build_ui()

func _make_table_cell_style(background_color, border_color):
	var cell_style = StyleBoxFlat.new()
	cell_style.bg_color = background_color
	cell_style.border_color = border_color
	cell_style.border_width_left = 1
	cell_style.border_width_right = 1
	cell_style.border_width_top = 0
	cell_style.border_width_bottom = 1
	cell_style.content_margin_left = 12
	cell_style.content_margin_right = 12
	cell_style.content_margin_top = 9
	cell_style.content_margin_bottom = 9
	return cell_style

func _init_styles():
	_selected_card_style = StyleBoxFlat.new()
	_selected_card_style.bg_color = Color(0.22, 0.19, 0.11, 0.96)
	_selected_card_style.border_color = Color(0.98, 0.80, 0.28, 1.0)
	_selected_card_style.set_border_width_all(3)
	_selected_card_style.set_corner_radius_all(8)
	_selected_card_style.set_content_margin_all(12)

	_unselected_card_style = StyleBoxFlat.new()
	_unselected_card_style.bg_color = Color(0.10, 0.13, 0.18, 0.92)
	_unselected_card_style.border_color = Color(0.28, 0.34, 0.44, 0.85)
	_unselected_card_style.set_border_width_all(1)
	_unselected_card_style.set_corner_radius_all(8)
	_unselected_card_style.set_content_margin_all(12)

	_hover_card_style = StyleBoxFlat.new()
	_hover_card_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
	_hover_card_style.border_color = Color(0.62, 0.70, 0.82, 0.95)
	_hover_card_style.set_border_width_all(2)
	_hover_card_style.set_corner_radius_all(8)
	_hover_card_style.set_content_margin_all(12)

	_table_frame_style = StyleBoxFlat.new()
	_table_frame_style.bg_color = Color(0.08, 0.10, 0.14, 0.94)
	_table_frame_style.border_color = Color(0.30, 0.36, 0.46, 0.90)
	_table_frame_style.set_border_width_all(1)
	_table_frame_style.set_corner_radius_all(8)
	_table_frame_style.set_content_margin_all(0)

	var grid_line_color = Color(0.22, 0.27, 0.36, 0.78)
	var selected_line_color = Color(0.66, 0.54, 0.20, 0.80)
	_header_cell_style = _make_table_cell_style(Color(0.14, 0.18, 0.25, 0.98), grid_line_color)
	_header_selected_cell_style = _make_table_cell_style(Color(0.25, 0.21, 0.11, 0.98), selected_line_color)
	_row_even_cell_style = _make_table_cell_style(Color(0.09, 0.11, 0.16, 0.94), grid_line_color)
	_row_odd_cell_style = _make_table_cell_style(Color(0.11, 0.14, 0.20, 0.94), grid_line_color)
	_row_even_selected_cell_style = _make_table_cell_style(Color(0.16, 0.15, 0.11, 0.96), selected_line_color)
	_row_odd_selected_cell_style = _make_table_cell_style(Color(0.19, 0.17, 0.12, 0.96), selected_line_color)

func _build_ui():
	_instruction_label = Label.new()
	_instruction_label.text = "Select a ruleset:"
	_instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction_label.add_theme_font_size_override("font_size", 17)
	add_child(_instruction_label)

	ruleset_grid = GridContainer.new()
	ruleset_grid.columns = 2
	ruleset_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ruleset_grid.add_theme_constant_override("h_separation", 14)
	ruleset_grid.add_theme_constant_override("v_separation", 10)
	add_child(ruleset_grid)

	var saved_ruleset = _normalize_ruleset(str(VW.Settings.get_value("match_setup", "ruleset", DEFAULT_RULESET)))
	for option_info in RULESET_OPTIONS:
		var ruleset_id = str(option_info.id)
		var card_entry = _create_ruleset_card(option_info)
		ruleset_grid.add_child(card_entry.panel)
		ruleset_cards[ruleset_id] = card_entry

	var table_frame = PanelContainer.new()
	table_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_frame.add_theme_stylebox_override("panel", _table_frame_style)
	add_child(table_frame)

	_table_scroll = ScrollContainer.new()
	_table_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_table_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(_table_scroll, false, true)
	table_frame.add_child(_table_scroll)

	comparison_table = VBoxContainer.new()
	comparison_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comparison_table.add_theme_constant_override("separation", 0)
	_table_scroll.add_child(comparison_table)

	_build_comparison_table()
	select_ruleset(saved_ruleset, false)

func _build_table_cell(text_value, stretch_ratio, font_size, alignment = HORIZONTAL_ALIGNMENT_LEFT):
	var cell_panel = PanelContainer.new()
	cell_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cell_panel.size_flags_stretch_ratio = stretch_ratio
	cell_panel.custom_minimum_size = Vector2(0, 0)
	cell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cell_label = Label.new()
	cell_label.text = text_value
	cell_label.horizontal_alignment = alignment
	cell_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cell_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cell_label.add_theme_font_size_override("font_size", font_size)
	cell_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell_panel.add_child(cell_label)

	return {
		panel = cell_panel,
		label = cell_label
	}

func _build_comparison_table():
	for child in comparison_table.get_children():
		comparison_table.remove_child(child)
		child.queue_free()
	comparison_rows.clear()

	var header_row = HBoxContainer.new()
	header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_theme_constant_override("separation", 0)
	comparison_table.add_child(header_row)

	var header_element = _build_table_cell("Element", 0.24, 14, HORIZONTAL_ALIGNMENT_LEFT)
	var header_original = _build_table_cell("Original", 0.38, 14, HORIZONTAL_ALIGNMENT_LEFT)
	var header_recharged = _build_table_cell("Recharged", 0.38, 14, HORIZONTAL_ALIGNMENT_LEFT)
	header_row.add_child(header_element.panel)
	header_row.add_child(header_original.panel)
	header_row.add_child(header_recharged.panel)
	_header_row_entry = {
		row = header_row,
		element_cell = header_element.panel,
		element_label = header_element.label,
		original_cell = header_original.panel,
		original_label = header_original.label,
		recharged_cell = header_recharged.panel,
		recharged_label = header_recharged.label
	}

	for row_index in range(RULESET_COMPARISON_ROWS.size()):
		var row_data = RULESET_COMPARISON_ROWS[row_index]
		var table_row = HBoxContainer.new()
		table_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table_row.add_theme_constant_override("separation", 0)
		comparison_table.add_child(table_row)

		var element_cell = _build_table_cell(str(row_data.element), 0.24, 13, HORIZONTAL_ALIGNMENT_LEFT)
		var original_cell = _build_table_cell(str(row_data.original), 0.38, 13, HORIZONTAL_ALIGNMENT_LEFT)
		var recharged_cell = _build_table_cell(str(row_data.recharged), 0.38, 13, HORIZONTAL_ALIGNMENT_LEFT)
		table_row.add_child(element_cell.panel)
		table_row.add_child(original_cell.panel)
		table_row.add_child(recharged_cell.panel)

		comparison_rows.append({
			row_index = row_index,
			row = table_row,
			element_cell = element_cell.panel,
			element_label = element_cell.label,
			original_cell = original_cell.panel,
			original_label = original_cell.label,
			recharged_cell = recharged_cell.panel,
			recharged_label = recharged_cell.label
		})

func _normalize_ruleset(ruleset_id):
	var normalized = str(ruleset_id).strip_edges().to_lower()
	for option_info in RULESET_OPTIONS:
		if str(option_info.id) == normalized:
			return normalized
	return DEFAULT_RULESET

func _create_ruleset_card(option_info):
	var ruleset_id = str(option_info.id)
	var card_panel = PanelContainer.new()
	card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_panel.custom_minimum_size = Vector2(0, 68)
	card_panel.add_theme_stylebox_override("panel", _unselected_card_style)

	var card_layout = VBoxContainer.new()
	card_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	card_layout.add_theme_constant_override("separation", 4)
	card_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.add_child(card_layout)

	var name_label = Label.new()
	name_label.text = str(option_info.label)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 21)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(name_label)

	var subtitle_label = Label.new()
	subtitle_label.text = str(option_info.subtitle)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_font_size_override("font_size", 13)
	subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86, 0.92))
	subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(subtitle_label)

	var card_button = VW.Chrome.invisible_button()
	VW.Chrome.attach_focus_ring(card_button)
	card_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.pass_drag_to_scroll(card_button)
	card_button.pressed.connect(func():
		if VW.Audio != null:
			VW.Audio.play_sound_effect("ui_click")
		select_ruleset(ruleset_id, true)
	)
	card_button.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			select_ruleset(ruleset_id, true)
			emit_signal("ruleset_activated", ruleset_id)
	)
	card_button.mouse_entered.connect(func():
		_hovered_ruleset_id = ruleset_id
		_refresh_card_styles()
	)
	card_button.mouse_exited.connect(func():
		if _hovered_ruleset_id == ruleset_id:
			_hovered_ruleset_id = ""
			_refresh_card_styles()
	)
	card_panel.add_child(card_button)

	return {
		ruleset_id = ruleset_id,
		panel = card_panel,
		button = card_button,
		name_label = name_label,
		subtitle_label = subtitle_label
	}

func select_ruleset(ruleset_id, notify = true):
	var cleaned_ruleset = _normalize_ruleset(ruleset_id)
	if not ruleset_cards.has(cleaned_ruleset):
		return
	selected_ruleset = cleaned_ruleset
	_refresh_card_styles()
	_refresh_table_styles()
	if notify:
		emit_signal("ruleset_selected", selected_ruleset)

func _refresh_card_styles():
	for ruleset_id in ruleset_cards.keys():
		var card_entry = ruleset_cards[ruleset_id]
		var is_selected = (ruleset_id == selected_ruleset)
		var is_hovered = (ruleset_id == _hovered_ruleset_id)
		if is_selected:
			card_entry.panel.add_theme_stylebox_override("panel", _selected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
			card_entry.subtitle_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84, 1.0))
		elif is_hovered:
			card_entry.panel.add_theme_stylebox_override("panel", _hover_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92, 1.0))
			card_entry.subtitle_label.add_theme_color_override("font_color", Color(0.86, 0.89, 0.94, 0.96))
		else:
			card_entry.panel.add_theme_stylebox_override("panel", _unselected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84, 1.0))
			card_entry.subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86, 0.92))

func _refresh_table_styles():
	var is_original_selected = (selected_ruleset == "original")
	var is_recharged_selected = (selected_ruleset == "recharged")
	if _header_row_entry != null:
		_header_row_entry.element_cell.add_theme_stylebox_override("panel", _header_cell_style)
		_header_row_entry.element_label.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94, 0.96))
		_header_row_entry.original_cell.add_theme_stylebox_override("panel", _header_selected_cell_style if is_original_selected else _header_cell_style)
		_header_row_entry.original_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0) if is_original_selected else Color(0.86, 0.88, 0.92, 0.94))
		_header_row_entry.recharged_cell.add_theme_stylebox_override("panel", _header_selected_cell_style if is_recharged_selected else _header_cell_style)
		_header_row_entry.recharged_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0) if is_recharged_selected else Color(0.86, 0.88, 0.92, 0.94))

	for row_entry in comparison_rows:
		var is_even = (int(row_entry.row_index) % 2 == 0)
		var base_style = _row_even_cell_style if is_even else _row_odd_cell_style
		var selected_style = _row_even_selected_cell_style if is_even else _row_odd_selected_cell_style
		row_entry.element_cell.add_theme_stylebox_override("panel", base_style)
		row_entry.element_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56, 1.0))
		row_entry.original_cell.add_theme_stylebox_override("panel", selected_style if is_original_selected else base_style)
		row_entry.original_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86, 1.0) if is_original_selected else Color(0.76, 0.80, 0.86, 0.92))
		row_entry.recharged_cell.add_theme_stylebox_override("panel", selected_style if is_recharged_selected else base_style)
		row_entry.recharged_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86, 1.0) if is_recharged_selected else Color(0.76, 0.80, 0.86, 0.92))

func get_selected_ruleset():
	return selected_ruleset

func save_settings():
	VW.Settings.change("match_setup", "ruleset", selected_ruleset)

func scroll_by_direction(direction):
	if _table_scroll == null or not is_instance_valid(_table_scroll):
		return false
	return VW.Chrome.scroll_container_by(_table_scroll, direction)

func update_responsive_layout():
	if ruleset_grid == null or not is_instance_valid(ruleset_grid):
		return
	var is_portrait = VW.is_portrait()
	var viewport_width = VW.get_viewport_size().x
	ruleset_grid.columns = 1 if is_portrait or viewport_width < 680.0 else 2

func focus_default_control():
	if ruleset_cards.has(selected_ruleset):
		var selected_button = ruleset_cards[selected_ruleset].button
		if is_instance_valid(selected_button):
			selected_button.call_deferred("grab_focus")
			return
	for ruleset_id in ruleset_cards.keys():
		var first_button = ruleset_cards[ruleset_id].button
		if is_instance_valid(first_button):
			first_button.call_deferred("grab_focus")
			return
