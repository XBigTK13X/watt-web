extends HBoxContainer

const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")

signal pip_activated(plant_number, slot_index, slot_data)
signal card_activated(plant_number)

var _plant_number = 0
var _slot_column = null
var _card_container = null
var _card_button = null
var _pip_controls = []
var _slot_data_list = []

class _CheckmarkOverlay extends Control:
	func _ready():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw():
		var badge_radius = max(7.0, min(size.x, size.y) * 0.34)
		var badge_center = Vector2(size.x - badge_radius - 1.0, size.y - badge_radius - 1.0)
		draw_circle(badge_center, badge_radius + 1.5, Color(0.05, 0.16, 0.08, 0.96))
		draw_circle(badge_center, badge_radius, Color(0.18, 0.78, 0.36, 1.0))
		var left_point = badge_center + Vector2(-badge_radius * 0.48, badge_radius * 0.02)
		var bottom_point = badge_center + Vector2(-badge_radius * 0.1, badge_radius * 0.42)
		var right_point = badge_center + Vector2(badge_radius * 0.52, -badge_radius * 0.38)
		draw_polyline(PackedVector2Array([left_point, bottom_point, right_point]), Color(0.98, 1.0, 0.98, 1.0), max(2.2, badge_radius * 0.28), true)

func setup(plant_definition, deck_id = "base_game", options = {}):
	for child in get_children():
		child.queue_free()
	_pip_controls.clear()
	_slot_data_list.clear()
	_slot_column = null
	_card_container = null
	_card_button = null
	var resource_labels = ResourceLabels.from_options(options)

	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_CENTER

	if plant_definition == null:
		_plant_number = 0
		return

	_plant_number = int(plant_definition.number)
	var options_game_state = options.get("game_state", null)
	var card_size = options.get("card_size", Vector2(124, 162))
	var capacity = ResourceMarket.plant_storage_capacity(plant_definition, options_game_state)
	var normalized_slots = _normalize_slots(capacity, options)
	_slot_data_list = normalized_slots

	if capacity > 0:
		_slot_column = VBoxContainer.new()
		_slot_column.name = "SlotColumn"
		_slot_column.alignment = BoxContainer.ALIGNMENT_CENTER
		var pip_separation = 4
		_slot_column.add_theme_constant_override("separation", pip_separation)
		var available_height = max(24.0, float(card_size.y) - float(pip_separation * max(0, capacity - 1)))
		var pip_side = clampi(int(floor(available_height / float(capacity))), 20, 34)
		var pip_size = Vector2(pip_side, pip_side)
		_slot_column.custom_minimum_size = Vector2(pip_side, card_size.y)
		add_child(_slot_column)

		for slot_index in range(capacity):
			var slot_data = normalized_slots[slot_index]
			var pip_control = _build_pip_control(slot_index, slot_data, pip_size)
			_slot_column.add_child(pip_control)
			_pip_controls.append(pip_control)

	var right_column = VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 4)
	right_column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(right_column)

	var card_interactive = bool(options.get("card_interactive", false))
	var card_disabled = bool(options.get("card_disabled", false))
	var card_selected = bool(options.get("card_selected", false))
	var card_highlighted = bool(options.get("card_highlighted", false))
	var highlight_color = options.get("highlight_color", Color(0.95, 0.78, 0.25, 1.0))
	var selected_color = options.get("selected_color", Color(0.24, 0.84, 0.44, 1.0))

	var border_color = Color(0.26, 0.31, 0.40, 0.88)
	var border_width = 2
	if card_selected:
		border_color = selected_color
		border_width = 3
	elif card_highlighted:
		border_color = highlight_color
		border_width = 3

	var card_visual = VW.Assets.build_plant_card(plant_definition, deck_id, card_size, resource_labels)
	card_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if card_interactive:
		var button = Button.new()
		button.name = "CardButton"
		button.custom_minimum_size = card_size + Vector2(8, 8)
		button.disabled = card_disabled
		button.focus_mode = Control.FOCUS_NONE if card_disabled else Control.FOCUS_ALL
		var normal_style = _make_card_style(Color(0.10, 0.12, 0.17, 0.92), border_color, border_width)
		var hover_style = _make_card_style(Color(0.14, 0.18, 0.25, 0.96), highlight_color if card_highlighted else Color(0.55, 0.74, 0.96, 1.0), 3)
		var disabled_style = _make_card_style(Color(0.08, 0.09, 0.12, 0.65), Color(0.20, 0.22, 0.27, 0.55), 1)
		button.add_theme_stylebox_override("normal", normal_style)
		button.add_theme_stylebox_override("hover", hover_style)
		button.add_theme_stylebox_override("pressed", hover_style)
		button.add_theme_stylebox_override("disabled", disabled_style)
		VW.Chrome.attach_focus_ring(button)
		VW.Chrome.pass_drag_to_scroll(button)
		var center_holder = CenterContainer.new()
		center_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_holder.add_child(card_visual)
		button.add_child(center_holder)
		var captured_number = _plant_number
		button.pressed.connect(func():
			emit_signal("card_activated", captured_number)
		)
		right_column.add_child(button)
		_card_button = button
		_card_container = button
	else:
		var frame = PanelContainer.new()
		frame.name = "CardFrame"
		frame.focus_mode = Control.FOCUS_NONE
		frame.mouse_filter = Control.MOUSE_FILTER_PASS
		frame.add_theme_stylebox_override("panel", _make_card_style(Color(0.10, 0.12, 0.17, 0.92), border_color, border_width))
		frame.add_child(card_visual)
		right_column.add_child(frame)
		_card_container = frame

	var default_fuel_text = _fuel_label_text(plant_definition)
	var alias_fuel_text = _fuel_label_text(plant_definition, resource_labels)
	if alias_fuel_text != default_fuel_text:
		var alias_label = Label.new()
		alias_label.name = "ResourceAliasLabel"
		alias_label.text = alias_fuel_text
		alias_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		alias_label.add_theme_font_size_override("font_size", 12)
		alias_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
		right_column.add_child(alias_label)
		tooltip_text = alias_fuel_text
		if card_visual is Control:
			card_visual.tooltip_text = alias_fuel_text
	if options_game_state != null:
		if AustraliaRules.is_uranium_mine(options_game_state, _plant_number) and str(options.get("footer_text", "")) == "":
			var mine_label = Label.new()
			mine_label.name = "uranium_mine_label"
			mine_label.text = "Uranium Mine (0 cities, 0 fuel)"
			mine_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mine_label.add_theme_font_size_override("font_size", 12)
			mine_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
			right_column.add_child(mine_label)
		var garbage_extra_cost = IndiaRules.garbage_extra_firing_cost(options_game_state)
		if garbage_extra_cost > 0 and not bool(plant_definition.is_hybrid) and str(plant_definition.fuel_type) == "garbage":
			var efficiency_label = Label.new()
			efficiency_label.name = "garbage_efficiency_label"
			efficiency_label.text = str(int(plant_definition.fuel_cost) + garbage_extra_cost) + "x Garbage (+" + str(garbage_extra_cost) + " India efficiency rule)"
			efficiency_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			efficiency_label.add_theme_font_size_override("font_size", 12)
			efficiency_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.34))
			right_column.add_child(efficiency_label)

	var footer_text = str(options.get("footer_text", ""))
	if footer_text != "":
		var footer_label = Label.new()
		footer_label.name = "FooterLabel"
		footer_label.text = footer_text
		footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		footer_label.add_theme_font_size_override("font_size", 12)
		var footer_color = options.get("footer_color", Color(0.78, 0.84, 0.92, 1.0))
		footer_label.add_theme_color_override("font_color", footer_color)
		right_column.add_child(footer_label)

