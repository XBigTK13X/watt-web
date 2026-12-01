extends RefCounted

func run(runner):
	_test_multi_gamepad_input(runner)
	_test_audio_music_cycling(runner)

func _test_multi_gamepad_input(runner):
	VW.Settings.load()
	VW.Settings.apply_keybinds()
	var confirm_events = InputMap.action_get_events("confirm_action")
	var has_all_devices_joypad = false
	for event in confirm_events:
		if event is InputEventJoypadButton and event.device == -1:
			has_all_devices_joypad = true
	runner.assert_true(has_all_devices_joypad, "Settings binds gamepad actions with device -1 (all devices)")

	for device_id in [0, 1, 2]:
		var button_a = InputEventJoypadButton.new()
		button_a.device = device_id
		button_a.button_index = JOY_BUTTON_A
		button_a.pressed = true
		runner.assert_true(button_a.is_action_pressed("confirm_action"), "Gamepad device " + str(device_id) + " triggers confirm_action")

		var button_b = InputEventJoypadButton.new()
		button_b.device = device_id
		button_b.button_index = JOY_BUTTON_B
		button_b.pressed = true
		runner.assert_true(button_b.is_action_pressed("pass_action"), "Gamepad device " + str(device_id) + " triggers pass_action")

		var button_x = InputEventJoypadButton.new()
		button_x.device = device_id
		button_x.button_index = JOY_BUTTON_X
		button_x.pressed = true
		runner.assert_true(button_x.is_action_pressed("quick_bid"), "Gamepad device " + str(device_id) + " triggers quick_bid")

		var button_right_shoulder = InputEventJoypadButton.new()
		button_right_shoulder.device = device_id
		button_right_shoulder.button_index = JOY_BUTTON_RIGHT_SHOULDER
		button_right_shoulder.pressed = true
		runner.assert_true(button_right_shoulder.is_action_pressed("next_panel"), "Gamepad device " + str(device_id) + " triggers next_panel")

		var button_left_shoulder = InputEventJoypadButton.new()
		button_left_shoulder.device = device_id
		button_left_shoulder.button_index = JOY_BUTTON_LEFT_SHOULDER
		button_left_shoulder.pressed = true
		runner.assert_true(button_left_shoulder.is_action_pressed("previous_panel"), "Gamepad device " + str(device_id) + " triggers previous_panel")

		var button_dpad = InputEventJoypadButton.new()
		button_dpad.device = device_id
		button_dpad.button_index = JOY_BUTTON_DPAD_UP
		button_dpad.pressed = true
		runner.assert_true(button_dpad.is_action_pressed("pan_up"), "Gamepad device " + str(device_id) + " triggers pan_up")

func _test_audio_music_cycling(runner):
	runner.assert_true(VW.Audio.format_music_prefix("menu") == "Menu", "Audio prefix formats menu")
	runner.assert_true(VW.Audio.format_music_prefix("united_states") == "United States", "Audio prefix formats united_states")
	runner.assert_true(VW.Audio.format_music_prefix("uk_ireland") == "UK Ireland", "Audio prefix formats uk_ireland")
	runner.assert_true(VW.Audio.format_music_prefix("baden_wurttemberg") == "Baden Wurttemberg", "Audio prefix formats baden_wurttemberg")

	var tracks = ["t1", "t2", "t3"]
	var cycle_one = []
	for ii in range(3):
		cycle_one.append(VW.Audio._next_track_for_category("germany", tracks))
	var unique_cycle_one = {}
	for path in cycle_one:
		unique_cycle_one[path] = true
	runner.assert_true(unique_cycle_one.size() == 3, "Map music plays all 3 tracks before repeating")

	var first_of_cycle_two = VW.Audio._next_track_for_category("germany", tracks)
	runner.assert_true(first_of_cycle_two != cycle_one[2], "Map music does not repeat immediately across cycle boundary")

	var menu_first = VW.Audio._next_track_for_category("menu", ["m1", "m2", "m3"])
	runner.assert_true(menu_first.begins_with("m"), "Menu music maintains independent session cycle")
