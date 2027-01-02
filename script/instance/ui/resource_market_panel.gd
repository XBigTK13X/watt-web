extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const DualResourceMarketUi = preload("res://script/instance/ui/dual_resource_market_ui.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
const ResourceTrackGrid = preload("res://script/instance/ui/resource_track_grid.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

signal purchase_requested(cart)
signal pass_requested

const ALL_PRICES = [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16]
const RESOURCE_TYPES = ["coal", "oil", "garbage", "uranium"]

var _track_grid = null
var _cart_items_row = null
var _cart_summary_row = null
var _coal_storage_label = null
var _uranium_export_panel = null
var _uranium_export_label = null
var _uranium_export_grid = null
var _warning_label = null
var _purchase_button = null
var _remove_one_button = null
var _clear_button = null
var _pass_button = null

var _current_game_state = null
var _map_definition = null
var _restricted_seat_index = -1
var _read_only = false
var _pending_cart = {
	"coal": 0,
	"oil": 0,
	"garbage": 0,
	"uranium": 0
}
var _pending_placements = []
var _next_placement_id = 1
var _owned_plant_cards = {}
var _warning_text = ""
var _bin_cells = {}
var _last_feedback_seq = -1
var _market_switcher_row = null
var _north_market_button = null
var _south_market_button = null
var _market_lock_label = null
var _selected_market_id = ""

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

	_market_switcher_row = HBoxContainer.new()
	_market_switcher_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_switcher_row.add_theme_constant_override("separation", 8)
	_market_switcher_row.visible = false
	layout.add_child(_market_switcher_row)

	var market_chooser_title = Label.new()
	market_chooser_title.text = "Korea Resource Market:"
	market_chooser_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	market_chooser_title.add_theme_font_size_override("font_size", 15)
	_market_switcher_row.add_child(market_chooser_title)

	_north_market_button = VW.Chrome.styled_button("North Market", 14)
	_north_market_button.name = "north_market_button"
	_north_market_button.custom_minimum_size = Vector2(148, 36)
	VW.Chrome.attach_focus_ring(_north_market_button)
	_north_market_button.pressed.connect(_on_market_selected.bind(KoreaRules.MARKET_NORTH))
	_market_switcher_row.add_child(_north_market_button)

	_south_market_button = VW.Chrome.styled_button("South Market", 14)
	_south_market_button.name = "south_market_button"
	_south_market_button.custom_minimum_size = Vector2(148, 36)
	VW.Chrome.attach_focus_ring(_south_market_button)
	_south_market_button.pressed.connect(_on_market_selected.bind(KoreaRules.MARKET_SOUTH))
	_market_switcher_row.add_child(_south_market_button)

	_market_lock_label = Label.new()
	_market_lock_label.name = "market_lock_label"
	_market_lock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_market_lock_label.add_theme_font_size_override("font_size", 14)
	_market_lock_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	_market_switcher_row.add_child(_market_lock_label)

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

	_coal_storage_label = Label.new()
	_coal_storage_label.name = "coal_storage_label"
	_coal_storage_label.visible = false
	_coal_storage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coal_storage_label.add_theme_font_size_override("font_size", 14)
	_coal_storage_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	layout.add_child(_coal_storage_label)

	_uranium_export_panel = VW.Chrome.panel_container(Vector2(0, 128), Color(0.10, 0.13, 0.18, 0.96), Color(0.96, 0.80, 0.28, 0.85))
	_uranium_export_panel.name = "uranium_export_panel"
	_uranium_export_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uranium_export_panel.visible = false
	layout.add_child(_uranium_export_panel)

	var uranium_export_box = VBoxContainer.new()
	uranium_export_box.add_theme_constant_override("separation", 6)
	_uranium_export_panel.add_child(uranium_export_box)

	_uranium_export_label = Label.new()
	_uranium_export_label.name = "uranium_export_label"
	_uranium_export_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_uranium_export_label.add_theme_font_size_override("font_size", 14)
	_uranium_export_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	uranium_export_box.add_child(_uranium_export_label)

	_uranium_export_grid = GridContainer.new()
	_uranium_export_grid.name = "uranium_export_grid"
	_uranium_export_grid.columns = 12
	_uranium_export_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uranium_export_grid.add_theme_constant_override("h_separation", 4)
	_uranium_export_grid.add_theme_constant_override("v_separation", 4)
	uranium_export_box.add_child(_uranium_export_grid)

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

	_remove_one_button = VW.Chrome.styled_button("Remove One", 14)
	_remove_one_button.name = "remove_one_button"
	_remove_one_button.custom_minimum_size = Vector2(132, 36)
	_remove_one_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_remove_one_button)
	_remove_one_button.pressed.connect(_on_remove_one_pressed)
	cart_header_row.add_child(_remove_one_button)

	_clear_button = VW.Chrome.styled_button("Reset", 14)
	_clear_button.custom_minimum_size = Vector2(118, 36)
	_clear_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_clear_button)
	VW.Chrome.bind_action_hotkey_label(_clear_button, "Reset", "reset_action")
	_clear_button.pressed.connect(_on_clear_pressed)
	cart_header_row.add_child(_clear_button)

	_purchase_button = VW.Chrome.styled_button("Purchase", 16)
	_purchase_button.custom_minimum_size = Vector2(156, 36)
	_purchase_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_purchase_button)
	VW.Chrome.bind_action_hotkey_label(_purchase_button, "Purchase", "quick_bid")
	_purchase_button.pressed.connect(_on_purchase_pressed)
	cart_header_row.add_child(_purchase_button)

	_pass_button = VW.Chrome.styled_button("Pass", 16)
	_pass_button.custom_minimum_size = Vector2(118, 36)
	_pass_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_pass_button)
	VW.Chrome.bind_action_hotkey_label(_pass_button, "Pass", "pass_action")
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
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed():
	if not is_visible_in_tree():
		return
	var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus_owner == null or not is_instance_valid(focus_owner) or not focus_owner.is_visible_in_tree():
		call_deferred("focus_default_control")

