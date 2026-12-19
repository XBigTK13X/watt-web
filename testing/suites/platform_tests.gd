extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

func run(runner):
	_test_multi_gamepad_input(runner)
	_test_audio_music_cycling(runner)
	_test_file_logging_and_clean_shutdown(runner)
	_test_match_timestamps_persistence(runner)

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

		var button_y = InputEventJoypadButton.new()
		button_y.device = device_id
		button_y.button_index = JOY_BUTTON_Y
		button_y.pressed = true
		runner.assert_true(button_y.is_action_pressed("reset_action"), "Gamepad device " + str(device_id) + " triggers reset_action")

	var keybinds = VW.Settings.get_keybinds()
	var gamepad_binds = VW.Settings.get_gamepad_binds()
	runner.assert_true(int(keybinds.get("reset_action", -1)) == KEY_R, "Settings defaults reset_action keyboard bind to KEY_R")
	runner.assert_true(int(gamepad_binds.get("reset_action", -1)) == JOY_BUTTON_Y, "Settings defaults reset_action gamepad bind to JOY_BUTTON_Y")
	runner.assert_true(int(keybinds.get("quick_bid", -1)) == KEY_C, "Settings defaults quick_bid keyboard bind to KEY_C")
	runner.assert_true(int(gamepad_binds.get("quick_bid", -1)) == JOY_BUTTON_X, "Settings defaults quick_bid gamepad bind to JOY_BUTTON_X")
	runner.assert_true(int(keybinds.get("pass_action", -1)) == KEY_P, "Settings defaults pass_action keyboard bind to KEY_P")
	runner.assert_true(int(gamepad_binds.get("pass_action", -1)) == JOY_BUTTON_B, "Settings defaults pass_action gamepad bind to JOY_BUTTON_B")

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

func _test_file_logging_and_clean_shutdown(runner):
	runner.assert_true(bool(ProjectSettings.get_setting("debug/file_logging/enable_file_logging", false)), "Project settings enable Godot file logging")
	runner.assert_true(not VW.get_tree().is_auto_accept_quit(), "VW disables auto_accept_quit for coordinated clean exit")

	var test_log_path = "user://logs/test_session.log"
	var opened = VW.Log.open_log_file(test_log_path)
	runner.assert_true(opened and VW.Log.is_file_logging_active(), "VW.Log opens session log file")
	VW.Log.info("platform_test_info_line")
	var first_warn = VW.Log.warn("platform_test_warn_line")
	var duplicate_warn = VW.Log.warn("platform_test_warn_line")
	VW.Log.error("platform_test_error_line")
	runner.assert_true(first_warn and not duplicate_warn, "VW.Log deduplicates repeated warnings")

	var prepared_first = VW.prepare_for_shutdown("test_close_request")
	var prepared_second = VW.prepare_for_shutdown("test_close_request_duplicate")
	runner.assert_true(prepared_first and not prepared_second, "VW.prepare_for_shutdown runs once and guards against re-entry")
	runner.assert_true(VW.is_shutting_down(), "VW marks shutting down state during cleanup")
	runner.assert_true(VW.Network.mode == VW.Network.Mode.NONE, "Shutdown stops active network peers")

	VW.Log.close()
	var log_reader = FileAccess.open(test_log_path, FileAccess.READ)
	var log_contents = log_reader.get_as_text() if log_reader != null else ""
	if log_reader != null:
		log_reader.close()
	runner.assert_true(log_contents.contains("platform_test_info_line"), "Session log file contains info entries")
	runner.assert_true(log_contents.contains("platform_test_warn_line"), "Session log file contains warn entries")
	runner.assert_true(log_contents.contains("platform_test_error_line"), "Session log file contains error entries")
	runner.assert_true(log_contents.contains("Shutdown requested (test_close_request)"), "Session log file records shutdown sequence")
	if FileAccess.file_exists(test_log_path):
		DirAccess.remove_absolute(test_log_path)
	VW.reset()
	VW.Settings.load()
	VW.Database.load_all()

func _test_match_timestamps_persistence(runner):
	var previous_active_game = VW.GameLibrary.active_game
	var match_state = VW.GameLibrary.create_new_game({
		title = "Timestamp Test Match",
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var game_id = str(match_state.get("game_id", ""))
	runner.assert_true(int(match_state.get("created_at", 0)) > 0, "Created match stores created_at timestamp")
	runner.assert_true(int(match_state.get("last_action_at", 0)) >= int(match_state.get("created_at", 0)), "Created match initializes last_action_at timestamp")

	var historical_timestamp = 1700000000
	match_state["created_at"] = historical_timestamp
	match_state["last_action_at"] = historical_timestamp
	VW.GameLibrary.save_active_game(false)
	runner.assert_true(int(match_state.get("last_action_at", 0)) == historical_timestamp, "Non-action save preserves last_action_at")

	var seat_index = GameEngine.active_seat(match_state)
	var first_plant = int(match_state.actual_market[0])
	var action_result = GameEngine.submit_player_action(match_state, seat_index, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = first_plant }, false)
	runner.assert_true(bool(action_result.get("accepted", false)), "Selecting plant for auction succeeds for timestamp test")
	VW.GameLibrary.save_active_game(true)
	var updated_last_action = int(match_state.get("last_action_at", 0))
	runner.assert_true(int(match_state.get("created_at", 0)) == historical_timestamp, "Action commit preserves original created_at")
	runner.assert_true(updated_last_action > historical_timestamp, "Action commit updates last_action_at")

	VW.GameLibrary.active_game = null
	var reloaded_game = VW.GameLibrary.resume_game(game_id)
	runner.assert_true(reloaded_game != null, "Saved match reloads cleanly")
	runner.assert_true(int(reloaded_game.get("created_at", 0)) == historical_timestamp, "Persisted created_at survives reload")
	runner.assert_true(int(reloaded_game.get("last_action_at", 0)) == updated_last_action, "Persisted last_action_at survives reload")

	var saved_list = VW.GameLibrary.list_saved_games()
	var found_entry = null
	for entry in saved_list:
		if str(entry.get("game_id", "")) == game_id:
			found_entry = entry
			break
	runner.assert_true(found_entry != null and int(found_entry.get("created_at", 0)) == historical_timestamp and int(found_entry.get("last_action_at", 0)) == updated_last_action, "list_saved_games exposes persisted created_at and last_action_at")

	VW.GameLibrary.delete_saved_game(game_id)
	VW.GameLibrary.active_game = previous_active_game
