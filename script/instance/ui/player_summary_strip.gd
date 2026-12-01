extends PanelContainer

const GameEngine = preload("res://script/instance/rules/game_engine.gd")

var _player_tabs = null
var _selected_seat_index = -1
var _responsive_rows = []
var _plants_panels = []
var _robot_panels = []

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
	_player_tabs.add_theme_constant_override("icon_max_width", 20)
	tab_bar.add_theme_constant_override("icon_max_width", 20)
	VW.Chrome.attach_focus_ring(tab_bar)
	add_child(_player_tabs)
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)

func _update_responsive_layout():
	var is_portrait = VW.is_portrait()
	for row_box in _responsive_rows:
		if is_instance_valid(row_box):
			row_box.vertical = is_portrait
	for plants_panel in _plants_panels:
		if is_instance_valid(plants_panel):
			var is_robot = bool(plants_panel.get_meta("is_robot", false))
			plants_panel.custom_minimum_size = Vector2(0 if is_portrait else 536, 220)
			plants_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if (is_portrait or is_robot) else Control.SIZE_SHRINK_END
	for robot_panel in _robot_panels:
		if is_instance_valid(robot_panel):
			robot_panel.custom_minimum_size = Vector2(0 if is_portrait else 380, 0)

func _on_player_tab_changed(tab_index):
	if tab_index >= 0 and tab_index < _player_tabs.get_tab_count():
		var tab_control = _player_tabs.get_tab_control(tab_index)
		if tab_control != null and tab_control.has_meta("seat_index"):
			_selected_seat_index = int(tab_control.get_meta("seat_index"))