func focus_default_control():
	if not is_visible_in_tree():
		return false
	if _track_grid != null and is_instance_valid(_track_grid):
		for resource_type in RESOURCE_TYPES:
			var row_btn = _track_grid.find_child("row_button_" + resource_type, true, false)
			if row_btn is Control and not row_btn.disabled and row_btn.focus_mode != Control.FOCUS_NONE and row_btn.is_visible_in_tree():
				row_btn.grab_focus()
				return true
	for button in [_purchase_button, _remove_one_button, _clear_button, _pass_button]:
		if button != null and is_instance_valid(button) and not button.disabled and button.focus_mode != Control.FOCUS_NONE and button.is_visible_in_tree():
			button.grab_focus()
			return true
	return false

func _unhandled_input(event):
	if not is_visible_in_tree() or event.is_echo():
		return
	if VW.Chrome.is_text_input_focused() or not VW.Chrome.is_control_in_active_scope(self):
		return
	if event.is_action_pressed("quick_bid") and _purchase_button != null and not _purchase_button.disabled:
		_on_purchase_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("reset_action") and _clear_button != null and not _clear_button.disabled:
		_on_clear_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pass_action") and _pass_button != null and not _pass_button.disabled:
		_on_pass_pressed()
		get_viewport().set_input_as_handled()

func set_restricted_seat_index(seat_index):
	_restricted_seat_index = int(seat_index)

func set_read_only(read_only):
	_read_only = bool(read_only)

func set_state(map_definition, game_state):
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var had_focus_inside = current_focus != null and is_instance_valid(current_focus) and (self == current_focus or is_ancestor_of(current_focus))
	_current_game_state = game_state
	_map_definition = map_definition
	_selected_market_id = DualResourceMarketUi.initial_selection(_current_game_state, _selected_market_id)
	_reset_cart()
	_update_market_switcher()
	_rebuild_market_grid()
	_update_uranium_export_market()
	_refresh_cart_ui()
	_apply_resource_feedback(game_state)
	if had_focus_inside and is_visible_in_tree():
		if not focus_default_control():
			VW.Chrome.ensure_valid_focus(self, _pass_button)

func clear_staged_selection():
	_reset_cart()
	_rebuild_market_grid()
	_refresh_cart_ui()

func _reset_cart():
	_pending_placements.clear()
	_sync_pending_cart_from_placements()
	_warning_text = ""

