extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")

signal power_plants_requested(payload)
signal move_resource_requested(payload)
signal sell_uranium_requested(payload)
signal pass_requested

const RESOURCE_TYPES = ["coal", "oil", "garbage", "uranium"]

class RedCrossOverlay:
	extends Control

	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw():
		var padding = 3.0
		var top_left = Vector2(padding, padding)
		var bottom_right = size - Vector2(padding, padding)
		var top_right = Vector2(size.x - padding, padding)
		var bottom_left = Vector2(padding, size.y - padding)
		var cross_color = Color(0.96, 0.18, 0.18, 0.96)
		draw_line(top_left, bottom_right, cross_color, 3.5, true)
		draw_line(top_right, bottom_left, cross_color, 3.5, true)

var _header_label = null
var _resources_box = null
var _plants_grid = null
var _payments_grid = null
var _cart_summary_label = null
var _clear_button = null
var _power_button = null
var _pass_button = null
var _uranium_sales_panel = null
var _uranium_sales_label = null
var _sell_uranium_button = null
var _hold_uranium_button = null

var _current_game_state = null
var _selected_plants = []
var _selected_pip_indices = {}
var _pending_move_source = null
var _last_phase = -1
var _last_active_seat = -1
var _preselected_phase_five_key = ""
var _plant_buttons = {}
var _plant_cards = {}
var _resource_count_labels = {}
var _resource_overlay_counts = {}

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

	var root_scroll = ScrollContainer.new()
	root_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(root_scroll, false, true)
	add_child(root_scroll)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	root_scroll.add_child(layout)

	_header_label = Label.new()
	_header_label.text = "Bureaucracy (Phase 5)"
	_header_label.add_theme_font_size_override("font_size", 20)
	_header_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	layout.add_child(_header_label)

	_uranium_sales_panel = VW.Chrome.panel_container(Vector2(0, 112), Color(0.16, 0.12, 0.05, 0.98), Color(0.96, 0.80, 0.28, 0.95))
	_uranium_sales_panel.name = "uranium_sales_panel"
	_uranium_sales_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uranium_sales_panel.visible = false
	layout.add_child(_uranium_sales_panel)

	var uranium_sales_box = VBoxContainer.new()
	uranium_sales_box.add_theme_constant_override("separation", 8)
	_uranium_sales_panel.add_child(uranium_sales_box)

	_uranium_sales_label = Label.new()
	_uranium_sales_label.name = "uranium_sales_label"
	_uranium_sales_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_uranium_sales_label.add_theme_font_size_override("font_size", 15)
	_uranium_sales_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62))
	uranium_sales_box.add_child(_uranium_sales_label)

	var uranium_sales_buttons = HBoxContainer.new()
	uranium_sales_buttons.add_theme_constant_override("separation", 12)
	uranium_sales_box.add_child(uranium_sales_buttons)

	_sell_uranium_button = VW.Chrome.styled_button("Sell Uranium", 15)
	_sell_uranium_button.name = "sell_uranium_button"
	_sell_uranium_button.custom_minimum_size = Vector2(160, 38)
	_sell_uranium_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_sell_uranium_button)
	_sell_uranium_button.pressed.connect(_on_sell_uranium_pressed)
	uranium_sales_buttons.add_child(_sell_uranium_button)

	_hold_uranium_button = VW.Chrome.styled_button("Hold Uranium", 15)
	_hold_uranium_button.name = "hold_uranium_button"
	_hold_uranium_button.custom_minimum_size = Vector2(160, 38)
	_hold_uranium_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_hold_uranium_button)
	_hold_uranium_button.pressed.connect(_on_hold_uranium_pressed)
	uranium_sales_buttons.add_child(_hold_uranium_button)

	var resources_panel = VW.Chrome.panel_container(Vector2(0, 76), Color(0.10, 0.13, 0.18, 0.96), Color(0.45, 0.56, 0.72, 0.85))
	resources_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(resources_panel)

	_resources_box = HFlowContainer.new()
	_resources_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_box.add_theme_constant_override("h_separation", 20)
	_resources_box.add_theme_constant_override("v_separation", 10)
	resources_panel.add_child(_resources_box)

	var plants_panel = VW.Chrome.panel_container(Vector2(0, 120), Color(0.10, 0.13, 0.18, 0.72), Color(0.32, 0.39, 0.50, 0.70))
	plants_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(plants_panel)

	_plants_grid = HFlowContainer.new()
	_plants_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plants_grid.add_theme_constant_override("h_separation", 16)
	_plants_grid.add_theme_constant_override("v_separation", 16)
	plants_panel.add_child(_plants_grid)

	var cart_panel = VW.Chrome.panel_container(Vector2(0, 104), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.9))
	cart_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(cart_panel)

	var cart_box = VBoxContainer.new()
	cart_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_box.add_theme_constant_override("separation", 8)
	cart_panel.add_child(cart_box)

	var cart_header_row = HBoxContainer.new()
	cart_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_header_row.add_theme_constant_override("separation", 12)
	cart_box.add_child(cart_header_row)

	var cart_title = Label.new()
	cart_title.text = "Power Cart"
	cart_title.add_theme_font_size_override("font_size", 18)
	cart_title.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	cart_header_row.add_child(cart_title)

	_cart_summary_label = Label.new()
	_cart_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_summary_label.custom_minimum_size = Vector2(180, 0)
	_cart_summary_label.clip_text = true
	_cart_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cart_summary_label.add_theme_font_size_override("font_size", 16)
	cart_header_row.add_child(_cart_summary_label)

	var cart_buttons_row = HBoxContainer.new()
	cart_buttons_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_buttons_row.add_theme_constant_override("separation", 12)
	cart_box.add_child(cart_buttons_row)

	_clear_button = VW.Chrome.styled_button("Reset", 14)
	_clear_button.custom_minimum_size = Vector2(118, 38)
	_clear_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.bind_action_hotkey_label(_clear_button, "Reset", "reset_action")
	_clear_button.pressed.connect(_on_clear_pressed)
	cart_buttons_row.add_child(_clear_button)

	_power_button = VW.Chrome.styled_button("Power", 16)
	_power_button.custom_minimum_size = Vector2(142, 38)
	_power_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.bind_action_hotkey_label(_power_button, "Power", "quick_bid")
	_power_button.pressed.connect(_on_power_pressed)
	cart_buttons_row.add_child(_power_button)

	_pass_button = VW.Chrome.styled_button("Pass", 16)
	_pass_button.custom_minimum_size = Vector2(118, 38)
	_pass_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.bind_action_hotkey_label(_pass_button, "Pass", "pass_action")
	_pass_button.pressed.connect(_on_pass_pressed)
	cart_buttons_row.add_child(_pass_button)

	layout.add_child(_build_payments_card())
	VW.Chrome.connect_layout_listener(self, _update_payments_columns)
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed():
	if not is_visible_in_tree():
		return
	var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus_owner == null or not is_instance_valid(focus_owner) or not focus_owner.is_visible_in_tree():
		call_deferred("focus_default_control")