func set_state(game_state):
	_responsive_rows.clear()
	_plants_panels.clear()
	_robot_panels.clear()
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
		page_margin.add_theme_constant_override("margin_left", 12)
		page_margin.add_theme_constant_override("margin_right", 12)
		page_margin.add_theme_constant_override("margin_top", 12)
		page_margin.add_theme_constant_override("margin_bottom", 12)
		tab_scroll.add_child(page_margin)

		var mode_string = str(player.get("control_mode", ""))
		var is_robot_tab = mode_string == "automa_robots"

		var page_box = VBoxContainer.new()
		page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page_box.add_theme_constant_override("separation", 16)
		page_margin.add_child(page_box)

		var is_portrait = VW.is_portrait()
		var content_parent = page_box
		var left_column = null
		var right_column = null
		if is_robot_tab:
			var two_col_row = BoxContainer.new()
			two_col_row.vertical = is_portrait
			two_col_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			two_col_row.add_theme_constant_override("separation", 16)
			page_box.add_child(two_col_row)
			_responsive_rows.append(two_col_row)

			left_column = VBoxContainer.new()
			left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
			left_column.size_flags_stretch_ratio = 1.0
			left_column.add_theme_constant_override("separation", 14)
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
			top_row.add_theme_constant_override("separation", 16)
			page_box.add_child(top_row)
			_responsive_rows.append(top_row)
			content_parent = top_row

		var border_color = Color(0.98, 0.82, 0.25) if is_active else VW.Assets.get_player_color(player.color)
		var header_card = VW.Chrome.panel_container(Vector2(0, 96), Color(0.14, 0.17, 0.22, 0.96), border_color)
		header_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content_parent.add_child(header_card)

		var header_box = VBoxContainer.new()
		header_box.add_theme_constant_override("separation", 10)
		header_card.add_child(header_box)

		var name_row = HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 12)
		header_box.add_child(name_row)

		var house = TextureRect.new()
		house.texture = VW.Assets.get_house_texture(player.color)
		house.custom_minimum_size = Vector2(40, 40)
		house.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		house.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		name_row.add_child(house)

		if is_active:
			var turn_marker = VW.Assets.get_token_texture("turn_order_marker")
			if turn_marker != null:
				var marker_rect = TextureRect.new()
				marker_rect.texture = turn_marker
				marker_rect.custom_minimum_size = Vector2(28, 28)
				marker_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				marker_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				marker_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				name_row.add_child(marker_rect)

		var name_label = Label.new()
		name_label.text = str(player.player_name) + " (" + str(player.control_mode) + ")"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 24)
		name_row.add_child(name_label)

		var elektro_row = HBoxContainer.new()
		elektro_row.add_theme_constant_override("separation", 10)
		header_box.add_child(elektro_row)

		var city_total = GameEngine.player_city_count(player)
		var elektro_label = Label.new()
		elektro_label.text = str(player.elektro)
		elektro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elektro_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		elektro_label.add_theme_font_size_override("font_size", 22)
		elektro_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.28))
		elektro_row.add_child(elektro_label)

		var badge_texture = VW.Assets.get_ui_texture("elektro_badge")
		if badge_texture != null:
			var badge = TextureRect.new()
			badge.texture = badge_texture
			badge.custom_minimum_size = Vector2(24, 24)
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			elektro_row.add_child(badge)

		var separator_label = Label.new()
		separator_label.text = "   |   "
		separator_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		separator_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		separator_label.add_theme_font_size_override("font_size", 20)
		elektro_row.add_child(separator_label)

		var cities_label = Label.new()
		cities_label.text = str(city_total) + (" City" if city_total == 1 else " Cities")
		cities_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cities_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cities_label.add_theme_font_size_override("font_size", 20)
		elektro_row.add_child(cities_label)

		var house_texture = VW.Assets.get_token_texture("house_token")
		if house_texture != null:
			var house_icon = TextureRect.new()
			house_icon.texture = house_texture
			house_icon.custom_minimum_size = Vector2(24, 24)
			house_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			house_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			house_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			elektro_row.add_child(house_icon)

		var stored = player.get("stored_resources", {})
		var fuel_row = HFlowContainer.new()
		fuel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fuel_row.add_theme_constant_override("h_separation", 16)
		fuel_row.add_theme_constant_override("v_separation", 8)
		header_box.add_child(fuel_row)
		for resource_key in ["coal", "oil", "garbage", "uranium"]:
			var resource_item = HBoxContainer.new()
			resource_item.add_theme_constant_override("separation", 6)
			fuel_row.add_child(resource_item)
			var resource_icon = TextureRect.new()
			resource_icon.texture = VW.Assets.get_resource_texture(resource_key)
			resource_icon.custom_minimum_size = Vector2(24, 24)
			resource_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			resource_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			resource_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			resource_item.add_child(resource_icon)
			var resource_count = Label.new()
			resource_count.text = resource_key.capitalize() + ": " + str(int(stored.get(resource_key, 0)))
			resource_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			resource_count.add_theme_font_size_override("font_size", 17)
			resource_item.add_child(resource_count)

		var plants_panel = VW.Chrome.panel_container(Vector2(0 if is_portrait else 536, 220), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
		plants_panel.set_meta("is_robot", is_robot_tab)
		plants_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if (is_portrait or is_robot_tab) else Control.SIZE_SHRINK_END
		content_parent.add_child(plants_panel)
		_plants_panels.append(plants_panel)

		var plants_box = VBoxContainer.new()
		plants_box.add_theme_constant_override("separation", 10)
		plants_panel.add_child(plants_box)

		var plants_title = Label.new()
		plants_title.text = "Power Plants"
		plants_title.add_theme_font_size_override("font_size", 18)
		plants_title.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
		plants_box.add_child(plants_title)

		var plants_row = HFlowContainer.new()
		plants_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plants_row.add_theme_constant_override("h_separation", 16)
		plants_row.add_theme_constant_override("v_separation", 12)
		plants_box.add_child(plants_row)

		if player.plants.is_empty():
			var no_plants = Label.new()
			no_plants.text = "No power plants owned"
			no_plants.add_theme_font_size_override("font_size", 16)
			plants_row.add_child(no_plants)
		else:
			var plant_allocations = _allocate_resources_to_plants(player, deck_id)
			for plant_number in player.plants:
				var plant_def = VW.Database.get_plant(deck_id, int(plant_number))
				if plant_def != null:
					var plant_column = VBoxContainer.new()
					plant_column.add_theme_constant_override("separation", 6)
					plant_column.add_child(VW.Assets.build_plant_card(plant_def, deck_id, Vector2(156, 204)))
					var stacked = plant_allocations.get(int(plant_number), [])
					if not stacked.is_empty():
						var stacked_row = HFlowContainer.new()
						stacked_row.alignment = FlowContainer.ALIGNMENT_CENTER
						stacked_row.add_theme_constant_override("h_separation", 4)
						stacked_row.add_theme_constant_override("v_separation", 4)
						for resource_type in stacked:
							var resource_icon = TextureRect.new()
							resource_icon.texture = VW.Assets.get_resource_texture(resource_type)
							resource_icon.custom_minimum_size = Vector2(22, 22)
							resource_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
							resource_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
							stacked_row.add_child(resource_icon)
						plant_column.add_child(stacked_row)
					plants_row.add_child(plant_column)

		if mode_string == "automa_frida":
			var frida_panel = VW.Chrome.panel_container(Vector2(0, 220), Color(0.10, 0.12, 0.17, 0.95), Color(0.45, 0.56, 0.72, 0.9))
			frida_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			page_box.add_child(frida_panel)
			var frida_container = VBoxContainer.new()
			frida_container.add_theme_constant_override("separation", 10)
			frida_panel.add_child(frida_container)
			_populate_frida_cards(frida_container, game_state, player)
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
			_populate_robot_pieces(robot_container, player)

	if _player_tabs.get_tab_count() > 0:
		_player_tabs.current_tab = clamp(restore_tab_index, 0, _player_tabs.get_tab_count() - 1)

static func _format_robot_token(token_value):
	var raw = str(token_value)
	if raw == "":
		return "None"
	for prefix in ["FIRST_CITY_", "AUCTION_", "RESOURCE_", "BUILD_", "ABILITY_"]:
		if raw.begins_with(prefix):
			raw = raw.substr(prefix.length())
			break
	return raw.replace("_", " ").capitalize()

func _make_module_badge(title_text, body_text, accent_color):
	var badge_panel = VW.Chrome.panel_container(Vector2(148, 48), Color(0.11, 0.14, 0.19, 0.94), accent_color)
	var badge_box = VBoxContainer.new()
	badge_box.add_theme_constant_override("separation", 2)
	badge_panel.add_child(badge_box)

	var header_label = Label.new()
	header_label.text = title_text
	header_label.add_theme_font_size_override("font_size", 11)
	header_label.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
	badge_box.add_child(header_label)

	var detail_label = Label.new()
	detail_label.text = body_text
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.add_theme_font_size_override("font_size", 12)
	badge_box.add_child(detail_label)
	return badge_panel

func _populate_frida_cards(container, game_state, player):
	var frida_state = game_state.get("frida_state", {})
	var phase_cards = frida_state.get("phase_cards", [])
	var side_index = int(player.get("frida_side", 0))
	var side_label = "Left" if side_index == 0 else "Right"
	var draw_count = frida_state.get("draw_pile", []).size()
	var discard_count = frida_state.get("discard_pile", []).size()

	var header = Label.new()
	header.text = "Frida Cards (Side: " + side_label + " | Deck: " + str(draw_count) + ", Discard: " + str(discard_count) + ")"
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
	container.add_child(header)

	if phase_cards.is_empty():
		var pending_label = Label.new()
		pending_label.text = "Awaiting round card draw"
		pending_label.add_theme_font_size_override("font_size", 15)
		pending_label.add_theme_color_override("font_color", Color(0.75, 0.71, 0.62))
		container.add_child(pending_label)
		return

	var cards_row = HFlowContainer.new()
	cards_row.add_theme_constant_override("h_separation", 18)
	cards_row.add_theme_constant_override("v_separation", 12)
	container.add_child(cards_row)

	var phase_titles = ["Plant", "Resource", "Build"]
	for card_index in range(min(3, phase_cards.size())):
		var card_data = phase_cards[card_index]
		var card_id = str(card_data.get("id", "F01"))
		var card_texture = VW.Assets.get_frida_card_texture(card_id, side_index)
		if card_texture != null:
			var card_wrapper = VBoxContainer.new()
			card_wrapper.add_theme_constant_override("separation", 6)
			var phase_tag = Label.new()
			phase_tag.text = phase_titles[card_index]
			phase_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			phase_tag.add_theme_font_size_override("font_size", 14)
			phase_tag.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
			card_wrapper.add_child(phase_tag)

			var card_rect = TextureRect.new()
			card_rect.texture = card_texture
			card_rect.custom_minimum_size = Vector2(160, 234)
			card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

			card_wrapper.add_child(card_rect)
			cards_row.add_child(card_wrapper)
		else:
			cards_row.add_child(_make_module_badge(phase_titles[card_index], card_id, Color(0.81, 0.64, 0.27, 0.95)))

func _populate_robot_pieces(container, player):
	var profile = player.get("robot_profile", {})
	var header = Label.new()
	header.text = "Robot Pieces"
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
	container.add_child(header)

	if profile.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No robot pieces assigned"
		empty_label.add_theme_font_size_override("font_size", 15)
		container.add_child(empty_label)
		return

	var pieces_stack = VBoxContainer.new()
	pieces_stack.add_theme_constant_override("separation", 0)
	pieces_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pieces_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.add_child(pieces_stack)

	var module_entries = [
		{ title = "1st City", key = "first_city", color = Color(0.45, 0.62, 0.82, 0.95) },
		{ title = "Auction", key = "auction", color = Color(0.81, 0.64, 0.27, 0.95) },
		{ title = "Resources", key = "resource", color = Color(0.42, 0.72, 0.50, 0.95) },
		{ title = "Building", key = "build", color = Color(0.78, 0.48, 0.34, 0.95) },
		{ title = "Ability", key = "ability", color = Color(0.74, 0.52, 0.82, 0.95) }
	]
	for entry in module_entries:
		var piece_key = str(profile.get(entry.key, ""))
		var piece_texture = VW.Assets.get_robot_piece_texture(entry.key, piece_key)
		if piece_texture != null:
			var piece_rect = TextureRect.new()
			piece_rect.texture = piece_texture
			piece_rect.custom_minimum_size = Vector2(340, 110)
			piece_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			piece_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
			piece_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			piece_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pieces_stack.add_child(piece_rect)
		else:
			var value_text = _format_robot_token(piece_key)
			pieces_stack.add_child(_make_module_badge(entry.title, value_text, entry.color))

static func show_end_game_modal(parent_node, game_state):
	var overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.02, 0.03, 0.05, 0.80)
	parent_node.add_child(overlay)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel = VW.Chrome.panel_container(VW.Chrome.clamped_panel_size(Vector2(640, 420)))
	center.add_child(panel)
	VW.Chrome.connect_layout_listener(panel, func():
		if is_instance_valid(panel):
			panel.custom_minimum_size = VW.Chrome.clamped_panel_size(Vector2(640, 420))
	)

	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)

	var title_label = Label.new()
	title_label.text = "Final Standings & Tiebreakers"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 24)
	layout.add_child(title_label)

	var standings = game_state.get("standings", [])
	for rank_index in range(standings.size()):
		var entry = standings[rank_index]
		var line = Label.new()
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text = "#" + str(rank_index + 1) + " " + str(entry.player_name) + " | Powered: " + str(entry.powered_cities) + " | Elektro: " + str(entry.elektro) + " | Built: " + str(entry.built_cities)
		layout.add_child(line)

	var menu_button = VW.Chrome.styled_button("Return to Main Menu")
	menu_button.pressed.connect(func():
		VW.GameLibrary.suspend_active_game()
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
	)
	layout.add_child(menu_button)

