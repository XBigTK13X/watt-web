extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")

func run(runner):
	await _test_chrome_focus_helpers_and_line_edit(runner)
	await _test_settings_menu_focus_and_cancel(runner)
	await _test_main_menu_saved_game_focus(runner)
	await _test_match_setup_line_edit_and_region_cancel(runner)
	await _test_host_board_tabs_and_panels(runner)

func _press_ui_action(root_node, action_name):
	var event = InputEventAction.new()
	event.action = action_name
	event.pressed = true
	Input.parse_input_event(event)
	root_node.get_viewport().push_input(event)
	var release = InputEventAction.new()
	release.action = action_name
	release.pressed = false
	Input.parse_input_event(release)
	root_node.get_viewport().push_input(release)

func _wait_frames(root_node, count = 2):
	for _step in range(count):
		await root_node.get_tree().process_frame

func _test_chrome_focus_helpers_and_line_edit(runner):
	VW.Chrome.set_gamepad_active(true)
	var scroll = ScrollContainer.new()
	VW.Chrome.configure_scroll_container(scroll, false, true)
	runner.assert_true(scroll.follow_focus, "configure_scroll_container enables follow_focus")

	var btn = VW.Chrome.styled_button("Test", 14)
	VW.Chrome.pass_drag_to_scroll(btn)
	runner.assert_true(btn.focus_mode == Control.FOCUS_ALL, "pass_drag_to_scroll preserves FOCUS_ALL")
	runner.assert_true(btn.mouse_filter == Control.MOUSE_FILTER_PASS, "pass_drag_to_scroll sets MOUSE_FILTER_PASS")
	scroll.free()
	btn.free()

func _test_settings_menu_focus_and_cancel(runner):
	VW.Chrome.set_gamepad_active(true)
	var SettingsMenu = load("res://script/scene/game/settings_menu.gd")
	var menu = SettingsMenu.new()
	runner.get_tree().root.add_child(menu)
	await _wait_frames(runner, 3)

	runner.assert_true(menu._tab_container.get_tab_count() == 2, "SETTINGS_MENU has two tabs")
	runner.assert_true(menu._tab_container.current_tab == 0, "SETTINGS_MENU starts on Game Settings tab")
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == menu._fullscreen_toggle, "SETTINGS_MENU starts with focus on Game Settings first control")

	var reached_footer = false
	for _step in range(12):
		var focus_owner = runner.get_viewport().gui_get_focus_owner()
		if focus_owner == menu._cycle_music_button or focus_owner == menu._reset_button or focus_owner == menu._back_button:
			reached_footer = true
			break
		_press_ui_action(runner, "ui_down")
		await _wait_frames(runner, 1)
	runner.assert_true(reached_footer, "SETTINGS_MENU ui_down traverses Game Settings tab to footer")
	runner.assert_true(menu._cycle_music_button.focus_mode == Control.FOCUS_ALL, "SETTINGS_MENU Cycle Music button has FOCUS_ALL")

	menu._fullscreen_toggle.grab_focus()
	await _wait_frames(runner, 1)
	_press_ui_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == menu._tab_bar, "SETTINGS_MENU ui_up from first Game Settings control returns to TabBar")

	_press_ui_action(runner, "ui_down")
	await _wait_frames(runner, 1)
	var after_tab_down = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(after_tab_down != null and menu._tab_container.get_current_tab_control().is_ancestor_of(after_tab_down), "SETTINGS_MENU ui_down from TabBar enters Game Settings tab")

	_press_ui_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	_press_ui_action(runner, "ui_right")
	await _wait_frames(runner, 1)
	runner.assert_true(menu._tab_container.current_tab == 1, "SETTINGS_MENU ui_right on TabBar switches to Input Settings tab")

	var reached_binding = false
	for _step in range(18):
		var focus_owner = runner.get_viewport().gui_get_focus_owner()
		if focus_owner != null and (menu._keybind_buttons.values().has(focus_owner) or menu._gamepad_buttons.values().has(focus_owner)):
			reached_binding = true
			break
		_press_ui_action(runner, "ui_down")
		await _wait_frames(runner, 1)
	runner.assert_true(reached_binding, "SETTINGS_MENU ui_down traverses into keybind/gamepad binding buttons on Input Settings tab")

	_press_ui_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == menu._tab_bar, "SETTINGS_MENU ui_up from first Input Settings binding returns to TabBar")

	_press_ui_action(runner, "ui_left")
	await _wait_frames(runner, 1)
	runner.assert_true(menu._tab_container.current_tab == 0, "SETTINGS_MENU ui_left on TabBar switches back to Game Settings tab")
	var final_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(final_focus != null and final_focus.is_visible_in_tree(), "SETTINGS_MENU focus remains valid and visible after switching tabs")

	var all_bindings_focusable = true
	for key_btn in menu._keybind_buttons.values():
		if key_btn.focus_mode != Control.FOCUS_ALL:
			all_bindings_focusable = false
	for pad_btn in menu._gamepad_buttons.values():
		if pad_btn.focus_mode != Control.FOCUS_ALL:
			all_bindings_focusable = false
	runner.assert_true(all_bindings_focusable, "SETTINGS_MENU all keyboard and gamepad binding buttons have FOCUS_ALL")

	menu.queue_free()
	await _wait_frames(runner, 2)