func _sync_pending_cart_from_placements():
	for resource_type in RESOURCE_TYPES:
		_pending_cart[resource_type] = 0
	for placement in _pending_placements:
		var resource_name = str(placement.get("resource", ""))
		if _pending_cart.has(resource_name):
			_pending_cart[resource_name] = int(_pending_cart[resource_name]) + 1

func _is_dual_market_mode():
	return DualResourceMarketUi.is_dual_market_mode(_current_game_state)

func _locked_market_id():
	return DualResourceMarketUi.locked_market_id(_current_game_state)

func _selected_market():
	return DualResourceMarketUi.selected_market(_current_game_state, _selected_market_id)

func _update_market_switcher():
	if _market_switcher_row == null or not is_instance_valid(_market_switcher_row):
		return
	if not _is_dual_market_mode():
		_market_switcher_row.visible = false
		return
	_market_switcher_row.visible = true
	DualResourceMarketUi.apply_switcher_state(_north_market_button, _south_market_button, _market_lock_label, _selected_market_id, _locked_market_id())

func _on_market_selected(market_id):
	if not _is_dual_market_mode():
		return
	var normalized_market = str(market_id).strip_edges().to_lower()
	if normalized_market == _selected_market_id:
		return
	_selected_market_id = normalized_market
	_reset_cart()
	_update_market_switcher()
	_rebuild_market_grid()
	_refresh_cart_ui()

func _rebuild_market_grid():
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var focused_name = current_focus.name if current_focus != null and is_instance_valid(current_focus) and _track_grid.is_ancestor_of(current_focus) else ""
	var row_enabled = {}
	for resource_type in RESOURCE_TYPES:
		row_enabled[resource_type] = _can_add_resource(resource_type)
	_bin_cells = ResourceTrackGrid.rebuild_market_grid(_map_definition, _track_grid, _current_game_state, _pending_cart, _on_resource_row_activated, row_enabled, _selected_market(), _selected_market_id)
	_update_coal_storage_indicator()
	_update_uranium_export_market()
	if focused_name != "":
		var restored = _track_grid.find_child(focused_name, true, false)
		if VW.Chrome.is_control_focusable(restored):
			restored.grab_focus()
		else:
			VW.Chrome.ensure_valid_focus(self, _purchase_button)

func _step_max_resource_price():
	return IndiaRules.step_max_resource_price(_current_game_state)

func _round_robin_single_token_buy():
	return IndiaRules.round_robin_single_token_buy(_current_game_state)

func _can_add_resource(resource_type):
	if _current_game_state == null:
		return false
	if AustraliaRules.export_market_enabled(_current_game_state) and str(resource_type) == "uranium":
		return false
	var phase = int(_current_game_state.get("phase", 1))
	if phase != 3:
		return false
	var players = _current_game_state.get("players", [])
	var active_seat_index = GameEngine.active_seat(_current_game_state)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_local_turn = not _read_only and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots" and (_restricted_seat_index < 0 or active_seat_index == _restricted_seat_index)
	if not is_local_turn:
		return false
	if _round_robin_single_token_buy() and _cart_total_count() >= 1:
		return false
	if _is_dual_market_mode():
		var locked_market = _locked_market_id()
		if locked_market != "" and locked_market != _selected_market_id:
			return false
	var simulation = _simulate_pending_cart()
	var next_price = ResourceMarket.next_unit_price(simulation.market, resource_type, _step_max_resource_price())
	if next_price < 0 and resource_type == "coal" and RechargedRules.can_buy_coal_from_storage(_current_game_state, int(simulation.storage_remaining), simulation.market):
		next_price = RechargedRules.COAL_STORAGE_PRICE
	if next_price < 0:
		return false
	next_price = ResourceMarket.effective_unit_price(_current_game_state, active_player, resource_type, next_price)
	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var simulated_player = _simulated_player(active_player)
	if not ResourceMarket.can_store_resource(simulated_player, deck_id, resource_type, 1, _current_game_state):
		return false
	var current_cost = int(simulation.total_cost) if bool(simulation.valid) else -1
	if current_cost < 0:
		return false
	var remaining_elektro = int(active_player.get("elektro", 0)) - current_cost
	return remaining_elektro >= next_price

