extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

signal plant_nominated(plant_number)
signal bid_placed(amount)
signal auction_passed()

var _actual_row = null
var _futures_row = null
var _markets_row = null
var _markets_divider = null
var _payments_grid = null
var _step_label = null
var _auction_box = null
var _auction_info_label = null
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
var _owned_plants_row = null
var _last_feedback_seq = -1
var _previous_market_plants = []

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

	var futures_col = VBoxContainer.new()
	futures_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	futures_col.add_theme_constant_override("separation", 8)
	_markets_row.add_child(futures_col)

	var futures_label = Label.new()
	futures_label.text = "Futures Market"
	futures_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	futures_col.add_child(futures_label)

	_futures_row = HFlowContainer.new()
	_futures_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_futures_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_futures_row.add_theme_constant_override("h_separation", 12)
	_futures_row.add_theme_constant_override("v_separation", 12)
	futures_col.add_child(_futures_row)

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

	_owned_plants_row = HFlowContainer.new()
	_owned_plants_row.add_theme_constant_override("h_separation", 8)
	_owned_plants_row.add_theme_constant_override("v_separation", 6)
	owned_vbox.add_child(_owned_plants_row)

	var auction_layout = VBoxContainer.new()
	auction_layout.add_theme_constant_override("separation", 8)
	_auction_box.add_child(auction_layout)

	_auction_info_label = Label.new()
	_auction_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	auction_layout.add_child(_auction_info_label)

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
	_bid_reset_button.custom_minimum_size = Vector2(88, 36)
	_bid_reset_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_bid_reset_button)
	_bid_reset_button.pressed.connect(_reset_ante)
	bid_controls.add_child(_bid_reset_button)

	_pass_button = VW.Chrome.styled_button("Pass", 14)
	_pass_button.custom_minimum_size = Vector2(96, 36)
	_pass_button.icon = VW.Assets.get_icon_texture("action_pass")
	_pass_button.expand_icon = true
	_pass_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_pass_button)
	_pass_button.pressed.connect(func(): auction_passed.emit())
	bid_controls.add_child(_pass_button)

	_bid_commit_button = VW.Chrome.styled_button("Bid", 16)
	_bid_commit_button.custom_minimum_size = Vector2(104, 36)
	_bid_commit_button.focus_mode = Control.FOCUS_ALL
	VW.Chrome.attach_focus_ring(_bid_commit_button)
	_bid_commit_button.pressed.connect(_commit_ante_bid)
	bid_controls.add_child(_bid_commit_button)

	_pending_bid_label = Label.new()
	_pending_bid_label.add_theme_font_size_override("font_size", 15)
	_pending_bid_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	bid_controls.add_child(_pending_bid_label)

	layout.add_child(_build_payments_card())
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)

func _unhandled_input(event):
	if not is_visible_in_tree() or not _is_local_turn:
		return
	if _auction_box != null and _auction_box.visible:
		if event.is_action_pressed("quick_bid"):
			if _pending_ante <= 0:
				_add_ante(1)
			_commit_ante_bid()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pass_action") and not event.is_action_pressed("ui_cancel"):
			auction_passed.emit()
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
	if _auction_box != null and _auction_box.visible:
		for btn in [_bid_plus_one_button, _bid_plus_five_button, _pass_button]:
			if btn != null and is_instance_valid(btn) and not btn.disabled and btn.is_visible_in_tree():
				btn.grab_focus()
				return true
	if _actual_row != null and is_instance_valid(_actual_row):
		for child in _actual_row.get_children():
			if child is BaseButton and not child.disabled and child.focus_mode != Control.FOCUS_NONE:
				child.grab_focus()
				return true
	return false

func _update_responsive_layout():
	if _markets_row == null or not is_instance_valid(_markets_row):
		return
	var viewport_width = VW.get_viewport_size().x
	var is_portrait = VW.is_portrait()
	_markets_row.vertical = is_portrait
	_markets_divider.visible = not is_portrait
	if _payments_grid != null and is_instance_valid(_payments_grid):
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

	var bg_texture = VW.Assets.get_ui_texture("payment_cell_bg")
	var house_texture = VW.Assets.get_token_texture("house_token")
	var badge_texture = VW.Assets.get_ui_texture("elektro_badge")
	var payouts = GameEngine.BUREAUCRACY_PAYOUTS
	for city_count in range(payouts.size()):
		var cell = Control.new()
		cell.custom_minimum_size = Vector2(148, 44)
		if bg_texture != null:
			var bg = TextureRect.new()
			bg.texture = bg_texture
			bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.stretch_mode = TextureRect.STRETCH_SCALE
			cell.add_child(bg)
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