func _allocate_resources_to_plants(player, deck_id):
	var allocations = {}
	var stored = player.get("stored_resources", {})
	var remaining = {
		"coal": int(stored.get("coal", 0)),
		"oil": int(stored.get("oil", 0)),
		"garbage": int(stored.get("garbage", 0)),
		"uranium": int(stored.get("uranium", 0))
	}

	var plant_defs = {}
	for plant_number in player.get("plants", []):
		var number_key = int(plant_number)
		allocations[number_key] = []
		var plant_def = VW.Database.get_plant(deck_id, number_key)
		if plant_def != null:
			plant_defs[number_key] = plant_def

	for plant_number in player.get("plants", []):
		var number_key = int(plant_number)
		var plant_def = plant_defs.get(number_key, null)
		if plant_def == null:
			continue
		var fuel_type = str(plant_def.fuel_type)
		var capacity = int(plant_def.fuel_cost) * 2
		if fuel_type in ["coal", "oil", "garbage", "uranium"]:
			var take = min(capacity, remaining[fuel_type])
			remaining[fuel_type] -= take
			for _step in range(take):
				allocations[number_key].append(fuel_type)

	for plant_number in player.get("plants", []):
		var number_key = int(plant_number)
		var plant_def = plant_defs.get(number_key, null)
		if plant_def == null:
			continue
		var fuel_type = str(plant_def.fuel_type)
		var capacity = int(plant_def.fuel_cost) * 2
		if fuel_type == "hybrid_oil_coal":
			var take_coal = min(capacity, remaining["coal"])
			remaining["coal"] -= take_coal
			for _step in range(take_coal):
				allocations[number_key].append("coal")
			var take_oil = min(capacity - take_coal, remaining["oil"])
			remaining["oil"] -= take_oil
			for _step in range(take_oil):
				allocations[number_key].append("oil")
		elif fuel_type == "hybrid_oil_garbage":
			var take_garbage = min(capacity, remaining["garbage"])
			remaining["garbage"] -= take_garbage
			for _step in range(take_garbage):
				allocations[number_key].append("garbage")
			var take_oil = min(capacity - take_garbage, remaining["oil"])
			remaining["oil"] -= take_oil
			for _step in range(take_oil):
				allocations[number_key].append("oil")

	return allocations