func _update_payments_columns():
	if _payments_grid == null or not is_instance_valid(_payments_grid):
		return
	var viewport_width = VW.get_viewport_size().x
	if viewport_width >= 1250.0:
		_payments_grid.columns = 7
	elif viewport_width >= 900.0:
		_payments_grid.columns = 5
	else:
		_payments_grid.columns = 3

func _build_payments_card():
	var card = VW.Chrome.panel_container(Vector2(0, 0), Color(0.14, 0.16, 0.21, 0.96), Color(0.85, 0.68, 0.25, 0.85))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var card_layout = VBoxContainer.new()
	card_layout.add_theme_constant_override("separation", 8)
	card.add_child(card_layout)

	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	card_layout.add_child(header_row)

	var title_label = Label.new()
	title_label.text = "PAYMENTS (Bureaucracy Income)"
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_label)

	var legend_label = Label.new()
	legend_label.text = "Cities Powered | Elektro Earned"
	legend_label.add_theme_font_size_override("font_size", 13)
	header_row.add_child(legend_label)

	_payments_grid = GridContainer.new()
	_payments_grid.columns = 7
	_payments_grid.add_theme_constant_override("h_separation", 10)
	_payments_grid.add_theme_constant_override("v_separation", 10)
	card_layout.add_child(_payments_grid)

	var background_texture = VW.Assets.get_ui_texture("payment_cell_bg")
	var house_texture = VW.Assets.get_token_texture("house_token")
	var badge_texture = VW.Assets.get_ui_texture("elektro_badge")
	var payouts = GameEngine.BUREAUCRACY_PAYOUTS
	for city_count in range(payouts.size()):
		var cell = Control.new()
		cell.custom_minimum_size = Vector2(148, 44)
		if background_texture != null:
			var background_rect = TextureRect.new()
			background_rect.texture = background_texture
			background_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			background_rect.stretch_mode = TextureRect.STRETCH_SCALE
			cell.add_child(background_rect)
		else:
			var fallback_draw = _SlantedCellBackground.new()
			fallback_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
			fallback_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(fallback_draw)

		var cell_row = HBoxContainer.new()
		cell_row.set_anchors_preset(Control.PRESET_FULL_RECT)
		cell_row.add_theme_constant_override("separation", 0)
		cell.add_child(cell_row)

		var left_half = HBoxContainer.new()
		left_half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_half.alignment = BoxContainer.ALIGNMENT_CENTER
		left_half.add_theme_constant_override("separation", 5)
		cell_row.add_child(left_half)

		var cities_label = Label.new()
		cities_label.text = "20+" if city_count == 20 else str(city_count)
		cities_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cities_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cities_label.add_theme_font_size_override("font_size", 15)
		cities_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
		left_half.add_child(cities_label)

		if house_texture != null:
			var house_icon = TextureRect.new()
			house_icon.texture = house_texture
			house_icon.custom_minimum_size = Vector2(18, 18)
			house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			left_half.add_child(house_icon)

		var right_half = HBoxContainer.new()
		right_half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_half.alignment = BoxContainer.ALIGNMENT_CENTER
		right_half.add_theme_constant_override("separation", 5)
		cell_row.add_child(right_half)

		var payout_label = Label.new()
		payout_label.text = str(payouts[city_count])
		payout_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		payout_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		payout_label.add_theme_font_size_override("font_size", 15)
		payout_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
		right_half.add_child(payout_label)

		if badge_texture != null:
			var badge = TextureRect.new()
			badge.texture = badge_texture
			badge.custom_minimum_size = Vector2(18, 18)
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			right_half.add_child(badge)

		_payments_grid.add_child(cell)

	return card

