extends RefCounted

const ALL_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16]
const RESOURCE_TYPES = ["coal", "oil", "garbage", "uranium"]

static func rebuild_market_grid(grid_container, current_game_state, pending_cart, on_row_activated, row_enabled_by_resource = {}):
	var bin_cells = {}
	if current_game_state == null:
		return bin_cells

	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.queue_free()

	var corner = Label.new()
	corner.text = "Price"
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	corner.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	grid_container.add_child(corner)

	for price in ALL_PRICES:
		var price_cell = VW.Chrome.panel_container(Vector2(0, 34), Color(0.16, 0.19, 0.26, 0.95), Color(0.85, 0.68, 0.25, 0.8))
		price_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var price_row = HBoxContainer.new()
		price_row.alignment = BoxContainer.ALIGNMENT_CENTER
		price_row.add_theme_constant_override("separation", 3)
		price_cell.add_child(price_row)
		var price_label = Label.new()
		price_label.text = str(price)
		price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		price_label.add_theme_font_size_override("font_size", 15)
		price_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
		price_row.add_child(price_label)
		var badge_texture = VW.Assets.get_ui_texture("elektro_badge")
		if badge_texture != null:
			var badge = TextureRect.new()
			badge.texture = badge_texture
			badge.custom_minimum_size = Vector2(18, 18)
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			price_row.add_child(badge)
		grid_container.add_child(price_cell)

	var market = current_game_state.get("resource_market", {})
	var map_definition = VW.Database.get_map(current_game_state.get("map_id", "germany"))
	var seat_count = current_game_state.get("players", []).size()
	var refill_table = [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]
	if map_definition != null and map_definition.player_count_info.has(seat_count):
		refill_table = map_definition.player_count_info[seat_count].get("refill", refill_table)
	var current_step = clamp(int(current_game_state.get("step", 1)), 1, 3)

	for resource_index in range(RESOURCE_TYPES.size()):
		var resource_type = RESOURCE_TYPES[resource_index]
		var bins = market.get(resource_type, [])
		var bin_by_price = {}
		var next_price = -1
		for bin_entry in bins:
			var price_value = int(bin_entry.get("price", 0))
			var amount = int(bin_entry.get("amount", 0))
			bin_by_price[price_value] = bin_entry
			if amount > 0 and next_price == -1:
				next_price = price_value

		var row_header_box = VBoxContainer.new()
		row_header_box.alignment = BoxContainer.ALIGNMENT_CENTER
		row_header_box.add_theme_constant_override("separation", 4)

		var row_button = Button.new()
		row_button.name = "row_button_" + resource_type
		row_button.text = resource_type.capitalize()
		row_button.icon = VW.Assets.get_resource_texture(resource_type)
		row_button.expand_icon = true
		row_button.add_theme_constant_override("icon_max_width", 56)
		row_button.add_theme_font_size_override("font_size", 16)
		row_button.custom_minimum_size = Vector2(180, 62)
		row_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		VW.Chrome.pass_drag_to_scroll(row_button)
		var row_enabled = bool(row_enabled_by_resource.get(resource_type, true))
		row_button.disabled = not row_enabled
		row_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if row_enabled else Control.CURSOR_ARROW
		VW.Chrome.attach_focus_ring(row_button)
		row_button.focus_mode = Control.FOCUS_ALL if row_enabled else Control.FOCUS_NONE
		row_button.pressed.connect(func(): on_row_activated.call(resource_type))
		row_header_box.add_child(row_button)

		var refill_row = HBoxContainer.new()
		refill_row.alignment = BoxContainer.ALIGNMENT_CENTER
		refill_row.add_theme_constant_override("separation", 6)
		for step_index in range(3):
			var is_active_step = (step_index == current_step - 1)
			var square_bg = Color(0.24, 0.30, 0.18, 0.98) if is_active_step else Color(0.11, 0.14, 0.19, 0.95)
			var square_border = Color(0.96, 0.80, 0.28, 0.98) if is_active_step else Color(0.35, 0.42, 0.54, 0.85)
			var rate_square = VW.Chrome.panel_container(Vector2(30, 28), square_bg, square_border)
			rate_square.modulate = Color(1, 1, 1, 1.0) if is_active_step else Color(1, 1, 1, 0.32)
			var rate_label = Label.new()
			var rate_value = int(refill_table[step_index][resource_index]) if step_index < refill_table.size() and resource_index < refill_table[step_index].size() else 0
			rate_label.text = str(rate_value)
			rate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rate_label.add_theme_font_size_override("font_size", 14)
			rate_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.38) if is_active_step else Color(0.82, 0.86, 0.92))
			rate_square.add_child(rate_label)
			refill_row.add_child(rate_square)
		row_header_box.add_child(refill_row)
		grid_container.add_child(row_header_box)

		var pending_remaining = int(pending_cart.get(resource_type, 0))
		for price in ALL_PRICES:
			if bin_by_price.has(price):
				var entry = bin_by_price[price]
				var capacity = int(entry.get("capacity", 0))
				var amount = int(entry.get("amount", 0))
				var is_cheapest = (price == next_price)
				var border_color = Color(0.35, 0.92, 0.45, 0.95) if is_cheapest else Color(0.35, 0.42, 0.54, 0.85)
				var space_panel = VW.Chrome.panel_container(Vector2(0, 96), Color(0.13, 0.16, 0.22, 0.95), border_color)
				space_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var slot_box = VBoxContainer.new()
				slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
				slot_box.add_theme_constant_override("separation", 2)
				space_panel.add_child(slot_box)
				if capacity == 3:
					var top_checked = 0 < amount and pending_remaining > 0
					if top_checked:
						pending_remaining -= 1
					var top_row = HBoxContainer.new()
					top_row.alignment = BoxContainer.ALIGNMENT_CENTER
					top_row.add_child(_make_slot_icon(resource_type, Vector2(38, 38), 0 < amount, top_checked))
					slot_box.add_child(top_row)
					var bottom_left_checked = 1 < amount and pending_remaining > 0
					if bottom_left_checked:
						pending_remaining -= 1
					var bottom_right_checked = 2 < amount and pending_remaining > 0
					if bottom_right_checked:
						pending_remaining -= 1
					var bottom_row = HBoxContainer.new()
					bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER
					bottom_row.add_theme_constant_override("separation", 2)
					bottom_row.add_child(_make_slot_icon(resource_type, Vector2(38, 38), 1 < amount, bottom_left_checked))
					bottom_row.add_child(_make_slot_icon(resource_type, Vector2(38, 38), 2 < amount, bottom_right_checked))
					slot_box.add_child(bottom_row)
				else:
					for slot_index in range(capacity):
						var is_checked = slot_index < amount and pending_remaining > 0
						if is_checked:
							pending_remaining -= 1
						slot_box.add_child(_make_slot_icon(resource_type, Vector2(44, 44), slot_index < amount, is_checked))
				grid_container.add_child(space_panel)
				bin_cells[resource_type + ":" + str(price)] = space_panel
			else:
				var unused_panel = VW.Chrome.panel_container(Vector2(0, 96), Color(0.06, 0.07, 0.10, 0.65), Color(0.18, 0.21, 0.27, 0.4))
				unused_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid_container.add_child(unused_panel)
	return bin_cells

static func _make_slot_icon(resource_type, icon_size, is_filled, is_checked = false):
	var token_icon = TextureRect.new()
	token_icon.texture = VW.Assets.get_resource_texture(resource_type)
	token_icon.custom_minimum_size = icon_size
	token_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	token_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	token_icon.modulate = Color(1, 1, 1, 1.0) if is_filled else Color(0.3, 0.3, 0.35, 0.28)
	if is_checked:
		var check_label = Label.new()
		check_label.text = "✓"
		check_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		check_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		check_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		check_label.add_theme_font_size_override("font_size", 26)
		check_label.add_theme_color_override("font_color", Color(0.25, 0.98, 0.42))
		check_label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.06, 0.95))
		check_label.add_theme_constant_override("outline_size", 6)
		token_icon.add_child(check_label)
	return token_icon