static func _fuel_label_text(plant_definition, resource_labels = {}):
	if plant_definition == null:
		return ""
	if bool(plant_definition.is_step_three):
		return "Trigger Step 3"
	if bool(plant_definition.is_ecological):
		return "Ecological (0 fuel)"
	var fuel_type = str(plant_definition.fuel_type)
	if ResourceLabels.fuel_has_alias(fuel_type, resource_labels):
		return str(int(plant_definition.fuel_cost)) + "x " + ResourceLabels.fuel_display_name(fuel_type, resource_labels)
	return str(int(plant_definition.fuel_cost)) + "x " + fuel_type

func _normalize_slots(capacity, options):
	var normalized = []
	var provided_slots = options.get("slots", null)
	if typeof(provided_slots) == TYPE_ARRAY:
		for slot_index in range(capacity):
			if slot_index < provided_slots.size() and typeof(provided_slots[slot_index]) == TYPE_DICTIONARY:
				var entry = provided_slots[slot_index].duplicate(true)
				if not entry.has("resource"):
					entry["resource"] = ""
				if not entry.has("checked"):
					entry["checked"] = false
				if not entry.has("interactive"):
					entry["interactive"] = false
				if not entry.has("selected"):
					entry["selected"] = false
				if not entry.has("move_target"):
					entry["move_target"] = false
				normalized.append(entry)
			else:
				normalized.append({ resource = "", checked = false, interactive = false, selected = false, move_target = false })
		return normalized

	var stored_tokens = options.get("stored_tokens", [])
	for slot_index in range(capacity):
		var resource_name = ""
		if slot_index < stored_tokens.size():
			resource_name = str(stored_tokens[slot_index])
		normalized.append({
			resource = resource_name,
			checked = false,
			interactive = false,
			selected = false,
			move_target = false
		})
	return normalized

