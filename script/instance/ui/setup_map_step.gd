extends VBoxContainer

signal map_selected(map_id)
signal map_activated(map_id)

const StarRatingView = preload("res://script/instance/ui/star_rating_view.gd")
const SetupMapDetailPanel = preload("res://script/instance/ui/setup_map_detail_panel.gd")

const DEFAULT_RULESET = "original"

var content_split = null
var map_list_scroll = null
var map_grid = null
var map_cards = {}
var ordered_map_ids = []
var detail_panel = null
var selected_map_id = ""
var active_ruleset = DEFAULT_RULESET

var _selected_card_style = null
var _unselected_card_style = null
var _hover_card_style = null
var _preview_frame_style = null
var _hovered_map_id = ""
var _focused_map_id = ""
var _instruction_label = null

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_init_styles()
	_build_ui()
	configure_for_ruleset(str(VW.Settings.get_value("match_setup", "ruleset", DEFAULT_RULESET)))

func _init_styles():
	_selected_card_style = StyleBoxFlat.new()
	_selected_card_style.bg_color = Color(0.22, 0.19, 0.11, 0.96)
	_selected_card_style.border_color = Color(0.98, 0.80, 0.28, 1.0)
	_selected_card_style.set_border_width_all(3)
	_selected_card_style.set_corner_radius_all(7)
	_selected_card_style.set_content_margin_all(6)

	_unselected_card_style = StyleBoxFlat.new()
	_unselected_card_style.bg_color = Color(0.10, 0.13, 0.18, 0.92)
	_unselected_card_style.border_color = Color(0.28, 0.34, 0.44, 0.85)
	_unselected_card_style.set_border_width_all(1)
	_unselected_card_style.set_corner_radius_all(7)
	_unselected_card_style.set_content_margin_all(6)

	_hover_card_style = StyleBoxFlat.new()
	_hover_card_style.bg_color = Color(0.15, 0.19, 0.26, 0.96)
	_hover_card_style.border_color = Color(0.62, 0.70, 0.82, 0.95)
	_hover_card_style.set_border_width_all(2)
	_hover_card_style.set_corner_radius_all(7)
	_hover_card_style.set_content_margin_all(6)

	_preview_frame_style = StyleBoxFlat.new()
	_preview_frame_style.bg_color = Color(0.05, 0.07, 0.10, 1.0)
	_preview_frame_style.border_color = Color(0.24, 0.28, 0.36, 0.90)
	_preview_frame_style.set_border_width_all(1)
	_preview_frame_style.set_corner_radius_all(4)
	_preview_frame_style.set_content_margin_all(2)

func _build_ui():
	_instruction_label = Label.new()
	_instruction_label.text = "Select a map:"
	_instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction_label.add_theme_font_size_override("font_size", 17)
	add_child(_instruction_label)

	content_split = BoxContainer.new()
	content_split.vertical = false
	content_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_split.add_theme_constant_override("separation", 14)
	add_child(content_split)

	map_list_scroll = ScrollContainer.new()
	map_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_list_scroll.size_flags_stretch_ratio = 2.0
	map_list_scroll.custom_minimum_size = Vector2(0, 0)
	VW.Chrome.configure_scroll_container(map_list_scroll, false, true)
	content_split.add_child(map_list_scroll)

	map_grid = GridContainer.new()
	map_grid.columns = 6
	map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_grid.add_theme_constant_override("h_separation", 8)
	map_grid.add_theme_constant_override("v_separation", 8)
	map_list_scroll.add_child(map_grid)

	detail_panel = SetupMapDetailPanel.new()
	detail_panel.size_flags_stretch_ratio = 1.0
	content_split.add_child(detail_panel)

func _normalize_ruleset(ruleset_id):
	var normalized = str(ruleset_id).strip_edges().to_lower()
	if normalized == "original" or normalized == "recharged":
		return normalized
	return DEFAULT_RULESET

