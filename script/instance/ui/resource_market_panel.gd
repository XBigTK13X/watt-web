extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")

signal purchase_requested(cart)
signal pass_requested

const ALL_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16]
const RESOURCE_TYPES = ["coal", "oil", "garbage", "uranium"]

var _track_grid = null
var _cart_items_row = null
var _cart_summary_row = null
var _warning_label = null
var _purchase_button = null
var _clear_button = null
var _pass_button = null

var _current_game_state = null
var _pending_cart = {
	"coal": 0,
	"oil": 0,
	"garbage": 0,
	"uranium": 0
}
var _warning_text = ""

func _ready():
	var panel_alt = VW.Assets.get_ui_texture("panel_frame_alt") if VW.Assets != null else null
	if panel_alt != null:
		var style_box = StyleBoxTexture.new()
		style_box.texture = panel_alt
		style_box.texture_margin_left = 16
		style_box.texture_margin_right = 16
		style_box.texture_margin_top = 16
		style_box.texture_margin_bottom = 16
		style_box.set_content_margin_all(16)
		add_theme_stylebox_override("panel", style_box)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 10)
	add_child(layout)

	var track_scroll = ScrollContainer.new()
	track_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(track_scroll, true, true)
	layout.add_child(track_scroll)

	_track_grid = GridContainer.new()
	_track_grid.columns = ALL_PRICES.size() + 1
	_track_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_track_grid.add_theme_constant_override("h_separation", 6)
	_track_grid.add_theme_constant_override("v_separation", 8)
	track_scroll.add_child(_track_grid)

	var cart_panel = VW.Chrome.panel_container(Vector2(0, 120), Color(0.11, 0.14, 0.20, 0.96), Color(0.45, 0.56, 0.72, 0.85))
	cart_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(cart_panel)

	var cart_box = VBoxContainer.new()
	cart_box.add_theme_constant_override("separation", 10)
	cart_panel.add_child(cart_box)

	var cart_header_row = HFlowContainer.new()
	cart_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_header_row.add_theme_constant_override("h_separation", 12)
	cart_header_row.add_theme_constant_override("v_separation", 8)
	cart_box.add_child(cart_header_row)

	var cart_title = Label.new()
	cart_title.text = "Order Cart"
	cart_title.add_theme_font_size_override("font_size", 18)
	cart_title.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	cart_header_row.add_child(cart_title)

	_cart_summary_row = HBoxContainer.new()
	_cart_summary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_summary_row.add_theme_constant_override("separation", 6)
	cart_header_row.add_child(_cart_summary_row)

	_clear_button = VW.Chrome.styled_button("Clear", 14)
	_clear_button.custom_minimum_size = Vector2(96, 36)
	_clear_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_clear_button)
	_clear_button.pressed.connect(_on_clear_pressed)
	cart_header_row.add_child(_clear_button)

	_purchase_button = VW.Chrome.styled_button("Purchase", 16)
	_purchase_button.custom_minimum_size = Vector2(140, 36)
	_purchase_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_purchase_button)
	_purchase_button.pressed.connect(_on_purchase_pressed)
	cart_header_row.add_child(_purchase_button)

	_pass_button = VW.Chrome.styled_button("Pass", 16)
	_pass_button.custom_minimum_size = Vector2(96, 36)
	_pass_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_pass_button)
	_pass_button.pressed.connect(_on_pass_pressed)
	cart_header_row.add_child(_pass_button)

	_cart_items_row = HFlowContainer.new()
	_cart_items_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_items_row.add_theme_constant_override("h_separation", 14)
	_cart_items_row.add_theme_constant_override("v_separation", 8)
	cart_box.add_child(_cart_items_row)

	_warning_label = Label.new()
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning_label.add_theme_font_size_override("font_size", 14)
	_warning_label.add_theme_color_override("font_color", Color(0.96, 0.42, 0.36))
	_warning_label.visible = false
	cart_box.add_child(_warning_label)

func set_state(game_state):
	_current_game_state = game_state
	_reset_cart()
	_rebuild_market_grid()
	_refresh_cart_ui()

func _reset_cart():
	for resource_type in RESOURCE_TYPES:
		_pending_cart[resource_type] = 0
	_warning_text = ""

