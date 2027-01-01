extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")

func run(runner):
	await _test_modal_blocks_shoulder_tabs_and_panel_hotkeys(runner)
	await _test_end_game_modal_cancel_and_tab_bar_up(runner)
	await _test_non_focusable_scroll_containers(runner)
	await _test_settings_keyboard_rebind_gamepad_cancel(runner)
	await _test_bureaucracy_move_mode_cancel_focus(runner)
	await _test_mouse_opened_dialog_switches_to_gamepad(runner)

func _wait_frames(root_node, frame_count = 2):
	for _frame_index in range(frame_count):
		await root_node.get_tree().process_frame

func _push_action(root_node, action_name):
	var viewport = root_node.get_viewport()
	var press_event = InputEventAction.new()
	press_event.action = action_name
	press_event.pressed = true
	viewport.push_input(press_event)
	var release_event = InputEventAction.new()
	release_event.action = action_name
	release_event.pressed = false
	viewport.push_input(release_event)

func _test_modal_blocks_shoulder_tabs_and_panel_hotkeys(runner):
	VW.Chrome.set_gamepad_active(true)
	var state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "human" },
			{ player_name = "Bob", color = "blue", control_mode = "human" }
		]
	})
	var saved_id = str(state.get("game_id", ""))
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
	runner.get_tree().root.add_child(board)
	VW.Chrome.push_focus_scope(board)
	await _wait_frames(runner, 3)

	var active_seat = GameEngine.active_seat(state)
	state.phase = 4
	state.players[active_seat].elektro = 100
	board._game_state = state
	board._refresh_all()
	board._tab_container.current_tab = 0
	await _wait_frames(runner, 2)

	var target_city_id = ""
	for city_id in board._map_view._city_buttons.keys():
		if not board._map_view._city_buttons[city_id].disabled:
			target_city_id = city_id
			break
	board._map_view._toggle_stage_city(target_city_id)
	await _wait_frames(runner, 1)
	runner.assert_true(board._map_view._staged_cities.has(target_city_id), "MapBoardView stages city before opening ActionLogModal")

	board._toggle_action_log_modal()
	await _wait_frames(runner, 2)
	runner.assert_true(board._action_log_modal.visible, "ActionLogModal opens on HostBoard")

	_push_action(runner, "next_panel")
	await _wait_frames(runner, 2)
	var focus_after_shoulder = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(board._tab_container.current_tab == 0, "next_panel does not switch HostBoard tabs while ActionLogModal is open")
	runner.assert_true(focus_after_shoulder != null and board._action_log_modal.is_ancestor_of(focus_after_shoulder), "next_panel does not steal focus out of ActionLogModal")

	_push_action(runner, "reset_action")
	_push_action(runner, "quick_bid")
	await _wait_frames(runner, 2)
	runner.assert_true(board._map_view._staged_cities.has(target_city_id), "reset_action and quick_bid do not leak through ActionLogModal to MapBoardView")
	runner.assert_true(int(board._game_state.get("phase", 0)) == 4, "ActionLogModal prevents underlying purchase action from advancing phase")

	board._action_log_modal.close_modal()
	await _wait_frames(runner, 1)
	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_end_game_modal_cancel_and_tab_bar_up(runner):
	VW.Chrome.set_gamepad_active(true)
	var state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "human" },
			{ player_name = "Bob", color = "blue", control_mode = "human" }
		]
	})
	var saved_id = str(state.get("game_id", ""))
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
	runner.get_tree().root.add_child(board)
	VW.Chrome.push_focus_scope(board)
	await _wait_frames(runner, 3)

	var tab_bar = board._tab_container.get_tab_bar()
	board._tab_container.current_tab = board._tab_container.get_tab_count() - 1
	await _wait_frames(runner, 2)
	tab_bar.grab_focus()
	await _wait_frames(runner, 1)
	_push_action(runner, "ui_up")
	await _wait_frames(runner, 2)
	var top_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(top_focus == board._action_log_button or top_focus == board._undo_button, "Pressing ui_up from rightmost HostBoard TabBar tab reaches top status bar button")

	state["finished"] = true
	state["standings"] = [
		{ player_name = "Alice", powered_cities = 15, elektro = 80, built_cities = 17 },
		{ player_name = "Bob", powered_cities = 12, elektro = 50, built_cities = 14 }
	]
	board._game_state = state
	board._refresh_all()
	await _wait_frames(runner, 2)
	runner.assert_true(board._end_game_modal != null and board._end_game_modal.visible, "EndGameStandingsModal opens when match is finished")

	_push_action(runner, "next_panel")
	await _wait_frames(runner, 1)
	var modal_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(modal_focus != null and board._end_game_modal.is_ancestor_of(modal_focus), "next_panel does not steal focus out of EndGameStandingsModal")

	_push_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not board._end_game_modal.visible, "ui_cancel dismisses EndGameStandingsModal to Inspect Board")
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == board._standings_toggle_button, "Dismissing EndGameStandingsModal via ui_cancel focuses Show Standings button")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_non_focusable_scroll_containers(runner):
	VW.Chrome.set_gamepad_active(true)
	var state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "human" },
			{ player_name = "Robot 1", color = "blue", control_mode = "automa_robots" }
		]
	})
	var saved_id = str(state.get("game_id", ""))
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_TOP_LEFT)
	board.size = Vector2(960, 460)
	runner.get_tree().root.add_child(board)
	VW.Chrome.push_focus_scope(board)
	await _wait_frames(runner, 3)

	board._tab_container.current_tab = 4
	await _wait_frames(runner, 2)
	var player_tabs = board._player_strip._player_tabs
	for tab_index in range(player_tabs.get_tab_count()):
		var tab_node = player_tabs.get_tab_control(tab_index)
		if int(tab_node.get_meta("seat_index", -1)) == 1:
			player_tabs.current_tab = tab_index
			break
	await _wait_frames(runner, 2)
	var inner_tab_bar = player_tabs.get_tab_bar()
	var robot_scroll = player_tabs.get_current_tab_control()
	inner_tab_bar.grab_focus()
	await _wait_frames(runner, 1)

	_push_action(runner, "ui_down")
	await _wait_frames(runner, 2)
	runner.assert_true(robot_scroll.scroll_vertical > 0, "ui_down scrolls overflowing PlayerSummaryStrip Robot tab")

	_push_action(runner, "ui_up")
	await _wait_frames(runner, 2)
	runner.assert_true(robot_scroll.scroll_vertical == 0 and runner.get_viewport().gui_get_focus_owner() == inner_tab_bar, "ui_up scrolls PlayerSummaryStrip back to top before leaving inner TabBar")

	_push_action(runner, "ui_up")
	await _wait_frames(runner, 2)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == board._tab_container.get_tab_bar(), "ui_up at top of PlayerSummaryStrip returns focus to outer HostBoard TabBar")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

	var MatchSetup = load("res://script/scene/game/match_setup.gd")
	var setup_scene = MatchSetup.new()
	setup_scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	setup_scene.size = Vector2(720, 360)
	runner.get_tree().root.add_child(setup_scene)
	VW.Chrome.push_focus_scope(setup_scene)
	await _wait_frames(runner, 3)
	setup_scene._panel.custom_minimum_size = Vector2(720, 320)
	setup_scene._panel.size = Vector2(720, 320)

	setup_scene.go_to_step(MatchSetup.STEP_REGIONS)
	await _wait_frames(runner, 2)
	setup_scene._regions_step.auto_select_regions()
	await _wait_frames(runner, 1)
	setup_scene.go_to_step(MatchSetup.STEP_CONFIRM)
	await _wait_frames(runner, 3)

	var confirm_scroll = setup_scene._confirm_step._scroll_container
	setup_scene._next_button.grab_focus()
	await _wait_frames(runner, 1)
	_push_action(runner, "ui_down")
	await _wait_frames(runner, 2)
	runner.assert_true(confirm_scroll.scroll_vertical > 0, "ui_down from Start Match scrolls overflowing SetupConfirmStep summary")
	_push_action(runner, "ui_up")
	await _wait_frames(runner, 2)
	runner.assert_true(confirm_scroll.scroll_vertical == 0, "ui_up from Start Match scrolls SetupConfirmStep summary back up")

	VW.Chrome.pop_focus_scope(setup_scene)
	setup_scene.queue_free()
	await _wait_frames(runner, 2)

