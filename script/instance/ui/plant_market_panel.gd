extends PanelContainer

const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

signal plant_nominated(plant_number)
signal bid_placed(amount)
signal auction_passed()
signal plant_replacement_selected(discard_plant_number)
signal pass_phase_requested()

var _actual_row = null
var _futures_row = null
var _futures_column = null
var _futures_visible = true
var _markets_row = null
var _markets_divider = null
var _step_label = null
var _auction_box = null
var _auction_info_label = null
var _auction_bidders_row = null
var _bid_plus_five_button = null
var _bid_plus_one_button = null
var _bid_reset_button = null
var _pass_button = null
var _bid_commit_button = null
var _pending_bid_label = null
var _pending_ante = 0
var _current_bid_base = 0
var _active_player_elektro = 0
var _is_local_turn = false
var _restricted_seat_index = -1
var _read_only = false
var _deck_id = "base_game"
var _game_state = null
var _plant_cards = {}
var _owned_summary_panel = null
var _owned_summary_label = null
var _owned_content_row = null
var _pass_phase_button = null
var _owned_plants_row = null
var _replacement_banner = null
var _replacement_label = null
var _replacement_preview_box = null
var _round_summary_panel = null
var _round_summary_title_label = null
var _round_summary_row = null
var _last_feedback_seq = -1
var _previous_market_plants = []
var _market_card_size = Vector2(142, 186)

func set_restricted_seat_index(seat_index):
	_restricted_seat_index = int(seat_index)

func set_read_only(read_only):
	_read_only = bool(read_only)

func _ready():
	var panel_alt = VW.Assets.get_ui_texture("panel_frame_alt") if VW.Assets != null else null
	if panel_alt != null:
		var style_box = StyleBoxTexture.new()
		style_box.texture = panel_alt
		style_box.texture_margin_left = 16
		style_box.texture_margin_right = 16
		style_box.texture_margin_top = 16
		style_box.texture_margin_bottom = 16
		style_box.set_content_margin_all(14)
		add_theme_stylebox_override("panel", style_box)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll, false, true)
	add_child(scroll)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 14)
	scroll.add_child(layout)

	var header_row = HBoxContainer.new()
	layout.add_child(header_row)

	var title_label = Label.new()
	title_label.text = "Power Plant Market"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 18)
	header_row.add_child(title_label)

	_step_label = Label.new()
	_step_label.text = "Step 1"
	header_row.add_child(_step_label)

	_markets_row = BoxContainer.new()
	_markets_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_markets_row.add_theme_constant_override("separation", 20)
	layout.add_child(_markets_row)

	var actual_col = VBoxContainer.new()
	actual_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actual_col.add_theme_constant_override("separation", 8)
	_markets_row.add_child(actual_col)

	var actual_label = Label.new()
	actual_label.text = "Actual Market"
	actual_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actual_col.add_child(actual_label)

	_actual_row = HFlowContainer.new()
	_actual_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_actual_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actual_row.add_theme_constant_override("h_separation", 12)
	_actual_row.add_theme_constant_override("v_separation", 12)
	actual_col.add_child(_actual_row)

	_markets_divider = VSeparator.new()
	_markets_row.add_child(_markets_divider)

	_futures_column = VBoxContainer.new()
	_futures_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_futures_column.add_theme_constant_override("separation", 8)
	_markets_row.add_child(_futures_column)

	var futures_label = Label.new()
	futures_label.text = "Futures Market"
	futures_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_futures_column.add_child(futures_label)

	_futures_row = HFlowContainer.new()
	_futures_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_futures_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_futures_row.add_theme_constant_override("h_separation", 12)
	_futures_row.add_theme_constant_override("v_separation", 12)
	_futures_column.add_child(_futures_row)

	_auction_box = VW.Chrome.panel_container(Vector2(0, 110), Color(0.14, 0.17, 0.24, 0.98), Color(0.95, 0.78, 0.28, 1.0))
	_auction_box.visible = false
	layout.add_child(_auction_box)

	_owned_summary_panel = VW.Chrome.panel_container(Vector2(0, 56), Color(0.10, 0.13, 0.18, 0.94), Color(0.40, 0.50, 0.65, 0.85))
	_owned_summary_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_owned_summary_panel)

	var owned_vbox = VBoxContainer.new()
	owned_vbox.add_theme_constant_override("separation", 6)
	_owned_summary_panel.add_child(owned_vbox)

	_owned_summary_label = Label.new()
	_owned_summary_label.text = "Your Plants & Fuel: None"
	_owned_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_owned_summary_label.add_theme_font_size_override("font_size", 14)
	_owned_summary_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	owned_vbox.add_child(_owned_summary_label)

	_replacement_banner = VW.Chrome.panel_container(Vector2(0, 64), Color(0.24, 0.16, 0.08, 0.98), Color(0.95, 0.78, 0.25, 1.0))
	_replacement_banner.visible = false
	owned_vbox.add_child(_replacement_banner)

	var replacement_row = HBoxContainer.new()
	replacement_row.add_theme_constant_override("separation", 12)
	_replacement_banner.add_child(replacement_row)

	_replacement_preview_box = CenterContainer.new()
	replacement_row.add_child(_replacement_preview_box)

	_replacement_label = Label.new()
	_replacement_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replacement_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_replacement_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_replacement_label.add_theme_font_size_override("font_size", 16)
	_replacement_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.34))
	replacement_row.add_child(_replacement_label)

	_owned_content_row = BoxContainer.new()
	_owned_content_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_owned_content_row.add_theme_constant_override("separation", 14)
	owned_vbox.add_child(_owned_content_row)

	_pass_phase_button = VW.Chrome.styled_button("Pass", 14)
	_pass_phase_button.custom_minimum_size = Vector2(130, 36)
	VW.Chrome.bind_action_hotkey_label(_pass_phase_button, "Pass", "pass_action")
	_pass_phase_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pass_phase_button.icon = VW.Assets.get_icon_texture("action_pass")
	_pass_phase_button.expand_icon = true
	_pass_phase_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_pass_phase_button)
	_pass_phase_button.pressed.connect(func(): pass_phase_requested.emit())
	_pass_phase_button.visible = false
	_owned_content_row.add_child(_pass_phase_button)

	_owned_plants_row = HFlowContainer.new()
	_owned_plants_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_owned_plants_row.add_theme_constant_override("h_separation", 14)
	_owned_plants_row.add_theme_constant_override("v_separation", 10)
	_owned_content_row.add_child(_owned_plants_row)

	_round_summary_panel = VW.Chrome.panel_container(Vector2(0, 52), Color(0.09, 0.12, 0.17, 0.94), Color(0.45, 0.56, 0.72, 0.85))
	_round_summary_panel.name = "round_summary_panel"
	_round_summary_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(_round_summary_panel)

	var round_summary_vbox = VBoxContainer.new()
	round_summary_vbox.add_theme_constant_override("separation", 6)
	_round_summary_panel.add_child(round_summary_vbox)

	_round_summary_title_label = Label.new()
	_round_summary_title_label.name = "round_summary_title_label"
	_round_summary_title_label.text = "Round 1 Plant Purchases"
	_round_summary_title_label.add_theme_font_size_override("font_size", 14)
	_round_summary_title_label.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
	round_summary_vbox.add_child(_round_summary_title_label)

	_round_summary_row = HFlowContainer.new()
	_round_summary_row.name = "round_summary_row"
	_round_summary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round_summary_row.add_theme_constant_override("h_separation", 10)
	_round_summary_row.add_theme_constant_override("v_separation", 6)
	round_summary_vbox.add_child(_round_summary_row)

	var auction_layout = VBoxContainer.new()
	auction_layout.add_theme_constant_override("separation", 8)
	_auction_box.add_child(auction_layout)

	_auction_info_label = Label.new()
	_auction_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	auction_layout.add_child(_auction_info_label)

	_auction_bidders_row = HFlowContainer.new()
	_auction_bidders_row.name = "auction_bidders_row"
	_auction_bidders_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auction_bidders_row.add_theme_constant_override("h_separation", 10)
	_auction_bidders_row.add_theme_constant_override("v_separation", 6)
	auction_layout.add_child(_auction_bidders_row)

	var bid_controls = HFlowContainer.new()
	bid_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bid_controls.add_theme_constant_override("h_separation", 10)
	bid_controls.add_theme_constant_override("v_separation", 8)
	auction_layout.add_child(bid_controls)

	_bid_plus_five_button = VW.Chrome.styled_button("+5", 14)
	_bid_plus_five_button.custom_minimum_size = Vector2(76, 36)
	_bid_plus_five_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_bid_plus_five_button)
	_bid_plus_five_button.pressed.connect(func(): _add_ante(5))
	bid_controls.add_child(_bid_plus_five_button)

	_bid_plus_one_button = VW.Chrome.styled_button("+1", 14)
	_bid_plus_one_button.custom_minimum_size = Vector2(76, 36)
	_bid_plus_one_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_bid_plus_one_button)
	_bid_plus_one_button.pressed.connect(func(): _add_ante(1))
	bid_controls.add_child(_bid_plus_one_button)

	_bid_reset_button = VW.Chrome.styled_button("Reset", 14)
	_bid_reset_button.custom_minimum_size = Vector2(116, 36)
	_bid_reset_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_bid_reset_button)
	VW.Chrome.bind_action_hotkey_label(_bid_reset_button, "Reset", "reset_action")
	_bid_reset_button.pressed.connect(_reset_ante)
	bid_controls.add_child(_bid_reset_button)

	_bid_commit_button = VW.Chrome.styled_button("Bid", 16)
	_bid_commit_button.custom_minimum_size = Vector2(116, 36)
	_bid_commit_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_bid_commit_button)
	VW.Chrome.bind_action_hotkey_label(_bid_commit_button, "Bid", "quick_bid")
	_bid_commit_button.pressed.connect(_commit_ante_bid)
	bid_controls.add_child(_bid_commit_button)

	_pass_button = VW.Chrome.styled_button("Pass", 14)
	_pass_button.custom_minimum_size = Vector2(116, 36)
	_pass_button.icon = VW.Assets.get_icon_texture("action_pass")
	_pass_button.expand_icon = true
	_pass_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_pass_button)
	VW.Chrome.bind_action_hotkey_label(_pass_button, "Pass", "pass_action")
	_pass_button.pressed.connect(func(): auction_passed.emit())
	bid_controls.add_child(_pass_button)

	_pending_bid_label = Label.new()
	_pending_bid_label.add_theme_font_size_override("font_size", 15)
	_pending_bid_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	bid_controls.add_child(_pending_bid_label)

	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	_update_responsive_layout()