func _apply_resource_feedback(game_state):
	if game_state == null:
		return
	var current_seq = int(game_state.get("action_seq", 0))
	if _last_feedback_seq < 0:
		_last_feedback_seq = current_seq
		return
	var unseen = VisualFeedbackHelpers.collect_unseen_events(game_state, _last_feedback_seq)
	_last_feedback_seq = int(unseen.next_seq)
	for event_data in unseen.events:
		var action_type = str(event_data.get("action_type", ""))
		if action_type != "buy_resource" and action_type != "frida_resources" and action_type != "robot_resources":
			continue
		var accent = VisualFeedbackHelpers.player_color(str(event_data.get("player_color", "")))
		var price_bins = event_data.get("resource_prices", [])
		for bin_entry in price_bins:
			var resource_name = str(bin_entry.get("resource", ""))
			var price_value = int(bin_entry.get("price", 0))
			var count_value = int(bin_entry.get("count", 0))
			var bin_key = resource_name + ":" + str(price_value)
			var cell = _bin_cells.get(bin_key, null)
			if cell != null and is_instance_valid(cell):
				VisualFeedbackHelpers.pulse_control(cell, Vector2(1.10, 1.10), accent.lightened(0.45), 0.6)

func _simulate_pending_cart():
	var simulated_market = {}
	if _current_game_state != null:
		simulated_market = _selected_market().duplicate(true)
	var storage_remaining = int(_current_game_state.get("usa_coal_storage", 0)) if _current_game_state != null else 0
	var active_player = DualResourceMarketUi.active_player(_current_game_state)
	var step_max_price = _step_max_resource_price()
	var total_cost = 0
	var storage_bought = 0
	var storage_spent = 0
	var valid = true
	for resource_type in RESOURCE_TYPES:
		var count = int(_pending_cart.get(resource_type, 0))
		for _step in range(count):
			var price = ResourceMarket.next_unit_price(simulated_market, resource_type, step_max_price)
			if price >= 0:
				ResourceMarket.buy_one(simulated_market, resource_type, step_max_price)
			elif resource_type == "coal" and RechargedRules.can_buy_coal_from_storage(_current_game_state, storage_remaining, simulated_market):
				price = RechargedRules.COAL_STORAGE_PRICE
				storage_remaining -= 1
				storage_bought += 1
				storage_spent += price
			else:
				valid = false
				price = 0
			if not valid:
				break
			price = ResourceMarket.effective_unit_price(_current_game_state, active_player, resource_type, price)
			total_cost += price
		if not valid:
			break
	return {
		market = simulated_market,
		storage_remaining = storage_remaining,
		storage_bought = storage_bought,
		storage_spent = storage_spent,
		total_cost = total_cost,
		valid = valid
	}

func _simulated_market():
	return _simulate_pending_cart().market

func _cart_total_cost():
	var simulation = _simulate_pending_cart()
	if not bool(simulation.valid):
		return -1
	return int(simulation.total_cost)

func _update_uranium_export_market():
	if _uranium_export_panel == null or not is_instance_valid(_uranium_export_panel):
		return
	if _current_game_state == null or not AustraliaRules.export_market_enabled(_current_game_state):
		_uranium_export_panel.visible = false
		return
	var export_price = AustraliaRules.highest_available_export_space(_current_game_state)
	var token_count = AustraliaRules.export_market_token_count(_current_game_state)
	_uranium_export_label.text = "Uranium Export Market | Current Export Price: " + str(export_price) + "E | " + str(token_count) + "/12 tokens on spaces 1-12 (sold in Phase 5, not buyable in Phase 3)"
	ResourceTrackGrid.rebuild_uranium_export_grid(_current_game_state, _uranium_export_grid)
	_uranium_export_panel.visible = true

func _update_coal_storage_indicator():
	if _coal_storage_label == null or not is_instance_valid(_coal_storage_label):
		return
	if _current_game_state == null or not RechargedRules.usa_coal_storage_active(_current_game_state):
		_coal_storage_label.visible = false
		return
	var storage_total = RechargedRules.coal_storage_count(_current_game_state)
	var simulation = _simulate_pending_cart()
	var pending_storage = int(simulation.storage_bought) if bool(simulation.valid) else 0
	var remaining_storage = int(simulation.storage_remaining) if bool(simulation.valid) else storage_total
	var indicator_text = RechargedRules.coal_storage_space_title(_current_game_state) + ": " + str(storage_total) + " coal (8 Elektro each when spaces 1..8 are depleted)"
	if pending_storage > 0:
		indicator_text += " | In cart: " + str(pending_storage) + " (remaining " + str(remaining_storage) + ")"
	_coal_storage_label.text = indicator_text
	_coal_storage_label.visible = true