class _SlantedCellBackground extends Control:
	func _draw():
		var cell_width = size.x
		var cell_height = size.y
		if cell_width <= 0 or cell_height <= 0:
			return
		var mid_top = cell_width * 0.51
		var mid_bot = cell_width * 0.43
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(mid_top, 0), Vector2(mid_bot, cell_height), Vector2(0, cell_height)]), Color(0.14, 0.21, 0.32, 0.98))
		draw_colored_polygon(PackedVector2Array([Vector2(mid_top, 0), Vector2(cell_width, 0), Vector2(cell_width, cell_height), Vector2(mid_bot, cell_height)]), Color(0.24, 0.18, 0.09, 0.98))
		draw_line(Vector2(mid_top, 0), Vector2(mid_bot, cell_height), Color(0.88, 0.71, 0.28, 1.0), 2.0, true)
		draw_rect(Rect2(Vector2(1, 1), Vector2(cell_width - 2, cell_height - 2)), Color(0.53, 0.63, 0.78, 0.95), false, 2.0)

func focus_default_control():
	if not is_visible_in_tree():
		return false
	if _sell_uranium_button != null and is_instance_valid(_sell_uranium_button) and _sell_uranium_button.is_visible_in_tree() and not _sell_uranium_button.disabled:
		_sell_uranium_button.grab_focus()
		return true
	for plant_number in _plant_buttons.keys():
		var plant_button = _plant_buttons[plant_number]
		if plant_button != null and is_instance_valid(plant_button) and not plant_button.disabled and plant_button.focus_mode != Control.FOCUS_NONE and plant_button.is_visible_in_tree():
			plant_button.grab_focus()
			return true
	for button in [_pass_button, _power_button, _clear_button]:
		if button != null and is_instance_valid(button) and not button.disabled and button.focus_mode != Control.FOCUS_NONE and button.is_visible_in_tree():
			button.grab_focus()
			return true
	return false

func _unhandled_input(event):
	if not is_visible_in_tree() or event.is_echo():
		return
	if VW.Chrome.is_text_input_focused() or not VW.Chrome.is_control_in_active_scope(self):
		return
	if event.is_action_pressed("quick_bid") and _power_button != null and not _power_button.disabled:
		_on_power_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("reset_action") and _clear_button != null and not _clear_button.disabled:
		_on_clear_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pass_action") and _pass_button != null and not _pass_button.disabled:
		_on_pass_pressed()
		get_viewport().set_input_as_handled()

func set_state(game_state):
	_current_game_state = game_state
	if _current_game_state == null:
		return
	var phase = int(_current_game_state.get("phase", 1))
	var active_seat = GameEngine.active_seat(_current_game_state)
	if phase != _last_phase or active_seat != _last_active_seat:
		_selected_plants.clear()
		_selected_pip_indices.clear()
		_pending_move_source = null
		_last_phase = phase
		_last_active_seat = active_seat
		if phase == 5 and active_seat >= 0 and active_seat < _current_game_state.get("players", []).size() and IndiaRules.mandatory_max_powering(_current_game_state):
			var phase_five_key = str(active_seat) + ":" + str(int(_current_game_state.get("round_number", 1)))
			if _preselected_phase_five_key != phase_five_key:
				var active_player_for_plan = _current_game_state.get("players", [])[active_seat]
				_selected_plants = IndiaRules.max_powering_plan(active_player_for_plan, _current_game_state).get("plants", []).duplicate()
				_preselected_phase_five_key = phase_five_key
	_rebuild_view()

func _is_interactive(phase, active_player):
	if phase != 5 or active_player == null:
		return false
	var control_mode = str(active_player.get("control_mode", "local"))
	return control_mode != "automa_frida" and control_mode != "automa_robots"