func _unhandled_input(event):
	if not is_visible_in_tree() or not _is_local_turn or event.is_echo():
		return
	if VW.Chrome.is_text_input_focused() or not VW.Chrome.is_control_in_active_scope(self):
		return
	if _auction_box != null and _auction_box.visible:
		if event.is_action_pressed("quick_bid"):
			if _pending_ante <= 0:
				_add_ante(1)
			if _bid_commit_button != null and not _bid_commit_button.disabled:
				_commit_ante_bid()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("reset_action") and _bid_reset_button != null and not _bid_reset_button.disabled:
			_reset_ante()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pass_action") and _pass_button != null and not _pass_button.disabled:
			auction_passed.emit()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pass_action") and _pass_phase_button != null and _pass_phase_button.visible and not _pass_phase_button.disabled:
		pass_phase_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("confirm_action"):
		var focus_owner = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		if focus_owner is BaseButton and not focus_owner.disabled and _actual_row != null and _actual_row.is_ancestor_of(focus_owner):
			focus_owner.pressed.emit()
			get_viewport().set_input_as_handled()

func focus_default_control():
	if not is_visible_in_tree():
		return false
	if _replacement_banner != null and _replacement_banner.visible and _owned_plants_row != null:
		for child in _owned_plants_row.get_children():
			if child.has_method("get_card_button"):
				var card_button = child.get_card_button()
				if card_button != null and is_instance_valid(card_button) and not card_button.disabled and card_button.focus_mode != Control.FOCUS_NONE and card_button.is_visible_in_tree():
					card_button.grab_focus()
					return true
	if _auction_box != null and _auction_box.visible:
		for btn in [_bid_plus_one_button, _bid_plus_five_button, _pass_button]:
			if btn != null and is_instance_valid(btn) and not btn.disabled and btn.is_visible_in_tree():
				btn.grab_focus()
				return true
	if _actual_row != null and is_instance_valid(_actual_row):
		for child in _actual_row.get_children():
			var target_button = child if child is BaseButton else child.get_meta("card_button", null)
			if target_button is BaseButton and not target_button.disabled and target_button.focus_mode != Control.FOCUS_NONE:
				target_button.grab_focus()
				return true
	if _pass_phase_button != null and is_instance_valid(_pass_phase_button) and _pass_phase_button.visible and not _pass_phase_button.disabled:
		_pass_phase_button.grab_focus()
		return true
	return false