func _cart_total_count():
	var total = 0
	for resource_type in RESOURCE_TYPES:
		total += int(_pending_cart.get(resource_type, 0))
	return total

func _simulated_player(active_player, excluded_placement_index = -1):
	var simulated = active_player.duplicate(true)
	var deck_id = str(_current_game_state.get("deck_id", "base_game")) if _current_game_state != null else "base_game"
	ResourceMarket.ensure_plant_resources(simulated, deck_id, _current_game_state)
	for placement_index in range(_pending_placements.size()):
		if placement_index == excluded_placement_index:
			continue
		var placement = _pending_placements[placement_index]
		ResourceMarket.add_resource_to_plant(simulated, deck_id, int(placement.get("plant_number", 0)), str(placement.get("resource", "")), _current_game_state)
	return simulated

func _resource_labels():
	return ResourceLabels.resolve(_map_definition, _current_game_state)

func _resource_display_name(resource_type):
	return ResourceLabels.display_name(resource_type, _resource_labels())

func _on_resource_row_activated(resource_type):
	if _current_game_state == null:
		return
	var resource_display_name = _resource_display_name(resource_type)
	var phase = int(_current_game_state.get("phase", 1))
	if phase != 3:
		_warning_text = "Cannot add " + resource_display_name + ": resources can only be bought in Phase 3."
		_refresh_cart_ui()
		return
	if AustraliaRules.export_market_enabled(_current_game_state) and str(resource_type) == "uranium":
		_warning_text = "[Australia] Uranium is not sold on the standard market; it is exported in Phase 5 on the 12-space Uranium Export Market."
		_refresh_cart_ui()
		return

	var players = _current_game_state.get("players", [])
	var active_seat_index = GameEngine.active_seat(_current_game_state)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_local_turn = not _read_only and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots" and (_restricted_seat_index < 0 or active_seat_index == _restricted_seat_index)
	if not is_local_turn:
		_warning_text = "Cannot add " + resource_display_name + ": wait for your turn."
		_refresh_cart_ui()
		return
	if _round_robin_single_token_buy() and _cart_total_count() >= 1:
		_warning_text = "[India] Round-robin Phase 3 allows only 1 resource token per turn."
		_refresh_cart_ui()
		return
	if _is_dual_market_mode():
		var locked_market = _locked_market_id()
		if locked_market != "" and locked_market != _selected_market_id:
			_warning_text = "Cannot add " + resource_display_name + ": already locked to " + KoreaRules.market_label(locked_market) + " market for this round."
			_refresh_cart_ui()
			return

	var simulation = _simulate_pending_cart()
	var step_max_price = _step_max_resource_price()
	var raw_next_price = ResourceMarket.next_unit_price(simulation.market, resource_type)
	if raw_next_price >= 0 and step_max_price >= 0 and raw_next_price > step_max_price:
		_warning_text = "[India] Step-locked: Step " + str(int(_current_game_state.get("step", 1))) + " only permits market spaces up to " + str(step_max_price) + " Elektro."
		_refresh_cart_ui()
		return
	var next_price = ResourceMarket.next_unit_price(simulation.market, resource_type, step_max_price)
	if next_price < 0 and resource_type == "coal" and RechargedRules.can_buy_coal_from_storage(_current_game_state, int(simulation.storage_remaining), simulation.market):
		next_price = RechargedRules.COAL_STORAGE_PRICE
	if next_price < 0:
		_warning_text = "Cannot add " + resource_display_name + ": no " + ResourceLabels.log_name(resource_type, _resource_labels()) + " remaining in market."
		_refresh_cart_ui()
		return
	next_price = ResourceMarket.effective_unit_price(_current_game_state, active_player, resource_type, next_price)

	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var simulated_player = _simulated_player(active_player)
	if not ResourceMarket.can_store_resource(simulated_player, deck_id, resource_type, 1, _current_game_state):
		_warning_text = "Cannot add " + resource_display_name + ": your power plants cannot hold any more " + ResourceLabels.log_name(resource_type, _resource_labels()) + "."
		_refresh_cart_ui()
		return

	var current_cost = int(simulation.total_cost) if bool(simulation.valid) else -1
	var player_elektro = int(active_player.get("elektro", 0))
	var remaining_elektro = player_elektro - current_cost
	if remaining_elektro < next_price:
		_warning_text = "Cannot add " + resource_display_name + ": costs " + str(next_price) + "E, but only " + str(remaining_elektro) + "E remaining."
		_refresh_cart_ui()
		return

	var valid_plants = ResourceMarket.find_valid_plants_for_resource(simulated_player, deck_id, resource_type, _current_game_state)
	if valid_plants.is_empty():
		_warning_text = "Cannot add " + resource_display_name + ": your power plants cannot hold any more " + ResourceLabels.log_name(resource_type, _resource_labels()) + "."
		_refresh_cart_ui()
		return

	_pending_placements.append({
		id = _next_placement_id,
		resource = resource_type,
		plant_number = int(valid_plants[0])
	})
	_next_placement_id += 1
	_sync_pending_cart_from_placements()
	_warning_text = ""
	_rebuild_market_grid()
	_refresh_cart_ui()
	var focused_button = _track_grid.find_child("row_button_" + resource_type, true, false)
	if focused_button != null and not focused_button.disabled and focused_button.focus_mode != Control.FOCUS_NONE and focused_button.is_visible_in_tree():
		focused_button.grab_focus()
	elif _purchase_button != null and not _purchase_button.disabled and _purchase_button.focus_mode != Control.FOCUS_NONE and _purchase_button.is_visible_in_tree():
		_purchase_button.grab_focus()

