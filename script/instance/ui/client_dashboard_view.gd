extends VBoxContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

signal action_requested(action_name, parameters)
signal view_requested(view_index)

var _status_label = null
var _elektro_label = null
var _plants_container = null
var _resources_label = null
var _storage_tokens_box = null
var _actions_title = null
var _phase_hint_label = null
var _phase_actions_box = null
var _body_split = null
var _left_column = null
var _right_column = null
var _header_panel = null
var _storage_panel = null
var _plants_panel = null
var _actions_panel = null
var _tracked_seat = -1
var _last_elektro = -1
var _last_stored = {}
var _last_plants = []
var _was_my_turn = false
var _selected_plants = []
var _last_phase = -1
var _last_active_seat = -1
var _last_public_state = {}
var _last_private_state = {}

func _ready():
	add_theme_constant_override("separation", 12)

	_body_split = BoxContainer.new()
	_body_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_split.add_theme_constant_override("separation", 14)
	add_child(_body_split)

	_left_column = VBoxContainer.new()
	_left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_column.size_flags_stretch_ratio = 1.05
	_left_column.add_theme_constant_override("separation", 10)
	_body_split.add_child(_left_column)

	_right_column = VBoxContainer.new()
	_right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_column.size_flags_stretch_ratio = 0.95
	_right_column.add_theme_constant_override("separation", 10)
	_body_split.add_child(_right_column)

	_header_panel = VW.Chrome.panel_container(Vector2(0, 84), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.95))
	_left_column.add_child(_header_panel)

	var header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	_header_panel.add_child(header_row)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 18)
	header_row.add_child(_status_label)

	var elektro_box = HBoxContainer.new()
	elektro_box.add_theme_constant_override("separation", 6)
	header_row.add_child(elektro_box)

	var elektro_texture = VW.Assets.get_ui_texture("elektro_badge")
	if elektro_texture != null:
		var badge = TextureRect.new()
		badge.texture = elektro_texture
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		elektro_box.add_child(badge)

	_elektro_label = Label.new()
	_elektro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_elektro_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_elektro_label.add_theme_font_size_override("font_size", 24)
	_elektro_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	elektro_box.add_child(_elektro_label)

	_storage_panel = VW.Chrome.panel_container(Vector2(0, 60), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
	_left_column.add_child(_storage_panel)

	var storage_box = VBoxContainer.new()
	storage_box.add_theme_constant_override("separation", 6)
	_storage_panel.add_child(storage_box)

	_resources_label = Label.new()
	_resources_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_resources_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	storage_box.add_child(_resources_label)

	_storage_tokens_box = HFlowContainer.new()
	_storage_tokens_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_storage_tokens_box.add_theme_constant_override("h_separation", 12)
	_storage_tokens_box.add_theme_constant_override("v_separation", 6)
	_storage_tokens_box.visible = false
	storage_box.add_child(_storage_tokens_box)

	_plants_panel = VW.Chrome.panel_container(Vector2(0, 186), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
	_plants_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_column.add_child(_plants_panel)

	var plants_scroll = ScrollContainer.new()
	plants_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plants_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(plants_scroll, true, false)
	_plants_panel.add_child(plants_scroll)

	_plants_container = HBoxContainer.new()
	_plants_container.add_theme_constant_override("separation", 10)
	plants_scroll.add_child(_plants_container)

	_actions_panel = VW.Chrome.panel_container(Vector2(0, 180), Color(0.12, 0.15, 0.21, 0.97), Color(0.85, 0.68, 0.25, 0.9))
	_actions_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_column.add_child(_actions_panel)

	var actions_layout = VBoxContainer.new()
	actions_layout.add_theme_constant_override("separation", 10)
	_actions_panel.add_child(actions_layout)

	_actions_title = Label.new()
	_actions_title.text = "Available Actions"
	_actions_title.add_theme_font_size_override("font_size", 16)
	actions_layout.add_child(_actions_title)

	_phase_hint_label = Label.new()
	_phase_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phase_hint_label.visible = false
	actions_layout.add_child(_phase_hint_label)

	var actions_scroll = ScrollContainer.new()
	actions_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(actions_scroll, false, true)
	actions_layout.add_child(actions_scroll)

	_phase_actions_box = HFlowContainer.new()
	_phase_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phase_actions_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phase_actions_box.add_theme_constant_override("h_separation", 10)
	_phase_actions_box.add_theme_constant_override("v_separation", 10)
	actions_scroll.add_child(_phase_actions_box)

	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)

func _update_responsive_layout():
	if _body_split == null or not is_instance_valid(_body_split):
		return
	var is_portrait = VW.is_portrait()
	_body_split.vertical = is_portrait
	_left_column.size_flags_stretch_ratio = 0.95 if is_portrait else 1.05
	_right_column.size_flags_stretch_ratio = 1.05 if is_portrait else 0.95
	_status_label.add_theme_font_size_override("font_size", 17 if is_portrait else 22)
	_elektro_label.add_theme_font_size_override("font_size", 22 if is_portrait else 28)
	_resources_label.add_theme_font_size_override("font_size", 15 if is_portrait else 18)
	_actions_title.add_theme_font_size_override("font_size", 16 if is_portrait else 20)
	_phase_hint_label.add_theme_font_size_override("font_size", 15 if is_portrait else 17)
	for child in _phase_actions_box.get_children():
		if child is Button:
			var base_width = float(child.get_meta("base_width", 148))
			child.custom_minimum_size = Vector2(base_width if is_portrait else max(base_width, 180.0), 54 if is_portrait else 60)

func update_state(public_state, private_state):
	_last_public_state = public_state
	_last_private_state = private_state
	var seat_index = int(private_state.get("seat_index", -1))
	var bound_seat = VW.Network.local_seat_index if VW.Network != null else seat_index
	if bound_seat >= 0 and seat_index != bound_seat:
		seat_index = -1
	var is_spectator = (VW.Network != null and VW.Network.local_seat_index == -2) or bool(private_state.get("spectator", false))
	var player_name = "Spectator" if is_spectator else (str(private_state.get("player_name", "Unassigned Seat")) if seat_index >= 0 else "Unassigned Seat")
	var active_seat = int(public_state.get("active_seat", -1))
	var phase = int(public_state.get("phase", 1))
	var step = int(public_state.get("step", 1))
	if phase != _last_phase or active_seat != _last_active_seat:
		_selected_plants.clear()
		_last_phase = phase
		_last_active_seat = active_seat
	var is_my_turn = not is_spectator and seat_index >= 0 and seat_index == active_seat
	var turn_badge = "Read-Only" if is_spectator else ("YOUR TURN" if is_my_turn else ("Select a Seat" if seat_index < 0 else "Waiting"))

	_status_label.text = player_name + " (" + turn_badge + ") | Step " + str(step) + " Phase " + str(phase)
	_elektro_label.text = "-" if is_spectator else (str(private_state.get("elektro", 0)) if seat_index >= 0 else "0")

	var stored = private_state.get("stored_resources", {}) if seat_index >= 0 else {}
	var deck_id = str(public_state.get("deck_id", "base_game"))
	var preview = null
	if phase == 5 and is_my_turn and seat_index >= 0:
		var simulation_state = {
			deck_id = deck_id,
			end_game_triggered = bool(public_state.get("end_game_triggered", false)),
			players = [private_state]
		}
		preview = BureaucracyRules.preview_power_plants(simulation_state, 0, _selected_plants)
		_selected_plants = preview.fired_plants.duplicate()

	if _storage_tokens_box != null:
		for child in _storage_tokens_box.get_children():
			child.queue_free()
		if preview != null:
			_storage_tokens_box.visible = true
			_resources_label.visible = false
			BureaucracyPanel.populate_resource_tokens(_storage_tokens_box, stored, preview.used_resources, {}, {}, 24)
		else:
			_storage_tokens_box.visible = false
			_resources_label.visible = true
			_resources_label.text = "Stored Fuel -> Coal: " + str(stored.get("coal", 0)) + " | Oil: " + str(stored.get("oil", 0)) + " | Garbage: " + str(stored.get("garbage", 0)) + " | Uranium: " + str(stored.get("uranium", 0))

	for child in _plants_container.get_children():
		child.queue_free()

	var owned_plants = private_state.get("plants", []) if seat_index >= 0 else []
	var plant_cards_by_num = {}
	if owned_plants.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No power plants owned yet."
		_plants_container.add_child(empty_label)
	else:
		for plant_number in owned_plants:
			var numeric_plant = int(plant_number)
			var plant_def = VW.Database.get_plant(deck_id, numeric_plant)
			if plant_def != null:
				if preview != null:
					var is_selected = _selected_plants.has(numeric_plant)
					var has_fuel = BureaucracyRules.can_power_plant_with_resources(plant_def, preview.remaining_resources)
					var clickable = is_selected or has_fuel
					var selectable_card = BureaucracyPanel.build_selectable_plant_card(plant_def, deck_id, is_selected, clickable, has_fuel, Vector2(120, 156))
					if clickable:
						selectable_card.pressed.connect(_on_phase_five_plant_toggled.bind(numeric_plant))
					plant_cards_by_num[numeric_plant] = selectable_card
					_plants_container.add_child(selectable_card)
				else:
					var card_node = VW.Assets.build_plant_card(plant_def, deck_id, Vector2(128, 168))
					plant_cards_by_num[numeric_plant] = card_node
					_plants_container.add_child(card_node)

	_rebuild_phase_actions(public_state, private_state, is_my_turn, preview)
	_apply_dashboard_deltas(seat_index, is_my_turn, is_spectator, private_state, stored, owned_plants, plant_cards_by_num)

func _on_phase_five_plant_toggled(plant_number):
	if _selected_plants.has(plant_number):
		_selected_plants.erase(plant_number)
	else:
		_selected_plants.append(plant_number)
	update_state(_last_public_state, _last_private_state)

func _apply_dashboard_deltas(seat_index, is_my_turn, is_spectator, private_state, stored, owned_plants, plant_cards_by_num):
	if is_spectator or seat_index < 0:
		_tracked_seat = -1
		_was_my_turn = false
		return
	var current_elektro = int(private_state.get("elektro", 0))
	var current_stored = stored.duplicate(true)
	var current_plants = owned_plants.duplicate()
	var seat_color = VisualFeedbackHelpers.player_color(str(private_state.get("color", "")))
	if _header_panel != null and is_instance_valid(_header_panel):
		var header_style = _header_panel.get_theme_stylebox("panel")
		if header_style is StyleBoxFlat:
			header_style.border_color = Color(0.35, 0.96, 0.50, 1.0) if is_my_turn else Color(0.85, 0.68, 0.25, 0.95)
	if _tracked_seat != seat_index:
		_tracked_seat = seat_index
		_last_elektro = current_elektro
		_last_stored = current_stored
		_last_plants = current_plants
		_was_my_turn = is_my_turn
		return
	if is_my_turn and not _was_my_turn:
		VisualFeedbackHelpers.pulse_control(_header_panel, Vector2(1.03, 1.03), Color(0.85, 1.0, 0.88, 1.0), 0.6)
		VisualFeedbackHelpers.pulse_control(_actions_panel, Vector2(1.03, 1.03), Color(1.0, 0.96, 0.72, 1.0), 0.6)
	_was_my_turn = is_my_turn
	var elektro_delta = current_elektro - _last_elektro
	if elektro_delta != 0:
		var delta_color = Color(0.35, 0.94, 0.50, 1.0) if elektro_delta > 0 else seat_color
		VisualFeedbackHelpers.pulse_control(_elektro_label, Vector2(1.18, 1.18), delta_color.lightened(0.3), 0.55)
	_last_elektro = current_elektro
	if current_stored != _last_stored:
		VisualFeedbackHelpers.pulse_control(_storage_panel, Vector2(1.03, 1.03), Color(0.78, 0.94, 1.0, 1.0), 0.5)
	_last_stored = current_stored
	if current_plants != _last_plants:
		VisualFeedbackHelpers.pulse_control(_plants_panel, Vector2(1.03, 1.03), seat_color.lightened(0.35), 0.55)
		for plant_num in current_plants:
			if not _last_plants.has(plant_num) and plant_cards_by_num.has(int(plant_num)):
				VisualFeedbackHelpers.pulse_control(plant_cards_by_num[int(plant_num)], Vector2(1.10, 1.10), seat_color.lightened(0.4), 0.65)
	_last_plants = current_plants

func _make_action_button(label_text, base_width, icon_texture = null, font_size = 16):
	var is_portrait = VW.is_portrait()
	var button = VW.Chrome.styled_button(label_text, font_size)
	button.set_meta("base_width", base_width)
	button.custom_minimum_size = Vector2(base_width if is_portrait else max(float(base_width), 180.0), 54 if is_portrait else 60)
	if icon_texture != null:
		button.icon = icon_texture
		button.expand_icon = true
	return button

func _make_nominate_plant_card(deck_id, plant_number, clickable):
	var plant = VW.Database.get_plant(deck_id, plant_number)
	var card_texture = VW.Assets.get_plant_card_texture(deck_id, plant)
	if card_texture != null:
		var texture_button = TextureButton.new()
		texture_button.texture_normal = card_texture
		texture_button.ignore_texture_size = true
		texture_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		texture_button.custom_minimum_size = Vector2(118, 154)
		texture_button.disabled = not clickable
		texture_button.modulate = Color(1, 1, 1, 1.0 if clickable else 0.55)
		texture_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
		VW.Chrome.attach_focus_ring(texture_button)
		texture_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
		VW.Chrome.pass_drag_to_scroll(texture_button)
		if clickable:
			texture_button.pressed.connect(func(): action_requested.emit("select_plant_for_auction", { plant_number = plant_number }))
		return texture_button
	var fallback_button = _make_action_button("Nominate #" + str(plant_number), 152, null, 15)
	fallback_button.disabled = not clickable
	fallback_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
	if clickable:
		fallback_button.pressed.connect(func(): action_requested.emit("select_plant_for_auction", { plant_number = plant_number }))
	return fallback_button

func _rebuild_phase_actions(public_state, private_state, is_my_turn, preview = null):
	for child in _phase_actions_box.get_children():
		child.queue_free()
	_phase_hint_label.visible = false
	_phase_hint_label.text = ""

	if not is_my_turn:
		_phase_hint_label.text = "Waiting for active player..."
		_phase_hint_label.visible = true
		return

	var phase = int(public_state.get("phase", 1))
	var round_number = int(public_state.get("round_number", 1))
	var deck_id = str(public_state.get("deck_id", "base_game"))
	var elektro = int(private_state.get("elektro", 0))
	var auction = public_state.get("auction", {})
	var auction_active = bool(auction.get("active", false))

	if phase == 2:
		if auction_active:
			var auction_plant_num = int(auction.get("plant_number", 0))
			var current_bid = int(auction.get("current_bid", 0))
			_phase_hint_label.text = "Auctioning Plant #" + str(auction_plant_num) + " | High Bid: " + str(current_bid) + " Elektro"
			_phase_hint_label.visible = true

			var auction_plant = VW.Database.get_plant(deck_id, auction_plant_num)
			if auction_plant != null:
				_phase_actions_box.add_child(VW.Assets.build_plant_card(auction_plant, deck_id, Vector2(116, 152)))

			var bid_one = _make_action_button("Bid +1", 136, VW.Assets.get_icon_texture("action_bid_plus1"), 16)
			bid_one.disabled = elektro < current_bid + 1
			bid_one.pressed.connect(func(): action_requested.emit("place_bid", { increment = 1 }))
			_phase_actions_box.add_child(bid_one)

			var bid_five = _make_action_button("Bid +5", 136, VW.Assets.get_icon_texture("action_bid_plus5"), 16)
			bid_five.disabled = elektro < current_bid + 5
			bid_five.pressed.connect(func(): action_requested.emit("place_bid", { increment = 5 }))
			_phase_actions_box.add_child(bid_five)

			var pass_bid = _make_action_button("Pass Bid", 136, VW.Assets.get_icon_texture("action_pass"), 16)
			pass_bid.pressed.connect(func(): action_requested.emit("pass_auction", {}))
			_phase_actions_box.add_child(pass_bid)
			return
		else:
			_phase_hint_label.text = "Round 1: Tap a plant card to nominate (mandatory buy)." if round_number == 1 else "Tap a plant card to nominate, or pass Phase 2."
			_phase_hint_label.visible = true
			var surcharge = int(public_state.get("frida_surcharge", GameEngine._frida_surcharge_for_human(public_state)))
			for plant_number in public_state.get("actual_market", []):
				var num = int(plant_number)
				var can_nominate = elektro >= num + surcharge
				_phase_actions_box.add_child(_make_nominate_plant_card(deck_id, num, can_nominate))
			var open_market_button = _make_action_button("Full Plant Market", 164, null, 15)
			open_market_button.pressed.connect(func(): view_requested.emit(2))
			_phase_actions_box.add_child(open_market_button)
			if round_number > 1:
				var pass_phase_button = _make_action_button("Pass Phase 2", 152, null, 15)
				pass_phase_button.pressed.connect(func(): action_requested.emit("pass_phase", {}))
				_phase_actions_box.add_child(pass_phase_button)
			return
	elif phase == 3:
		var market = public_state.get("resource_market", {})
		for resource_type in ["coal", "oil", "garbage", "uranium"]:
			var next_price = -1
			for bin_entry in market.get(resource_type, []):
				if int(bin_entry.get("amount", 0)) > 0:
					next_price = int(bin_entry.get("price", 0))
					break
			var price_suffix = (" (" + str(next_price) + "E)") if next_price >= 0 else " (Empty)"
			var buy_button = _make_action_button("Buy " + resource_type.capitalize() + price_suffix, 180, VW.Assets.get_resource_texture(resource_type), 15)
			var can_store = ResourceMarket.can_store_resource(private_state, deck_id, resource_type, 1)
			buy_button.disabled = next_price < 0 or elektro < next_price or not can_store
			buy_button.pressed.connect(func(): action_requested.emit("buy_resource", { resource = resource_type, amount = 1 }))
			_phase_actions_box.add_child(buy_button)
		var open_resources_button = _make_action_button("Full Resource Market", 176, null, 15)
		open_resources_button.pressed.connect(func(): view_requested.emit(3))
		_phase_actions_box.add_child(open_resources_button)
		var done_resources = _make_action_button("Done Buying", 148, null, 15)
		done_resources.pressed.connect(func(): action_requested.emit("pass_phase", {}))
		_phase_actions_box.add_child(done_resources)
		return
	elif phase == 4:
		_phase_hint_label.text = "Open the Map tab and tap a city to build."
		_phase_hint_label.visible = true
		var open_map_button = _make_action_button("Open Map", 156, null, 15)
		open_map_button.pressed.connect(func(): view_requested.emit(1))
		_phase_actions_box.add_child(open_map_button)
		var done_build = _make_action_button("Done Building", 156, null, 15)
		done_build.pressed.connect(func(): action_requested.emit("pass_phase", {}))
		_phase_actions_box.add_child(done_build)
		return
	elif phase == 5:
		var capped = int(preview.capped_powered) if preview != null else 0
		var built = int(preview.built_cities) if preview != null else private_state.get("built_cities", []).size()
		var payout = int(preview.payout) if preview != null else 0
		var end_game = bool(public_state.get("end_game_triggered", false))
		var payout_text = "Final Round (0 elektro)" if end_game else ("+" + str(payout) + " elektro")
		_phase_hint_label.text = "Tap plants to power (" + str(capped) + " / " + str(built) + " cities) | Payout: " + payout_text
		_phase_hint_label.visible = true

		var clear_button = _make_action_button("Clear", 120, null, 15)
		clear_button.disabled = _selected_plants.is_empty()
		clear_button.pressed.connect(func():
			_selected_plants.clear()
			update_state(_last_public_state, _last_private_state)
		)
		_phase_actions_box.add_child(clear_button)

		var power_button = _make_action_button("Power", 160, VW.Assets.get_icon_texture("power_bolt"), 16)
		power_button.disabled = _selected_plants.is_empty()
		power_button.pressed.connect(func():
			var selected_copy = _selected_plants.duplicate()
			_selected_plants.clear()
			action_requested.emit("power_plants", { plants = selected_copy })
		)
		_phase_actions_box.add_child(power_button)

		var pass_button = _make_action_button("Pass", 130, VW.Assets.get_icon_texture("action_pass"), 15)
		pass_button.pressed.connect(func():
			_selected_plants.clear()
			action_requested.emit("pass_phase", {})
		)
		_phase_actions_box.add_child(pass_button)
