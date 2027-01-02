extends PanelContainer

const StarRatingView = preload("res://script/instance/ui/star_rating_view.gd")
const MapRulesSummaryBuilder = preload("res://script/instance/rules/map_rules_summary_builder.gd")

const CANONICAL_SECTION_ORDER = MapRulesSummaryBuilder.CANONICAL_SECTION_ORDER
const RATING_LABELS = {
	1: "Core Rules",
	2: "Light Variations",
	3: "Moderate Variations",
	4: "Major Variations",
	5: "Extensive Variations"
}

var name_label = null
var star_rating_view = null
var rating_label = null
var detail_scroll = null
var sections_box = null

var _displayed_map_id = ""
var _displayed_ruleset = ""
var _displayed_section_titles = []

func _ready():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 0)
	_apply_panel_style()
	_build_ui()

func _apply_panel_style():
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.11, 0.16, 0.95)
	panel_style.border_color = Color(0.32, 0.38, 0.48, 0.90)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 14
	panel_style.content_margin_right = 14
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", panel_style)

func _build_ui():
	var detail_layout = VBoxContainer.new()
	detail_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_layout.add_theme_constant_override("separation", 10)
	add_child(detail_layout)

	name_label = Label.new()
	name_label.text = ""
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
	detail_layout.add_child(name_label)

	var rating_row = HBoxContainer.new()
	rating_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rating_row.add_theme_constant_override("separation", 8)
	detail_layout.add_child(rating_row)

	star_rating_view = StarRatingView.new()
	star_rating_view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star_rating_view.configure(1, 16.0, 3.0, true)
	rating_row.add_child(star_rating_view)

	rating_label = Label.new()
	rating_label.text = ""
	rating_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rating_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rating_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rating_label.add_theme_font_size_override("font_size", 12)
	rating_label.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90, 0.94))
	rating_row.add_child(rating_label)

	var header_divider = HSeparator.new()
	detail_layout.add_child(header_divider)

	detail_scroll = ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(detail_scroll, false, true)
	detail_layout.add_child(detail_scroll)

	sections_box = VBoxContainer.new()
	sections_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections_box.add_theme_constant_override("separation", 14)
	detail_scroll.add_child(sections_box)

func _add_section(section_title, paragraph_parts):
	if paragraph_parts.is_empty():
		return
	if sections_box.get_child_count() > 0:
		var section_divider = HSeparator.new()
		sections_box.add_child(section_divider)

	var section_container = VBoxContainer.new()
	section_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section_container.add_theme_constant_override("separation", 8)
	sections_box.add_child(section_container)

	var heading_label = Label.new()
	heading_label.text = section_title
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_label.add_theme_font_size_override("font_size", 12)
	heading_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.44, 1.0))
	section_container.add_child(heading_label)

	for part_text in paragraph_parts:
		var paragraph_label = Label.new()
		paragraph_label.text = str(part_text)
		paragraph_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paragraph_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		paragraph_label.add_theme_font_size_override("font_size", 13)
		paragraph_label.add_theme_color_override("font_color", Color(0.86, 0.89, 0.94, 0.96))
		section_container.add_child(paragraph_label)

	_displayed_section_titles.append(section_title)

func show_map(map_id, map_definition, active_ruleset, force_refresh = false):
	if sections_box == null or not is_instance_valid(sections_box):
		return
	var target_map_id = str(map_id)
	var normalized_ruleset = str(active_ruleset).strip_edges().to_lower()
	if not force_refresh and target_map_id == _displayed_map_id and normalized_ruleset == _displayed_ruleset:
		return
	_displayed_map_id = target_map_id
	_displayed_ruleset = normalized_ruleset
	_displayed_section_titles.clear()

	for child in sections_box.get_children():
		sections_box.remove_child(child)
		child.queue_free()

	if target_map_id == "" or map_definition == null:
		name_label.text = ""
		rating_label.text = ""
		star_rating_view.set_rating(1)
		return

	var map_name = str(map_definition.display_name).strip_edges()
	if map_name == "":
		map_name = target_map_id.replace("_", " ").capitalize()
	var star_rating = int(map_definition.star_rating)
	name_label.text = map_name
	star_rating_view.set_rating(star_rating)
	rating_label.text = str(star_rating) + "/5  " + str(RATING_LABELS.get(star_rating, "Core Rules"))

	var sections = MapRulesSummaryBuilder.build_sections(map_definition, normalized_ruleset)
	for section_entry in sections:
		_add_section(str(section_entry.title), section_entry.items)

	if detail_scroll != null and is_instance_valid(detail_scroll):
		detail_scroll.scroll_vertical = 0

func get_displayed_map_id():
	return _displayed_map_id

func get_displayed_section_titles():
	return _displayed_section_titles.duplicate()

func get_displayed_text():
	if sections_box == null or not is_instance_valid(sections_box):
		return ""
	var text_lines = []
	for section_child in sections_box.get_children():
		if section_child is VBoxContainer:
			for label_child in section_child.get_children():
				if label_child is Label:
					text_lines.append(str(label_child.text))
	return "\n".join(text_lines)

func scroll_by_direction(direction):
	if detail_scroll == null or not is_instance_valid(detail_scroll):
		return false
	return VW.Chrome.scroll_container_by(detail_scroll, direction)