func _rebuild_view():
	if _current_game_state == null:
		return
	var phase = int(_current_game_state.get("phase", 1))
	var active_seat = GameEngine.active_seat(_current_game_state)
	var players = _current_game_state.get("players", [])
	var active_player = players[active_seat] if active_seat >= 0 and active_seat < players.size() else null
	var sales_active = bool(_current_game_state.get("uranium_sales_active", false))
	var interactive = _is_interactive(phase, active_player) and not sales_active

	if active_player == null:
		_header_label.text = "Bureaucracy (Phase 5) - No active player"
	else:
		var built_count = active_player.get("built_cities", []).size()
		var status_suffix = "" if phase == 5 else " (Active during Phase 5)"
		if sales_active:
			status_suffix = " | Uranium Sales sub-phase"
		_header_label.text = str(active_player.get("player_name", "Player")) + " | Elektro: " + str(int(active_player.get("elektro", 0))) + " | Cities Built: " + str(built_count) + status_suffix
	_update_uranium_sales_panel(phase, active_seat, active_player, sales_active)

	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var active_player_copy = active_player.duplicate(true) if active_player != null else null
	if active_player_copy != null:
		ResourceMarket.ensure_plant_resources(active_player_copy, deck_id, _current_game_state)
	_validate_pending_move_source(active_player_copy, deck_id, interactive)
	var fuel_allocations = _build_fuel_allocations(active_player_copy, deck_id)
	var preview = BureaucracyRules.preview_power_plants(_current_game_state, active_seat, _selected_plants, fuel_allocations)
	_selected_plants = preview.fired_plants.duplicate()
	var consumed_map = preview.get("plant_consumed_indices", {})
	for selected_key in _selected_pip_indices.keys().duplicate():
		if not _selected_plants.has(int(selected_key)):
			_selected_pip_indices.erase(selected_key)
	for fired_plant in _selected_plants:
		var plant_key = str(int(fired_plant))
		if not _selected_pip_indices.has(int(fired_plant)) and consumed_map.has(plant_key):
			_selected_pip_indices[int(fired_plant)] = consumed_map[plant_key].duplicate()

	_rebuild_resources(active_player_copy, preview.used_resources)
	_rebuild_plants(active_player_copy, consumed_map, interactive)
	_update_cart_bar(preview, interactive)

func _update_uranium_sales_panel(phase, active_seat, active_player, sales_active):
	if _uranium_sales_panel == null or not is_instance_valid(_uranium_sales_panel):
		return
	if not sales_active or phase != 5 or active_player == null or int(active_player.get("seat_index", active_seat)) != int(active_seat):
		_uranium_sales_panel.visible = false
		return
	var mines = AustraliaRules.owned_uranium_mines(active_player, _current_game_state)
	var units = AustraliaRules.uranium_units(active_player, _current_game_state)
	var export_price = AustraliaRules.highest_available_export_space(_current_game_state)
	var payout = units * export_price
	var mine_labels = []
	for mine_number in mines:
		mine_labels.append("#" + str(mine_number))
	var can_act = _is_interactive(phase, active_player)
	_uranium_sales_label.text = (
		"Uranium Sales (reverse turn order): " + str(active_player.get("player_name", "Player")) +
		" owns " + str(mines.size()) + " Uranium Mine(s) [" + ", ".join(mine_labels) + "]" +
		" producing " + str(units) + " units at " + str(export_price) + "E/unit = " + str(payout) + "E. Sell all output or Hold?"
	)
	_sell_uranium_button.disabled = not can_act
	_hold_uranium_button.disabled = not can_act
	_sell_uranium_button.focus_mode = Control.FOCUS_ALL if can_act else Control.FOCUS_NONE
	_hold_uranium_button.focus_mode = Control.FOCUS_ALL if can_act else Control.FOCUS_NONE
	_uranium_sales_panel.visible = true

func _on_sell_uranium_pressed():
	sell_uranium_requested.emit({ sell = true })

func _on_hold_uranium_pressed():
	sell_uranium_requested.emit({ sell = false })

func _rebuild_resources(active_player, used_resources):
	for child in _resources_box.get_children():
		child.queue_free()
	_resource_count_labels.clear()
	_resource_overlay_counts.clear()
	var stored = active_player.get("stored_resources", {}) if active_player != null else {}
	populate_resource_tokens(_resources_box, stored, used_resources, _resource_count_labels, _resource_overlay_counts, 30)

static func populate_resource_tokens(target_container, stored_resources, used_resources, count_labels_output = {}, overlay_counts_output = {}, icon_size = 28):
	for resource_type in RESOURCE_TYPES:
		var total_amount = int(stored_resources.get(resource_type, 0))
		var remove_amount = min(total_amount, int(used_resources.get(resource_type, 0)))
		overlay_counts_output[resource_type] = remove_amount

		var item_box = HBoxContainer.new()
		item_box.add_theme_constant_override("separation", 6)
		target_container.add_child(item_box)

		var count_label = Label.new()
		var removal_suffix = (" (-" + str(remove_amount) + ")") if remove_amount > 0 else ""
		count_label.text = resource_type.capitalize() + ": " + str(total_amount) + removal_suffix
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 15)
		if remove_amount > 0:
			count_label.add_theme_color_override("font_color", Color(0.98, 0.45, 0.40))
		item_box.add_child(count_label)
		count_labels_output[resource_type] = count_label

		if total_amount <= 0:
			var empty_icon = TextureRect.new()
			empty_icon.texture = VW.Assets.get_resource_texture(resource_type)
			empty_icon.custom_minimum_size = Vector2(icon_size, icon_size)
			empty_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			empty_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			empty_icon.modulate = Color(1, 1, 1, 0.35)
			item_box.add_child(empty_icon)
		else:
			for ii in range(total_amount):
				var token_holder = Control.new()
				token_holder.custom_minimum_size = Vector2(icon_size, icon_size)
				item_box.add_child(token_holder)

				var token_icon = TextureRect.new()
				token_icon.texture = VW.Assets.get_resource_texture(resource_type)
				token_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
				token_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				token_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				token_holder.add_child(token_icon)

				if ii < remove_amount:
					token_icon.modulate = Color(1.0, 0.72, 0.72, 0.9)
					var overlay = RedCrossOverlay.new()
					token_holder.add_child(overlay)

