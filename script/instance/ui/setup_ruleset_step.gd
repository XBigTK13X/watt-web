extends VBoxContainer

signal ruleset_selected(ruleset_id)
signal ruleset_activated(ruleset_id)

const DEFAULT_RULESET = "original"
const RULESET_OPTIONS = [
	{
		id = "original",
		label = "Original",
		summary = "First Edition base game. Standard shuffled deck (fixed 03-10 opening market) without plug/socket separation. City-count obsolescence and stagnant-market removal apply, and there is no discount token. Germany and USA use their standard rules (no #39 phase-out or 8E coal storage). 2-player: pure two-player game with 4 max plants, 10 cities for Step 2, and 21 cities to end."
	},
	{
		id = "recharged",
		label = "Recharged",
		summary = "Recharged Edition. Plug/socket deck setup splits 13 plug cards from 29 socket cards and opens with 8 plug cards; Garbage starts at 6 Elektro. The \"1\" discount token marks the lowest market plant instead of city-count obsolescence, with stagnant-market removal replaced by the discount token rule. Germany adds #39 Nuclear Phase-Out; USA adds an 8E coal storage space. 2-player: Against the Trust with 3 max plants, 7 cities for Step 2, and 18 cities to end."
	}
]

var ruleset_grid = null
var ruleset_cards = {}
var selected_ruleset = DEFAULT_RULESET

var _selected_card_style = null
var _unselected_card_style = null
var _hover_card_style = null
var _hovered_ruleset_id = ""
var _instruction_label = null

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

func _build_ui():
	_instruction_label = Label.new()
	_instruction_label.text = "Select a ruleset:"
	_instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction_label.add_theme_font_size_override("font_size", 17)
	add_child(_instruction_label)

	var grid_scroll = ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(grid_scroll, false, true)
	add_child(grid_scroll)

	ruleset_grid = GridContainer.new()
	ruleset_grid.columns = 2
	ruleset_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ruleset_grid.add_theme_constant_override("h_separation", 14)
	ruleset_grid.add_theme_constant_override("v_separation", 14)
	grid_scroll.add_child(ruleset_grid)

	var saved_ruleset = _normalize_ruleset(str(VW.Settings.get_value("match_setup", "ruleset", DEFAULT_RULESET)))
	for option_info in RULESET_OPTIONS:
		var ruleset_id = str(option_info.id)
		var card_entry = _create_ruleset_card(option_info)
		ruleset_grid.add_child(card_entry.panel)
		ruleset_cards[ruleset_id] = card_entry

	select_ruleset(saved_ruleset, false)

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
	card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_panel.add_theme_stylebox_override("panel", _unselected_card_style)

	var card_layout = VBoxContainer.new()
	card_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_layout.add_theme_constant_override("separation", 10)
	card_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.add_child(card_layout)

	var name_label = Label.new()
	name_label.text = str(option_info.label)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 21)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(name_label)

	var summary_label = Label.new()
	summary_label.text = str(option_info.summary)
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summary_label.add_theme_font_size_override("font_size", 13)
	summary_label.add_theme_color_override("font_color", Color(0.80, 0.83, 0.88, 0.94))
	summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(summary_label)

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
		summary_label = summary_label
	}

func select_ruleset(ruleset_id, notify = true):
	var cleaned_ruleset = _normalize_ruleset(ruleset_id)
	if not ruleset_cards.has(cleaned_ruleset):
		return
	selected_ruleset = cleaned_ruleset
	_refresh_card_styles()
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
			card_entry.summary_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84, 1.0))
		elif is_hovered:
			card_entry.panel.add_theme_stylebox_override("panel", _hover_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92, 1.0))
			card_entry.summary_label.add_theme_color_override("font_color", Color(0.86, 0.89, 0.94, 0.96))
		else:
			card_entry.panel.add_theme_stylebox_override("panel", _unselected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84, 1.0))
			card_entry.summary_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86, 0.92))

func get_selected_ruleset():
	return selected_ruleset

func save_settings():
	VW.Settings.change("match_setup", "ruleset", selected_ruleset)

func update_responsive_layout():
	if ruleset_grid == null or not is_instance_valid(ruleset_grid):
		return
	var is_portrait = VW.is_portrait()
	var viewport_width = VW.get_viewport_size().x
	ruleset_grid.columns = 1 if is_portrait or viewport_width < 760.0 else 2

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