func _on_remove_one_pressed():
	remove_one_resource()

func remove_one_resource(resource_type = ""):
	if _pending_placements.is_empty():
		return false
	var target_index = _pending_placements.size() - 1
	if str(resource_type) != "":
		target_index = -1
		var placement_index = _pending_placements.size() - 1
		while placement_index >= 0:
			if str(_pending_placements[placement_index].get("resource", "")) == str(resource_type):
				target_index = placement_index
				break
			placement_index -= 1
		if target_index < 0:
			return false
	_pending_placements.remove_at(target_index)
	_sync_pending_cart_from_placements()
	_warning_text = ""
	_rebuild_market_grid()
	_refresh_cart_ui()
	if _remove_one_button != null and is_instance_valid(_remove_one_button) and not _remove_one_button.disabled and _remove_one_button.focus_mode != Control.FOCUS_NONE and _remove_one_button.is_visible_in_tree():
		_remove_one_button.grab_focus()
	else:
		focus_default_control()
	return true

func _on_clear_pressed():
	_reset_cart()
	_rebuild_market_grid()
	_refresh_cart_ui()
	focus_default_control()

func _on_purchase_pressed():
	if _cart_total_count() <= 0:
		return
	var order = _pending_cart.duplicate(true)
	var placements_payload = []
	for placement in _pending_placements:
		placements_payload.append({
			resource = str(placement.get("resource", "")),
			plant_number = int(placement.get("plant_number", 0))
		})
	order["placements"] = placements_payload
	if _is_dual_market_mode() and _selected_market_id != "":
		order["market_id"] = _selected_market_id
	purchase_requested.emit(order)

func _on_staged_pip_activated(_plant_number, _slot_index, slot_data):
	if _current_game_state == null:
		return
	var placement_id = int(slot_data.get("placement_id", -1))
	if placement_id < 0:
		return
	var placement_index = -1
	for index in range(_pending_placements.size()):
		if int(_pending_placements[index].get("id", -1)) == placement_id:
			placement_index = index
			break
	if placement_index < 0:
		return
	var players = _current_game_state.get("players", [])
	var active_seat_index = GameEngine.active_seat(_current_game_state)
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	if active_player == null:
		return
	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var simulated_player = _simulated_player(active_player, placement_index)
	var resource_type = str(_pending_placements[placement_index].get("resource", ""))
	var current_plant = int(_pending_placements[placement_index].get("plant_number", 0))
	var valid_plants = ResourceMarket.find_valid_plants_for_resource(simulated_player, deck_id, resource_type, _current_game_state)
	if valid_plants.size() <= 1:
		return
	var current_position = valid_plants.find(current_plant)
	var next_plant = int(valid_plants[(current_position + 1) % valid_plants.size()])
	if next_plant == current_plant:
		return
	_pending_placements[placement_index]["plant_number"] = next_plant
	_refresh_cart_ui()
	_restore_staged_pip_focus(next_plant, placement_id)