func _validate_pending_move_source(active_player, deck_id, interactive):
	if _pending_move_source == null:
		return
	if not interactive or active_player == null:
		_pending_move_source = null
		return
	var source_plant = int(_pending_move_source.get("plant_number", 0))
	var source_slot = int(_pending_move_source.get("slot_index", -1))
	var source_resource = str(_pending_move_source.get("resource", ""))
	if not active_player.get("plants", []).has(source_plant):
		_pending_move_source = null
		return
	var tokens = active_player.get("plant_resources", {}).get(str(source_plant), [])
	if source_slot < 0 or source_slot >= tokens.size() or str(tokens[source_slot]) != source_resource:
		_pending_move_source = null
		return
	if BureaucracyRules.find_move_targets_for_resource(active_player, deck_id, source_plant, source_resource, _current_game_state).is_empty():
		_pending_move_source = null

func _rebuild_plants(active_player, plant_consumed_indices, interactive):
	for child in _plants_grid.get_children():
		_plants_grid.remove_child(child)
		child.queue_free()
	_plant_buttons.clear()
	_plant_cards.clear()
	if active_player == null:
		return
	var owned_plants = active_player.get("plants", [])
	if owned_plants.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No power plants owned."
		empty_label.add_theme_font_size_override("font_size", 16)
		_plants_grid.add_child(empty_label)
		return
	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var plant_resources = active_player.get("plant_resources", {})
	var move_mode = interactive and _pending_move_source != null
	var move_source_plant = int(_pending_move_source.get("plant_number", 0)) if move_mode else 0
	var move_source_slot = int(_pending_move_source.get("slot_index", -1)) if move_mode else -1
	var move_resource = str(_pending_move_source.get("resource", "")) if move_mode else ""
	var valid_move_targets = BureaucracyRules.find_move_targets_for_resource(active_player, deck_id, move_source_plant, move_resource, _current_game_state) if move_mode else []
	for plant_number in owned_plants:
		var numeric_plant = int(plant_number)
		var plant_definition = VW.Database.get_plant_for_state(_current_game_state, numeric_plant)
		if plant_definition == null:
			continue
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var is_selected = _selected_plants.has(numeric_plant)
		var has_fuel = BureaucracyRules.can_power_plant_with_tokens(plant_definition, tokens, _current_game_state)
		var is_move_source = move_mode and numeric_plant == move_source_plant
		var is_move_target = move_mode and valid_move_targets.has(numeric_plant)
		var clickable = false
		if move_mode:
			clickable = is_move_target or is_move_source
		else:
			clickable = interactive and (is_selected or has_fuel)
		var checked_indices = _selected_pip_indices.get(numeric_plant, plant_consumed_indices.get(plant_key, []))
		var allow_hybrid_pick = interactive and not move_mode and is_selected and _has_hybrid_choices(plant_definition, tokens)
		var capacity = ResourceMarket.plant_storage_capacity(plant_definition)
		var slots = []
		var any_interactive_pip = false
		for slot_index in range(capacity):
			var resource_name = str(tokens[slot_index]) if slot_index < tokens.size() else ""
			var is_checked = is_selected and checked_indices.has(slot_index)
			var is_slot_selected = is_move_source and slot_index == move_source_slot
			var is_slot_move_target = is_move_target and resource_name == ""
			var can_pick_for_move = interactive and resource_name != "" and not BureaucracyRules.find_move_targets_for_resource(active_player, deck_id, numeric_plant, resource_name, _current_game_state).is_empty()
			var slot_interactive = false
			if move_mode:
				slot_interactive = is_slot_selected or is_slot_move_target or can_pick_for_move
			elif allow_hybrid_pick:
				slot_interactive = resource_name != ""
			else:
				slot_interactive = can_pick_for_move
			if slot_interactive:
				any_interactive_pip = true
			slots.append({
				resource = resource_name,
				checked = is_checked,
				interactive = slot_interactive,
				selected = is_slot_selected,
				move_target = is_slot_move_target
			})
		var footer_text = "Powers " + str(plant_definition.cities_powered)
		var garbage_extra_cost = IndiaRules.garbage_extra_firing_cost(_current_game_state)
		if garbage_extra_cost > 0 and not bool(plant_definition.is_hybrid) and str(plant_definition.fuel_type) == "garbage":
			footer_text += " | " + str(IndiaRules.required_fuel_cost(plant_definition, _current_game_state)) + " Garbage (+" + str(garbage_extra_cost) + " rule)"
		var footer_color = Color(0.86, 0.90, 0.96)
		var card_highlighted = false
		var highlight_color = Color(0.95, 0.78, 0.25, 1.0)
		var move_resource_label = ResourceLabels.display_name(move_resource, ResourceLabels.for_state(_current_game_state)) if move_resource != "" else ""
		if move_mode:
			if is_move_target:
				footer_text = "Move " + move_resource_label + " Here"
				footer_color = Color(0.38, 0.88, 0.98)
				card_highlighted = true
				highlight_color = Color(0.38, 0.88, 0.98, 1.0)
			elif is_move_source:
				footer_text = "Moving " + move_resource_label
				footer_color = Color(0.98, 0.80, 0.24)
				card_highlighted = true
				highlight_color = Color(0.98, 0.80, 0.24, 1.0)
			elif ResourceMarket.plant_accepts_resource(plant_definition, move_resource):
				footer_text = "Full"
				footer_color = Color(0.75, 0.50, 0.50)
			else:
				footer_text = "Incompatible"
				footer_color = Color(0.65, 0.50, 0.50)
		elif is_selected:
			footer_text = "SELECTED"
			footer_color = Color(0.35, 0.96, 0.50)
		elif not has_fuel:
			footer_text = "No Fuel"
			footer_color = Color(0.75, 0.50, 0.50)

		var owned_card = OwnedPlantCard.new()
		owned_card.setup(plant_definition, deck_id, {
			card_size = Vector2(142, 186),
			slots = slots,
			card_interactive = true,
			card_disabled = not clickable,
			card_selected = is_selected,
			card_highlighted = card_highlighted,
			highlight_color = highlight_color,
			footer_text = footer_text,
			footer_color = footer_color,
			game_state = _current_game_state
		})
		if clickable:
			owned_card.card_activated.connect(_on_plant_toggled)
		if any_interactive_pip:
			owned_card.pip_activated.connect(_on_pip_activated)
		_plant_cards[numeric_plant] = owned_card
		_plant_buttons[numeric_plant] = owned_card.get_card_button()
		_plants_grid.add_child(owned_card)