func _rebuild_market_grid():
	if _current_game_state == null:
		return

	for child in _track_grid.get_children():
		child.queue_free()

	var corner = Label.new()
	corner.text = "Price"
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	corner.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	_track_grid.add_child(corner)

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
		_track_grid.add_child(price_cell)

	var market = _current_game_state.get("resource_market", {})
	var map_definition = VW.Database.get_map(_current_game_state.get("map_id", "germany"))
	var seat_count = _current_game_state.get("players", []).size()
	var refill_table = [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]
	if map_definition != null and map_definition.player_count_info.has(seat_count):
		refill_table = map_definition.player_count_info[seat_count].get("refill", refill_table)
	var current_step = clamp(int(_current_game_state.get("step", 1)), 1, 3)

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
		row_button.focus_mode = Control.FOCUS_ALL
		VW.Chrome.attach_focus_ring(row_button)
		VW.Chrome.pass_drag_to_scroll(row_button)
		row_button.pressed.connect(func(): _on_resource_row_activated(resource_type))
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
		_track_grid.add_child(row_header_box)

		var pending_remaining = int(_pending_cart.get(resource_type, 0))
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
				_track_grid.add_child(space_panel)
			else:
				var unused_panel = VW.Chrome.panel_container(Vector2(0, 96), Color(0.06, 0.07, 0.10, 0.65), Color(0.18, 0.21, 0.27, 0.4))
				unused_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_track_grid.add_child(unused_panel)

func _make_slot_icon(resource_type, icon_size, is_filled, is_checked = false):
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

func _simulated_market():
	var base_market = _current_game_state.get("resource_market", {})
	var simulated = base_market.duplicate(true)
	for resource_type in RESOURCE_TYPES:
		var count = int(_pending_cart.get(resource_type, 0))
		for _step in range(count):
			ResourceMarket.buy_one(simulated, resource_type)
	return simulated

func _cart_total_cost():
	var base_market = _current_game_state.get("resource_market", {})
	var simulated = base_market.duplicate(true)
	var total = 0
	for resource_type in RESOURCE_TYPES:
		var count = int(_pending_cart.get(resource_type, 0))
		for _step in range(count):
			var price = ResourceMarket.next_unit_price(simulated, resource_type)
			if price < 0:
				return -1
			total += price
			ResourceMarket.buy_one(simulated, resource_type)
	return total

func _cart_total_count():
	var total = 0
	for resource_type in RESOURCE_TYPES:
		total += int(_pending_cart.get(resource_type, 0))
	return total

func _simulated_player(active_player):
	var simulated = active_player.duplicate(true)
	var stored = simulated.get("stored_resources", {}).duplicate(true)
	for resource_type in RESOURCE_TYPES:
		stored[resource_type] = int(stored.get(resource_type, 0)) + int(_pending_cart.get(resource_type, 0))
	simulated["stored_resources"] = stored
	return simulated

func _on_resource_row_activated(resource_type):
	if _current_game_state == null:
		return
	var phase = int(_current_game_state.get("phase", 1))
	if phase != 3:
		_warning_text = "Cannot add " + resource_type.capitalize() + ": resources can only be bought in Phase 3."
		_refresh_cart_ui()
		return

	var players = _current_game_state.get("players", [])
	var active_seat_index = GameEngine.active_seat(_current_game_state)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var is_local_turn = active_player != null and str(active_player.get("control_mode", "local")) == "local"
	if not is_local_turn:
		_warning_text = "Cannot add " + resource_type.capitalize() + ": wait for your turn."
		_refresh_cart_ui()
		return

	var simulated_market = _simulated_market()
	var next_price = ResourceMarket.next_unit_price(simulated_market, resource_type)
	if next_price < 0:
		_warning_text = "Cannot add " + resource_type.capitalize() + ": no " + resource_type + " remaining in market."
		_refresh_cart_ui()
		return

	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var simulated_player = _simulated_player(active_player)
	if not ResourceMarket.can_store_resource(simulated_player, deck_id, resource_type, 1):
		_warning_text = "Cannot add " + resource_type.capitalize() + ": your power plants cannot hold any more " + resource_type + "."
		_refresh_cart_ui()
		return

	var current_cost = _cart_total_cost()
	var player_elektro = int(active_player.get("elektro", 0))
	var remaining_elektro = player_elektro - current_cost
	if remaining_elektro < next_price:
		_warning_text = "Cannot add " + resource_type.capitalize() + ": costs " + str(next_price) + "E, but only " + str(remaining_elektro) + "E remaining."
		_refresh_cart_ui()
		return

	_pending_cart[resource_type] = int(_pending_cart.get(resource_type, 0)) + 1
	_warning_text = ""
	_rebuild_market_grid()
	_refresh_cart_ui()
	var focused_button = _track_grid.find_child("row_button_" + resource_type, true, false)
	if focused_button != null:
		focused_button.grab_focus()