func _resolve_market_card_size(actual_count):
	if not VW.is_portrait() and int(actual_count) <= 4:
		return Vector2(142, 186)
	var viewport_width = 1280.0
	if is_inside_tree() and get_viewport() != null:
		viewport_width = get_viewport().get_visible_rect().size.x
	if viewport_width <= 0.0:
		viewport_width = 1280.0
	var column_count = max(1, int(actual_count))
	var available_width = viewport_width * (0.88 if VW.is_portrait() else 0.44)
	var horizontal_gap = 12.0
	var slot_width = (available_width - horizontal_gap * float(column_count - 1)) / float(column_count)
	var card_width = clamp(slot_width - 8.0, 84.0, 142.0)
	var card_height = round(card_width * 186.0 / 142.0)
	return Vector2(round(card_width), card_height)

func _update_responsive_layout():
	if _markets_row == null or not is_instance_valid(_markets_row):
		return
	var is_portrait = VW.is_portrait()
	_markets_row.vertical = is_portrait
	_markets_divider.visible = _futures_visible and not is_portrait
	if _owned_content_row != null and is_instance_valid(_owned_content_row):
		_owned_content_row.vertical = is_portrait
	if _game_state != null:
		var actual_count = 0
		for market_plant in _game_state.get("actual_market", []):
			if int(market_plant) > 0:
				actual_count += 1
		var future_count = 0
		if not PlantMarket.no_future_market_enabled(_game_state):
			for market_plant in _game_state.get("futures_market", []):
				if int(market_plant) > 0:
					future_count += 1
		var target_card_size = _resolve_market_card_size(max(actual_count, future_count))
		if target_card_size != _market_card_size:
			_market_card_size = target_card_size
			set_state(_game_state)

func set_state(game_state):
	_game_state = game_state
	_deck_id = str(game_state.get("deck_id", "base_game"))
	var step = int(game_state.get("step", 1))
	var phase = int(game_state.get("phase", 1))
	var round_number = int(game_state.get("round_number", 1))
	var auction = game_state.get("auction", {})
	var auction_active = bool(auction.get("active", false))
	var pending_replacement = game_state.get("pending_plant_replacement", {})
	var replacement_active = bool(pending_replacement.get("active", false))
	var active_seat_index = GameEngine.active_seat(game_state)
	var players = game_state.get("players", [])
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_local_turn = not _read_only and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots" and (_restricted_seat_index < 0 or active_seat_index == _restricted_seat_index)
	var minimum_costs = GameEngine.market_minimum_costs(game_state)
	var provided_minimum_costs = game_state.get("market_min_costs", {})
	var active_elektro = int(active_player.get("elektro", 0)) if active_player != null else 0
	_is_local_turn = is_local_turn

	var actual_market_count = 0
	for market_plant in game_state.get("actual_market", []):
		if int(market_plant) > 0:
			actual_market_count += 1
	var future_market_entries = []
	var no_future_market = PlantMarket.no_future_market_enabled(game_state)
	if not no_future_market:
		for market_plant in game_state.get("futures_market", []):
			if int(market_plant) > 0:
				future_market_entries.append(int(market_plant))
	_futures_visible = not no_future_market and not future_market_entries.is_empty()
	if _futures_column != null and is_instance_valid(_futures_column):
		_futures_column.visible = _futures_visible
	if _markets_divider != null and is_instance_valid(_markets_divider):
		_markets_divider.visible = _futures_visible and not VW.is_portrait()
	var market_configuration = PlantMarket.get_market_configuration_for_state(game_state)
	var market_note = ""
	if step == 3:
		market_note = " (" + str(int(market_configuration.step_three)) + "-card market)"
	elif actual_market_count >= 5:
		market_note = " (5-plant actual market)"
	elif int(market_configuration.actual) != 4:
		market_note = " (" + str(int(market_configuration.actual)) + "-plant actual market)"
	elif int(market_configuration.futures) != 4:
		market_note = " (" + str(int(market_configuration.actual)) + " Current + " + str(int(market_configuration.futures)) + " Future market)"
	_step_label.text = "Step " + str(step) + market_note
	_market_card_size = _resolve_market_card_size(max(actual_market_count, future_market_entries.size()))

	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var had_focus_inside = current_focus != null and is_instance_valid(current_focus) and (self == current_focus or is_ancestor_of(current_focus))

	for child in _actual_row.get_children():
		_actual_row.remove_child(child)
		child.queue_free()
	for child in _futures_row.get_children():
		_futures_row.remove_child(child)
		child.queue_free()
	_plant_cards.clear()

	var auction_plant_number = int(auction.get("plant_number", 0)) if auction_active else 0
	var high_bidder_seat = int(auction.get("high_bidder_seat", -1)) if auction_active else -1
	var high_bidder_color = str(players[high_bidder_seat].get("color", "")) if high_bidder_seat >= 0 and high_bidder_seat < players.size() else ""
	var current_auction_bid = int(auction.get("current_bid", 0)) if auction_active else 0

	var discount_token = game_state.get("discount_token", {})
	var discount_active = typeof(discount_token) == TYPE_DICTIONARY and bool(discount_token.get("active", false))
	var discounted_plant_number = int(discount_token.get("plant_number", 0)) if discount_active else 0

	var actual_entries = []
	var has_any_surcharge = false
	for plant_number in game_state.get("actual_market", []):
		var numeric_plant = int(plant_number)
		if numeric_plant <= 0:
			continue
		var minimum_cost = int(minimum_costs.get(str(numeric_plant), numeric_plant))
		if not game_state.has("frida_state") and typeof(provided_minimum_costs) == TYPE_DICTIONARY and provided_minimum_costs.has(str(numeric_plant)):
			minimum_cost = max(minimum_cost, int(provided_minimum_costs.get(str(numeric_plant), numeric_plant)))
		if minimum_cost > numeric_plant:
			has_any_surcharge = true
		var nuclear_eligibility = { allowed = true, reason = "" }
		if active_seat_index >= 0:
			nuclear_eligibility = AuctionRules.can_player_buy_plant(game_state, active_seat_index, numeric_plant)
		actual_entries.append({
			plant_number = numeric_plant,
			minimum_cost = minimum_cost,
			is_discounted = discount_active and numeric_plant == discounted_plant_number,
			nuclear_restricted = not bool(nuclear_eligibility.get("allowed", true)),
			restriction_reason = str(nuclear_eligibility.get("reason", ""))
		})

	var frida_surcharge_color = _resolve_frida_surcharge_color(game_state)
	var reserve_header_space = has_any_surcharge or auction_active or discount_active
	for entry in actual_entries:
		var numeric_plant = int(entry.plant_number)
		var minimum_cost = int(entry.minimum_cost)
		var nuclear_restricted = bool(entry.nuclear_restricted)
		var can_nominate = phase == 2 and not auction_active and not replacement_active and is_local_turn and active_elektro >= minimum_cost and not nuclear_restricted
		var is_active_auction = auction_active and numeric_plant == auction_plant_number
		var card_slot = _make_market_card(numeric_plant, can_nominate, minimum_cost, is_active_auction, high_bidder_color, high_bidder_seat, current_auction_bid, reserve_header_space, frida_surcharge_color, bool(entry.is_discounted), nuclear_restricted, str(entry.restriction_reason))
		_plant_cards[numeric_plant] = card_slot.get_meta("card_button", card_slot)
		_actual_row.add_child(card_slot)
	for numeric_plant in future_market_entries:
		var future_eligibility = { allowed = true, reason = "" }
		if active_seat_index >= 0:
			future_eligibility = AuctionRules.can_player_buy_plant(game_state, active_seat_index, numeric_plant)
		var card_slot = _make_market_card(numeric_plant, false, numeric_plant, false, "", -1, 0, reserve_header_space, "", false, not bool(future_eligibility.get("allowed", true)), str(future_eligibility.get("reason", "")))
		_plant_cards[numeric_plant] = card_slot.get_meta("card_button", card_slot)
		_futures_row.add_child(card_slot)

	_refresh_owned_summary(game_state, active_seat_index)
	_refresh_round_summary(auction, round_number)
	if _pass_phase_button != null and is_instance_valid(_pass_phase_button):
		var can_decline_bonus = int(auction.get("bought_discounted_seat", -1)) == active_seat_index
		var can_pass_phase = phase == 2 and (round_number > 1 or can_decline_bonus) and not auction_active and not replacement_active and is_local_turn
		_pass_phase_button.visible = can_pass_phase
		_pass_phase_button.disabled = not can_pass_phase
		_pass_phase_button.focus_mode = Control.FOCUS_ALL if can_pass_phase else Control.FOCUS_NONE

	_auction_box.visible = auction_active
	if _auction_box.visible:
		var bidder_name = players[high_bidder_seat].player_name if high_bidder_seat >= 0 and high_bidder_seat < players.size() else "None"
		var active_bidder_name = active_player.player_name if active_player != null else "None"
		var passed_seats = auction.get("passed_seats", [])
		_auction_info_label.text = "Auctioning Plant #" + str(auction_plant_number) + " | High Bid: " + str(current_auction_bid) + " Elektro (" + bidder_name + ") | Waiting on: " + active_bidder_name + " | Passed: " + str(passed_seats.size())
		_refresh_auction_bidders(game_state, auction, players, high_bidder_seat, current_auction_bid)
		_pending_ante = 0
		_current_bid_base = current_auction_bid
		_active_player_elektro = active_elektro
		_is_local_turn = is_local_turn
		_refresh_bid_controls()
	_apply_plant_market_feedback(game_state)
	if had_focus_inside and is_visible_in_tree():
		if not focus_default_control():
			VW.Chrome.ensure_valid_focus(self)