static func _has_hybrid_choices(plant_definition, tokens):
	if plant_definition == null or not bool(plant_definition.is_hybrid):
		return false
	if tokens.size() <= int(plant_definition.fuel_cost):
		return false
	var distinct_fuels = {}
	for token in tokens:
		distinct_fuels[str(token)] = true
	return distinct_fuels.size() > 1

func _build_fuel_allocations(active_player, deck_id):
	var allocations = {}
	if active_player == null:
		return allocations
	var plant_resources = active_player.get("plant_resources", {})
	for plant_number in _selected_plants:
		var numeric_plant = int(plant_number)
		if not _selected_pip_indices.has(numeric_plant):
			continue
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var plant_def = VW.Database.get_plant_for_state(_current_game_state, numeric_plant)
		if plant_def == null or bool(plant_def.is_ecological):
			continue
		var chosen = []
		for slot_index in _selected_pip_indices[numeric_plant]:
			var idx = int(slot_index)
			if idx >= 0 and idx < tokens.size():
				chosen.append(str(tokens[idx]))
		if chosen.size() == IndiaRules.required_fuel_cost(plant_def, _current_game_state):
			allocations[plant_key] = chosen
	return allocations

static func build_selectable_plant_card(plant_definition, deck_id, is_selected, clickable, has_fuel, card_size = Vector2(156, 204)):
	var border_color = Color(0.28, 0.92, 0.45, 1.0) if is_selected else (Color(0.55, 0.65, 0.78, 0.9) if clickable else Color(0.32, 0.35, 0.42, 0.7))
	var background_color = Color(0.14, 0.24, 0.18, 0.96) if is_selected else Color(0.11, 0.14, 0.19, 0.96)
	var card_button = Button.new()
	card_button.custom_minimum_size = card_size + Vector2(16, 34)
	card_button.disabled = not clickable
	card_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
	card_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	VW.Chrome.attach_focus_ring(card_button)
	VW.Chrome.pass_drag_to_scroll(card_button)

	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = background_color
	normal_style.border_color = border_color
	normal_style.set_border_width_all(3 if is_selected else 2)
	normal_style.set_corner_radius_all(8)
	normal_style.set_content_margin_all(6)
	card_button.add_theme_stylebox_override("normal", normal_style)
	card_button.add_theme_stylebox_override("hover", normal_style)
	card_button.add_theme_stylebox_override("pressed", normal_style)
	card_button.add_theme_stylebox_override("disabled", normal_style)

	var card_box = VBoxContainer.new()
	card_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_box.add_theme_constant_override("separation", 4)
	card_button.add_child(card_box)

	var card_visual = VW.Assets.build_plant_card(plant_definition, deck_id, card_size)
	card_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_visual.modulate = Color(1, 1, 1, 1.0 if (is_selected or has_fuel) else 0.42)
	card_box.add_child(card_visual)

	var status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.add_theme_font_size_override("font_size", 13)
	if is_selected:
		status_label.text = "SELECTED"
		status_label.add_theme_color_override("font_color", Color(0.35, 0.96, 0.50))
	elif not has_fuel:
		status_label.text = "No Fuel"
		status_label.add_theme_color_override("font_color", Color(0.75, 0.50, 0.50))
	else:
		status_label.text = "Powers " + str(plant_definition.cities_powered)
		status_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	card_box.add_child(status_label)
	return card_button