func _restore_staged_pip_focus(plant_number, placement_id):
	var card = _owned_plant_cards.get(int(plant_number), null)
	if card == null or not is_instance_valid(card):
		return
	var slot_list = card.get_slot_data_list()
	var pip_controls = card.get_pip_controls()
	for slot_index in range(min(slot_list.size(), pip_controls.size())):
		if int(slot_list[slot_index].get("placement_id", -1)) == int(placement_id):
			var pip_button = pip_controls[slot_index]
			if pip_button != null and is_instance_valid(pip_button) and pip_button.focus_mode != Control.FOCUS_NONE and pip_button.is_visible_in_tree():
				pip_button.grab_focus()
				return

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
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_local_turn = not _read_only and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots" and (_restricted_seat_index < 0 or active_seat_index == _restricted_seat_index)
	var badge_texture = VW.Assets.get_ui_texture("elektro_badge")

	if total_count == 0:
		_add_summary_label("Select a resource row above to add to cart | Available: " + str(player_elektro))
		_add_elektro_badge(badge_texture)
	else:
		_add_summary_label("Total: " + str(total_cost))
		_add_elektro_badge(badge_texture)
		_add_summary_label("| Remaining: " + str(remaining_elektro))
		_add_elektro_badge(badge_texture)

	_owned_plant_cards.clear()
	var deck_id = str(_current_game_state.get("deck_id", "base_game"))
	var display_seat = _restricted_seat_index if _restricted_seat_index >= 0 and _restricted_seat_index < players.size() else active_seat_index
	var display_player = players[display_seat] if display_seat >= 0 and display_seat < players.size() else null
	if display_player == null or display_player.get("plants", []).is_empty():
		var none_label = Label.new()
		none_label.text = "No power plants owned"
		none_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		_cart_items_row.add_child(none_label)
	else:
		var player_copy = display_player.duplicate(true)
		ResourceMarket.ensure_plant_resources(player_copy, deck_id, _current_game_state)
		var plant_resources = player_copy.get("plant_resources", {})
		var can_cycle = phase == 3 and is_local_turn
		for plant_number in player_copy.get("plants", []):
			var numeric_plant = int(plant_number)
			var plant_def = VW.Database.get_plant_for_state(_current_game_state, numeric_plant)
			if plant_def == null:
				continue
			var capacity = ResourceMarket.plant_storage_capacity(plant_def, _current_game_state)
			var slots = []
			for committed_token in plant_resources.get(str(numeric_plant), []):
				if slots.size() < capacity:
					slots.append({
						resource = str(committed_token),
						checked = false,
						interactive = false
					})
			for placement in _pending_placements:
				if int(placement.get("plant_number", 0)) == numeric_plant and slots.size() < capacity:
					slots.append({
						resource = str(placement.get("resource", "")),
						checked = true,
						interactive = can_cycle,
						placement_id = int(placement.get("id", -1))
					})
			while slots.size() < capacity:
				slots.append({
					resource = "",
					checked = false,
					interactive = false
				})
			var owned_card = OwnedPlantCard.new()
			owned_card.setup(plant_def, deck_id, {
				card_size = Vector2(104, 136),
				slots = slots,
				map_definition = _map_definition,
				game_state = _current_game_state
			})
			owned_card.pip_activated.connect(_on_staged_pip_activated)
			_cart_items_row.add_child(owned_card)
			_owned_plant_cards[numeric_plant] = owned_card

	var can_purchase = phase == 3 and is_local_turn and total_count > 0 and total_cost >= 0 and remaining_elektro >= 0
	_purchase_button.disabled = not can_purchase
	_remove_one_button.disabled = not (phase == 3 and is_local_turn and total_count > 0)
	_clear_button.disabled = total_count == 0
	_pass_button.disabled = not (phase == 3 and is_local_turn)

	if _warning_text != "":
		_warning_label.text = _warning_text
		_warning_label.visible = true
	else:
		_warning_label.visible = false
	_update_coal_storage_indicator()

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