func _apply_plant_market_feedback(game_state):
	var actual_plants = []
	for plant_number in game_state.get("actual_market", []):
		if int(plant_number) > 0:
			actual_plants.append(int(plant_number))
	var current_plants = actual_plants.duplicate()
	for plant_number in game_state.get("futures_market", []):
		if int(plant_number) > 0:
			current_plants.append(int(plant_number))
	var current_seq = int(game_state.get("action_seq", 0))
	if _last_feedback_seq < 0:
		_last_feedback_seq = current_seq
		_previous_market_plants = current_plants
		return
	var unseen = VisualFeedbackHelpers.collect_unseen_events(game_state, _last_feedback_seq)
	_last_feedback_seq = int(unseen.next_seq)
	for plant_number in actual_plants:
		if not _previous_market_plants.has(plant_number) and _plant_cards.has(plant_number):
			VisualFeedbackHelpers.pulse_control(_plant_cards[plant_number], Vector2(1.08, 1.08), Color(0.75, 1.0, 0.80, 1.0), 0.55)
	_previous_market_plants = current_plants
	for event_data in unseen.events:
		var action_type = str(event_data.get("action_type", ""))
		var plant_num = int(event_data.get("plant_number", 0))
		var accent = VisualFeedbackHelpers.player_color(str(event_data.get("player_color", "")))
		if action_type == "select_plant_for_auction" and _plant_cards.has(plant_num):
			var target_card = _plant_cards[plant_num]
			VisualFeedbackHelpers.pulse_control(target_card, Vector2(1.10, 1.10), accent.lightened(0.35), 0.6)
		elif action_type == "place_bid":
			VisualFeedbackHelpers.pulse_control(_auction_info_label, Vector2(1.04, 1.04), accent.lightened(0.35), 0.45)
			VisualFeedbackHelpers.pulse_control(_auction_box, Vector2(1.01, 1.01), Color(1.15, 1.08, 0.85, 1.0), 0.4)
		elif action_type == "auction_won" or action_type == "frida_claim":
			VisualFeedbackHelpers.pulse_control(_markets_row, Vector2(1.015, 1.015), accent.lightened(0.4), 0.45)

func _add_ante(delta):
	if not _is_local_turn:
		return
	if _current_bid_base + _pending_ante + delta > _active_player_elektro:
		return
	_pending_ante += delta
	_refresh_bid_controls()

func _reset_ante():
	_pending_ante = 0
	_refresh_bid_controls()

func _commit_ante_bid():
	if not _is_local_turn or _pending_ante <= 0:
		return
	if _current_bid_base + _pending_ante > _active_player_elektro:
		return
	bid_placed.emit(_pending_ante)

