extends RefCounted

const MatchSetup = preload("res://script/scene/game/match_setup.gd")
const MatchSetupRules = preload("res://script/instance/rules/match_setup_rules.gd")
const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const RulesReferenceModal = preload("res://script/instance/ui/rules_reference_modal.gd")
const HUMAN = 0
const FRIDA = 1
const ROBOT = 2

func _names(setup):
	return setup._seats_step.seat_rows.map(func(row): return row.name_input.text)

func _resize_table(setup, seat_count):
	var option = setup._seats_step.seats_option
	option.select(option.get_item_index(seat_count))
	option.item_selected.emit(option.selected)

func _assert_rules_reference_summary(runner, ruleset_id, expected_ruleset_label, expected_note_fragment):
	var match_state = GameEngine.create_match({
		map_id = "germany",
		ruleset = ruleset_id,
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	runner.assert_true(str(match_state.get("ruleset", "")) == ruleset_id, "Match state persists ruleset " + ruleset_id)
	var rules_view = RulesReferenceModal.create_embedded_panel(match_state, -1)
	var summary_text = str(rules_view._rules_label.text).to_lower()
	runner.assert_true(summary_text.find("ruleset: " + expected_ruleset_label.to_lower()) >= 0, "Rules Reference displays Ruleset " + expected_ruleset_label)
	runner.assert_true(summary_text.find(expected_note_fragment.to_lower()) >= 0, "Rules Reference displays map rules summary for " + expected_ruleset_label)
	if ruleset_id == "original":
		runner.assert_true(summary_text.find("nuclear power phase-out") < 0, "Original Rules Reference omits Recharged Germany notes")
	rules_view.free()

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
	runner.assert_true(setup._seats_step.visible and not setup._ruleset_step.visible and not setup._map_step.visible and not setup._deck_step.visible and not setup._regions_step.visible and not setup._confirm_step.visible, "Only Step 1 is visible initially")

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
	runner.assert_true(setup._current_step == MatchSetup.STEP_RULESET and setup._ruleset_step.visible, "Next from Step 1 advances to Step 2 (Ruleset)")
	runner.assert_true(not setup._map_step.visible and setup._next_button.text == "Next: Choose Map", "Ruleset step precedes Map step")
	runner.assert_true(setup._ruleset_step.get_selected_ruleset() == "original", "Ruleset step defaults to Original")
	runner.assert_true(setup._ruleset_step.ruleset_cards.has("original") and setup._ruleset_step.ruleset_cards.has("recharged"), "Ruleset step shows Original and Recharged cards")
	var combined_ruleset_summary = (
		str(setup._ruleset_step.ruleset_cards["original"].summary_label.text) + " " +
		str(setup._ruleset_step.ruleset_cards["recharged"].summary_label.text)
	).to_lower()
	runner.assert_true(combined_ruleset_summary.find("plug") >= 0 and combined_ruleset_summary.find("socket") >= 0, "Ruleset summaries explain plug/socket setup")
	runner.assert_true(combined_ruleset_summary.find("\"1\" discount token") >= 0, "Ruleset summaries explain the discount token")
	runner.assert_true(combined_ruleset_summary.find("#39") >= 0 and combined_ruleset_summary.find("8e") >= 0, "Ruleset summaries explain Germany #39 and USA 8E map rules")
	runner.assert_true(combined_ruleset_summary.find("against the trust") >= 0, "Ruleset summaries explain 2P Against the Trust")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_MAP and setup._map_step.visible, "Next from Step 2 advances to Step 3 (Map)")
	var listed_maps = VW.Database.list_maps(false, false, "original")
	runner.assert_true(setup._map_step.map_cards.size() == listed_maps.size(), "Step 3 displays a card for every Original-compatible map")
	for map_id in listed_maps:
		runner.assert_true(setup._map_step.map_cards.has(map_id), "Step 3 includes Original-compatible map " + map_id)
	for map_id in setup._map_step.map_cards.keys():
		var card_entry = setup._map_step.map_cards[map_id]
		var map_definition = VW.Database.get_map(map_id)
		runner.assert_true(card_entry.preview_rect.texture != null, "Step 3 map card renders preview image for " + map_id)
		runner.assert_true(card_entry.name_label.text == map_definition.display_name, "Step 3 map card shows map name label for " + map_id)
		runner.assert_true(card_entry.summary_label.text.strip_edges() != "", "Step 3 map card shows rules explanation for " + map_id)
	runner.assert_true(setup._map_step.map_cards["germany"].summary_label.text == "Standard base game rules.", "Original base game map explains standard rules")
	runner.assert_true(setup._map_step.map_cards["italy"].summary_label.text != "Standard base game rules.", "Expansion map explains differences from base game")

	setup._map_step.map_cards["italy"].button.pressed.emit()
	runner.assert_true(setup._map_step.get_selected_map_id() == "italy", "Clicking a map card selects that map")

	setup._on_back_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_RULESET and setup._ruleset_step.visible and not setup._map_step.visible, "Going back from Map returns to Ruleset")
	setup._ruleset_step.ruleset_cards["recharged"].button.pressed.emit()
	runner.assert_true(setup._ruleset_step.get_selected_ruleset() == "recharged", "Clicking the Recharged card selects Recharged")
	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_MAP and setup._map_step.visible, "Next from Ruleset advances to Map")
	var recharged_maps = VW.Database.list_maps(false, false, "recharged")
	runner.assert_true(setup._map_step.map_cards.size() == recharged_maps.size(), "Step 3 displays a card for every Recharged-compatible map")
	runner.assert_true(setup._map_step.get_selected_map_id() == "italy", "Switching to Recharged preserves a compatible map selection")
	runner.assert_true(setup._map_step.map_cards["germany"].summary_label.text.to_lower().find("nuclear") >= 0 and setup._map_step.map_cards["germany"].summary_label.text.find("#39") >= 0, "Recharged Germany card shows Nuclear Phase-Out note")
	runner.assert_true(setup._map_step.map_cards["united_states"].summary_label.text.to_lower().find("coal storage") >= 0 and setup._map_step.map_cards["united_states"].summary_label.text.find("8 Elektro") >= 0, "Recharged USA card shows coal storage note")

	var germany_definition = VW.Database.get_map("germany")
	var italy_definition = VW.Database.get_map("italy")
	var original_germany_editions = germany_definition.editions.duplicate()
	var original_italy_editions = italy_definition.editions.duplicate()
	germany_definition.editions = ["original"]
	italy_definition.editions = ["recharged"]
	setup._on_back_pressed()
	setup._ruleset_step.ruleset_cards["original"].button.pressed.emit()
	setup._on_next_pressed()
	runner.assert_true(setup._map_step.map_cards.has("germany") and not setup._map_step.map_cards.has("italy"), "Original filter uses map editions")
	runner.assert_true(setup._map_step.get_selected_map_id() != "italy" and setup._map_step.map_cards.has(setup._map_step.get_selected_map_id()), "Unavailable selected map falls back cleanly")
	setup._on_back_pressed()
	setup._ruleset_step.ruleset_cards["recharged"].button.pressed.emit()
	setup._on_next_pressed()
	runner.assert_true(not setup._map_step.map_cards.has("germany"), "Recharged filter excludes Original-only maps")
	runner.assert_true(setup._map_step.map_cards.has("italy"), "Recharged filter includes Recharged-only maps")
	germany_definition.editions = original_germany_editions
	italy_definition.editions = original_italy_editions
	setup._map_step.map_cards["italy"].button.pressed.emit()
	runner.assert_true(setup._map_step.get_selected_map_id() == "italy", "Clicking a map card after ruleset switch selects that map")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_DECK and setup._deck_step.visible, "Next from Map advances to Step 4 (Deck)")
	var listed_decks = VW.Database.list_decks()
	runner.assert_true(setup._deck_step.deck_cards.size() == listed_decks.size(), "Step 4 displays a card for every plant deck")
	for deck_id in listed_decks:
		var deck_entry = setup._deck_step.deck_cards[deck_id]
		var deck_data = VW.Database.get_deck(deck_id)
		runner.assert_true(deck_entry.preview_nodes.size() == 3, "Step 4 deck card shows sample plant cards for " + deck_id)
		runner.assert_true(deck_entry.name_label.text == deck_data.display_name, "Step 4 deck card shows deck name label for " + deck_id)
		runner.assert_true(deck_entry.summary_label.text.strip_edges() != "", "Step 4 deck card shows deck summary for " + deck_id)
	setup._deck_step.deck_cards["new_plants_1"].button.pressed.emit()
	runner.assert_true(setup._deck_step.get_selected_deck_id() == "new_plants_1", "Clicking a deck card selects that deck")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_REGIONS and setup._regions_step.visible, "Next from Deck advances to Step 5 (Regions)")
	runner.assert_true(setup._next_button.disabled, "Step 5 Next button starts disabled before regions are picked")
	runner.assert_true(setup._regions_step.auto_select_button != null, "Step 5 includes an Auto Select button")

	setup._regions_step.auto_select_button.pressed.emit()
	var italy_definition_for_regions = VW.Database.get_map("italy")
	var auto_regions = setup._regions_step.get_chosen_regions()
	runner.assert_true(auto_regions.size() == setup._regions_step.required_region_count, "Auto Select picks the required number of regions")
	runner.assert_true(MatchSetupRules.are_regions_connected(italy_definition_for_regions, auto_regions), "Auto Select picks contiguous regions")
	runner.assert_true(not setup._next_button.disabled, "Auto Select enables advancing to Confirm")

	setup._on_next_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_CONFIRM and setup._confirm_step.visible, "Next from Regions advances to Step 6 (Confirm)")
	runner.assert_true(setup._next_button.text == "Start Match", "Step 6 primary button starts the match")
	var seats = setup._pending_match_config.seats
	runner.assert_true(seats[0].player_name == "Frida Left" and seats[4].player_name == "Frida Right" and seats[3].player_name == "Player 4", "Match configuration reserves the Frida names")
	runner.assert_true(setup._pending_match_config.map_id == "italy", "Confirmation config preserves selected map")
	runner.assert_true(setup._pending_match_config.ruleset == "recharged", "Confirmation config preserves selected ruleset")
	runner.assert_true(setup._pending_match_config.deck_id == "new_plants_1", "Confirmation config preserves selected deck")
	runner.assert_true(setup._pending_match_config.active_regions == auto_regions, "Confirmation config preserves chosen regions")
	runner.assert_true(setup._confirm_step.map_name_label.text.find("Italy") >= 0, "Confirmation screen displays chosen map name")
	runner.assert_true(setup._confirm_step.ruleset_value_label.text.find("Recharged") >= 0, "Confirmation screen displays chosen ruleset")
	runner.assert_true(setup._confirm_step.deck_value_label.text.find("New Plants 1") >= 0, "Confirmation screen displays chosen deck name")
	runner.assert_true(setup._confirm_step.seats_summary_list.get_child_count() == 6, "Confirmation screen displays all configured seats")

	setup._on_back_pressed()
	runner.assert_true(setup._current_step == MatchSetup.STEP_REGIONS and setup._regions_step.get_chosen_regions() == auto_regions, "Going back from Confirm preserves chosen regions")

	setup._seats_step.save_settings()
	setup._ruleset_step.save_settings()
	setup._map_step.save_settings()
	setup._deck_step.save_settings()
	setup.queue_free()

	var reopened = MatchSetup.new()
	runner.add_child(reopened)
	reopened._seats_step.seat_rows[0].radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(reopened._seats_step.seat_rows[0].name_input.text == "Alex" and reopened._seats_step.seat_rows[4].name_input.text == "Frida Left", "Reopening setup restores the Human name behind a Frida seat")
	runner.assert_true(reopened._ruleset_step.get_selected_ruleset() == "recharged", "Reopening setup remembers the last selected ruleset")
	runner.assert_true(reopened._map_step.get_selected_map_id() == "italy", "Reopening setup remembers the last selected map")
	runner.assert_true(reopened._deck_step.get_selected_deck_id() == "new_plants_1", "Reopening setup remembers the last selected deck")
	reopened.queue_free()

	_assert_rules_reference_summary(runner, "original", "Original", "standard base game rules")
	_assert_rules_reference_summary(runner, "recharged", "Recharged", "nuclear power phase-out")

	VW.Settings._settings = original_settings
	VW.Settings.settings_path = original_path
	await runner.get_tree().process_frame
