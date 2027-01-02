extends VBoxContainer

const AuctionRules = preload("res://script/instance/rules/auction_rules.gd")
const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const BureaucracyRules = preload("res://script/instance/rules/bureaucracy_rules.gd")
const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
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
var _outage_banner_label = null
var _uranium_export_label = null
var _uranium_mines_label = null
var _sell_uranium_button = null
var _hold_uranium_button = null
var _storage_panel = null
var _plants_panel = null
var _actions_panel = null
var _tracked_seat = -1
var _last_elektro = -1
var _last_stored = {}
var _last_plants = []
var _was_my_turn = false
var _selected_plants = []
var _selected_pip_indices = {}
var _last_phase = -1
var _last_active_seat = -1
var _last_public_state = {}
var _last_private_state = {}
var _phase_five_plant_cards = {}
var _nominate_card_size = Vector2(118, 154)
var _is_portrait = false
var _preselected_phase_five_key = ""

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

	_header_panel = VW.Chrome.panel_container(Vector2(0, 76), Color(0.11, 0.14, 0.20, 0.96), Color(0.85, 0.68, 0.25, 0.95))
	_header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_column.add_child(_header_panel)

	var header_row = HBoxContainer.new()
	header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_theme_constant_override("separation", 10)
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

	_outage_banner_label = Label.new()
	_outage_banner_label.name = "outage_banner_label"
	_outage_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outage_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outage_banner_label.add_theme_font_size_override("font_size", 14)
	_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.34))
	_outage_banner_label.visible = false
	_left_column.add_child(_outage_banner_label)

	_uranium_export_label = Label.new()
	_uranium_export_label.name = "uranium_export_label"
	_uranium_export_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uranium_export_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_uranium_export_label.add_theme_font_size_override("font_size", 14)
	_uranium_export_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	_uranium_export_label.visible = false
	_left_column.add_child(_uranium_export_label)

	_uranium_mines_label = Label.new()
	_uranium_mines_label.name = "uranium_mines_label"
	_uranium_mines_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uranium_mines_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_uranium_mines_label.add_theme_font_size_override("font_size", 14)
	_uranium_mines_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.44))
	_uranium_mines_label.visible = false
	_left_column.add_child(_uranium_mines_label)

	_storage_panel = VW.Chrome.panel_container(Vector2(0, 56), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
	_storage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_column.add_child(_storage_panel)

	var storage_box = VBoxContainer.new()
	storage_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	storage_box.add_theme_constant_override("separation", 6)
	_storage_panel.add_child(storage_box)

	_resources_label = Label.new()
	_resources_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_plants_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_actions_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_column.add_child(_actions_panel)

	var actions_layout = VBoxContainer.new()
	actions_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_layout.add_theme_constant_override("separation", 10)
	_actions_panel.add_child(actions_layout)

	_actions_title = Label.new()
	_actions_title.text = "Available Actions"
	_actions_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions_title.add_theme_font_size_override("font_size", 16)
	actions_layout.add_child(_actions_title)

	_phase_hint_label = Label.new()
	_phase_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_update_responsive_layout()

func _resolve_nominate_card_size(plant_count):
	if not VW.is_portrait() and int(plant_count) <= 4:
		return Vector2(118, 154)
	var viewport_width = 1280.0
	if is_inside_tree() and get_viewport() != null:
		viewport_width = get_viewport().get_visible_rect().size.x
	if viewport_width <= 0.0:
		viewport_width = 1280.0
	var column_count = max(1, int(plant_count))
	var available_width = viewport_width * (0.90 if VW.is_portrait() else 0.44)
	var horizontal_gap = 10.0
	var slot_width = (available_width - horizontal_gap * float(column_count - 1)) / float(column_count)
	var card_width = clamp(slot_width, 76.0, 118.0)
	var card_height = round(card_width * 154.0 / 118.0)
	return Vector2(round(card_width), card_height)

func _resolve_future_card_size(plant_count):
	var viewport_width = 1280.0
	if is_inside_tree() and get_viewport() != null:
		viewport_width = get_viewport().get_visible_rect().size.x
	if viewport_width <= 0.0:
		viewport_width = 1280.0
	var column_count = max(1, int(plant_count))
	var available_width = viewport_width * (0.88 if VW.is_portrait() else 0.44)
	var horizontal_gap = 6.0
	var slot_width = (available_width - horizontal_gap * float(column_count - 1)) / float(column_count)
	var card_width = clamp(slot_width, 54.0, 90.0)
	var card_height = round(card_width * 154.0 / 118.0)
	return Vector2(round(card_width), card_height)

func _append_future_market_cards(public_state, deck_id):
	if PlantMarket.no_future_market_enabled(public_state):
		return
	var future_plants = []
	for raw_plant in public_state.get("futures_market", []):
		var numeric_plant = int(raw_plant)
		if numeric_plant > 0:
			future_plants.append(numeric_plant)
	if future_plants.is_empty():
		return
	var future_section = VBoxContainer.new()
	future_section.name = "client_future_market_section"
	future_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	future_section.add_theme_constant_override("separation", 4)
	future_section.set_meta("future_market_count", future_plants.size())
	var future_title = Label.new()
	future_title.name = "client_future_market_title"
	future_title.text = "Future Market (" + str(future_plants.size()) + ")"
	future_title.add_theme_font_size_override("font_size", 13)
	future_title.add_theme_color_override("font_color", Color(0.90, 0.82, 0.55))
	future_section.add_child(future_title)
	var future_row = HFlowContainer.new()
	future_row.name = "client_future_market_row"
	future_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	future_row.add_theme_constant_override("h_separation", 6)
	future_row.add_theme_constant_override("v_separation", 6)
	future_row.set_meta("future_market_count", future_plants.size())
	future_section.add_child(future_row)
	var future_card_size = _resolve_future_card_size(future_plants.size())
	for plant_number in future_plants:
		var plant_definition = VW.Database.get_plant_for_state(public_state, plant_number)
		var card_control = null
		if plant_definition != null:
			card_control = VW.Assets.build_plant_card(plant_definition, deck_id, future_card_size, ResourceLabels.for_state(public_state))
		else:
			var fallback_label = Label.new()
			fallback_label.text = "#" + str(plant_number)
			fallback_label.custom_minimum_size = future_card_size
			card_control = fallback_label
		card_control.name = "client_future_market_card_" + str(plant_number)
		card_control.modulate = Color(1.0, 1.0, 1.0, 0.76)
		card_control.set_meta("plant_number", plant_number)
		card_control.set_meta("future_market_card", true)
		if card_control is Control:
			card_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		future_row.add_child(card_control)
	_phase_actions_box.add_child(future_section)

func _update_outage_banner(public_state, phase):
	if _outage_banner_label == null or not is_instance_valid(_outage_banner_label):
		return
	var map_definition = VW.Database.get_map(str(public_state.get("map_id", ""))) if VW.Database != null else null
	var map_rule_overrides = map_definition.rule_overrides if map_definition != null else {}
	if not IndiaRules.grid_outage_enabled_for_overrides(map_rule_overrides):
		_outage_banner_label.visible = false
		return
	var players = public_state.get("players", [])
	var outage_threshold = IndiaRules.outage_threshold(players.size())
	var new_cities_built = int(public_state.get("round_new_cities_built", 0))
	var outage_active = bool(public_state.get("grid_outage_active", false))
	if phase == 4:
		if new_cities_built > outage_threshold:
			_outage_banner_label.text = "GRID OVERLOAD WARNING: " + str(new_cities_built) + " new cities built > " + str(outage_threshold) + " (2 x " + str(players.size()) + " players); Grid Power Outage will trigger in Phase 5 (all lose 3E per connected city)"
			_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
		else:
			_outage_banner_label.text = "India Grid Monitor: " + str(new_cities_built) + " / " + str(outage_threshold) + " new cities built this Phase 4 (outage triggers above " + str(outage_threshold) + ")"
			_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
		_outage_banner_label.visible = true
	elif phase == 5 and outage_active:
		_outage_banner_label.text = "GRID POWER OUTAGE: all players lose 3E per connected city from their Phase 5 payout"
		_outage_banner_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
		_outage_banner_label.visible = true
	else:
		_outage_banner_label.visible = false

func _update_australia_indicators(public_state, private_state, seat_index):
	var map_definition = VW.Database.get_map(str(public_state.get("map_id", ""))) if VW.Database != null else null
	var export_enabled = AustraliaRules.export_market_enabled_for_map(map_definition) or typeof(public_state.get("uranium_export_market", [])) == TYPE_ARRAY and not public_state.get("uranium_export_market", []).is_empty()
	if _uranium_export_label != null and is_instance_valid(_uranium_export_label):
		if export_enabled:
			var export_price = AustraliaRules.highest_available_export_space(public_state)
			var token_count = AustraliaRules.export_market_token_count(public_state)
			_uranium_export_label.text = "Uranium Export Market: " + str(token_count) + "/12 tokens | Current Export Price: " + str(export_price) + "E"
			_uranium_export_label.visible = true
		else:
			_uranium_export_label.visible = false
	if _uranium_mines_label != null and is_instance_valid(_uranium_mines_label):
		var player_mines = []
		if seat_index >= 0 and typeof(private_state) == TYPE_DICTIONARY:
			var private_mines = private_state.get("uranium_mines", [])
			if typeof(private_mines) == TYPE_ARRAY:
				for raw_mine in private_mines:
					var mine_number = int(raw_mine)
					if mine_number > 0 and not player_mines.has(mine_number):
						player_mines.append(mine_number)
			if player_mines.is_empty() and typeof(private_state.get("plants", [])) == TYPE_ARRAY and map_definition != null:
				var lookup_state = {
					map_id = str(public_state.get("map_id", "")),
					deck_id = str(public_state.get("deck_id", "base_game")),
					plant_overrides = public_state.get("plant_overrides", {})
				}
				for raw_plant in private_state.get("plants", []):
					if AustraliaRules.is_uranium_mine(lookup_state, int(raw_plant)) and not player_mines.has(int(raw_plant)):
						player_mines.append(int(raw_plant))
		if export_enabled or not player_mines.is_empty():
			var mine_labels = []
			for mine_number in player_mines:
				mine_labels.append("#" + str(mine_number))
			var mine_list_text = ", ".join(mine_labels) if not mine_labels.is_empty() else "none"
			_uranium_mines_label.text = "Your Uranium Mines (" + str(player_mines.size()) + "): " + mine_list_text + " | Produces " + str(AustraliaRules.uranium_units({ "uranium_mines": player_mines }, public_state)) + " units"
			_uranium_mines_label.visible = true
		else:
			_uranium_mines_label.visible = false

func _update_responsive_layout():
	if _body_split == null or not is_instance_valid(_body_split):
		return
	var is_portrait = VW.is_portrait()
	var was_portrait = _is_portrait
	_is_portrait = is_portrait
	_body_split.vertical = is_portrait
	_left_column.size_flags_stretch_ratio = 0.95 if is_portrait else 1.05
	_right_column.size_flags_stretch_ratio = 1.05 if is_portrait else 0.95
	_plants_panel.custom_minimum_size = Vector2(0, 152 if is_portrait else 186)
	_actions_panel.custom_minimum_size = Vector2(0, 160 if is_portrait else 180)
	_status_label.add_theme_font_size_override("font_size", 15 if is_portrait else 22)
	_elektro_label.add_theme_font_size_override("font_size", 20 if is_portrait else 28)
	_resources_label.add_theme_font_size_override("font_size", 14 if is_portrait else 18)
	_actions_title.add_theme_font_size_override("font_size", 15 if is_portrait else 20)
	_phase_hint_label.add_theme_font_size_override("font_size", 14 if is_portrait else 17)
	for child in _phase_actions_box.get_children():
		if child is Button:
			var base_width = float(child.get_meta("base_width", 148))
			var base_font_size = int(child.get_meta("base_font_size", 16))
			child.add_theme_font_size_override("font_size", min(base_font_size, 14) if is_portrait else base_font_size)
			child.custom_minimum_size = Vector2(min(base_width, 136.0) if is_portrait else max(base_width, 180.0), 48 if is_portrait else 60)
	if was_portrait != is_portrait and not _last_public_state.is_empty():
		update_state(_last_public_state, _last_private_state)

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
		_selected_pip_indices.clear()
		_last_phase = phase
		_last_active_seat = active_seat
	var is_my_turn = not is_spectator and seat_index >= 0 and seat_index == active_seat
	var phase_five_key = str(seat_index) + ":" + str(int(public_state.get("round_number", 1))) + ":" + str(active_seat)
	if is_my_turn and phase == 5 and IndiaRules.mandatory_max_powering(public_state) and _preselected_phase_five_key != phase_five_key:
		var plan_player = {
			seat_index = seat_index,
			plants = private_state.get("plants", []).duplicate(),
			plant_resources = private_state.get("plant_resources", {}).duplicate(true),
			stored_resources = private_state.get("stored_resources", {}).duplicate(true)
		}
		_selected_plants = IndiaRules.max_powering_plan(plan_player, public_state).get("plants", []).duplicate()
		_preselected_phase_five_key = phase_five_key
	var turn_badge = "Read-Only" if is_spectator else ("YOUR TURN" if is_my_turn else ("Select a Seat" if seat_index < 0 else "Waiting"))

	var recharged_status = RechargedRules.status_summary(public_state)
	var status_map_definition = VW.Database.get_map(str(public_state.get("map_id", ""))) if VW.Database != null else null
	var swapped_phase_note = " | Swapped Phase 1/2" if status_map_definition != null and bool(status_map_definition.rule_overrides.get("swap_turn_order_and_auction_phases", false)) else ""
	_status_label.text = player_name + " (" + turn_badge + ") | Step " + str(step) + " Phase " + str(phase) + swapped_phase_note + (" | " + recharged_status if recharged_status != "" else "")
	_elektro_label.text = "-" if is_spectator else (str(private_state.get("elektro", 0)) if seat_index >= 0 else "0")
	_update_outage_banner(public_state, phase)
	_update_australia_indicators(public_state, private_state, seat_index)

	var stored = private_state.get("stored_resources", {}) if seat_index >= 0 else {}
	var deck_id = str(public_state.get("deck_id", "base_game"))
	var owned_plants = private_state.get("plants", []) if seat_index >= 0 else []
	var player_snapshot = {
		plants = owned_plants.duplicate(),
		plant_resources = private_state.get("plant_resources", {}).duplicate(true),
		stored_resources = stored.duplicate(true)
	}
	ResourceMarket.ensure_plant_resources(player_snapshot, deck_id, public_state)
	var plant_resources = player_snapshot.get("plant_resources", {})

	var preview = null
	if phase == 5 and is_my_turn and seat_index >= 0 and not bool(public_state.get("uranium_sales_active", false)):
		var simulation_state = {
			deck_id = deck_id,
			map_id = str(public_state.get("map_id", "germany")),
			ruleset = str(public_state.get("ruleset", "original")),
			plant_overrides = public_state.get("plant_overrides", {}).duplicate(true),
			end_game_triggered = bool(public_state.get("end_game_triggered", false)),
			grid_outage_active = bool(public_state.get("grid_outage_active", false)),
			final_round_cash_bureaucracy = bool(public_state.get("final_round_cash_bureaucracy", false)),
			round_new_cities_built = int(public_state.get("round_new_cities_built", 0)),
			players = [private_state]
		}
		var fuel_allocations = _build_fuel_allocations(plant_resources, deck_id, public_state)
		preview = BureaucracyRules.preview_power_plants(simulation_state, 0, _selected_plants, fuel_allocations)
		_selected_plants = preview.fired_plants.duplicate()
		var consumed_map = preview.get("plant_consumed_indices", {})
		for selected_key in _selected_pip_indices.keys().duplicate():
			if not _selected_plants.has(int(selected_key)):
				_selected_pip_indices.erase(selected_key)
		for fired_plant in _selected_plants:
			var plant_key = str(int(fired_plant))
			if not _selected_pip_indices.has(int(fired_plant)) and consumed_map.has(plant_key):
				_selected_pip_indices[int(fired_plant)] = consumed_map[plant_key].duplicate()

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
			var coal_storage_suffix = ""
			if RechargedRules.usa_coal_storage_active(public_state):
				coal_storage_suffix = " | " + RechargedRules.coal_storage_display_label(public_state) + ": " + str(RechargedRules.coal_storage_count(public_state)) + " coal (8E each)"
			var resource_labels = ResourceLabels.for_state(public_state)
			_resources_label.text = "Stored Fuel -> " + ResourceLabels.display_name("coal", resource_labels) + ": " + str(stored.get("coal", 0)) + " | " + ResourceLabels.display_name("oil", resource_labels) + ": " + str(stored.get("oil", 0)) + " | " + ResourceLabels.display_name("garbage", resource_labels) + ": " + str(stored.get("garbage", 0)) + " | " + ResourceLabels.display_name("uranium", resource_labels) + ": " + str(stored.get("uranium", 0)) + coal_storage_suffix

	for child in _plants_container.get_children():
		_plants_container.remove_child(child)
		child.queue_free()

	var plant_cards_by_num = {}
	if owned_plants.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No power plants owned yet."
		_plants_container.add_child(empty_label)
	else:
		for plant_number in owned_plants:
			var numeric_plant = int(plant_number)
			var plant_def = VW.Database.get_plant_for_state(public_state, numeric_plant)
			if plant_def != null:
				if preview != null:
					var plant_key = str(numeric_plant)
					var tokens = plant_resources.get(plant_key, [])
					var is_selected = _selected_plants.has(numeric_plant)
					var has_fuel = BureaucracyRules.can_power_plant_with_tokens(plant_def, tokens, public_state)
					var clickable = is_selected or has_fuel
					var checked_indices = _selected_pip_indices.get(numeric_plant, preview.get("plant_consumed_indices", {}).get(plant_key, []))
					var allow_pip_pick = is_selected and BureaucracyPanel._has_hybrid_choices(plant_def, tokens)
					var capacity = ResourceMarket.plant_storage_capacity(plant_def)
					var slots = []
					for slot_index in range(capacity):
						var resource_name = str(tokens[slot_index]) if slot_index < tokens.size() else ""
						var is_checked = is_selected and checked_indices.has(slot_index)
						slots.append({
							resource = resource_name,
							checked = is_checked,
							interactive = allow_pip_pick and resource_name != ""
						})
					var footer_text = "SELECTED" if is_selected else ("No Fuel" if not has_fuel else ("Powers " + str(plant_def.cities_powered)))
					var footer_color = Color(0.35, 0.96, 0.50) if is_selected else (Color(0.75, 0.50, 0.50) if not has_fuel else Color(0.86, 0.90, 0.96))
					var owned_card = OwnedPlantCard.new()
					owned_card.setup(plant_def, deck_id, {
						card_size = Vector2(114, 148),
						slots = slots,
						card_interactive = true,
						card_disabled = not clickable,
						card_selected = is_selected,
						footer_text = footer_text,
						footer_color = footer_color,
						game_state = public_state
					})
					if clickable:
						owned_card.card_activated.connect(_on_phase_five_plant_toggled)
					if allow_pip_pick:
						owned_card.pip_activated.connect(_on_phase_five_hybrid_pip_activated)
					plant_cards_by_num[numeric_plant] = owned_card
					_plants_container.add_child(owned_card)
				else:
					var owned_card = OwnedPlantCard.new()
					owned_card.setup(plant_def, deck_id, {
						card_size = Vector2(120, 156),
						stored_tokens = plant_resources.get(str(numeric_plant), []),
						game_state = public_state
					})
					plant_cards_by_num[numeric_plant] = owned_card
					_plants_container.add_child(owned_card)

	_phase_five_plant_cards = plant_cards_by_num
	_rebuild_phase_actions(public_state, private_state, is_my_turn, preview)
	_apply_dashboard_deltas(seat_index, is_my_turn, is_spectator, private_state, stored, owned_plants, plant_cards_by_num)

func _build_fuel_allocations(plant_resources, deck_id, game_state = null):
	var allocations = {}
	for plant_number in _selected_plants:
		var numeric_plant = int(plant_number)
		if not _selected_pip_indices.has(numeric_plant):
			continue
		var plant_key = str(numeric_plant)
		var tokens = plant_resources.get(plant_key, [])
		var plant_def = VW.Database.get_plant_for_state(game_state, numeric_plant)
		if plant_def == null or bool(plant_def.is_ecological):
			continue
		var chosen = []
		for slot_index in _selected_pip_indices[numeric_plant]:
			var idx = int(slot_index)
			if idx >= 0 and idx < tokens.size():
				chosen.append(str(tokens[idx]))
		if chosen.size() == IndiaRules.required_fuel_cost(plant_def, game_state):
			allocations[plant_key] = chosen
	return allocations

func _on_phase_five_plant_toggled(plant_number):
	if _selected_plants.has(plant_number):
		_selected_plants.erase(plant_number)
		_selected_pip_indices.erase(int(plant_number))
	else:
		_selected_plants.append(plant_number)
	update_state(_last_public_state, _last_private_state)
	var rebuilt_card = _phase_five_plant_cards.get(int(plant_number), null)
	if rebuilt_card != null and is_instance_valid(rebuilt_card):
		var card_button = rebuilt_card.get_card_button()
		if card_button != null and is_instance_valid(card_button) and not card_button.disabled and card_button.focus_mode != Control.FOCUS_NONE:
			card_button.grab_focus()

func _on_phase_five_hybrid_pip_activated(plant_number, slot_index, _slot_data):
	var numeric_plant = int(plant_number)
	if not _selected_pip_indices.has(numeric_plant):
		return
	var indices = _selected_pip_indices[numeric_plant].duplicate()
	if indices.has(slot_index):
		return
	var plant_def = VW.Database.get_plant_for_state(_last_public_state, numeric_plant)
	var needed = int(plant_def.fuel_cost) if plant_def != null else indices.size()
	while indices.size() >= needed and not indices.is_empty():
		indices.pop_front()
	indices.append(slot_index)
	_selected_pip_indices[numeric_plant] = indices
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

func _build_nine_space_client_track(public_state, resource_labels):
	var track_panel = VW.Chrome.panel_container(Vector2(0, 112), Color(0.10, 0.13, 0.18, 0.96), Color(0.45, 0.56, 0.72, 0.85))
	track_panel.name = "client_nine_space_resource_track"
	track_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_panel.set_meta("nine_space_track", true)
	var track_grid = GridContainer.new()
	track_grid.name = "client_nine_space_track_grid"
	track_grid.columns = ResourceMarket.NINE_SPACE_PRICES.size() + 1
	track_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_grid.add_theme_constant_override("h_separation", 2)
	track_grid.add_theme_constant_override("v_separation", 2)
	track_panel.add_child(track_grid)
	var corner_label = Label.new()
	corner_label.text = "Space"
	corner_label.add_theme_font_size_override("font_size", 11)
	corner_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
	track_grid.add_child(corner_label)
	for price in ResourceMarket.NINE_SPACE_PRICES:
		var price_header = Label.new()
		price_header.name = "client_track_price_" + str(price)
		price_header.text = str(price)
		price_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_header.add_theme_font_size_override("font_size", 11)
		price_header.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
		track_grid.add_child(price_header)
	var active_market = public_state.get("resource_market", {})
	for resource_type in ["coal", "oil", "garbage", "uranium"]:
		var resource_header = Label.new()
		resource_header.text = ResourceLabels.display_name(resource_type, resource_labels)
		resource_header.add_theme_font_size_override("font_size", 11)
		resource_header.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
		track_grid.add_child(resource_header)
		var bins_by_price = {}
		for bin_entry in active_market.get(resource_type, []):
			bins_by_price[int(bin_entry.get("price", 0))] = bin_entry
		for price in ResourceMarket.NINE_SPACE_PRICES:
			var bin_entry = bins_by_price.get(price, {})
			var capacity = int(bin_entry.get("capacity", 0))
			var amount = int(bin_entry.get("amount", 0))
			var cell_label = Label.new()
			cell_label.name = "client_track_" + resource_type + "_" + str(price)
			cell_label.text = "-" if capacity <= 0 else str(amount) + "/" + str(capacity)
			cell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell_label.add_theme_font_size_override("font_size", 11)
			cell_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28) if amount > 0 else Color(0.58, 0.64, 0.74))
			cell_label.set_meta("resource", resource_type)
			cell_label.set_meta("price", price)
			cell_label.set_meta("capacity", capacity)
			cell_label.set_meta("amount", amount)
			if capacity <= 0:
				cell_label.tooltip_text = ResourceLabels.display_name(resource_type, resource_labels) + " space " + str(price) + ": no slots"
			else:
				cell_label.tooltip_text = ResourceLabels.display_name(resource_type, resource_labels) + " space " + str(price) + ": " + str(amount) + "/" + str(capacity) + " " + resource_type
			track_grid.add_child(cell_label)
	return track_panel