func _refresh_bid_controls():
	var new_price = _current_bid_base + _pending_ante
	_pending_bid_label.text = "Ante: +" + str(_pending_ante) + " | New Price: " + str(new_price) + " Elektro"
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	_bid_plus_five_button.disabled = not _is_local_turn or _active_player_elektro < new_price + 5
	_bid_plus_one_button.disabled = not _is_local_turn or _active_player_elektro < new_price + 1
	_bid_reset_button.disabled = not _is_local_turn or _pending_ante <= 0
	_bid_commit_button.disabled = not _is_local_turn or _pending_ante <= 0 or _active_player_elektro < new_price
	_pass_button.disabled = not _is_local_turn
	var bid_buttons = [_bid_plus_five_button, _bid_plus_one_button, _bid_reset_button, _bid_commit_button, _pass_button]
	for btn in bid_buttons:
		if btn != null and is_instance_valid(btn):
			btn.focus_mode = Control.FOCUS_NONE if btn.disabled else Control.FOCUS_ALL
	if current_focus != null and is_instance_valid(current_focus) and current_focus in bid_buttons and current_focus.disabled:
		VW.Chrome.focus_first_valid([_bid_commit_button, _bid_plus_one_button, _bid_plus_five_button, _bid_reset_button, _pass_button])

func _refresh_owned_summary(game_state, active_seat_index):
	if _owned_summary_panel == null or not is_instance_valid(_owned_summary_panel):
		return
	var players = game_state.get("players", [])
	var target_seat = _restricted_seat_index if _restricted_seat_index >= 0 and _restricted_seat_index < players.size() else active_seat_index
	if target_seat < 0 or target_seat >= players.size():
		_owned_summary_panel.visible = false
		if _replacement_banner != null:
			_replacement_banner.visible = false
		return
	_owned_summary_panel.visible = true
	var player = players[target_seat]
	var stored = player.get("stored_resources", {})
	var fuel_parts = []
	for fuel_key in ["coal", "oil", "garbage", "uranium"]:
		var qty = int(stored.get(fuel_key, 0))
		if qty > 0:
			fuel_parts.append(fuel_key.capitalize() + ": " + str(qty))
	var fuel_text = ", ".join(fuel_parts) if not fuel_parts.is_empty() else "None"
	_owned_summary_label.text = str(player.get("player_name", "Player")) + " | Fuel: " + fuel_text + " | Owned Plants:"

	var pending_replacement = game_state.get("pending_plant_replacement", {})
	var is_replacing_here = bool(pending_replacement.get("active", false)) and int(pending_replacement.get("seat_index", -1)) == target_seat and _is_local_turn and not _read_only
	if _replacement_banner != null:
		_replacement_banner.visible = is_replacing_here
		for child in _replacement_preview_box.get_children():
			child.queue_free()
		if is_replacing_here:
			var new_plant_number = int(pending_replacement.get("new_plant_number", 0))
			_replacement_label.text = "Plant limit reached! Pick an owned plant to replace with Plant #" + str(new_plant_number)
			var won_plant = GameEngine.get_plant(_game_state, new_plant_number)
			if won_plant != null:
				_replacement_preview_box.add_child(VW.Assets.build_plant_card(won_plant, _deck_id, Vector2(72, 94), ResourceLabels.for_state(_game_state)))

	for child in _owned_plants_row.get_children():
		child.queue_free()
	var owned = player.get("plants", [])
	if owned.is_empty():
		var none_label = Label.new()
		none_label.text = "None"
		none_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		_owned_plants_row.add_child(none_label)
		return
	ResourceMarket.ensure_plant_resources(player, _deck_id, _game_state)
	var plant_resources = player.get("plant_resources", {})
	var first_replace_button = null
	for plant_number in owned:
		var numeric_plant = int(plant_number)
		var plant = GameEngine.get_plant(_game_state, numeric_plant)
		if plant != null:
			var owned_card = OwnedPlantCard.new()
			var card_options = {
				card_size = Vector2(124, 162),
				stored_tokens = plant_resources.get(str(numeric_plant), []),
				game_state = _game_state
			}
			if is_replacing_here:
				card_options["card_interactive"] = true
				card_options["card_highlighted"] = true
				card_options["footer_text"] = "Replace #" + str(numeric_plant)
				card_options["footer_color"] = Color(0.98, 0.86, 0.34)
				owned_card.card_activated.connect(func(selected_number):
					plant_replacement_selected.emit(selected_number)
				)
			owned_card.setup(plant, _deck_id, card_options)
			_owned_plants_row.add_child(owned_card)
			if is_replacing_here and first_replace_button == null:
				first_replace_button = owned_card.get_card_button()
		else:
			var fallback_label = Label.new()
			fallback_label.text = "#" + str(plant_number)
			_owned_plants_row.add_child(fallback_label)
	if is_replacing_here and first_replace_button != null and is_instance_valid(first_replace_button) and is_visible_in_tree():
		first_replace_button.call_deferred("grab_focus")

func _seat_in_list(seat_list, target_seat):
	var normalized_target = int(target_seat)
	for entry in seat_list:
		if int(entry) == normalized_target:
			return true
	return false