func _map_display_name(map_id, map_definition):
	if map_definition != null and str(map_definition.display_name).strip_edges() != "":
		return str(map_definition.display_name).strip_edges()
	return str(map_id).replace("_", " ").capitalize()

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
	ordered_map_ids.clear()
	_hovered_map_id = ""
	_focused_map_id = ""
	selected_map_id = ""

	var available_maps = VW.Database.list_maps(false, false, active_ruleset)
	available_maps.sort_custom(func(first_map_id, second_map_id):
		var first_definition = VW.Database.get_map(first_map_id)
		var second_definition = VW.Database.get_map(second_map_id)
		var first_name = _map_display_name(first_map_id, first_definition).to_lower()
		var second_name = _map_display_name(second_map_id, second_definition).to_lower()
		if first_name == second_name:
			return str(first_map_id) < str(second_map_id)
		return first_name < second_name
	)

	for map_id in available_maps:
		var map_definition = VW.Database.get_map(map_id)
		var card_entry = _create_map_card(map_id, map_definition)
		map_grid.add_child(card_entry.panel)
		map_cards[map_id] = card_entry
		ordered_map_ids.append(map_id)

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
	_refresh_detail_panel(true)
	update_responsive_layout()

func _create_map_card(map_id, map_definition):
	var card_panel = PanelContainer.new()
	card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_panel.size_flags_vertical = Control.SIZE_FILL
	card_panel.add_theme_stylebox_override("panel", _unselected_card_style)

	var card_layout = VBoxContainer.new()
	card_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_layout.add_theme_constant_override("separation", 4)
	card_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.add_child(card_layout)

	var preview_frame = PanelContainer.new()
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_theme_stylebox_override("panel", _preview_frame_style)
	card_layout.add_child(preview_frame)

	var preview_rect = TextureRect.new()
	preview_rect.texture = VW.Assets.get_map_preview_texture(map_id)
	preview_rect.custom_minimum_size = Vector2(0, 82)
	preview_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(preview_rect)

	var map_name = _map_display_name(map_id, map_definition)
	var name_label = Label.new()
	name_label.text = map_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layout.add_child(name_label)

	var map_star_rating = int(map_definition.star_rating) if map_definition != null else 1
	var star_rating_view = StarRatingView.new()
	star_rating_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	star_rating_view.configure(map_star_rating, 13.0, 3.0, false)
	card_layout.add_child(star_rating_view)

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
		_refresh_detail_panel()
	)
	card_button.mouse_exited.connect(func():
		if _hovered_map_id == map_id:
			_hovered_map_id = ""
			_refresh_card_styles()
			_refresh_detail_panel()
	)
	card_button.focus_entered.connect(func():
		_focused_map_id = map_id
		_refresh_detail_panel()
	)
	card_button.focus_exited.connect(func():
		if _focused_map_id == map_id:
			_focused_map_id = ""
			_refresh_detail_panel()
	)
	card_panel.add_child(card_button)

	return {
		map_id = map_id,
		panel = card_panel,
		button = card_button,
		preview_rect = preview_rect,
		name_label = name_label,
		star_rating_view = star_rating_view,
		star_rating = map_star_rating
	}

func select_map(map_id, notify = true):
	var cleaned_map_id = str(map_id)
	if not map_cards.has(cleaned_map_id):
		return
	selected_map_id = cleaned_map_id
	_refresh_card_styles()
	_refresh_detail_panel()
	if notify:
		emit_signal("map_selected", selected_map_id)

func _resolve_detail_map_id():
	if _hovered_map_id != "" and map_cards.has(_hovered_map_id):
		return _hovered_map_id
	if _focused_map_id != "" and map_cards.has(_focused_map_id):
		return _focused_map_id
	if selected_map_id != "" and map_cards.has(selected_map_id):
		return selected_map_id
	if not ordered_map_ids.is_empty():
		return str(ordered_map_ids[0])
	return ""