func _make_action_button(label_text, base_width, icon_texture = null, font_size = 16):
	var is_portrait = VW.is_portrait()
	var resolved_font_size = min(int(font_size), 14) if is_portrait else int(font_size)
	var button = VW.Chrome.styled_button(label_text, resolved_font_size)
	button.set_meta("base_width", base_width)
	button.set_meta("base_font_size", int(font_size))
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size = Vector2(min(float(base_width), 136.0) if is_portrait else max(float(base_width), 180.0), 48 if is_portrait else 60)
	if icon_texture != null:
		button.icon = icon_texture
		button.expand_icon = true
	return button

func _resolve_frida_surcharge_color(public_state):
	var players = public_state.get("players", [])
	var auction = public_state.get("auction", {})
	var bought_this_round = auction.get("bought_this_round", [])
	var round_passed_seats = auction.get("round_passed_seats", [])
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
		if player_color_name != "":
			return player_color_name
	return ""

func _make_discount_badge(badge_width, badge_height):
	var badge_panel = PanelContainer.new()
	badge_panel.name = "discount_token_badge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(badge_width, badge_height)
	var badge_style = StyleBoxFlat.new()
	badge_style.bg_color = Color(0.05, 0.07, 0.11, 0.96)
	badge_style.border_color = Color(0.98, 0.78, 0.24, 1.0)
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(5)
	badge_panel.add_theme_stylebox_override("panel", badge_style)
	var badge_label = Label.new()
	badge_label.name = "discount_token_label"
	badge_label.text = "1E DISCOUNT"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", 11)
	badge_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
	badge_panel.add_child(badge_label)
	return badge_panel