func _refresh_auction_bidders(game_state, auction, players, high_bidder_seat, current_bid):
	if _auction_bidders_row == null or not is_instance_valid(_auction_bidders_row):
		return
	for child in _auction_bidders_row.get_children():
		_auction_bidders_row.remove_child(child)
		child.queue_free()

	var turn_order = game_state.get("turn_order", [])
	var passed_seats = auction.get("passed_seats", [])
	var bought_this_round = auction.get("bought_this_round", [])
	var round_passed_seats = auction.get("round_passed_seats", [])
	var raw_player_bids = auction.get("player_bids", {})
	var bids_by_seat = {}
	if typeof(raw_player_bids) == TYPE_DICTIONARY:
		for seat_key in raw_player_bids.keys():
			bids_by_seat[str(seat_key)] = int(raw_player_bids[seat_key])
	if high_bidder_seat >= 0 and current_bid > 0 and not bids_by_seat.has(str(high_bidder_seat)):
		bids_by_seat[str(high_bidder_seat)] = current_bid

	var currency_texture = VW.Assets.get_ui_texture("elektro_badge") if VW.Assets != null else null
	for seat_entry in turn_order:
		var seat_index = int(seat_entry)
		if seat_index < 0 or seat_index >= players.size():
			continue
		var seat_key = str(seat_index)
		var has_bid = bids_by_seat.has(seat_key)
		var is_high_bidder = seat_index == high_bidder_seat
		if not has_bid and not is_high_bidder and (_seat_in_list(bought_this_round, seat_index) or _seat_in_list(round_passed_seats, seat_index)):
			continue
		var player = players[seat_index]
		var player_color_key = str(player.get("color", ""))
		var player_color = VW.Assets.get_player_color(player_color_key)
		var has_passed = _seat_in_list(passed_seats, seat_index)
		var bid_amount = int(bids_by_seat.get(seat_key, 0))

		var marker_panel = PanelContainer.new()
		marker_panel.name = "bidder_marker_" + seat_key
		marker_panel.set_meta("seat_index", seat_index)
		marker_panel.set_meta("player_color", player_color_key)
		marker_panel.set_meta("bid_amount", bid_amount)
		marker_panel.set_meta("has_bid", has_bid)
		marker_panel.set_meta("is_high_bidder", is_high_bidder)
		marker_panel.set_meta("has_passed", has_passed)
		var marker_border = player_color if is_high_bidder else Color(0.32, 0.38, 0.48, 0.85)
		var marker_bg = Color(0.14, 0.17, 0.24, 0.98) if is_high_bidder else Color(0.10, 0.13, 0.19, 0.92)
		marker_panel.add_theme_stylebox_override("panel", VW.Chrome.make_plant_card_style(marker_bg, marker_border, 2 if is_high_bidder else 1, 6, 8))
		if has_passed:
			marker_panel.modulate = Color(1.0, 1.0, 1.0, 0.56)

		var marker_column = VBoxContainer.new()
		marker_column.alignment = BoxContainer.ALIGNMENT_CENTER
		marker_column.add_theme_constant_override("separation", 3)
		marker_panel.add_child(marker_column)

		var color_row = HBoxContainer.new()
		color_row.name = "bidder_color_row"
		color_row.alignment = BoxContainer.ALIGNMENT_CENTER
		color_row.add_theme_constant_override("separation", 5)
		marker_column.add_child(color_row)

		var house_texture = VW.Assets.get_house_texture(player_color_key)
		if house_texture != null:
			var house_icon = TextureRect.new()
			house_icon.name = "bidder_house_icon"
			house_icon.texture = house_texture
			house_icon.custom_minimum_size = Vector2(20, 20)
			house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			color_row.add_child(house_icon)

		var name_label = Label.new()
		name_label.name = "bidder_name_label"
		name_label.text = str(player.get("player_name", "Player " + str(seat_index + 1)))
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.add_theme_color_override("font_color", player_color.lightened(0.35))
		color_row.add_child(name_label)

		var money_row = HBoxContainer.new()
		money_row.name = "bidder_money_row"
		money_row.alignment = BoxContainer.ALIGNMENT_CENTER
		money_row.add_theme_constant_override("separation", 4)
		marker_column.add_child(money_row)

		if currency_texture != null:
			var currency_icon = TextureRect.new()
			currency_icon.name = "bid_currency_icon"
			currency_icon.texture = currency_texture
			currency_icon.custom_minimum_size = Vector2(16, 16)
			currency_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			currency_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			currency_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			money_row.add_child(currency_icon)

		var bid_value_label = Label.new()
		bid_value_label.name = "bid_value_label"
		bid_value_label.add_theme_font_size_override("font_size", 13)
		if has_bid:
			bid_value_label.text = str(bid_amount) + "E" + (" (Pass)" if has_passed else "")
		elif has_passed:
			bid_value_label.text = "Pass"
		else:
			bid_value_label.text = "--E"
		var bid_text_color = Color(0.98, 0.84, 0.32, 1.0) if is_high_bidder else (Color(0.68, 0.72, 0.78, 1.0) if (has_passed or not has_bid) else Color(0.94, 0.92, 0.86, 1.0))
		bid_value_label.add_theme_color_override("font_color", bid_text_color)
		money_row.add_child(bid_value_label)

		_auction_bidders_row.add_child(marker_panel)

func _refresh_round_summary(auction, round_number):
	if _round_summary_panel == null or not is_instance_valid(_round_summary_panel):
		return
	if _round_summary_title_label != null and is_instance_valid(_round_summary_title_label):
		_round_summary_title_label.text = "Round " + str(round_number) + " Plant Purchases"
	for child in _round_summary_row.get_children():
		_round_summary_row.remove_child(child)
		child.queue_free()

	var round_purchases = auction.get("round_purchases", [])
	if round_purchases.is_empty():
		var empty_label = Label.new()
		empty_label.name = "round_summary_empty_label"
		empty_label.text = "No plants won yet this round"
		empty_label.add_theme_font_size_override("font_size", 13)
		empty_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		_round_summary_row.add_child(empty_label)
		return

	var currency_texture = VW.Assets.get_ui_texture("elektro_badge") if VW.Assets != null else null
	for entry in round_purchases:
		var seat_index = int(entry.get("seat_index", -1))
		var player_name = str(entry.get("player_name", "Player"))
		var player_color_key = str(entry.get("player_color", ""))
		var plant_number = int(entry.get("plant_number", 0))
		var cost = int(entry.get("cost", 0))
		var is_frida = bool(entry.get("is_frida", false))
		var accent_color = VW.Assets.get_player_color(player_color_key)

		var pill_panel = PanelContainer.new()
		pill_panel.name = "round_purchase_" + str(plant_number)
		pill_panel.set_meta("seat_index", seat_index)
		pill_panel.set_meta("player_name", player_name)
		pill_panel.set_meta("player_color", player_color_key)
		pill_panel.set_meta("plant_number", plant_number)
		pill_panel.set_meta("cost", cost)
		pill_panel.add_theme_stylebox_override("panel", VW.Chrome.make_plant_card_style(Color(0.11, 0.14, 0.20, 0.96), accent_color, 2, 6, 8))

		var pill_row = HBoxContainer.new()
		pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pill_row.add_theme_constant_override("separation", 6)
		pill_panel.add_child(pill_row)

		var house_texture = VW.Assets.get_house_texture(player_color_key)
		if house_texture != null:
			var house_icon = TextureRect.new()
			house_icon.name = "round_purchase_house_icon"
			house_icon.texture = house_texture
			house_icon.custom_minimum_size = Vector2(18, 18)
			house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pill_row.add_child(house_icon)

		var summary_label = Label.new()
		summary_label.name = "round_purchase_label"
		summary_label.text = (player_name + " won #" + str(plant_number) + " (Frida)") if is_frida else (player_name + " won #" + str(plant_number) + " for " + str(cost) + "E")
		summary_label.add_theme_font_size_override("font_size", 13)
		summary_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
		pill_row.add_child(summary_label)

		if not is_frida and currency_texture != null:
			var currency_icon = TextureRect.new()
			currency_icon.name = "round_purchase_currency_icon"
			currency_icon.texture = currency_texture
			currency_icon.custom_minimum_size = Vector2(15, 15)
			currency_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			currency_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			currency_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pill_row.add_child(currency_icon)

		_round_summary_row.add_child(pill_panel)