func _refresh_detail_panel(force_refresh = false):
	if detail_panel == null or not is_instance_valid(detail_panel):
		return
	var target_map_id = _resolve_detail_map_id()
	var map_definition = VW.Database.get_map(target_map_id) if target_map_id != "" else null
	detail_panel.show_map(target_map_id, map_definition, active_ruleset, force_refresh)

func _refresh_card_styles():
	for map_id in map_cards.keys():
		var card_entry = map_cards[map_id]
		var is_selected = (map_id == selected_map_id)
		var is_hovered = (map_id == _hovered_map_id)
		if is_selected:
			card_entry.panel.add_theme_stylebox_override("panel", _selected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
		elif is_hovered:
			card_entry.panel.add_theme_stylebox_override("panel", _hover_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92, 1.0))
		else:
			card_entry.panel.add_theme_stylebox_override("panel", _unselected_card_style)
			card_entry.name_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84, 1.0))

func get_selected_map_id():
	return selected_map_id

func get_displayed_detail_map_id():
	if detail_panel == null or not is_instance_valid(detail_panel):
		return ""
	return detail_panel.get_displayed_map_id()

func get_displayed_detail_text():
	if detail_panel == null or not is_instance_valid(detail_panel):
		return ""
	return detail_panel.get_displayed_text()

func get_active_ruleset():
	return active_ruleset

func save_settings():
	if selected_map_id != "" and map_cards.has(selected_map_id):
		VW.Settings.change("match_setup", "map_id", selected_map_id)

func scroll_detail_by_direction(direction):
	if detail_panel == null or not is_instance_valid(detail_panel):
		return false
	return detail_panel.scroll_by_direction(direction)

func _apply_card_sizing(preview_height, name_font_size, star_size):
	for map_id in map_cards.keys():
		var card_entry = map_cards[map_id]
		if is_instance_valid(card_entry.preview_rect):
			card_entry.preview_rect.custom_minimum_size = Vector2(0, preview_height)
		if is_instance_valid(card_entry.name_label):
			card_entry.name_label.add_theme_font_size_override("font_size", name_font_size)
		if is_instance_valid(card_entry.star_rating_view):
			card_entry.star_rating_view.configure(card_entry.star_rating, star_size, 3.0, false)

func update_responsive_layout():
	if map_grid == null or not is_instance_valid(map_grid) or content_split == null or not is_instance_valid(content_split):
		return
	var is_portrait = VW.is_portrait()
	var viewport_size = VW.get_viewport_size()
	var viewport_width = viewport_size.x
	var viewport_height = viewport_size.y
	if is_portrait or viewport_width < 680.0:
		content_split.vertical = true
		map_list_scroll.size_flags_stretch_ratio = 1.6
		detail_panel.size_flags_stretch_ratio = 1.0
		map_grid.columns = 2 if viewport_width < 460.0 else 3
		_apply_card_sizing(72, 13, 12.0)
	else:
		content_split.vertical = false
		map_list_scroll.size_flags_stretch_ratio = 2.0
		detail_panel.size_flags_stretch_ratio = 1.0
		if viewport_width >= 1500.0:
			map_grid.columns = 6
			var wide_preview_height = 104 if viewport_height >= 960.0 else 86
			_apply_card_sizing(wide_preview_height, 14, 14.0)
		elif viewport_width >= 1180.0:
			map_grid.columns = 6
			var medium_preview_height = 84 if viewport_height >= 820.0 else 72
			_apply_card_sizing(medium_preview_height, 13, 12.0)
		elif viewport_width >= 900.0:
			map_grid.columns = 4
			_apply_card_sizing(78, 13, 12.0)
		else:
			map_grid.columns = 3
			_apply_card_sizing(76, 13, 12.0)

func focus_default_control():
	if map_cards.has(selected_map_id):
		var selected_button = map_cards[selected_map_id].button
		if is_instance_valid(selected_button):
			selected_button.call_deferred("grab_focus")
			return
	for map_id in ordered_map_ids:
		if map_cards.has(map_id):
			var first_button = map_cards[map_id].button
			if is_instance_valid(first_button):
				first_button.call_deferred("grab_focus")
				return