func _make_nuclear_ban_badge(badge_width, badge_height):
	var badge_panel = PanelContainer.new()
	badge_panel.name = "nuclear_ban_badge"
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(badge_width, badge_height)
	var badge_style = StyleBoxFlat.new()
	badge_style.bg_color = Color(0.20, 0.06, 0.07, 0.96)
	badge_style.border_color = Color(0.94, 0.34, 0.34, 1.0)
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(5)
	badge_panel.add_theme_stylebox_override("panel", badge_style)
	var badge_label = Label.new()
	badge_label.name = "nuclear_ban_label"
	badge_label.text = "NUCLEAR BAN"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", 11)
	badge_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.78, 1.0))
	badge_panel.add_child(badge_label)
	return badge_panel

func _make_nominate_plant_card(deck_id, plant_number, clickable, minimum_cost = -1, frida_color = "", is_discounted = false, nuclear_restricted = false, restriction_reason = "", game_state = null):
	if nuclear_restricted:
		clickable = false
	var resolved_minimum_cost = int(plant_number) if int(minimum_cost) < 0 else int(minimum_cost)
	var surcharge_amount = max(0, resolved_minimum_cost - int(plant_number))
	var plant = VW.Database.get_plant_for_state(game_state, plant_number)
	var card_texture = VW.Assets.get_plant_card_texture(deck_id, plant)
	var dynamic_override = plant != null and bool(plant.is_override)
	var nominate_size = _nominate_card_size
	var badge_height = max(20.0, round(nominate_size.y * 0.15))
	if card_texture != null or dynamic_override:
		var texture_button = null
		if card_texture != null:
			texture_button = TextureButton.new()
			texture_button.texture_normal = card_texture
			texture_button.ignore_texture_size = true
			texture_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		else:
			texture_button = Button.new()
			texture_button.flat = true
			var dynamic_holder = CenterContainer.new()
			dynamic_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			dynamic_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dynamic_card = VW.Assets.build_plant_card(plant, deck_id, nominate_size, ResourceLabels.for_state(game_state))
			if dynamic_card is Control:
				dynamic_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dynamic_holder.add_child(dynamic_card)
			texture_button.add_child(dynamic_holder)
		texture_button.custom_minimum_size = nominate_size
		texture_button.disabled = not clickable
		texture_button.modulate = Color(1, 1, 1, 1.0 if clickable else 0.55)
		texture_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
		texture_button.set_meta("minimum_cost", resolved_minimum_cost)
		texture_button.set_meta("nuclear_restricted", bool(nuclear_restricted))
		texture_button.set_meta("nuclear_ban_reason", str(restriction_reason))
		if nuclear_restricted:
			texture_button.tooltip_text = restriction_reason
		VW.Chrome.attach_focus_ring(texture_button)
		texture_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
		VW.Chrome.pass_drag_to_scroll(texture_button)
		if clickable:
			texture_button.pressed.connect(func(): action_requested.emit("select_plant_for_auction", { plant_number = plant_number }))
		if nuclear_restricted:
			var ban_slot = VBoxContainer.new()
			ban_slot.alignment = BoxContainer.ALIGNMENT_END
			ban_slot.add_theme_constant_override("separation", 3)
			ban_slot.add_child(_make_nuclear_ban_badge(nominate_size.x, badge_height))
			ban_slot.add_child(texture_button)
			return ban_slot
		if is_discounted:
			var discount_slot = VBoxContainer.new()
			discount_slot.alignment = BoxContainer.ALIGNMENT_END
			discount_slot.add_theme_constant_override("separation", 3)
			discount_slot.add_child(_make_discount_badge(nominate_size.x, badge_height))
			discount_slot.add_child(texture_button)
			return discount_slot
		if surcharge_amount > 0:
			var border_color = VW.Assets.get_player_color(frida_color) if frida_color != "" else Color(0.98, 0.78, 0.24, 1.0)
			var card_slot = VBoxContainer.new()
			card_slot.alignment = BoxContainer.ALIGNMENT_END
			card_slot.add_theme_constant_override("separation", 3)
			var badge_panel = PanelContainer.new()
			badge_panel.name = "frida_cost_badge"
			badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_panel.custom_minimum_size = Vector2(nominate_size.x, badge_height)
			var badge_style = StyleBoxFlat.new()
			badge_style.bg_color = Color(0.05, 0.07, 0.11, 0.96)
			badge_style.border_color = border_color
			badge_style.set_border_width_all(2)
			badge_style.set_corner_radius_all(5)
			badge_panel.add_theme_stylebox_override("panel", badge_style)
			var badge_row = HBoxContainer.new()
			badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
			badge_row.add_theme_constant_override("separation", 4)
			badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_panel.add_child(badge_row)
			var house_texture = VW.Assets.get_house_texture(frida_color) if frida_color != "" else null
			if house_texture != null:
				var house_icon = TextureRect.new()
				house_icon.name = "frida_cost_house_icon"
				house_icon.texture = house_texture
				house_icon.custom_minimum_size = Vector2(16, 16)
				house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				house_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				badge_row.add_child(house_icon)
			var cost_label = Label.new()
			cost_label.name = "frida_cost_label"
			cost_label.text = str(resolved_minimum_cost)
			cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cost_label.add_theme_font_size_override("font_size", 11)
			cost_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
			badge_row.add_child(cost_label)
			var currency_texture = VW.Assets.get_ui_texture("elektro_badge") if VW.Assets != null else null
			if currency_texture != null:
				var currency_icon = TextureRect.new()
				currency_icon.name = "frida_cost_currency_icon"
				currency_icon.texture = currency_texture
				currency_icon.custom_minimum_size = Vector2(13, 13)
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
			surcharge_label.add_theme_font_size_override("font_size", 11)
			surcharge_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0))
			badge_row.add_child(surcharge_label)
			card_slot.add_child(badge_panel)
			card_slot.add_child(texture_button)
			return card_slot
		return texture_button
	var label_text = "Nominate #" + str(plant_number) + (" (NUCLEAR BAN)" if nuclear_restricted else (" (1E DISCOUNT)" if is_discounted else (" (Min " + str(resolved_minimum_cost) + "E)" if surcharge_amount > 0 else "")))
	var fallback_button = _make_action_button(label_text, max(96.0, nominate_size.x + 24.0), null, 15)
	fallback_button.custom_minimum_size = Vector2(max(96.0, nominate_size.x), 48 if VW.is_portrait() else 60)
	fallback_button.set_meta("minimum_cost", resolved_minimum_cost)
	fallback_button.set_meta("nuclear_restricted", bool(nuclear_restricted))
	fallback_button.set_meta("nuclear_ban_reason", str(restriction_reason))
	if nuclear_restricted:
		fallback_button.tooltip_text = restriction_reason
	fallback_button.disabled = not clickable
	fallback_button.focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
	if clickable:
		fallback_button.pressed.connect(func(): action_requested.emit("select_plant_for_auction", { plant_number = plant_number }))
	return fallback_button