func _update_cart_bar(preview, interactive):
	var fired = preview.fired_plants
	var capped = int(preview.capped_powered)
	var built = int(preview.built_cities)
	var payout = int(preview.payout)
	var end_game = bool(_current_game_state.get("end_game_triggered", false)) if _current_game_state != null else false
	var plant_tags = []
	for plant_number in fired:
		plant_tags.append("#" + str(plant_number))
	var plants_text = (", ".join(plant_tags)) if not plant_tags.is_empty() else "none"
	var final_cash_bureaucracy = IndiaRules.final_round_cash_bureaucracy(_current_game_state)
	var payout_text = "Final Round (0 elektro)" if end_game and not final_cash_bureaucracy else ("+" + str(payout) + " elektro")
	var outage_note = ""
	if IndiaRules.outage_penalty_applies(_current_game_state):
		outage_note = " | GRID OUTAGE: -" + str(int(preview.get("grid_outage_penalty", 0))) + "E"
	var mandatory_note = ""
	if IndiaRules.mandatory_max_powering(_current_game_state):
		mandatory_note = " | Mandatory max powering"
	var move_prefix = ""
	if _pending_move_source != null:
		move_prefix = "Moving " + str(_pending_move_source.get("resource", "")).capitalize() + " from #" + str(int(_pending_move_source.get("plant_number", 0))) + " | "
	_cart_summary_label.text = move_prefix + "Powering " + str(capped) + " / " + str(built) + " cities (" + plants_text + ") | Payout: " + payout_text + outage_note + mandatory_note

	_clear_button.disabled = not interactive or (fired.is_empty() and _pending_move_source == null)
	_clear_button.focus_mode = Control.FOCUS_NONE if _clear_button.disabled else Control.FOCUS_ALL
	_power_button.disabled = not interactive or fired.is_empty()
	_power_button.focus_mode = Control.FOCUS_NONE if _power_button.disabled else Control.FOCUS_ALL
	_pass_button.disabled = not interactive
	_pass_button.focus_mode = Control.FOCUS_NONE if _pass_button.disabled else Control.FOCUS_ALL

func _focus_plant_card_button(plant_number):
	var rebuilt_button = _plant_buttons.get(int(plant_number), null)
	if rebuilt_button != null and is_instance_valid(rebuilt_button) and not rebuilt_button.disabled and rebuilt_button.focus_mode != Control.FOCUS_NONE and rebuilt_button.is_visible_in_tree():
		rebuilt_button.grab_focus()
		return
	VW.Chrome.ensure_valid_focus(self, _pass_button)

func _focus_plant_pip_button(plant_number, slot_index):
	var target_card = _plant_cards.get(int(plant_number), null)
	if target_card != null and is_instance_valid(target_card):
		var pip_control = target_card.get_pip_control(int(slot_index))
		if pip_control != null and is_instance_valid(pip_control) and pip_control.focus_mode != Control.FOCUS_NONE and pip_control.is_visible_in_tree():
			pip_control.grab_focus()
			return
	_focus_plant_card_button(plant_number)

func _emit_resource_move(target_plant_number):
	if _pending_move_source == null:
		return
	var payload = {
		from_plant = int(_pending_move_source.get("plant_number", 0)),
		to_plant = int(target_plant_number),
		resource = str(_pending_move_source.get("resource", "")),
		slot_index = int(_pending_move_source.get("slot_index", -1))
	}
	_pending_move_source = null
	_rebuild_view()
	_focus_plant_card_button(target_plant_number)
	move_resource_requested.emit(payload)

func _on_plant_toggled(plant_number):
	var numeric_plant = int(plant_number)
	if _pending_move_source != null:
		if numeric_plant == int(_pending_move_source.get("plant_number", 0)):
			_pending_move_source = null
			_rebuild_view()
			_focus_plant_card_button(numeric_plant)
			return
		var active_seat = GameEngine.active_seat(_current_game_state) if _current_game_state != null else -1
		var players = _current_game_state.get("players", []) if _current_game_state != null else []
		var active_player = players[active_seat].duplicate(true) if active_seat >= 0 and active_seat < players.size() else null
		var deck_id = str(_current_game_state.get("deck_id", "base_game")) if _current_game_state != null else "base_game"
		var move_resource = str(_pending_move_source.get("resource", ""))
		if active_player != null and ResourceMarket.can_store_resource_on_plant(active_player, deck_id, numeric_plant, move_resource, 1, _current_game_state):
			_emit_resource_move(numeric_plant)
		return
	if _selected_plants.has(numeric_plant):
		_selected_plants.erase(numeric_plant)
		_selected_pip_indices.erase(numeric_plant)
	else:
		_selected_plants.append(numeric_plant)
	_rebuild_view()
	_focus_plant_card_button(numeric_plant)

