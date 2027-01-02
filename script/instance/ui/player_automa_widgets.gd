extends RefCounted

const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")

class EndGameStandingsOverlay extends ColorRect:
	var cancel_callback = Callable()

	func _input(event):
		if not visible or not is_visible_in_tree():
			return
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			var viewport = get_viewport()
			if viewport != null:
				viewport.set_input_as_handled()
			if cancel_callback.is_valid():
				cancel_callback.call()

static func _make_module_badge(title_text, body_text, accent_color):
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

static func _populate_frida_cards(container, game_state, player):
	var frida_state = game_state.get("frida_state", {})
	var phase_cards = frida_state.get("phase_cards", [])
	var side_index = int(player.get("frida_side", 0))
	var side_label = "Left" if side_index == 0 else "Right"
	var draw_count = frida_state.get("draw_pile", []).size()
	var discard_count = frida_state.get("discard_pile", []).size()

	var header = Label.new()
	header.text = "Frida Cards (Side: " + side_label + " | Deck: " + str(draw_count) + ", Discard: " + str(discard_count) + ")"
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
	container.add_child(header)

	if phase_cards.is_empty():
		var pending_label = Label.new()
		pending_label.text = "Awaiting round card draw"
		pending_label.add_theme_font_size_override("font_size", 14)
		pending_label.add_theme_color_override("font_color", Color(0.75, 0.71, 0.62))
		container.add_child(pending_label)
		return

	var cards_row = HFlowContainer.new()
	cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("h_separation", 12)
	cards_row.add_theme_constant_override("v_separation", 8)
	container.add_child(cards_row)

	var phase_titles = ["Plant", "Resource", "Build"]
	for card_index in range(min(3, phase_cards.size())):
		var card_data = phase_cards[card_index]
		var card_id = str(card_data.get("id", "F01"))
		var card_texture = VW.Assets.get_frida_card_texture(card_id, side_index)
		if card_texture != null:
			var card_wrapper = VBoxContainer.new()
			card_wrapper.add_theme_constant_override("separation", 3)
			var phase_tag = Label.new()
			phase_tag.text = phase_titles[card_index]
			phase_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			phase_tag.add_theme_font_size_override("font_size", 13)
			phase_tag.add_theme_color_override("font_color", Color(0.94, 0.80, 0.43))
			card_wrapper.add_child(phase_tag)

			var card_rect = TextureRect.new()
			card_rect.texture = card_texture
			card_rect.custom_minimum_size = Vector2(126, 184)
			card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

			card_wrapper.add_child(card_rect)
			cards_row.add_child(card_wrapper)
		else:
			cards_row.add_child(_make_module_badge(phase_titles[card_index], card_id, Color(0.81, 0.64, 0.27, 0.95)))

static func _populate_robot_pieces(container, player):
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
	var viewport = parent_node.get_viewport()
	var previous_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var overlay = EndGameStandingsOverlay.new()
	overlay.name = "EndGameStandingsModal"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.02, 0.03, 0.05, 0.80)
	parent_node.add_child(overlay)
	VW.Chrome.push_focus_scope(overlay, previous_focus)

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

	var buttons_row = HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", 12)
	layout.add_child(buttons_row)

	var dismiss_modal = func():
		if on_hide_callback.is_valid():
			on_hide_callback.call()
		else:
			overlay.visible = false
			VW.Chrome.pop_focus_scope(overlay)
	overlay.cancel_callback = dismiss_modal

	var hide_button = VW.Chrome.styled_button("Inspect Board")
	hide_button.name = "HideStandingsButton"
	hide_button.pressed.connect(dismiss_modal)
	buttons_row.add_child(hide_button)

	var menu_button = VW.Chrome.styled_button("Return to Main Menu")
	menu_button.name = "ReturnToMainMenuButton"
	menu_button.pressed.connect(func():
		VW.GameLibrary.suspend_active_game()
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
	)
	buttons_row.add_child(menu_button)
	overlay.set_meta("hide_button", hide_button)
	overlay.set_meta("menu_button", menu_button)
	menu_button.call_deferred("grab_focus")
	return overlay

static func _allocate_resources_to_plants(player, deck_id, game_state = null):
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
		var plant_def = VW.Database.get_plant_for_state(game_state, number_key)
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
