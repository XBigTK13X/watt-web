extends RefCounted

const MatchSetup = preload("res://script/scene/game/match_setup.gd")
const HUMAN = 0
const FRIDA = 1
const ROBOT = 2

func _names(setup):
	return setup._seat_rows.map(func(row): return row.name_input.text)

func _resize_table(setup, seat_count):
	var option = setup._seats_option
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
	var rows = setup._seat_rows
	runner.assert_true(_names(setup) == ["Player 1", "Frida Left", "Frida Right", "Player 4"], "Setup repairs duplicate saved names and excess Fridas")
	runner.assert_true(rows[0].radio_buttons[FRIDA].disabled and rows[3].radio_buttons[HUMAN].button_pressed, "Setup disables a third Frida")
	rows[0].radio_buttons[FRIDA].pressed.emit()
	runner.assert_true(rows[0].radio_buttons[HUMAN].button_pressed and setup._row_modes.count("automa_frida") == 2, "A third Frida cannot displace either selected Frida")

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
	for row in rows:
		row.radio_buttons[ROBOT].pressed.emit()
	runner.assert_true(_names(setup) == ["Robot 1", "Robot 2", "Robot 3", "Robot 4", "Robot 5", "Robot 6"], "Robots can fill the entire table")
	for row in rows:
		row.radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(setup._row_modes.count("human") == 6 and _names(setup) == ["Alex", "Sam", "Player 3", "Player 4", "Player 5", "Player 6"], "Humans can fill the entire table")

	rows[4].radio_buttons[FRIDA].pressed.emit()
	rows[0].radio_buttons[FRIDA].pressed.emit()
	rows[3].name_input.text = "Frida Right"
	setup._regions_mode_option.select(1)
	setup._on_start_match()
	var seats = setup._pending_match_config.seats
	runner.assert_true(seats[0].player_name == "Frida Left" and seats[4].player_name == "Frida Right" and seats[3].player_name == "Player 4", "Match configuration reserves the Frida names")
	setup.queue_free()
	var reopened = MatchSetup.new()
	runner.add_child(reopened)
	reopened._seat_rows[0].radio_buttons[HUMAN].pressed.emit()
	runner.assert_true(reopened._seat_rows[0].name_input.text == "Alex" and reopened._seat_rows[4].name_input.text == "Frida Left", "Reopening setup restores the Human name behind a Frida seat")
	reopened.queue_free()
	VW.Settings._settings = original_settings
	VW.Settings.settings_path = original_path
	await runner.get_tree().process_frame