func _test_main_menu_saved_game_focus(runner):
	VW.Chrome.set_gamepad_active(true)
	var MainMenu = load("res://script/scene/game/main_menu.gd")
	var state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "human" },
			{ player_name = "Bob", color = "blue", control_mode = "human" }
		]
	})
	var saved_id = str(state.get("game_id", ""))
	VW.GameLibrary.suspend_active_game()
	var menu = MainMenu.new()
	runner.get_tree().root.add_child(menu)
	await _wait_frames(runner, 3)

	runner.assert_true(menu._game_rows.size() > 0, "MAIN_MENU lists saved game row")
	if menu._game_rows.size() > 0:
		var row = menu._game_rows[0]
		runner.assert_true(row.resume_button.focus_mode == Control.FOCUS_ALL, "MAIN_MENU saved game Resume button has FOCUS_ALL")
		runner.assert_true(row.delete_button.focus_mode == Control.FOCUS_ALL, "MAIN_MENU saved game Delete button has FOCUS_ALL")

	menu.queue_free()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_match_setup_line_edit_and_region_cancel(runner):
	VW.Chrome.set_gamepad_active(true)
	var MatchSetup = load("res://script/scene/game/match_setup.gd")
	var setup = MatchSetup.new()
	runner.get_tree().root.add_child(setup)
	await _wait_frames(runner, 3)

	runner.assert_true(setup._seat_rows.size() > 0, "MATCH_SETUP builds seat rows")
	if setup._seat_rows.size() > 0:
		var name_input = setup._seat_rows[0].name_input
		name_input.grab_focus()
		await _wait_frames(runner, 2)
		runner.assert_true(not name_input.is_editing(), "MATCH_SETUP LineEdit does not auto-enter edit() in gamepad mode")
		_press_ui_action(runner, "ui_right")
		await _wait_frames(runner, 2)
		var after_right = runner.get_viewport().gui_get_focus_owner()
		runner.assert_true(after_right != name_input, "MATCH_SETUP LineEdit allows ui_right traversal out when not editing")

	setup._open_region_picker("germany", 2)
	await _wait_frames(runner, 2)
	runner.assert_true(setup._region_picker_box.visible, "MATCH_SETUP opens region picker")
	runner.assert_true(setup._region_picker_map != null, "MATCH_SETUP region picker includes map preview")
	runner.assert_true(setup._region_picker_status.text.find("0 / 3") >= 0, "MATCH_SETUP region picker starts at 0 / 3")
	runner.assert_true(setup._launch_match_button.disabled, "MATCH_SETUP launch button disabled until enough regions enabled")

	var region_one_button = setup._region_buttons["region_1"]
	var region_two_button = setup._region_buttons["region_2"]
	var region_four_button = setup._region_buttons["region_4"]
	var region_five_button = setup._region_buttons["region_5"]
	var region_six_button = setup._region_buttons["region_6"]

	region_one_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(setup._chosen_regions == ["region_1"], "MATCH_SETUP enables first region regardless")
	runner.assert_true(setup._region_picker_status.text.find("1 / 3") >= 0, "MATCH_SETUP updates status to 1 / 3")

	region_six_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(not region_six_button.button_pressed and setup._chosen_regions.size() == 1, "MATCH_SETUP blocks non-adjacent region")
	runner.assert_true(setup._region_picker_warning.text != "", "MATCH_SETUP shows warning for non-adjacent region")

	region_two_button.button_pressed = true
	region_four_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(setup._chosen_regions.size() == 3, "MATCH_SETUP enables adjacent regions up to required count")
	runner.assert_true(setup._region_picker_status.text.find("3 / 3") >= 0, "MATCH_SETUP updates status to 3 / 3")
	runner.assert_true(not setup._launch_match_button.disabled, "MATCH_SETUP enables launch button when enough regions selected")

	region_five_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(not region_five_button.button_pressed and setup._chosen_regions.size() == 3, "MATCH_SETUP blocks selecting beyond required region count")

	_press_ui_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not setup._region_picker_box.visible and setup._setup_box.visible, "MATCH_SETUP ui_cancel steps back from Region Picker to Setup")

	setup.queue_free()
	await _wait_frames(runner, 2)