func _resource_discount_player(public_state, private_state):
	if typeof(private_state) == TYPE_DICTIONARY and private_state.has("built_cities"):
		return private_state
	var seat_index = int(private_state.get("seat_index", -1)) if typeof(private_state) == TYPE_DICTIONARY else -1
	if seat_index >= 0:
		for player_entry in public_state.get("players", []):
			if int(player_entry.get("seat_index", -1)) == seat_index:
				return player_entry
	if typeof(private_state) == TYPE_DICTIONARY:
		return private_state
	return {}

func _rebuild_phase_actions(public_state, private_state, is_my_turn, preview = null):
	for child in _phase_actions_box.get_children():
		_phase_actions_box.remove_child(child)
		child.queue_free()
	_sell_uranium_button = null
	_hold_uranium_button = null
	_phase_hint_label.visible = false
	_phase_hint_label.text = ""
	var phase = int(public_state.get("phase", 1))
	var round_number = int(public_state.get("round_number", 1))
	var deck_id = str(public_state.get("deck_id", "base_game"))

	if not is_my_turn:
		if phase == 2:
			_append_future_market_cards(public_state, deck_id)
		_phase_hint_label.text = "Waiting for active player..."
		_phase_hint_label.visible = true
		return
	var elektro = int(private_state.get("elektro", 0))
	var auction = public_state.get("auction", {})
	var auction_active = bool(auction.get("active", false))
	if phase == 5 and bool(public_state.get("uranium_sales_active", false)):
		var mines = []
		var private_mines = private_state.get("uranium_mines", [])
		if typeof(private_mines) == TYPE_ARRAY:
			for raw_mine in private_mines:
				mines.append(int(raw_mine))
		if mines.is_empty() and typeof(private_state.get("plants", [])) == TYPE_ARRAY:
			var lookup_state = {
				map_id = str(public_state.get("map_id", "")),
				deck_id = deck_id,
				plant_overrides = public_state.get("plant_overrides", {})
			}
			for raw_plant in private_state.get("plants", []):
				if AustraliaRules.is_uranium_mine(lookup_state, int(raw_plant)):
					mines.append(int(raw_plant))
		var units = AustraliaRules.uranium_units({ uranium_mines = mines }, public_state)
		var export_price = AustraliaRules.highest_available_export_space(public_state)
		var payout = units * export_price
		_phase_hint_label.text = "Uranium Sales (reverse turn order): your " + str(mines.size()) + " mine(s) produce " + str(units) + " units at " + str(export_price) + "E/unit = +" + str(payout) + "E. Sell all or Hold."
		_phase_hint_label.visible = true
		_sell_uranium_button = _make_action_button("Sell Uranium +" + str(payout) + "E", 184, VW.Assets.get_resource_texture("uranium"), 15)
		_sell_uranium_button.name = "sell_uranium_button"
		_sell_uranium_button.pressed.connect(func(): action_requested.emit("sell_uranium", { sell = true }))
		_phase_actions_box.add_child(_sell_uranium_button)
		_hold_uranium_button = _make_action_button("Hold Uranium", 160, null, 15)
		_hold_uranium_button.name = "hold_uranium_button"
		_hold_uranium_button.pressed.connect(func(): action_requested.emit("sell_uranium", { sell = false }))
		_phase_actions_box.add_child(_hold_uranium_button)
		return

	if phase == 2:
		var pending_replacement = public_state.get("pending_plant_replacement", {})
		var replacement_active = bool(pending_replacement.get("active", false)) and int(pending_replacement.get("seat_index", -1)) == int(private_state.get("seat_index", -1))
		if replacement_active:
			var new_plant_number = int(pending_replacement.get("new_plant_number", 0))
			_phase_hint_label.text = "Plant limit reached! Pick an owned plant to replace with Plant #" + str(new_plant_number)
			_phase_hint_label.visible = true
			var won_plant = VW.Database.get_plant_for_state(public_state, new_plant_number)
			if won_plant != null:
				_phase_actions_box.add_child(VW.Assets.build_plant_card(won_plant, deck_id, Vector2(96, 126)))
			for owned_number in private_state.get("plants", []):
				var numeric_owned = int(owned_number)
				var replace_button = _make_action_button("Replace #" + str(numeric_owned), 148, null, 15)
				replace_button.pressed.connect(func(): action_requested.emit("replace_plant", { discard_plant_number = numeric_owned }))
				_phase_actions_box.add_child(replace_button)
			return
		if auction_active:
			var auction_plant_num = int(auction.get("plant_number", 0))
			var current_bid = int(auction.get("current_bid", 0))
			var auction_viewer_seat = int(private_state.get("seat_index", -1))
			var auction_eligibility = AuctionRules.can_player_buy_plant(public_state, auction_viewer_seat, auction_plant_num)
			var auction_restricted = not bool(auction_eligibility.get("allowed", true))
			_phase_hint_label.text = "Auctioning Plant #" + str(auction_plant_num) + " | High Bid: " + str(current_bid) + " Elektro"
			if auction_restricted:
				_phase_hint_label.text += " | NUCLEAR BAN: " + str(auction_eligibility.get("reason", ""))
			_phase_hint_label.visible = true

			var auction_plant = VW.Database.get_plant_for_state(public_state, auction_plant_num)
			if auction_plant != null:
				_phase_actions_box.add_child(VW.Assets.build_plant_card(auction_plant, deck_id, Vector2(116, 152)))

			var bid_one = _make_action_button("Bid +1", 136, VW.Assets.get_icon_texture("action_bid_plus1"), 16)
			bid_one.disabled = auction_restricted or elektro < current_bid + 1
			bid_one.focus_mode = Control.FOCUS_NONE if bid_one.disabled else Control.FOCUS_ALL
			bid_one.pressed.connect(func(): action_requested.emit("place_bid", { increment = 1 }))
			_phase_actions_box.add_child(bid_one)

			var bid_five = _make_action_button("Bid +5", 136, VW.Assets.get_icon_texture("action_bid_plus5"), 16)
			bid_five.disabled = auction_restricted or elektro < current_bid + 5
			bid_five.focus_mode = Control.FOCUS_NONE if bid_five.disabled else Control.FOCUS_ALL
			bid_five.pressed.connect(func(): action_requested.emit("place_bid", { increment = 5 }))
			_phase_actions_box.add_child(bid_five)

			var pass_bid = _make_action_button("Pass", 136, VW.Assets.get_icon_texture("action_pass"), 16)
			pass_bid.pressed.connect(func(): action_requested.emit("pass_auction", {}))
			_phase_actions_box.add_child(pass_bid)
			return
		else:
			var auction_state = public_state.get("auction", {})
			var viewer_bonus_buy = int(private_state.get("seat_index", -1)) >= 0 and int(auction_state.get("bought_discounted_seat", -1)) == int(private_state.get("seat_index", -1))
			_phase_hint_label.text = ("Round 1: Tap a plant card to nominate (mandatory buy)." if round_number == 1 else "Tap a plant card to nominate, or pass Phase 2.") + (" | Manhattan discounted bonus: you may buy 1 additional plant this round" if viewer_bonus_buy else "")
			_phase_hint_label.visible = true
			var minimum_costs = GameEngine.market_minimum_costs(public_state)
			var provided_minimum_costs = public_state.get("market_min_costs", {})
			var frida_surcharge_color = _resolve_frida_surcharge_color(public_state)
			var discount_token = public_state.get("discount_token", {})
			var discount_active = typeof(discount_token) == TYPE_DICTIONARY and bool(discount_token.get("active", false))
			var discounted_plant_number = int(discount_token.get("plant_number", 0)) if discount_active else 0
			var actual_market_plants = public_state.get("actual_market", [])
			_nominate_card_size = _resolve_nominate_card_size(actual_market_plants.size())
			var nomination_viewer_seat = int(private_state.get("seat_index", -1))
			for plant_number in actual_market_plants:
				var numeric_plant = int(plant_number)
				if numeric_plant <= 0:
					continue
				var minimum_cost = int(minimum_costs.get(str(numeric_plant), numeric_plant))
				if typeof(provided_minimum_costs) == TYPE_DICTIONARY and provided_minimum_costs.has(str(numeric_plant)):
					minimum_cost = max(minimum_cost, int(provided_minimum_costs.get(str(numeric_plant), numeric_plant)))
				var nuclear_eligibility = { allowed = true, reason = "" }
				if nomination_viewer_seat >= 0:
					nuclear_eligibility = AuctionRules.can_player_buy_plant(public_state, nomination_viewer_seat, numeric_plant)
				var nuclear_restricted = not bool(nuclear_eligibility.get("allowed", true))
				var can_nominate = elektro >= minimum_cost and not nuclear_restricted
				var is_discounted = discount_active and numeric_plant == discounted_plant_number
				_phase_actions_box.add_child(_make_nominate_plant_card(deck_id, numeric_plant, can_nominate, minimum_cost, frida_surcharge_color, is_discounted, nuclear_restricted, str(nuclear_eligibility.get("reason", "")), public_state))
			var open_market_button = _make_action_button("Full Plant Market", 164, null, 15)
			open_market_button.pressed.connect(func(): view_requested.emit(2))
			_phase_actions_box.add_child(open_market_button)
			if round_number > 1 or viewer_bonus_buy:
				var pass_phase_button = _make_action_button("Pass", 152, null, 15)
				pass_phase_button.pressed.connect(func(): action_requested.emit("pass_phase", {}))
				_phase_actions_box.add_child(pass_phase_button)
			_append_future_market_cards(public_state, deck_id)
			return
	elif phase == 3:
		var resource_markets = public_state.get("resource_markets", {})
		var dual_markets = typeof(resource_markets) == TYPE_DICTIONARY and resource_markets.has(KoreaRules.MARKET_NORTH) and resource_markets.has(KoreaRules.MARKET_SOUTH)
		var coal_storage_available = RechargedRules.can_buy_coal_from_storage(public_state)
		var step_max_price = IndiaRules.step_max_resource_price(public_state)
		var round_robin_phase_three = IndiaRules.round_robin_single_token_buy(public_state)
		if dual_markets:
			var locked_market = str(private_state.get("round_resource_market", "")).strip_edges().to_lower()
			var viewer_seat_index = int(private_state.get("seat_index", -1))
			if locked_market == "" and viewer_seat_index >= 0:
				for player_entry in public_state.get("players", []):
					if int(player_entry.get("seat_index", -1)) == viewer_seat_index:
						locked_market = str(player_entry.get("round_resource_market", "")).strip_edges().to_lower()
						break
			if locked_market != "":
				_phase_hint_label.text = "Korea divided markets: locked to " + KoreaRules.market_label(locked_market) + " market for this round"
			else:
				_phase_hint_label.text = "Korea divided markets: choose North or South market; all Phase 3 purchases this round must come from one market"
			_phase_hint_label.visible = true
		elif RechargedRules.usa_coal_storage_active(public_state):
			_phase_hint_label.text = RechargedRules.coal_storage_space_title(public_state) + ": " + str(RechargedRules.coal_storage_count(public_state)) + " coal (8E each when spaces 1..8 are depleted)"
			_phase_hint_label.visible = true
		var added_phase_hints = []
		if round_robin_phase_three:
			added_phase_hints.append("India round-robin: buy at most 1 resource token per turn; passing ends your buying this round")
		if step_max_price >= 0:
			added_phase_hints.append("India Step " + str(int(public_state.get("step", 1))) + " price lock: spaces above " + str(step_max_price) + " Elektro are locked")
		if not added_phase_hints.is_empty():
			var india_hint_text = " | ".join(added_phase_hints)
			if _phase_hint_label.visible and _phase_hint_label.text != "":
				_phase_hint_label.text += " | " + india_hint_text
			else:
				_phase_hint_label.text = india_hint_text
			_phase_hint_label.visible = true
		var resource_labels = ResourceLabels.for_state(public_state)
		var phase_three_map_definition = VW.Database.get_map(str(public_state.get("map_id", ""))) if VW.Database != null else null
		if ResourceMarket.uses_nine_space_track_for_map(phase_three_map_definition):
			if not _phase_hint_label.visible or _phase_hint_label.text == "":
				_phase_hint_label.text = "9-space resource track: spaces 1..9 for Coal, Oil, Garbage, and Uranium"
				_phase_hint_label.visible = true
			_phase_actions_box.add_child(_build_nine_space_client_track(public_state, resource_labels))
		var discount_player = _resource_discount_player(public_state, private_state)
		var market_ids = [KoreaRules.MARKET_NORTH, KoreaRules.MARKET_SOUTH] if dual_markets else [""]
		for market_id in market_ids:
			var active_market = resource_markets.get(market_id, {}) if dual_markets else public_state.get("resource_market", {})
			var locked_market_for_market = ""
			if dual_markets:
				locked_market_for_market = str(private_state.get("round_resource_market", "")).strip_edges().to_lower()
				var viewer_seat_for_lock = int(private_state.get("seat_index", -1))
				if locked_market_for_market == "" and viewer_seat_for_lock >= 0:
					for player_entry in public_state.get("players", []):
						if int(player_entry.get("seat_index", -1)) == viewer_seat_for_lock:
							locked_market_for_market = str(player_entry.get("round_resource_market", "")).strip_edges().to_lower()
							break
			var market_prefix = (KoreaRules.market_label(market_id) + " ") if dual_markets else ""
			for resource_type in ["coal", "oil", "garbage", "uranium"]:
				var next_price = -1
				var raw_price_found = -1
				for bin_entry in active_market.get(resource_type, []):
					if int(bin_entry.get("amount", 0)) > 0:
						raw_price_found = int(bin_entry.get("price", 0))
						break
				var step_locked_price = raw_price_found >= 0 and step_max_price >= 0 and raw_price_found > step_max_price
				var price_suffix = ""
				if step_locked_price:
					price_suffix = " (Step Locked)"
				elif raw_price_found >= 0:
					next_price = raw_price_found
					price_suffix = " (" + str(next_price) + "E)"
				else:
					price_suffix = " (Empty)"
				if next_price < 0 and not step_locked_price and resource_type == "coal" and coal_storage_available and not dual_markets:
					next_price = RechargedRules.COAL_STORAGE_PRICE
					price_suffix = " (Storage " + str(RechargedRules.COAL_STORAGE_PRICE) + "E)"
				if next_price >= 0:
					var effective_price = ResourceMarket.effective_unit_price(public_state, discount_player, resource_type, next_price)
					next_price = effective_price
					if str(price_suffix).find("Storage ") < 0:
						price_suffix = " (" + str(effective_price) + "E)"
				var buy_button = _make_action_button("Buy " + market_prefix + ResourceLabels.display_name(resource_type, resource_labels) + price_suffix, 190, VW.Assets.get_resource_texture(resource_type), 15)
				var can_store = ResourceMarket.can_store_resource(private_state, deck_id, resource_type, 1, public_state)
				var locked_out = dual_markets and locked_market_for_market != "" and locked_market_for_market != market_id
				buy_button.disabled = next_price < 0 or elektro < next_price or not can_store or locked_out
				buy_button.focus_mode = Control.FOCUS_NONE if buy_button.disabled else Control.FOCUS_ALL
				var buy_resource_type = str(resource_type)
				var buy_market_id = str(market_id)
				if dual_markets:
					buy_button.pressed.connect(func(): action_requested.emit("buy_resource", { resource = buy_resource_type, amount = 1, market_id = buy_market_id }))
				else:
					buy_button.pressed.connect(func(): action_requested.emit("buy_resource", { resource = buy_resource_type, amount = 1 }))
				_phase_actions_box.add_child(buy_button)
		var open_resources_button = _make_action_button("Full Resource Market", 176, null, 15)
		open_resources_button.pressed.connect(func(): view_requested.emit(3))
		_phase_actions_box.add_child(open_resources_button)
		var done_resources = _make_action_button("Pass", 148, null, 15)
		done_resources.pressed.connect(func(): action_requested.emit("pass_phase", {}))
		_phase_actions_box.add_child(done_resources)
		return
	elif phase == 4:
		var phase_four_hint = "Open the Map tab and tap a city to build."
		var map_definition_for_phase_four = VW.Database.get_map(str(public_state.get("map_id", ""))) if VW.Database != null else null
		var phase_four_overrides = map_definition_for_phase_four.rule_overrides if map_definition_for_phase_four != null else {}
		if IndiaRules.grid_outage_enabled_for_overrides(phase_four_overrides):
			var phase_four_players = public_state.get("players", [])
			var phase_four_threshold = IndiaRules.outage_threshold(phase_four_players.size())
			phase_four_hint += " India grid builds: " + str(int(public_state.get("round_new_cities_built", 0))) + " / " + str(phase_four_threshold) + " (outage above " + str(phase_four_threshold) + ")"
		_phase_hint_label.text = phase_four_hint
		_phase_hint_label.visible = true
		var open_map_button = _make_action_button("Open Map", 156, null, 15)
		open_map_button.pressed.connect(func(): view_requested.emit(1))
		_phase_actions_box.add_child(open_map_button)
		var done_build = _make_action_button("Pass", 156, null, 15)
		done_build.pressed.connect(func(): action_requested.emit("pass_phase", {}))
		_phase_actions_box.add_child(done_build)
		return
	elif phase == 5:
		var capped = int(preview.capped_powered) if preview != null else 0
		var built = int(preview.built_cities) if preview != null else private_state.get("built_cities", []).size()
		var payout = int(preview.payout) if preview != null else 0
		var end_game = bool(public_state.get("end_game_triggered", false))
		var final_cash_bureaucracy = IndiaRules.final_round_cash_bureaucracy(public_state)
		var payout_text = "Final Round (0 elektro)" if end_game and not final_cash_bureaucracy else ("+" + str(payout) + " elektro")
		var phase_five_hint = "Tap plants to power (" + str(capped) + " / " + str(built) + " cities) | Payout: " + payout_text
		if IndiaRules.outage_penalty_applies(public_state):
			phase_five_hint += " | GRID OUTAGE: -3E per connected city"
		_phase_hint_label.text = phase_five_hint
		_phase_hint_label.visible = true

		var clear_button = _make_action_button("Reset", 120, null, 15)
		clear_button.disabled = _selected_plants.is_empty()
		clear_button.focus_mode = Control.FOCUS_NONE if clear_button.disabled else Control.FOCUS_ALL
		clear_button.pressed.connect(func():
			_selected_plants.clear()
			_selected_pip_indices.clear()
			update_state(_last_public_state, _last_private_state)
		)
		_phase_actions_box.add_child(clear_button)

		var power_button = _make_action_button("Power", 160, VW.Assets.get_icon_texture("power_bolt"), 16)
		power_button.disabled = _selected_plants.is_empty()
		power_button.focus_mode = Control.FOCUS_NONE if power_button.disabled else Control.FOCUS_ALL
		power_button.pressed.connect(func():
			var player_snapshot = {
				plants = private_state.get("plants", []).duplicate(),
				plant_resources = private_state.get("plant_resources", {}).duplicate(true),
				stored_resources = private_state.get("stored_resources", {}).duplicate(true)
			}
			ResourceMarket.ensure_plant_resources(player_snapshot, deck_id, public_state)
			var allocations_copy = _build_fuel_allocations(player_snapshot.get("plant_resources", {}), deck_id, public_state)
			var selected_copy = _selected_plants.duplicate()
			_selected_plants.clear()
			_selected_pip_indices.clear()
			action_requested.emit("power_plants", { plants = selected_copy, fuel_allocations = allocations_copy })
		)
		_phase_actions_box.add_child(power_button)

		var pass_button = _make_action_button("Pass", 130, VW.Assets.get_icon_texture("action_pass"), 15)
		pass_button.pressed.connect(func():
			_selected_plants.clear()
			_selected_pip_indices.clear()
			action_requested.emit("pass_phase", {})
		)
		_phase_actions_box.add_child(pass_button)
