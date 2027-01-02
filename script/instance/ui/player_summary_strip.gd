extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
const PlayerAutomaWidgets = preload("res://script/instance/ui/player_automa_widgets.gd")
const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

var _player_tabs = null
var _selected_seat_index = -1
var _responsive_rows = []
var _plants_panels = []
var _robot_panels = []
var _seat_elektro_labels = {}
var _seat_header_cards = {}
var _seat_plant_cards = {}
var _last_feedback_seq = -1

func _ready():
	var panel_alt = VW.Assets.get_ui_texture("panel_frame_alt") if VW.Assets != null else null
	if panel_alt != null:
		var style_box = StyleBoxTexture.new()
		style_box.texture = panel_alt
		style_box.texture_margin_left = 16
		style_box.texture_margin_right = 16
		style_box.texture_margin_top = 16
		style_box.texture_margin_bottom = 16
		style_box.set_content_margin_all(12)
		add_theme_stylebox_override("panel", style_box)

	_player_tabs = TabContainer.new()
	_player_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_player_tabs.add_theme_font_size_override("font_size", 15)
	_player_tabs.tab_changed.connect(_on_player_tab_changed)
	var tab_bar = _player_tabs.get_tab_bar()
	tab_bar.max_tab_width = 0
	tab_bar.focus_mode = Control.FOCUS_ALL
	tab_bar.add_theme_stylebox_override("tab_focus", StyleBoxEmpty.new())
	_player_tabs.add_theme_constant_override("icon_max_width", 20)
	tab_bar.add_theme_constant_override("icon_max_width", 20)
	add_child(_player_tabs)
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)

func focus_default_control():
	if not is_visible_in_tree() or _player_tabs == null:
		return false
	var tab_bar = _player_tabs.get_tab_bar()
	if tab_bar != null and tab_bar.is_visible_in_tree():
		tab_bar.grab_focus()
		return true
	return false

func _get_active_tab_scroll():
	if _player_tabs == null or not is_instance_valid(_player_tabs):
		return null
	var current_tab_control = _player_tabs.get_current_tab_control()
	return current_tab_control if current_tab_control is ScrollContainer else null

func try_gamepad_scroll_before_nav(focus_owner, direction):
	if direction.y >= 0.0:
		return false
	var tab_bar = _player_tabs.get_tab_bar() if _player_tabs != null and is_instance_valid(_player_tabs) else null
	if focus_owner != tab_bar:
		return false
	var tab_scroll = _get_active_tab_scroll()
	if tab_scroll == null or tab_scroll.scroll_vertical <= 0:
		return false
	return VW.Chrome.scroll_container_by(tab_scroll, direction)

func try_gamepad_scroll_fallback(focus_owner, direction):
	if direction.y <= 0.0:
		return false
	var tab_bar = _player_tabs.get_tab_bar() if _player_tabs != null and is_instance_valid(_player_tabs) else null
	if focus_owner != tab_bar:
		return false
	var tab_scroll = _get_active_tab_scroll()
	if tab_scroll == null:
		return false
	return VW.Chrome.scroll_container_by(tab_scroll, direction)

func _update_responsive_layout():
	var is_portrait = VW.is_portrait()
	for row_box in _responsive_rows:
		if is_instance_valid(row_box):
			row_box.vertical = is_portrait
	for header_card in _seat_header_cards.values():
		if is_instance_valid(header_card):
			var is_robot_header = bool(header_card.get_meta("is_robot", false))
			header_card.size_flags_stretch_ratio = 1.0 if (is_portrait or is_robot_header) else 0.55
	for plants_panel in _plants_panels:
		if is_instance_valid(plants_panel):
			var is_robot = bool(plants_panel.get_meta("is_robot", false))
			plants_panel.custom_minimum_size = Vector2(0, 196)
			plants_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			plants_panel.size_flags_stretch_ratio = 1.0 if (is_portrait or is_robot) else 1.45
	for robot_panel in _robot_panels:
		if is_instance_valid(robot_panel):
			robot_panel.custom_minimum_size = Vector2(0 if is_portrait else 380, 0)

func _on_player_tab_changed(tab_index):
	if tab_index >= 0 and tab_index < _player_tabs.get_tab_count():
		var tab_control = _player_tabs.get_tab_control(tab_index)
		if tab_control != null and tab_control.has_meta("seat_index"):
			_selected_seat_index = int(tab_control.get_meta("seat_index"))