func _build_active_auction_badge(high_bidder_color, high_bidder_seat, current_bid, badge_width):
	var player_color = VW.Assets.get_player_color(high_bidder_color) if high_bidder_color != "" else Color(0.98, 0.82, 0.28, 1.0)
	var badge_panel = PanelContainer.new()
	badge_panel.name = "active_auction_house_overlay"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(badge_width, 28)
	badge_panel.set_meta("player_color", high_bidder_color)
	badge_panel.set_meta("high_bidder_seat", high_bidder_seat)
	badge_panel.set_meta("current_bid", current_bid)
	var badge_style = VW.Chrome.make_plant_card_style(Color(0.05, 0.07, 0.11, 0.96), player_color, 2, 2, 6)
	badge_style.content_margin_left = 6
	badge_style.content_margin_right = 6
	badge_panel.add_theme_stylebox_override("panel", badge_style)

	var badge_row = HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_theme_constant_override("separation", 6)
	badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_child(badge_row)

	var house_texture = VW.Assets.get_house_texture(high_bidder_color)
	if house_texture != null:
		var house_icon = TextureRect.new()
		house_icon.name = "active_auction_house_icon"
		house_icon.texture = house_texture
		house_icon.custom_minimum_size = Vector2(20, 20)
		house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		house_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		house_icon.set_meta("player_color", high_bidder_color)
		badge_row.add_child(house_icon)

	var bid_label = Label.new()
	bid_label.name = "active_auction_bid_label"
	bid_label.text = str(current_bid)
	bid_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bid_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bid_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bid_label.add_theme_font_size_override("font_size", 14)
	bid_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
	bid_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	bid_label.add_theme_constant_override("outline_size", 2)
	badge_row.add_child(bid_label)

	var currency_texture = VW.Assets.get_ui_texture("elektro_badge") if VW.Assets != null else null
	if currency_texture != null:
		var currency_icon = TextureRect.new()
		currency_icon.name = "active_auction_currency_icon"
		currency_icon.texture = currency_texture
		currency_icon.custom_minimum_size = Vector2(16, 16)
		currency_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		currency_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		currency_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		currency_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_child(currency_icon)

	return badge_panel

func _resolve_frida_surcharge_color(game_state):
	var players = game_state.get("players", [])
	var auction = game_state.get("auction", {})
	var bought_this_round = auction.get("bought_this_round", [])
	var round_passed_seats = auction.get("round_passed_seats", [])
	var phase_cards = game_state.get("frida_state", {}).get("phase_cards", [])
	var best_ante = 0
	var best_color = ""
	var fallback_color = ""
	for player in players:
		if str(player.get("control_mode", "")) != "automa_frida":
			continue
		var seat_number = int(player.get("seat_index", -1))
		var already_done = false
		for bought_seat in bought_this_round:
			if int(bought_seat) == seat_number:
				already_done = true
				break
		if already_done:
			continue
		var already_passed = false
		for passed_seat in round_passed_seats:
			if int(passed_seat) == seat_number:
				already_passed = true
				break
		if already_passed:
			continue
		var player_color_name = str(player.get("color", ""))
		if fallback_color == "" and player_color_name != "":
			fallback_color = player_color_name
		if not phase_cards.is_empty():
			var card = phase_cards[0]
			var side = int(player.get("frida_side", 0))
			var choice = int(card.get("market1" if side == 0 else "market2", -1))
			if choice <= 0:
				continue
			var ante = int(card.get("ante1" if side == 0 else "ante2", 0))
			if ante > best_ante:
				best_ante = ante
				best_color = player_color_name
	return best_color if best_color != "" else fallback_color

func _build_adjusted_cost_badge(plant_number, minimum_cost, badge_width, frida_color = ""):
	var surcharge_amount = int(minimum_cost) - int(plant_number)
	if surcharge_amount <= 0:
		return null
	var border_color = VW.Assets.get_player_color(frida_color) if frida_color != "" else Color(0.98, 0.78, 0.24, 1.0)
	var badge_panel = PanelContainer.new()
	badge_panel.name = "frida_cost_badge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(badge_width, 28)
	badge_panel.set_meta("player_color", frida_color)
	var badge_style = VW.Chrome.make_plant_card_style(Color(0.05, 0.07, 0.11, 0.96), border_color, 2, 2, 6)
	badge_style.content_margin_left = 6
	badge_style.content_margin_right = 6
	badge_panel.add_theme_stylebox_override("panel", badge_style)

	var badge_row = HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_theme_constant_override("separation", 5)
	badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_child(badge_row)

	var house_texture = VW.Assets.get_house_texture(frida_color) if frida_color != "" else null
	if house_texture != null:
		var house_icon = TextureRect.new()
		house_icon.name = "frida_cost_house_icon"
		house_icon.texture = house_texture
		house_icon.custom_minimum_size = Vector2(20, 20)
		house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		house_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		house_icon.set_meta("player_color", frida_color)
		badge_row.add_child(house_icon)

	var cost_label = Label.new()
	cost_label.name = "frida_cost_label"
	cost_label.text = str(minimum_cost)
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_label.add_theme_font_size_override("font_size", 13)
	cost_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
	cost_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	cost_label.add_theme_constant_override("outline_size", 2)
	badge_row.add_child(cost_label)

	var currency_texture = VW.Assets.get_ui_texture("elektro_badge") if VW.Assets != null else null
	if currency_texture != null:
		var currency_icon = TextureRect.new()
		currency_icon.name = "frida_cost_currency_icon"
		currency_icon.texture = currency_texture
		currency_icon.custom_minimum_size = Vector2(15, 15)
		currency_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		currency_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		currency_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		currency_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_child(currency_icon)

	var surcharge_label = Label.new()
	surcharge_label.name = "frida_surcharge_label"
	surcharge_label.text = "(+" + str(surcharge_amount) + ")"
	surcharge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	surcharge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	surcharge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surcharge_label.add_theme_font_size_override("font_size", 12)
	surcharge_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
	surcharge_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	surcharge_label.add_theme_constant_override("outline_size", 2)
	badge_row.add_child(surcharge_label)
	return badge_panel

