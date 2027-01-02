extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")

const ALL_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16]
const CO2_TAX_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
const RESOURCE_TYPES = ["coal", "oil", "garbage", "uranium"]
const EXPORT_MARKET_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

static func rebuild_market_grid(map_definition, grid_container, current_game_state, pending_cart, on_row_activated, row_enabled_by_resource = {}, market_override = null, market_id = ""):
	var bin_cells = {}
	if current_game_state == null:
		return bin_cells

	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.queue_free()

	var nine_space_track = ResourceMarket.uses_nine_space_track_for_map(map_definition)
	var co2_track = not nine_space_track and AustraliaRules.step_three_co2_tax_enabled_for_map(map_definition)
	var prices = ResourceMarket.NINE_SPACE_PRICES if nine_space_track else (CO2_TAX_PRICES if co2_track else ALL_PRICES)
	var rendered_resources = ["coal", "oil", "garbage"] if co2_track else RESOURCE_TYPES
	grid_container.columns = prices.size() + 1

	var corner = Label.new()
	corner.text = ""
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	corner.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	grid_container.add_child(corner)

	for price in prices:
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

	var market = market_override if typeof(market_override) == TYPE_DICTIONARY else current_game_state.get("resource_market", {})
	var seat_count = current_game_state.get("players", []).size()
	var count_info = GameEngine._player_count_info(map_definition, seat_count, str(current_game_state.get("ruleset", "original")))
	var refill_table = count_info.get("refill")
	if str(market_id) != "":
		refill_table = KoreaRules.refill_table_for_market(count_info, str(market_id))
	if typeof(refill_table) != TYPE_ARRAY or refill_table.is_empty():
		refill_table = [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]

	var current_step = clamp(int(current_game_state.get("step", 1)), 1, 3)
	var step_max_price = IndiaRules.step_max_resource_price(current_game_state)
	var resource_labels = ResourceLabels.resolve(map_definition, current_game_state)
	var map_rule_overrides = map_definition.rule_overrides if map_definition != null and typeof(map_definition.rule_overrides) == TYPE_DICTIONARY else {}

	for resource_type in rendered_resources:
		var resource_index = RESOURCE_TYPES.find(resource_type)
		var bins = market.get(resource_type, [])
		var bin_by_price = {}
		var next_price = -1
		for bin_entry in bins:
			var price_value = int(bin_entry.get("price", 0))
			var amount = int(bin_entry.get("amount", 0))
			var bin_active = not bin_entry.has("active") or bool(bin_entry.get("active", true))
			bin_by_price[price_value] = bin_entry
			if bin_active and amount > 0 and next_price == -1 and (step_max_price < 0 or price_value <= step_max_price):
				next_price = price_value

		var row_header_box = VBoxContainer.new()
		row_header_box.alignment = BoxContainer.ALIGNMENT_CENTER
		row_header_box.add_theme_constant_override("separation", 4)

		var row_button = Button.new()
		row_button.name = "row_button_" + resource_type
		row_button.text = ResourceLabels.display_name(resource_type, resource_labels)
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
			rate_label.text = "+" + str(rate_value)
			rate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rate_label.add_theme_font_size_override("font_size", 14)
			rate_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.38) if is_active_step else Color(0.82, 0.86, 0.92))
			rate_square.add_child(rate_label)
			refill_row.add_child(rate_square)
		row_header_box.add_child(refill_row)
		grid_container.add_child(row_header_box)

		var pending_remaining = int(pending_cart.get(resource_type, 0))
		for price in prices:
			if bin_by_price.has(price):
				var entry = bin_by_price[price]
				var capacity = int(entry.get("capacity", 0))
				var amount = int(entry.get("amount", 0))
				var bin_active = not entry.has("active") or bool(entry.get("active", true))
				if co2_track:
					if current_step >= 3:
						bin_active = price >= 3
					else:
						bin_active = price <= 8
				var is_co2_disabled = co2_track and price <= 2 and current_step == 3
				var is_co2_locked = co2_track and price >= 9 and current_step < 3
				var is_step_locked = (step_max_price >= 0 and price > step_max_price) or is_co2_disabled or is_co2_locked
				var bin_disabled = not bin_active or is_step_locked
				var is_cheapest = (price == next_price) and not bin_disabled
				var border_color = Color(0.35, 0.92, 0.45, 0.95) if is_cheapest else Color(0.35, 0.42, 0.54, 0.85)
				var background_color = Color(0.13, 0.16, 0.22, 0.95)
				if bin_disabled:
					border_color = Color(0.72, 0.28, 0.28, 0.85)
					background_color = Color(0.09, 0.09, 0.12, 0.92)
				var space_panel = VW.Chrome.panel_container(Vector2(0, 96), background_color, border_color)
				space_panel.name = "market_cell_" + resource_type + "_" + str(price)
				space_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				space_panel.set_meta("price", price)
				space_panel.set_meta("resource", resource_type)
				space_panel.set_meta("capacity", capacity)
				space_panel.set_meta("amount", amount)
				space_panel.set_meta("step_locked", is_step_locked)
				space_panel.set_meta("disabled", bin_disabled)
				space_panel.set_meta("active", bin_active)
				space_panel.set_meta("co2_tax_disabled", is_co2_disabled)
				space_panel.set_meta("co2_tax_locked", is_co2_locked)
				space_panel.set_meta("inactive", not bin_active)
				var is_unlimited_bin = ResourceMarket.is_unlimited_space_bin(map_rule_overrides, resource_type, price)
				space_panel.set_meta("unlimited", is_unlimited_bin)
				if is_co2_disabled:
					space_panel.tooltip_text = "Step 3 CO2 Tax: space " + str(price) + " is permanently disabled"
				elif is_co2_locked:
					space_panel.tooltip_text = "CO2 Tax: space " + str(price) + " unlocks in Step 3"
				elif is_step_locked:
					space_panel.tooltip_text = "Step " + str(current_step) + " locked: spaces above " + str(step_max_price) + " Elektro cannot be purchased"
				var slot_box = VBoxContainer.new()
				slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
				slot_box.add_theme_constant_override("separation", 2)
				space_panel.add_child(slot_box)
				if is_step_locked:
					var lock_label = Label.new()
					lock_label.name = "step_lock_label_" + resource_type + "_" + str(price)
					if is_co2_disabled:
						lock_label.name = "co2_tax_disabled_label_" + resource_type + "_" + str(price)
						lock_label.text = "DISABLED"
					elif is_co2_locked:
						lock_label.name = "co2_tax_lock_label_" + resource_type + "_" + str(price)
						lock_label.text = "CO2 LOCKED"
					else:
						lock_label.text = "LOCKED"
					lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					lock_label.add_theme_font_size_override("font_size", 10)
					lock_label.add_theme_color_override("font_color", Color(0.96, 0.52, 0.48))
					slot_box.add_child(lock_label)
				var slot_rows = []
				var slot_icon_size = Vector2(44, 44)
				if capacity == 3:
					slot_rows = [[0], [1, 2]]
					slot_icon_size = Vector2(38, 38)
				elif capacity == 4:
					slot_rows = [[0, 1], [2, 3]]
					slot_icon_size = Vector2(38, 38)
				elif capacity == 2:
					slot_rows = [[0, 1]]
					slot_icon_size = Vector2(38, 38)
				elif capacity == 1:
					slot_rows = [[0]]
				if capacity <= 0:
					var no_slots_label = Label.new()
					no_slots_label.text = "-"
					no_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					no_slots_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					no_slots_label.add_theme_font_size_override("font_size", 14)
					no_slots_label.add_theme_color_override("font_color", Color(0.60, 0.66, 0.76))
					slot_box.add_child(no_slots_label)
				elif is_unlimited_bin and amount > 3:
					var unlimited_count_label = Label.new()
					unlimited_count_label.name = "unlimited_count_label_" + resource_type + "_" + str(price)
					unlimited_count_label.text = str(amount) + " tokens"
					unlimited_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					unlimited_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					unlimited_count_label.add_theme_font_size_override("font_size", 18)
					unlimited_count_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
					slot_box.add_child(unlimited_count_label)
					var unlimited_caption = Label.new()
					unlimited_caption.text = "unlimited"
					unlimited_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					unlimited_caption.add_theme_font_size_override("font_size", 10)
					unlimited_caption.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
					slot_box.add_child(unlimited_caption)
				else:
					var slot_index = 0
					for row_indices in slot_rows:
						var slot_row = HBoxContainer.new()
						slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
						slot_row.add_theme_constant_override("separation", 2)
						for _column_index in row_indices:
							var is_filled = slot_index < amount
							var is_checked = is_filled and pending_remaining > 0
							if is_checked:
								pending_remaining -= 1
							slot_row.add_child(_make_slot_icon(resource_type, slot_icon_size, is_filled, is_checked))
							slot_index += 1
						slot_box.add_child(slot_row)
				grid_container.add_child(space_panel)
				bin_cells[resource_type + ":" + str(price)] = space_panel
			else:
				var unused_panel = VW.Chrome.panel_container(Vector2(0, 96), Color(0.06, 0.07, 0.10, 0.65), Color(0.18, 0.21, 0.27, 0.4))
				unused_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid_container.add_child(unused_panel)
	return bin_cells

