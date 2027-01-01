extends RefCounted

const MatchSetup = preload("res://script/scene/game/match_setup.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const HUMAN = 0
const FRIDA = 1
const ROBOT = 2

func _names(setup):
	return setup._seats_step.seat_rows.map(func(row): return row.name_input.text)

func _resize_table(setup, seat_count):
	var option = setup._seats_step.seats_option
	option.select(option.get_item_index(seat_count))
	option.item_selected.emit(option.selected)

func run(runner):
	var original_settings = VW.Settings._settings
	var original_path = VW.Settings.settings_path
	VW.Settings._settings = ConfigFile.new()
	VW.Settings.settings_path = "user://test-match-setup.ini"
	VW.Settings.change("match_setup", "seat_count", 4)
	for seat_index in [1, 2, 3]:
		VW.Settings.change("match_setup", "slot_%d_mode" % seat_index, "automa_frida")
		VW.Settings.change("match_setup", "slot_%d_name" % seat_index, "Frida Right")
	var setup = MatchSetup.new()
	runner.add_child(setup)

	runner.assert_true(setup._current_step == MatchSetup.STEP_SEATS, "Match setup starts on Step 1 (Seats)")
	runner.assert_true(setup._seats_step.visible and not setup._map_step.visible and not setup._deck_step.visible and not setup._regions_step.visible and not setup._confirm_step.visible, "Only Step 1 is visible initially")

	var rows = setup._seats_step.seat_rows
	runner.assert_true(_names(setup) == ["Player 1", "Frida Left", "Frida Right", "Player 4"], "Setup repairs duplicate saved names and excess Fridas")
	runner.assert_true(rows[0].radio_buttons[FRIDA].disabled and rows[3].radio_buttons[HUMAN].button_pressed, "Setup disables a third Frida")
	rows[0].radio_buttons[FRIDA].pressed.emit()
	runner.assert_true(rows[0].radio_buttons[HUMAN].button_pressed and setup._seats_step.row_modes.count("automa_frida") == 2, "A third Frida cannot displace either selected Frida")

	rows[1].radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(rows[2].name_input.text == "Frida Left" and not rows[0].radio_buttons[FRIDA].disabled, "Removing Left promotes Right and frees a Frida seat")
	rows[0].name_input.text = "Alex"
	rows[0].radio_buttons[FRIDA].pressed.emit()
	runner.assert_true(_names(setup) == ["Frida Left", "Player 2", "Frida Right", "Player 4"], "Inserting an earlier Frida updates both sides")
	runner.assert_true(not rows[0].name_input.editable and not rows[2].name_input.editable, "Frida names are fixed")
	rows[2].radio_buttons[ROBOT].pressed.emit()
	rows[0].radio_buttons[ROBOT].pressed.emit()
	runner.assert_true(_names(setup) == ["Robot 1", "Player 2", "Robot 2", "Player 4"], "Robots are numbered in seat order")
	rows[0].radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(rows[0].name_input.editable and _names(setup) == ["Alex", "Player 2", "Robot 1", "Player 4"], "Restoring a Human recovers their name and renumbers Robots")

	rows[1].name_input.text = "Sam"
	_resize_table(setup, 6)
	runner.assert_true(_names(setup).slice(0, 3) == ["Alex", "Sam", "Robot 1"], "Resizing keeps edited names and current modes")
	for row in setup._seats_step.seat_rows:
		row.radio_buttons[ROBOT].pressed.emit()
	runner.assert_true(_names(setup) == ["Robot 1", "Robot 2", "Robot 3", "Robot 4", "Robot 5", "Robot 6"], "Robots can fill the entire table")
	for row in setup._seats_step.seat_rows:
		row.radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(setup._seats_step.row_modes.count("human") == 6 and _names(setup) == ["Alex", "Sam", "Player 3", "Player 4", "Player 5", "Player 6"], "Humans can fill the entire table")

	setup._seats_step.seat_rows[4].radio_buttons[FRIDA].pressed.emit()
	setup._seats_step.seat_rows[0].radio_buttons[FRIDA].pressed.emit()
	setup._seats_step.seat_rows[3].name_input.text = "Frida Right"

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_MAP and setup._map_step.visible, "Next from Step 1 advances to Step 2 (Map)")
	var listed_maps = VW.Database.list_maps()
	runner.assert_true(setup._map_step.map_cards.size() == listed_maps.size(), "Step 2 displays a card for every enabled map")
	for map_id in listed_maps:
		var card_entry = setup._map_step.map_cards[map_id]
		var map_definition = VW.Database.get_map(map_id)
		runner.assert_true(card_entry.preview_rect.texture != null, "Step 2 map card renders preview image for " + map_id)
		runner.assert_true(card_entry.name_label.text == map_definition.display_name, "Step 2 map card shows map name label for " + map_id)
		runner.assert_true(card_entry.summary_label.text.strip_edges() != "", "Step 2 map card shows rules explanation for " + map_id)
	runner.assert_true(setup._map_step.map_cards["germany"].summary_label.text == "Standard base game rules.", "Base game map explains standard rules")
	runner.assert_true(setup._map_step.map_cards["italy"].summary_label.text != "Standard base game rules.", "Expansion map explains differences from base game")

	setup._map_step.map_cards["italy"].button.pressed.emit()
	runner.assert_true(setup._map_step.get_selected_map_id() == "italy", "Clicking a map card selects that map")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_DECK and setup._deck_step.visible, "Next from Step 2 advances to Step 3 (Deck)")
	var listed_decks = VW.Database.list_decks()
	runner.assert_true(setup._deck_step.deck_cards.size() == listed_decks.size(), "Step 3 displays a card for every plant deck")
	for deck_id in listed_decks:
		var deck_entry = setup._deck_step.deck_cards[deck_id]
		var deck_data = VW.Database.get_deck(deck_id)
		runner.assert_true(deck_entry.preview_nodes.size() == 3, "Step 3 deck card shows sample plant cards for " + deck_id)
		runner.assert_true(deck_entry.name_label.text == deck_data.display_name, "Step 3 deck card shows deck name label for " + deck_id)
		runner.assert_true(deck_entry.summary_label.text.strip_edges() != "", "Step 3 deck card shows deck summary for " + deck_id)
	setup._deck_step.deck_cards["new_plants_1"].button.pressed.emit()
	runner.assert_true(setup._deck_step.get_selected_deck_id() == "new_plants_1", "Clicking a deck card selects that deck")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_REGIONS and setup._regions_step.visible, "Next from Step 3 advances to Step 4 (Regions)")
	runner.assert_true(setup._next_button.disabled, "Step 4 Next button starts disabled before regions are picked")
	runner.assert_true(setup._regions_step.auto_select_button != null, "Step 4 includes an Auto Select button")

	setup._regions_step.auto_select_button.pressed.emit()
	var italy_definition = VW.Database.get_map("italy")
	var auto_regions = setup._regions_step.get_chosen_regions()
	runner.assert_true(auto_regions.size() == setup._regions_step.required_region_count, "Auto Select picks the required number of regions")
	runner.assert_true(MatchSetupRules.are_regions_connected(italy_definition, auto_regions), "Auto Select picks contiguous regions")
	runner.assert_true(not setup._next_button.disabled, "Auto Select enables advancing to Step 5")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_CONFIRM and setup._confirm_step.visible, "Next from Step 4 advances to Step 5 (Confirm)")
	runner.assert_true(setup._next_button.text == "Start Match", "Step 5 primary button starts the match")
	var seats = setup._pending_match_config.seats
	runner.assert_true(seats[0].player_name == "Frida Left" and seats[4].player_name == "Frida Right" and seats[3].player_name == "Player 4", "Match configuration reserves the Frida names")
	runner.assert_true(setup._pending_match_config.map_id == "italy", "Confirmation config preserves selected map")
	runner.assert_true(setup._pending_match_config.deck_id == "new_plants_1", "Confirmation config preserves selected deck")
	runner.assert_true(setup._pending_match_config.active_regions == auto_regions, "Confirmation config preserves chosen regions")
	runner.assert_true(setup._confirm_step.map_name_label.text.find("Italy") >= 0, "Confirmation screen displays chosen map name")
	runner.assert_true(setup._confirm_step.deck_value_label.text.find("New Plants 1") >= 0, "Confirmation screen displays chosen deck name")
	runner.assert_true(setup._confirm_step.seats_summary_list.get_child_count() == 6, "Confirmation screen displays all configured seats")

	setup._on_back_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_REGIONS and setup._regions_step.get_chosen_regions() == auto_regions, "Going back from Step 5 preserves chosen regions")

	setup._seats_step.save_settings()
	setup._map_step.save_settings()
	setup._deck_step.save_settings()
	setup.queue_free()

	var reopened = MatchSetup.new()
	runner.add_child(reopened)
	reopened._seats_step.seat_rows[0].radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(reopened._seats_step.seat_rows[0].name_input.text == "Alex" and reopened._seats_step.seat_rows[4].name_input.text == "Frida Left", "Reopening setup restores the Human name behind a Frida seat")
	runner.assert_true(reopened._map_step.get_selected_map_id() == "italy", "Reopening setup remembers the last selected map")
	runner.assert_true(reopened._deck_step.get_selected_deck_id() == "new_plants_1", "Reopening setup remembers the last selected deck")
	reopened.queue_free()

	VW.Settings._settings = original_settings
	VW.Settings.settings_path = original_path
	await runner.get_tree().process_frame