func set_state(game_state):
	_game_state = game_state
	_deck_id = str(game_state.get("deck_id", "base_game"))
	var step = int(game_state.get("step", 1))
	var phase = int(game_state.get("phase", 1))
	var auction = game_state.get("auction", {})
	var auction_active = bool(auction.get("active", false))
	var active_seat_index = GameEngine.active_seat(game_state)
	var players = game_state.get("players", [])
	var active_player = players[active_seat_index] if active_seat_index >= 0 and active_seat_index < players.size() else null
	var active_mode = str(active_player.get("control_mode", "local")) if active_player != null else ""
	var is_local_turn = not _read_only and active_player != null and active_mode != "automa_frida" and active_mode != "automa_robots" and (_restricted_seat_index < 0 or active_seat_index == _restricted_seat_index)
	var surcharge = int(game_state.get("frida_surcharge", GameEngine._frida_surcharge_for_human(game_state))) if phase == 2 and not auction_active else 0
	var active_elektro = int(active_player.get("elektro", 0)) if active_player != null else 0
	_is_local_turn = is_local_turn

	_step_label.text = "Step " + str(step) + (" (6-card market)" if step == 3 else "")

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

	var focusable_cards = []
	for plant_number in game_state.get("actual_market", []):
		var num = int(plant_number)
		var can_nominate = phase == 2 and not auction_active and is_local_turn and active_elektro >= num + surcharge
		var card_node = _make_market_card(num, can_nominate)
		_plant_cards[num] = card_node
		_actual_row.add_child(card_node)
		if can_nominate:
			focusable_cards.append(card_node)
	for idx in range(focusable_cards.size()):
		var card = focusable_cards[idx]
		if idx > 0:
			card.focus_neighbor_left = card.get_path_to(focusable_cards[idx - 1])
		if idx + 1 < focusable_cards.size():
			card.focus_neighbor_right = card.get_path_to(focusable_cards[idx + 1])
	for plant_number in game_state.get("futures_market", []):
		var num = int(plant_number)
		var card_node = _make_market_card(num, false)
		_plant_cards[num] = card_node
		_futures_row.add_child(card_node)

	_refresh_owned_summary(game_state, active_seat_index)

	_auction_box.visible = auction_active
	if _auction_box.visible:
		var high_bidder_seat = int(auction.get("high_bidder_seat", -1))
		var current_bid = int(auction.get("current_bid", 0))
		var bidder_name = players[high_bidder_seat].player_name if high_bidder_seat >= 0 and high_bidder_seat < players.size() else "None"
		var active_bidder_name = active_player.player_name if active_player != null else "None"
		var passed_seats = auction.get("passed_seats", [])
		_auction_info_label.text = "Auctioning Plant #" + str(auction.get("plant_number", 0)) + " | High Bid: " + str(current_bid) + " Elektro (" + bidder_name + ") | Waiting on: " + active_bidder_name + " | Passed: " + str(passed_seats.size())
		_pending_ante = 0
		_current_bid_base = current_bid
		_active_player_elektro = active_elektro
		_is_local_turn = is_local_turn
		_refresh_bid_controls()
	_apply_plant_market_feedback(game_state)
	if had_focus_inside and is_visible_in_tree():
		if not focus_default_control():
			VW.Chrome.ensure_valid_focus(self)

func _apply_plant_market_feedback(game_state):
	var current_plants = []
	for num in game_state.get("actual_market", []):
		current_plants.append(int(num))
	for num in game_state.get("futures_market", []):
		current_plants.append(int(num))
	var current_seq = int(game_state.get("action_seq", 0))
	if _last_feedback_seq < 0:
		_last_feedback_seq = current_seq
		_previous_market_plants = current_plants
		return
	var unseen = VisualFeedbackHelpers.collect_unseen_events(game_state, _last_feedback_seq)
	_last_feedback_seq = int(unseen.next_seq)
	for num in current_plants:
		if not _previous_market_plants.has(num) and _plant_cards.has(num):
			VisualFeedbackHelpers.pulse_control(_plant_cards[num], Vector2(1.08, 1.08), Color(0.75, 1.0, 0.80, 1.0), 0.55)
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
	for child in _owned_plants_row.get_children():
		child.queue_free()
	var owned = player.get("plants", [])
	if owned.is_empty():
		var none_label = Label.new()
		none_label.text = "None"
		none_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		_owned_plants_row.add_child(none_label)
		return
	for plant_number in owned:
		var plant = VW.Database.get_plant(_deck_id, int(plant_number))
		var badge_panel = VW.Chrome.panel_container(Vector2(0, 34), Color(0.16, 0.20, 0.28, 0.96), Color(0.65, 0.72, 0.85, 0.85))
		var badge_label = Label.new()
		if plant != null:
			var fuel_desc = "Eco" if plant.is_ecological else (str(plant.fuel_cost) + " " + ("Coal/Oil" if plant.is_hybrid else str(plant.fuel_type).capitalize()))
			badge_label.text = "#" + str(plant.number) + " (" + fuel_desc + " -> " + str(plant.cities_powered) + ")"
		else:
			badge_label.text = "#" + str(plant_number)
		badge_label.add_theme_font_size_override("font_size", 13)
		badge_panel.add_child(badge_label)
		_owned_plants_row.add_child(badge_panel)

func _make_market_card(plant_number, clickable):
	var plant = VW.Database.get_plant(_deck_id, plant_number)
	var card_texture = VW.Assets.get_plant_card_texture(_deck_id, plant)
	if card_texture != null:
		var texture_button = TextureButton.new()
		texture_button.texture_normal = card_texture
		texture_button.ignore_texture_size = true
		texture_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		texture_button.custom_minimum_size = Vector2(142, 186)
		texture_button.disabled = not clickable
		texture_button.modulate = Color(1, 1, 1, 1.0 if clickable else 0.72)
		texture_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
		VW.Chrome.attach_focus_ring(texture_button)
		texture_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
		VW.Chrome.pass_drag_to_scroll(texture_button)
		if clickable:
			texture_button.pressed.connect(func(): plant_nominated.emit(plant_number))
		return texture_button

	var button = VW.Chrome.styled_button("#" + str(plant_number), 14)
	button.custom_minimum_size = Vector2(118, 76)
	if plant != null:
		button.text = "#" + str(plant.number) + "\n" + str(plant.fuel_cost) + " " + plant.fuel_type + "\n->" + str(plant.cities_powered) + " cities"
	button.disabled = not clickable
	button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
	VW.Chrome.pass_drag_to_scroll(button)
	if clickable:
		button.pressed.connect(func(): plant_nominated.emit(plant_number))
	return button
