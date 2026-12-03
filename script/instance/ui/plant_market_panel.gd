extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

signal plant_nominated(plant_number)
signal bid_placed(amount)
signal auction_passed()
signal plant_replacement_selected(discard_plant_number)
signal pass_phase_requested()

var _actual_row = null
var _futures_row = null
var _markets_row = null
var _markets_divider = null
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
var _owned_content_row = null
var _pass_phase_button = null
var _owned_plants_row = null
var _replacement_banner = null
var _replacement_label = null
var _replacement_preview_box = null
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

func _unhandled_input(event):
	if not is_visible_in_tree() or not _is_local_turn or event.is_echo():
		return
	if VW.Chrome.is_text_input_focused():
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
			if child is BaseButton and not child.disabled and child.focus_mode != Control.FOCUS_NONE:
				child.grab_focus()
				return true
	if _pass_phase_button != null and is_instance_valid(_pass_phase_button) and _pass_phase_button.visible and not _pass_phase_button.disabled:
		_pass_phase_button.grab_focus()
		return true
	return false

func _update_responsive_layout():
	if _markets_row == null or not is_instance_valid(_markets_row):
		return
	var is_portrait = VW.is_portrait()
	_markets_row.vertical = is_portrait
	_markets_divider.visible = not is_portrait
	if _owned_content_row != null and is_instance_valid(_owned_content_row):
		_owned_content_row.vertical = is_portrait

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

	for plant_number in game_state.get("actual_market", []):
		var num = int(plant_number)
		var can_nominate = phase == 2 and not auction_active and not replacement_active and is_local_turn and active_elektro >= num + surcharge
		var card_node = _make_market_card(num, can_nominate)
		_plant_cards[num] = card_node
		_actual_row.add_child(card_node)
	for plant_number in game_state.get("futures_market", []):
		var num = int(plant_number)
		var card_node = _make_market_card(num, false)
		_plant_cards[num] = card_node
		_futures_row.add_child(card_node)

	_refresh_owned_summary(game_state, active_seat_index)
	if _pass_phase_button != null and is_instance_valid(_pass_phase_button):
		var can_pass_phase = phase == 2 and round_number > 1 and not auction_active and not replacement_active and is_local_turn
		_pass_phase_button.visible = can_pass_phase
		_pass_phase_button.disabled = not can_pass_phase
		_pass_phase_button.focus_mode = Control.FOCUS_ALL if can_pass_phase else Control.FOCUS_NONE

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
			var won_plant = VW.Database.get_plant(_deck_id, new_plant_number)
			if won_plant != null:
				_replacement_preview_box.add_child(VW.Assets.build_plant_card(won_plant, _deck_id, Vector2(72, 94)))

	for child in _owned_plants_row.get_children():
		child.queue_free()
	var owned = player.get("plants", [])
	if owned.is_empty():
		var none_label = Label.new()
		none_label.text = "None"
		none_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		_owned_plants_row.add_child(none_label)
		return
	ResourceMarket.ensure_plant_resources(player, _deck_id)
	var plant_resources = player.get("plant_resources", {})
	var first_replace_button = null
	for plant_number in owned:
		var numeric_plant = int(plant_number)
		var plant = VW.Database.get_plant(_deck_id, numeric_plant)
		if plant != null:
			var owned_card = OwnedPlantCard.new()
			var card_options = {
				card_size = Vector2(124, 162),
				stored_tokens = plant_resources.get(str(numeric_plant), [])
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