func _test_settings_keyboard_rebind_gamepad_cancel(runner):
	VW.Chrome.set_gamepad_active(true)
	var SettingsMenu = load("res://script/scene/game/settings_menu.gd")
	var menu = SettingsMenu.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.size = Vector2(1280, 720)
	runner.get_tree().root.add_child(menu)
	VW.Chrome.push_focus_scope(menu)
	await _wait_frames(runner, 3)

	menu._tab_container.current_tab = 1
	await _wait_frames(runner, 2)
	menu._on_bind_button_pressed("quick_bid", "keyboard")
	runner.assert_true(menu._listening_action == "quick_bid" and menu._listening_mode == "keyboard", "SettingsMenu enters keyboard rebind listening mode")

	var joy_cancel = InputEventJoypadButton.new()
	joy_cancel.button_index = JOY_BUTTON_B
	joy_cancel.pressed = true
	runner.get_viewport().push_input(joy_cancel)
	await _wait_frames(runner, 2)
	runner.assert_true(menu._listening_action == null and menu._listening_mode == "", "Gamepad cancel button exits keyboard rebind listening mode in SettingsMenu")

	VW.Chrome.pop_focus_scope(menu)
	menu.queue_free()
	await _wait_frames(runner, 2)

func _test_bureaucracy_move_mode_cancel_focus(runner):
	VW.Chrome.set_gamepad_active(true)
	var state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "human" },
			{ player_name = "Bob", color = "blue", control_mode = "human" }
		]
	})
	var saved_id = str(state.get("game_id", ""))
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var board = HostBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
	runner.get_tree().root.add_child(board)
	VW.Chrome.push_focus_scope(board)
	await _wait_frames(runner, 3)

	var active_seat = GameEngine.active_seat(state)
	state.phase = 5
	state.players[active_seat].plants = [4, 8]
	state.players[active_seat].built_cities = ["berlin"]
	state.players[active_seat].plant_resources = { "4": ["coal", "coal"], "8": [] }
	state.players[active_seat].stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
	board._game_state = state
	board._refresh_all()
	board._tab_container.current_tab = 3
	await _wait_frames(runner, 2)

	var bureaucracy = board._bureaucracy_panel
	var source_card = bureaucracy._plant_cards.get(4, null)
	var source_pip = source_card.get_pip_control(0) if source_card != null else null
	runner.assert_true(source_pip is Button, "BureaucracyPanel exposes interactive source pip for movable coal")
	if source_pip is Button:
		source_pip.grab_focus()
		await _wait_frames(runner, 1)
		source_pip.pressed.emit()
		await _wait_frames(runner, 1)
		runner.assert_true(bureaucracy._pending_move_source != null, "Activating movable pip enters Bureaucracy move mode")
		var active_pip = bureaucracy._plant_cards[4].get_pip_control(0)
		active_pip.pressed.emit()
		await _wait_frames(runner, 2)
		var focus_after_cancel = runner.get_viewport().gui_get_focus_owner()
		runner.assert_true(bureaucracy._pending_move_source == null, "Re-activating source pip cancels Bureaucracy move mode")
		runner.assert_true(focus_after_cancel != null and VW.Chrome.is_control_focusable(focus_after_cancel) and bureaucracy.is_ancestor_of(focus_after_cancel), "Canceling Bureaucracy move mode retains valid focus inside BureaucracyPanel")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_mouse_opened_dialog_switches_to_gamepad(runner):
	VW.Chrome.set_gamepad_active(false)
	var MainMenu = load("res://script/scene/game/main_menu.gd")
	var menu = MainMenu.new()
	runner.get_tree().root.add_child(menu)
	VW.Chrome.push_focus_scope(menu)
	await _wait_frames(runner, 3)

	menu._on_delete_pressed("nonexistent_mouse_dialog_id", "Mouse Match")
	await _wait_frames(runner, 3)
	var focus_manager = VW.Chrome.get_focus_manager()
	var dialog = menu._delete_dialog
	runner.assert_true(dialog != null and dialog.visible, "DeleteConfirmDialog opens while gamepad is inactive")
	runner.assert_true(focus_manager._subwindow_target == dialog, "FocusManager hooks subwindow input even when dialog opens via mouse")
	runner.assert_true(not focus_manager._subwindow_overlay.visible, "Subwindow focus overlay stays hidden while gamepad is inactive")

	var pad_button = InputEventJoypadButton.new()
	pad_button.button_index = JOY_BUTTON_DPAD_RIGHT
	pad_button.pressed = true
	dialog.window_input.emit(pad_button)
	await _wait_frames(runner, 2)
	runner.assert_true(VW.Chrome.is_gamepad_active(), "Gamepad input inside mouse-opened ConfirmationDialog activates gamepad mode")
	runner.assert_true(focus_manager._subwindow_overlay.visible, "Subwindow focus overlay becomes visible after switching to gamepad in dialog")

	dialog.canceled.emit()
	await _wait_frames(runner, 2)
	VW.Chrome.pop_focus_scope(menu)
	menu.queue_free()
	await _wait_frames(runner, 2)