func _on_pip_activated(plant_number, slot_index, slot_data):
	if _current_game_state == null:
		return
	var numeric_plant = int(plant_number)
	var numeric_slot = int(slot_index)
	var resource_name = str(slot_data.get("resource", ""))
	var active_seat = GameEngine.active_seat(_current_game_state)
	var players = _current_game_state.get("players", [])
	if active_seat < 0 or active_seat >= players.size():
		return
	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var active_player = players[active_seat].duplicate(true)
	ResourceMarket.ensure_plant_resources(active_player, deck_id, _current_game_state)

	if _pending_move_source != null:
		var source_plant = int(_pending_move_source.get("plant_number", 0))
		var source_slot = int(_pending_move_source.get("slot_index", -1))
		var move_resource = str(_pending_move_source.get("resource", ""))
		if numeric_plant == source_plant and numeric_slot == source_slot:
			_pending_move_source = null
			_rebuild_view()
			_focus_plant_pip_button(numeric_plant, numeric_slot)
			return
		if numeric_plant != source_plant and resource_name == "" and ResourceMarket.can_store_resource_on_plant(active_player, deck_id, numeric_plant, move_resource, 1, _current_game_state):
			_emit_resource_move(numeric_plant)
			return
		if resource_name != "" and not BureaucracyRules.find_move_targets_for_resource(active_player, deck_id, numeric_plant, resource_name, _current_game_state).is_empty():
			_pending_move_source = {
				plant_number = numeric_plant,
				slot_index = numeric_slot,
				resource = resource_name
			}
			_rebuild_view()
			_focus_plant_pip_button(numeric_plant, numeric_slot)
			return
		_pending_move_source = null
		_rebuild_view()
		_focus_plant_pip_button(numeric_plant, numeric_slot)
		return

	var plant_definition = VW.Database.get_plant_for_state(_current_game_state, numeric_plant)
	var tokens = active_player.get("plant_resources", {}).get(str(numeric_plant), [])
	if _selected_plants.has(numeric_plant) and _has_hybrid_choices(plant_definition, tokens):
		_on_hybrid_pip_activated(numeric_plant, numeric_slot, slot_data)
		return
	if resource_name != "" and not BureaucracyRules.find_move_targets_for_resource(active_player, deck_id, numeric_plant, resource_name, _current_game_state).is_empty():
		_pending_move_source = {
			plant_number = numeric_plant,
			slot_index = numeric_slot,
			resource = resource_name
		}
		_rebuild_view()
		_focus_plant_pip_button(numeric_plant, numeric_slot)

func _on_hybrid_pip_activated(plant_number, slot_index, _slot_data):
	if _current_game_state == null:
		return
	var numeric_plant = int(plant_number)
	if not _selected_pip_indices.has(numeric_plant):
		return
	var indices = _selected_pip_indices[numeric_plant].duplicate()
	if indices.has(slot_index):
		return
	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var plant_def = VW.Database.get_plant_for_state(_current_game_state, numeric_plant)
	var needed = int(plant_def.fuel_cost) if plant_def != null else indices.size()
	while indices.size() >= needed and not indices.is_empty():
		indices.pop_front()
	indices.append(slot_index)
	_selected_pip_indices[numeric_plant] = indices
	_rebuild_view()
	_focus_plant_pip_button(numeric_plant, slot_index)

func clear_staged_selection():
	_selected_plants.clear()
	_selected_pip_indices.clear()
	_pending_move_source = null
	if _current_game_state != null:
		_rebuild_view()

func _on_clear_pressed():
	_selected_plants.clear()
	_selected_pip_indices.clear()
	_pending_move_source = null
	_rebuild_view()
	focus_default_control()

func _on_power_pressed():
	if _selected_plants.is_empty():
		return
	var deck_id = str(_current_game_state.get("deck_id", "base_game")) if _current_game_state != null else "base_game"
	var active_seat = GameEngine.active_seat(_current_game_state) if _current_game_state != null else -1
	var players = _current_game_state.get("players", []) if _current_game_state != null else []
	var active_player = players[active_seat].duplicate(true) if active_seat >= 0 and active_seat < players.size() else null
	if active_player != null:
		ResourceMarket.ensure_plant_resources(active_player, deck_id, _current_game_state)
	var allocations_copy = _build_fuel_allocations(active_player, deck_id)
	var selected_copy = _selected_plants.duplicate()
	_selected_plants.clear()
	_selected_pip_indices.clear()
	_pending_move_source = null
	power_plants_requested.emit({ plants = selected_copy, fuel_allocations = allocations_copy })

func _on_pass_pressed():
	_selected_plants.clear()
	_selected_pip_indices.clear()
	_pending_move_source = null
	pass_requested.emit()