func _build_pip_control(slot_index, slot_data, pip_size):
	var resource_name = str(slot_data.get("resource", ""))
	var is_checked = bool(slot_data.get("checked", false))
	var is_interactive = bool(slot_data.get("interactive", false))
	var is_selected = bool(slot_data.get("selected", false))
	var is_move_target = bool(slot_data.get("move_target", false))
	var is_empty = resource_name == ""

	var fill_color = Color(0.08, 0.10, 0.14, 0.92) if is_empty else Color(0.16, 0.21, 0.29, 0.98)
	var border_color = Color(0.32, 0.37, 0.46, 0.72) if is_empty else VW.Assets.get_resource_color(resource_name)
	var border_width = 1
	if is_selected:
		fill_color = Color(0.34, 0.28, 0.12, 0.98)
		border_color = Color(0.98, 0.80, 0.24, 1.0)
		border_width = 3
	elif is_move_target:
		fill_color = Color(0.10, 0.22, 0.28, 0.96)
		border_color = Color(0.38, 0.88, 0.98, 1.0)
		border_width = 2
	elif is_checked:
		border_color = Color(0.24, 0.86, 0.44, 1.0)
		border_width = 2

	var content_holder = CenterContainer.new()
	content_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if not is_empty:
		var icon_side = max(14, int(pip_size.x) - 6)
		var icon_rect = TextureRect.new()
		icon_rect.name = "ResourceIcon"
		icon_rect.texture = VW.Assets.get_resource_texture(resource_name)
		icon_rect.custom_minimum_size = Vector2(icon_side, icon_side)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_holder.add_child(icon_rect)

	var pip_container = null
	if is_interactive:
		var button = Button.new()
		button.name = "PipButton_" + str(slot_index)
		button.custom_minimum_size = pip_size
		button.focus_mode = Control.FOCUS_ALL
		var normal_style = _make_pip_style(fill_color, border_color, border_width)
		var hover_border = Color(0.98, 0.86, 0.36, 1.0) if is_selected else (Color(0.55, 0.94, 1.0, 1.0) if is_move_target else (Color(0.45, 0.95, 0.58, 1.0) if is_checked else Color(0.85, 0.92, 1.0, 1.0)))
		var hover_style = _make_pip_style(fill_color.lightened(0.14), hover_border, max(2, border_width))
		button.add_theme_stylebox_override("normal", normal_style)
		button.add_theme_stylebox_override("hover", hover_style)
		button.add_theme_stylebox_override("pressed", hover_style)
		VW.Chrome.attach_focus_ring(button)
		VW.Chrome.pass_drag_to_scroll(button)
		button.add_child(content_holder)
		var captured_plant = _plant_number
		var captured_index = slot_index
		var captured_data = slot_data.duplicate(true)
		button.pressed.connect(func():
			emit_signal("pip_activated", captured_plant, captured_index, captured_data)
		)
		pip_container = button
	else:
		var panel = PanelContainer.new()
		panel.name = "PipSocket_" + str(slot_index)
		panel.custom_minimum_size = pip_size
		panel.focus_mode = Control.FOCUS_NONE
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_theme_stylebox_override("panel", _make_pip_style(fill_color, border_color, border_width))
		panel.add_child(content_holder)
		pip_container = panel

	if is_checked and not is_empty:
		var checkmark = _CheckmarkOverlay.new()
		checkmark.name = "CheckmarkOverlay"
		pip_container.add_child(checkmark)

	return pip_container

func _make_pip_style(fill_color, border_color, border_width):
	var style = StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(2)
	return style

func _make_card_style(fill_color, border_color, border_width):
	if VW != null and VW.Chrome != null:
		return VW.Chrome.make_plant_card_style(fill_color, border_color, border_width, 4)
	var style = StyleBoxFlat.new()
	style.bg_color = fill_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.set_content_margin_all(4)
	return style

func get_plant_number():
	return _plant_number

func get_pip_count():
	return _pip_controls.size()

func get_pip_controls():
	return _pip_controls

func get_pip_control(slot_index):
	if slot_index >= 0 and slot_index < _pip_controls.size():
		return _pip_controls[slot_index]
	return null

func get_card_button():
	return _card_button

func get_slot_data_list():
	return _slot_data_list