func _on_clear_pressed():
	_reset_cart()
	_rebuild_market_grid()
	_refresh_cart_ui()

func _on_purchase_pressed():
	if _cart_total_count() <= 0:
		return
	var order = _pending_cart.duplicate(true)
	purchase_requested.emit(order)

func _on_pass_pressed():
	pass_requested.emit()

func _refresh_cart_ui():
	if _current_game_state == null:
		return

	for child in _cart_summary_row.get_children():
		child.queue_free()
	for child in _cart_items_row.get_children():
		child.queue_free()

	var total_count = _cart_total_count()
	var total_cost = _cart_total_cost()
	var players = _current_game_state.get("players", [])
	var active_seat_index = GameEngine.active_seat(_current_game_state)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var player_elektro = int(active_player.get("elektro", 0)) if active_player != null else 0
	var remaining_elektro = player_elektro - max(0, total_cost)
	var phase = int(_current_game_state.get("phase", 1))
	var is_local_turn = active_player != null and str(active_player.get("control_mode", "local")) == "local"
	var badge_texture = VW.Assets.get_ui_texture("elektro_badge")

	if total_count == 0:
		_add_summary_label("Select a resource row above to add to cart | Available: " + str(player_elektro))
		_add_elektro_badge(badge_texture)
	else:
		_add_summary_label("Total: " + str(total_cost))
		_add_elektro_badge(badge_texture)
		_add_summary_label("| Remaining: " + str(remaining_elektro))
		_add_elektro_badge(badge_texture)

	for resource_type in RESOURCE_TYPES:
		var count = int(_pending_cart.get(resource_type, 0))
		var item_box = HBoxContainer.new()
		item_box.add_theme_constant_override("separation", 8)
		var icon_rect = TextureRect.new()
		icon_rect.texture = VW.Assets.get_resource_texture(resource_type)
		icon_rect.custom_minimum_size = Vector2(66, 66)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.modulate = Color(1, 1, 1, 1.0) if count > 0 else Color(0.6, 0.6, 0.6, 0.45)
		item_box.add_child(icon_rect)

		var count_label = Label.new()
		count_label.text = resource_type.capitalize() + ": " + str(count)
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 18)
		count_label.modulate = Color(1, 1, 1, 1.0) if count > 0 else Color(0.7, 0.7, 0.75, 0.65)
		item_box.add_child(count_label)
		_cart_items_row.add_child(item_box)

	var can_purchase = phase == 3 and is_local_turn and total_count > 0 and total_cost >= 0 and remaining_elektro >= 0
	_purchase_button.disabled = not can_purchase
	_clear_button.disabled = total_count == 0
	_pass_button.disabled = not (phase == 3 and is_local_turn)

	if _warning_text != "":
		_warning_label.text = _warning_text
		_warning_label.visible = true
	else:
		_warning_label.visible = false

func _add_summary_label(text_value):
	var label = Label.new()
	label.text = text_value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	_cart_summary_row.add_child(label)

func _add_elektro_badge(badge_texture):
	if badge_texture == null:
		return
	var badge = TextureRect.new()
	badge.texture = badge_texture
	badge.custom_minimum_size = Vector2(20, 20)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cart_summary_row.add_child(badge)

func _phase_title(phase):
	match phase:
		1:
			return "Determine Player Order"
		2:
			return "Auction Power Plants"
		3:
			return "Buy Resources"
		4:
			return "Building"
		5:
			return "Bureaucracy"
		_:
			return "Unknown"