func _build_discount_badge(badge_width):
	var badge_panel = PanelContainer.new()
	badge_panel.name = "discount_token_badge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(badge_width, 28)
	var badge_style = VW.Chrome.make_plant_card_style(Color(0.05, 0.07, 0.11, 0.96), Color(0.98, 0.78, 0.24, 1.0), 2, 2, 6)
	badge_style.content_margin_left = 6
	badge_style.content_margin_right = 6
	badge_panel.add_theme_stylebox_override("panel", badge_style)
	var badge_label = Label.new()
	badge_label.name = "discount_token_label"
	badge_label.text = "1E DISCOUNT"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", 13)
	badge_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
	badge_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	badge_label.add_theme_constant_override("outline_size", 2)
	badge_panel.add_child(badge_label)
	return badge_panel

func _build_nuclear_ban_badge(badge_width):
	var badge_panel = PanelContainer.new()
	badge_panel.name = "nuclear_ban_badge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(badge_width, 28)
	var badge_style = VW.Chrome.make_plant_card_style(Color(0.20, 0.06, 0.07, 0.96), Color(0.94, 0.34, 0.34, 1.0), 2, 2, 6)
	badge_style.content_margin_left = 6
	badge_style.content_margin_right = 6
	badge_panel.add_theme_stylebox_override("panel", badge_style)
	var badge_label = Label.new()
	badge_label.name = "nuclear_ban_label"
	badge_label.text = "NUCLEAR BAN"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", 12)
	badge_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.78, 1.0))
	badge_panel.add_child(badge_label)
	return badge_panel

func _make_market_card(plant_number, clickable, minimum_cost = -1, is_active_auction = false, high_bidder_color = "", high_bidder_seat = -1, current_bid = 0, reserve_header_space = false, frida_surcharge_color = "", is_discounted = false, nuclear_restricted = false, restriction_reason = ""):
	if nuclear_restricted:
		clickable = false
	var resolved_minimum_cost = int(plant_number) if int(minimum_cost) < 0 else int(minimum_cost)
	var surcharge_amount = max(0, resolved_minimum_cost - int(plant_number))
	var plant = GameEngine.get_plant(_game_state, plant_number)
	var card_size = _market_card_size
	var button_size = card_size + Vector2(8, 8)
	var active_border_color = VW.Assets.get_player_color(high_bidder_color) if high_bidder_color != "" else Color(0.98, 0.82, 0.28, 1.0)
	var normal_border = active_border_color if is_active_auction else (Color(0.38, 0.48, 0.62, 0.92) if clickable else Color(0.24, 0.28, 0.36, 0.78))
	var normal_style = VW.Chrome.make_plant_card_style(Color(0.10, 0.12, 0.17, 0.94), normal_border, 3 if is_active_auction else 2, 4)
	var hover_style = VW.Chrome.make_plant_card_style(Color(0.14, 0.18, 0.25, 0.98), Color(0.95, 0.78, 0.28, 1.0), 3, 4)
	var disabled_style = VW.Chrome.make_plant_card_style(
		Color(0.10, 0.12, 0.17, 0.96) if is_active_auction else Color(0.08, 0.10, 0.14, 0.80),
		active_border_color if is_active_auction else Color(0.22, 0.25, 0.32, 0.68),
		3 if is_active_auction else 2,
		4
	)

	var card_button = Button.new()
	card_button.name = "market_card_" + str(plant_number)
	card_button.custom_minimum_size = button_size
	card_button.disabled = not clickable
	card_button.modulate = Color(1, 1, 1, 1.0 if (clickable or is_active_auction) else 0.74)
	card_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	card_button.add_theme_stylebox_override("normal", normal_style)
	card_button.add_theme_stylebox_override("hover", hover_style)
	card_button.add_theme_stylebox_override("pressed", hover_style)
	card_button.add_theme_stylebox_override("disabled", disabled_style)
	card_button.set_meta("minimum_cost", resolved_minimum_cost)
	card_button.set_meta("is_active_auction", is_active_auction)
	card_button.set_meta("nuclear_restricted", bool(nuclear_restricted))
	card_button.set_meta("nuclear_ban_reason", str(restriction_reason))

	if plant != null:
		var card_visual = VW.Assets.build_plant_card(plant, _deck_id, card_size, ResourceLabels.for_state(_game_state))
		card_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var center_holder = CenterContainer.new()
		center_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_holder.add_child(card_visual)
		card_button.add_child(center_holder)
	else:
		card_button.text = "#" + str(plant_number)

	if nuclear_restricted:
		card_button.tooltip_text = "Plant #" + str(plant_number) + " | NUCLEAR BAN: " + str(restriction_reason)
	elif is_discounted:
		card_button.tooltip_text = "Plant #" + str(plant_number) + " | Min Cost: " + str(resolved_minimum_cost) + " Elektro (1E DISCOUNT)"
	elif surcharge_amount > 0:
		card_button.tooltip_text = "Plant #" + str(plant_number) + " | Min Cost: " + str(resolved_minimum_cost) + " Elektro (+" + str(surcharge_amount) + " Frida)"

	VW.Chrome.attach_focus_ring(card_button)
	card_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
	VW.Chrome.pass_drag_to_scroll(card_button)
	if clickable:
		card_button.pressed.connect(func(): plant_nominated.emit(plant_number))

	var card_slot = VBoxContainer.new()
	card_slot.name = "market_card_slot_" + str(plant_number)
	card_slot.alignment = BoxContainer.ALIGNMENT_END
	card_slot.add_theme_constant_override("separation", 4)
	card_slot.set_meta("card_button", card_button)
	if is_active_auction:
		card_slot.add_child(_build_active_auction_badge(high_bidder_color, high_bidder_seat, current_bid, button_size.x))
		if nuclear_restricted:
			card_slot.add_child(_build_nuclear_ban_badge(button_size.x))
		elif is_discounted:
			card_slot.add_child(_build_discount_badge(button_size.x))
	elif nuclear_restricted:
		card_slot.add_child(_build_nuclear_ban_badge(button_size.x))
	elif is_discounted:
		card_slot.add_child(_build_discount_badge(button_size.x))
	elif surcharge_amount > 0:
		var badge_panel = _build_adjusted_cost_badge(plant_number, resolved_minimum_cost, button_size.x, frida_surcharge_color)
		if badge_panel != null:
			card_slot.add_child(badge_panel)
	elif reserve_header_space:
		var badge_spacer = Control.new()
		badge_spacer.name = "frida_cost_spacer"
		badge_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_spacer.custom_minimum_size = Vector2(button_size.x, 28)
		card_slot.add_child(badge_spacer)
	card_slot.add_child(card_button)
	return card_slot