func _test_host_board_tabs_and_panels(runner):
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
	runner.get_tree().root.add_child(board)
	await _wait_frames(runner, 3)

	var all_tabs_valid_focus = true
	for _tab_step in range(board._tab_container.get_tab_count()):
		_press_ui_action(runner, "next_panel")
		await _wait_frames(runner, 2)
		var owner = runner.get_viewport().gui_get_focus_owner()
		if owner == null or not is_instance_valid(owner) or not owner.is_visible_in_tree():
			all_tabs_valid_focus = false
	runner.assert_true(all_tabs_valid_focus, "HOST_BOARD switching tabs with next_panel never leaves focus null or hidden")

	board._tab_container.current_tab = 1
	await _wait_frames(runner, 2)
	var clickable_cards_focusable = true
	for card_num in state.get("actual_market", []):
		var card_node = board._plant_market_panel._plant_cards.get(int(card_num), null)
		if card_node != null and not card_node.disabled and card_node.focus_mode != Control.FOCUS_ALL:
			clickable_cards_focusable = false
	runner.assert_true(clickable_cards_focusable, "PlantMarketPanel clickable actual market cards have FOCUS_ALL")
	state.round_number = 2
	board._game_state = state
	board._refresh_all()
	await _wait_frames(runner, 2)
	runner.assert_true(not board._phase_action_button.visible, "HostBoard hides top-right Pass Phase 2 button in Phase 2")
	runner.assert_true(board._plant_market_panel._pass_phase_button.visible and board._plant_market_panel._pass_phase_button.focus_mode == Control.FOCUS_ALL, "PlantMarketPanel shows focusable Pass Phase 2 button in Round 2+")
	state.round_number = 1

	state.phase = 3
	var active_seat = GameEngine.active_seat(state)
	state.players[active_seat].plants = [3]
	board._resource_market_panel.set_state(state)
	await _wait_frames(runner, 2)
	var oil_btn = board._resource_market_panel._track_grid.find_child("row_button_oil", true, false)
	var uranium_btn = board._resource_market_panel._track_grid.find_child("row_button_uranium", true, false)
	runner.assert_true(oil_btn != null and oil_btn.focus_mode == Control.FOCUS_ALL, "ResourceMarketPanel enabled row button has FOCUS_ALL")
	runner.assert_true(uranium_btn != null and uranium_btn.focus_mode == Control.FOCUS_NONE, "ResourceMarketPanel disabled row button has FOCUS_NONE")

	state.phase = 4
	board._game_state = state
	board._refresh_all()
	board._tab_container.current_tab = 0
	var active_player = state.players[active_seat]
	active_player.built_cities = ["berlin"]
	board._map_view.set_state(VW.Database.get_map("germany"), state)
	await _wait_frames(runner, 2)
	runner.assert_true(not board._phase_action_button.visible, "HostBoard hides top-right Finish Building button in Phase 4")
	runner.assert_true(board._map_view._done_button.visible, "MapBoardView keeps Done Building button in bottom cart bar")
	runner.assert_true(board._map_view._city_list_panel.visible, "MapBoardView left city list column is always visible")
	runner.assert_true(board._map_view._canvas.focus_mode == Control.FOCUS_NONE, "MapCanvasView root has FOCUS_NONE")
	var city_list_focusable = board._map_view._city_list_box.get_child_count() > 0
	var list_sorted = true
	var excludes_built = true
	var previous_name = ""
	for child in board._map_view._city_list_box.get_children():
		if child.focus_mode != Control.FOCUS_ALL:
			city_list_focusable = false
		var cid = str(child.get_meta("city_id", ""))
		if cid == "berlin":
			excludes_built = false
		var city_obj = VW.Database.get_map("germany").cities.get(cid, null)
		if city_obj != null:
			if previous_name != "" and previous_name.naturalnocasecmp_to(str(city_obj.name)) > 0:
				list_sorted = false
			previous_name = str(city_obj.name)
	runner.assert_true(city_list_focusable, "MapBoardView City List entries have FOCUS_ALL")
	runner.assert_true(list_sorted, "MapBoardView City List entries are alphabetically sorted")
	runner.assert_true(excludes_built, "MapBoardView City List excludes cities built by viewing player")

	var disabled_plaque_ok = true
	for city_btn in board._map_view._city_buttons.values():
		if city_btn.disabled and city_btn.focus_mode != Control.FOCUS_NONE:
			disabled_plaque_ok = false
	runner.assert_true(disabled_plaque_ok, "MapBoardView disabled city plaques have FOCUS_NONE")

	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)