static func rebuild_uranium_export_grid(current_game_state, grid_container):
	var export_cells = {}
	if current_game_state == null:
		return export_cells
	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.queue_free()
	grid_container.columns = EXPORT_MARKET_PRICES.size()
	var export_price = AustraliaRules.highest_available_export_space(current_game_state)
	for price in EXPORT_MARKET_PRICES:
		var amount = AustraliaRules.export_market_space_amount(current_game_state, price)
		var is_occupied = amount > 0
		var is_current_price = price == export_price and export_price > 0
		var border_color = Color(0.96, 0.80, 0.28, 0.95) if is_current_price else Color(0.35, 0.42, 0.54, 0.85)
		var background_color = Color(0.18, 0.16, 0.09, 0.95) if is_current_price else Color(0.13, 0.16, 0.22, 0.95)
		var space_panel = VW.Chrome.panel_container(Vector2(0, 64), background_color, border_color)
		space_panel.name = "uranium_export_space_" + str(price)
		space_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		space_panel.set_meta("price", price)
		space_panel.set_meta("amount", amount)
		space_panel.set_meta("occupied", is_occupied)
		space_panel.set_meta("current_export_price", is_current_price)
		var slot_box = VBoxContainer.new()
		slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_box.add_theme_constant_override("separation", 2)
		space_panel.add_child(slot_box)
		var price_label = Label.new()
		price_label.name = "uranium_export_price_" + str(price)
		price_label.text = str(price) + "E"
		price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_label.add_theme_font_size_override("font_size", 12)
		price_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28) if is_current_price else Color(0.82, 0.86, 0.92))
		slot_box.add_child(price_label)
		slot_box.add_child(_make_slot_icon("uranium", Vector2(34, 34), is_occupied))
		grid_container.add_child(space_panel)
		export_cells[price] = space_panel
	return export_cells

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