func set_state(game_state):
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var had_focus_inside = current_focus != null and is_instance_valid(current_focus) and (self == current_focus or is_ancestor_of(current_focus))
	_responsive_rows.clear()
	_plants_panels.clear()
	_robot_panels.clear()
	_seat_elektro_labels.clear()
	_seat_header_cards.clear()
	_seat_plant_cards.clear()
	for child in _player_tabs.get_children():
		_player_tabs.remove_child(child)
		child.queue_free()

	var players = game_state.get("players", [])
	var turn_order = game_state.get("turn_order", [])
	var active_seat = GameEngine.active_seat(game_state)
	var deck_id = str(game_state.get("deck_id", "base_game"))
	var restore_tab_index = 0

	for order_pos in range(turn_order.size()):
		var seat_idx = int(turn_order[order_pos])
		if seat_idx < 0 or seat_idx >= players.size():
			continue
		var player = players[seat_idx]
		var is_active = seat_idx == active_seat
		if seat_idx == _selected_seat_index:
			restore_tab_index = _player_tabs.get_tab_count()

		var tab_scroll = ScrollContainer.new()
		var active_suffix = " *" if is_active else ""
		tab_scroll.name = str(player.player_name) + active_suffix
		tab_scroll.set_meta("seat_index", seat_idx)
		tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		VW.Chrome.configure_scroll_container(tab_scroll, false, true)
		_player_tabs.add_child(tab_scroll)
		var tab_index = _player_tabs.get_tab_count() - 1
		var tab_house_texture = VW.Assets.get_house_texture(player.color)
		if tab_house_texture != null:
			_player_tabs.set_tab_icon(tab_index, tab_house_texture)

		var page_margin = MarginContainer.new()
		page_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page_margin.add_theme_constant_override("margin_left", 10)
		page_margin.add_theme_constant_override("margin_right", 10)
		page_margin.add_theme_constant_override("margin_top", 6)
		page_margin.add_theme_constant_override("margin_bottom", 6)
		tab_scroll.add_child(page_margin)

		var mode_string = str(player.get("control_mode", ""))
		var is_robot_tab = mode_string == "automa_robots"

		var page_box = VBoxContainer.new()
		page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page_box.add_theme_constant_override("separation", 10)
		page_margin.add_child(page_box)

		var is_portrait = VW.is_portrait()
		var content_parent = page_box
		var left_column = null
		var right_column = null
		if is_robot_tab:
			var two_col_row = BoxContainer.new()
			two_col_row.vertical = is_portrait
			two_col_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			two_col_row.add_theme_constant_override("separation", 12)
			page_box.add_child(two_col_row)
			_responsive_rows.append(two_col_row)

			left_column = VBoxContainer.new()
			left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
			left_column.size_flags_stretch_ratio = 1.0
			left_column.add_theme_constant_override("separation", 10)
			two_col_row.add_child(left_column)

			right_column = VBoxContainer.new()
			right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			right_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
			right_column.size_flags_stretch_ratio = 0.58
			two_col_row.add_child(right_column)
			content_parent = left_column
		else:
			var top_row = BoxContainer.new()
			top_row.vertical = is_portrait
			top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top_row.add_theme_constant_override("separation", 12)
			page_box.add_child(top_row)
			_responsive_rows.append(top_row)
			content_parent = top_row

		var border_color = Color(0.98, 0.82, 0.25) if is_active else VW.Assets.get_player_color(player.color)
		var header_card = VW.Chrome.panel_container(Vector2(0, 88), Color(0.14, 0.17, 0.22, 0.96), border_color)
		header_card.set_meta("is_robot", is_robot_tab)
		header_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_card.size_flags_stretch_ratio = 1.0 if (is_portrait or is_robot_tab) else 0.55
		content_parent.add_child(header_card)
		_seat_header_cards[seat_idx] = header_card

		var header_box = VBoxContainer.new()
		header_box.add_theme_constant_override("separation", 6)
		header_card.add_child(header_box)

		var name_row = HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 8)
		header_box.add_child(name_row)

		var house = TextureRect.new()
		house.texture = VW.Assets.get_house_texture(player.color)
		house.custom_minimum_size = Vector2(32, 32)
		house.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		house.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		name_row.add_child(house)
		VisualFeedbackHelpers.add_auto_pass_badge(house, player, game_state)

		if is_active:
			var turn_marker = VW.Assets.get_token_texture("turn_order_marker")
			if turn_marker != null:
				var marker_rect = TextureRect.new()
				marker_rect.texture = turn_marker
				marker_rect.custom_minimum_size = Vector2(24, 24)
				marker_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				marker_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				marker_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				name_row.add_child(marker_rect)

		var name_label = Label.new()
		name_label.text = str(player.player_name) + " (" + str(player.control_mode) + ")"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.add_theme_font_size_override("font_size", 20)
		name_row.add_child(name_label)

		var elektro_row = HBoxContainer.new()
		elektro_row.add_theme_constant_override("separation", 8)
		header_box.add_child(elektro_row)

		var city_total = GameEngine.player_city_count(player)
		var elektro_label = Label.new()
		elektro_label.text = str(int(player.get("elektro", 0)))
		elektro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elektro_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		elektro_label.add_theme_font_size_override("font_size", 20)
		elektro_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
		elektro_row.add_child(elektro_label)
		_seat_elektro_labels[seat_idx] = elektro_label

		var badge_texture = VW.Assets.get_ui_texture("elektro_badge")
		if badge_texture != null:
			var badge = TextureRect.new()
			badge.texture = badge_texture
			badge.custom_minimum_size = Vector2(22, 22)
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			elektro_row.add_child(badge)

		var separator_label = Label.new()
		separator_label.text = "  |  "
		separator_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		separator_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		separator_label.add_theme_font_size_override("font_size", 18)
		elektro_row.add_child(separator_label)

		var cities_label = Label.new()
		cities_label.text = str(city_total)
		cities_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cities_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cities_label.add_theme_font_size_override("font_size", 18)
		elektro_row.add_child(cities_label)

		var house_texture = VW.Assets.get_house_texture(player.color)
		if house_texture != null:
			var house_icon = TextureRect.new()
			house_icon.texture = house_texture
			house_icon.custom_minimum_size = Vector2(22, 22)
			house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			elektro_row.add_child(house_icon)

		var stored = player.get("stored_resources", {})
		var fuel_row = HFlowContainer.new()
		fuel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fuel_row.add_theme_constant_override("h_separation", 10)
		fuel_row.add_theme_constant_override("v_separation", 4)
		header_box.add_child(fuel_row)
		for resource_key in ["coal", "oil", "garbage", "uranium"]:
			var resource_item = HBoxContainer.new()
			resource_item.add_theme_constant_override("separation", 5)
			fuel_row.add_child(resource_item)
			var resource_icon = TextureRect.new()
			resource_icon.texture = VW.Assets.get_resource_texture(resource_key)
			resource_icon.custom_minimum_size = Vector2(20, 20)
			resource_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			resource_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			resource_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			resource_item.add_child(resource_icon)
			var resource_count = Label.new()
			resource_count.text = resource_key.capitalize() + ": " + str(int(stored.get(resource_key, 0)))
			resource_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			resource_count.add_theme_font_size_override("font_size", 15)
			resource_item.add_child(resource_count)

		var owned_mines = AustraliaRules.owned_uranium_mines(player, game_state)
		var map_definition_for_mines = VW.Database.get_map(str(game_state.get("map_id", ""))) if VW.Database != null else null
		if AustraliaRules.export_market_enabled_for_map(map_definition_for_mines) or not owned_mines.is_empty():
			var uranium_mines_row = HBoxContainer.new()
			uranium_mines_row.add_theme_constant_override("separation", 8)
			header_box.add_child(uranium_mines_row)
			var uranium_mines_icon = TextureRect.new()
			uranium_mines_icon.texture = VW.Assets.get_resource_texture("uranium")
			uranium_mines_icon.custom_minimum_size = Vector2(22, 22)
			uranium_mines_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			uranium_mines_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			uranium_mines_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			uranium_mines_row.add_child(uranium_mines_icon)
			var uranium_mines_label = Label.new()
			uranium_mines_label.name = "uranium_mines_label"
			var mine_labels = []
			for mine_number in owned_mines:
				mine_labels.append("#" + str(mine_number))
			var mine_list_text = ", ".join(mine_labels) if not mine_labels.is_empty() else "none"
			uranium_mines_label.text = "Uranium Mines (" + str(owned_mines.size()) + "): " + mine_list_text + " | Produces " + str(AustraliaRules.uranium_units(player, game_state)) + " units | Export Price " + str(AustraliaRules.highest_available_export_space(game_state)) + "E"
			uranium_mines_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			uranium_mines_label.add_theme_font_size_override("font_size", 14)
			uranium_mines_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.44))
			uranium_mines_row.add_child(uranium_mines_label)

		var plants_panel = VW.Chrome.panel_container(Vector2(0, 196), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
		plants_panel.set_meta("is_robot", is_robot_tab)
		plants_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plants_panel.size_flags_stretch_ratio = 1.0 if (is_portrait or is_robot_tab) else 1.45
		content_parent.add_child(plants_panel)
		_plants_panels.append(plants_panel)

		var plants_box = VBoxContainer.new()
		plants_box.add_theme_constant_override("separation", 6)
		plants_panel.add_child(plants_box)

		var plants_title = Label.new()
		plants_title.text = "Power Plants"
		plants_title.add_theme_font_size_override("font_size", 16)
		plants_title.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
		plants_box.add_child(plants_title)

		var plants_row = HFlowContainer.new()
		plants_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plants_row.add_theme_constant_override("h_separation", 10)
		plants_row.add_theme_constant_override("v_separation", 8)
		plants_box.add_child(plants_row)

		if player.plants.is_empty():
			var no_plants = Label.new()
			no_plants.text = "No power plants owned"
			no_plants.add_theme_font_size_override("font_size", 15)
			plants_row.add_child(no_plants)
		else:
			ResourceMarket.ensure_plant_resources(player, deck_id, game_state)
			var plant_resources = player.get("plant_resources", {})
			for plant_number in player.plants:
				var numeric_plant = int(plant_number)
				var plant_def = VW.Database.get_plant_for_state(game_state, numeric_plant)
				if plant_def != null:
					var plant_footer_text = ""
					if AustraliaRules.is_uranium_mine(game_state, numeric_plant):
						plant_footer_text = "Uranium Mine (0 cities, 0 fuel)"
					var owned_card = OwnedPlantCard.new()
					owned_card.setup(plant_def, deck_id, {
						card_size = Vector2(124, 162),
						stored_tokens = plant_resources.get(str(numeric_plant), []),
						footer_text = plant_footer_text,
						game_state = game_state
					})
					if not _seat_plant_cards.has(seat_idx):
						_seat_plant_cards[seat_idx] = {}
					_seat_plant_cards[seat_idx][numeric_plant] = owned_card
					plants_row.add_child(owned_card)

		if mode_string == "automa_frida":
			var frida_panel = VW.Chrome.panel_container(Vector2(0, 196), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
			frida_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			page_box.add_child(frida_panel)
			var frida_container = VBoxContainer.new()
			frida_container.add_theme_constant_override("separation", 6)
			frida_panel.add_child(frida_container)
			PlayerAutomaWidgets._populate_frida_cards(frida_container, game_state, player)
		elif is_robot_tab:
			var robot_panel = VW.Chrome.panel_container(Vector2(0 if is_portrait else 380, 0), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
			robot_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			robot_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
			right_column.add_child(robot_panel)
			_robot_panels.append(robot_panel)
			var robot_container = VBoxContainer.new()
			robot_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			robot_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
			robot_container.add_theme_constant_override("separation", 8)
			robot_panel.add_child(robot_container)
			PlayerAutomaWidgets._populate_robot_pieces(robot_container, player)

	if _player_tabs.get_tab_count() > 0:
		_player_tabs.current_tab = clamp(restore_tab_index, 0, _player_tabs.get_tab_count() - 1)
	_apply_player_feedback(game_state)
	if had_focus_inside and is_visible_in_tree():
		VW.Chrome.ensure_valid_focus(self, _player_tabs.get_tab_bar())

func _apply_player_feedback(game_state):
	if game_state == null:
		return
	var current_seq = int(game_state.get("action_seq", 0))
	if _last_feedback_seq < 0:
		_last_feedback_seq = current_seq
		return
	var unseen = VisualFeedbackHelpers.collect_unseen_events(game_state, _last_feedback_seq)
	_last_feedback_seq = int(unseen.next_seq)
	for event_data in unseen.events:
		var seat_idx = int(event_data.get("seat_index", -1))
		if seat_idx < 0:
			continue
		var delta = int(event_data.get("elektro_delta", 0))
		var action_type = str(event_data.get("action_type", ""))
		var accent = Color(0.35, 0.94, 0.50, 1.0) if delta > 0 else VisualFeedbackHelpers.player_color(str(event_data.get("player_color", "")))
		if delta != 0:
			var elektro_label = _seat_elektro_labels.get(seat_idx, null)
			if elektro_label != null and is_instance_valid(elektro_label):
				VisualFeedbackHelpers.pulse_control(elektro_label, Vector2(1.16, 1.16), accent.lightened(0.3), 0.55)
		if action_type == "power_plants":
			var plant_map = _seat_plant_cards.get(seat_idx, {})
			for plant_num in event_data.get("powered_plants", []):
				var card_node = plant_map.get(int(plant_num), null)
				if card_node != null and is_instance_valid(card_node):
					VisualFeedbackHelpers.pulse_control(card_node, Vector2(1.08, 1.08), Color(1.0, 0.92, 0.45, 1.0), 0.7)

static func _format_robot_token(token_value):
	var raw = str(token_value)
	if raw == "":
		return "None"
	for prefix in ["FIRST_CITY_", "AUCTION_", "RESOURCE_", "BUILD_", "ABILITY_"]:
		if raw.begins_with(prefix):
			raw = raw.substr(prefix.length())
			break
	return raw.replace("_", " ").capitalize()


static func show_end_game_modal(parent_node, game_state, on_hide_callback = Callable()):
	return PlayerAutomaWidgets.show_end_game_modal(parent_node, game_state, on_hide_callback)
