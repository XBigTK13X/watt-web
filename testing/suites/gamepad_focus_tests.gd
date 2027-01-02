extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")

func run(runner):
	await _test_chrome_focus_helpers_and_line_edit(runner)
	await _test_settings_menu_focus_and_cancel(runner)
	await _test_main_menu_saved_game_focus(runner)
	await _test_match_setup_line_edit_and_region_cancel(runner)
	await _test_host_board_tabs_and_panels(runner)
	await _test_bureaucracy_focus_retention_and_overlay(runner)
	await _test_map_plaques_non_focusable_reticle_and_hotkeys(runner)
	await _test_map_zoom_focal_points_and_stable_pan(runner)
	await _test_host_turn_progression_restores_focus_on_same_phase(runner)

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

func _press_single_ui_action(root_node, action_name):
	var event = InputEventAction.new()
	event.action = action_name
	event.pressed = true
	root_node.get_viewport().push_input(event)
	var release = InputEventAction.new()
	release.action = action_name
	release.pressed = false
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
	menu._tab_bar.grab_focus()
	await _wait_frames(runner, 1)

	_press_single_ui_action(runner, "ui_down")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == menu._gamepad_icon_style_selector, "SETTINGS_MENU ui_down from TabBar focuses Controller Icons selector on Input Settings tab")

	var reached_binding = false
	for _step in range(18):
		var focus_owner = runner.get_viewport().gui_get_focus_owner()
		if focus_owner != null and (menu._keybind_buttons.values().has(focus_owner) or menu._gamepad_buttons.values().has(focus_owner)):
			reached_binding = true
			break
		_press_single_ui_action(runner, "ui_down")
		await _wait_frames(runner, 1)
	runner.assert_true(reached_binding, "SETTINGS_MENU ui_down traverses into keybind/gamepad binding buttons on Input Settings tab")

	_press_single_ui_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == menu._gamepad_icon_style_selector, "SETTINGS_MENU ui_up from first Input Settings binding returns to Controller Icons selector")

	_press_single_ui_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == menu._tab_bar, "SETTINGS_MENU ui_up from Controller Icons selector returns to TabBar")

	await _check_scrolled_bindings_up(runner, menu, menu._keybind_buttons, "keyboard")
	await _check_scrolled_bindings_up(runner, menu, menu._gamepad_buttons, "gamepad")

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

func _check_scrolled_bindings_up(runner, menu, buttons, column):
	var scroll = menu._tab_container.get_current_tab_control()
	var actions = VW.Settings.get_all_bindable_actions()
	buttons[actions.back()].grab_focus()
	await _wait_frames(runner)
	runner.assert_true(scroll.scroll_vertical > 0, "SETTINGS_MENU last " + column + " binding scrolls the list")
	for action_index in range(actions.size() - 2, -1, -1):
		_press_single_ui_action(runner, "ui_up")
		await _wait_frames(runner, 1)
		var action_name = actions[action_index]
		var expected_button = buttons[action_name]
		runner.assert_true(expected_button.has_focus(), "SETTINGS_MENU ui_up reaches " + column + " binding " + action_name)
		if not expected_button.has_focus():
			return

	_press_single_ui_action(runner, "ui_up")
	await _wait_frames(runner)
	runner.assert_true(menu._gamepad_icon_style_selector.has_focus() and scroll.scroll_vertical == 0, "SETTINGS_MENU ui_up from top " + column + " binding reveals and focuses Controller Icons")
	_press_single_ui_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(menu._tab_bar.has_focus(), "SETTINGS_MENU ui_up from revealed Controller Icons returns to TabBar")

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

	runner.assert_true(setup._seats_step.seat_rows.size() > 0, "MATCH_SETUP builds seat rows")
	if setup._seats_step.seat_rows.size() > 0:
		var name_input = setup._seats_step.seat_rows[0].name_input
		name_input.grab_focus()
		await _wait_frames(runner, 2)
		runner.assert_true(not name_input.is_editing(), "MATCH_SETUP LineEdit does not auto-enter edit() in gamepad mode")
		_press_ui_action(runner, "ui_right")
		await _wait_frames(runner, 2)
		var after_right = runner.get_viewport().gui_get_focus_owner()
		runner.assert_true(after_right != name_input, "MATCH_SETUP LineEdit allows ui_right traversal out when not editing")

	var seats_option = setup._seats_step.seats_option
	seats_option.select(seats_option.get_item_index(2))
	seats_option.item_selected.emit(seats_option.selected)
	setup._map_step.select_map("germany", false)
	setup.go_to_step(MatchSetup.STEP_REGIONS)
	await _wait_frames(runner, 2)
	runner.assert_true(setup._regions_step.visible, "MATCH_SETUP opens region picker step")
	runner.assert_true(setup._regions_step.region_picker_map != null, "MATCH_SETUP region picker includes map preview")
	runner.assert_true(setup._regions_step.status_label.text.find("0 / 3") >= 0, "MATCH_SETUP region picker starts at 0 / 3")
	runner.assert_true(setup._next_button.disabled, "MATCH_SETUP Next button disabled until enough regions enabled")

	var region_one_button = setup._regions_step.region_buttons["region_1"]
	var region_two_button = setup._regions_step.region_buttons["region_2"]
	var region_four_button = setup._regions_step.region_buttons["region_4"]
	var region_five_button = setup._regions_step.region_buttons["region_5"]
	var region_six_button = setup._regions_step.region_buttons["region_6"]

	region_one_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(setup._regions_step.chosen_regions == ["region_1"], "MATCH_SETUP enables first region regardless")
	runner.assert_true(setup._regions_step.status_label.text.find("1 / 3") >= 0, "MATCH_SETUP updates status to 1 / 3")

	region_six_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(not region_six_button.button_pressed and setup._regions_step.chosen_regions.size() == 1, "MATCH_SETUP blocks non-adjacent region")
	runner.assert_true(setup._regions_step.warning_label.text != "", "MATCH_SETUP shows warning for non-adjacent region")

	region_two_button.button_pressed = true
	region_four_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(setup._regions_step.chosen_regions.size() == 3, "MATCH_SETUP enables adjacent regions up to required count")
	runner.assert_true(setup._regions_step.status_label.text.find("3 / 3") >= 0, "MATCH_SETUP updates status to 3 / 3")
	runner.assert_true(not setup._next_button.disabled, "MATCH_SETUP enables Next button when enough regions selected")

	region_five_button.button_pressed = true
	await _wait_frames(runner, 1)
	runner.assert_true(not region_five_button.button_pressed and setup._regions_step.chosen_regions.size() == 3, "MATCH_SETUP blocks selecting beyond required region count")

	setup._on_next_pressed()
	await _wait_frames(runner, 2)
	runner.assert_true(setup._confirm_step.visible, "MATCH_SETUP advances from Region Picker to Confirm")

	_press_single_ui_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not setup._confirm_step.visible and setup._regions_step.visible, "MATCH_SETUP ui_cancel steps back from Confirm to Regions")

	_press_single_ui_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not setup._regions_step.visible and setup._deck_step.visible, "MATCH_SETUP ui_cancel steps back from Regions to Deck")

	_press_single_ui_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not setup._deck_step.visible and setup._map_step.visible, "MATCH_SETUP ui_cancel steps back from Deck to Map")

	_press_single_ui_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not setup._map_step.visible and setup._ruleset_step.visible, "MATCH_SETUP ui_cancel steps back from Map to Ruleset")

	_press_single_ui_action(runner, "ui_cancel")
	await _wait_frames(runner, 2)
	runner.assert_true(not setup._ruleset_step.visible and setup._seats_step.visible, "MATCH_SETUP ui_cancel steps back from Ruleset to Seats")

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
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.size = Vector2(1280, 720)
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
	runner.assert_true(board._map_view._done_button.visible, "MapBoardView keeps Pass button in bottom cart bar")
	runner.assert_true(not ("_city_list_panel" in board._map_view), "MapBoardView no longer creates a left city list column")
	runner.assert_true(board._map_view._canvas.focus_mode == Control.FOCUS_NONE, "MapCanvasView root has FOCUS_NONE")

	var disabled_plaque_ok = true
	for city_btn in board._map_view._city_buttons.values():
		if city_btn.disabled and city_btn.focus_mode != Control.FOCUS_NONE:
			disabled_plaque_ok = false
	runner.assert_true(disabled_plaque_ok, "MapBoardView disabled city plaques have FOCUS_NONE")

	runner.assert_true(board._rules_log_tab._log_container == null, "HostBoard System tab excludes action log container")
	runner.assert_true(board._action_log_button != null and is_instance_valid(board._action_log_button), "HostBoard header includes Action Log button")
	runner.assert_true(not board._action_log_modal.visible, "ActionLogModal starts hidden")

	board._action_log_button.emit_signal("pressed")
	await _wait_frames(runner, 2)
	runner.assert_true(board._action_log_modal.visible, "Action Log button opens ActionLogModal")
	runner.assert_true(board._action_log_modal._scroll_container.scroll_vertical == 0, "ActionLogModal scrollbar starts at top")
	runner.assert_true(board._action_log_modal.position.y >= board._status_bar.get_global_rect().end.y - 1.0, "ActionLogModal starts below top header")

	var l2_press = InputEventJoypadMotion.new()
	l2_press.axis = JOY_AXIS_TRIGGER_LEFT
	l2_press.axis_value = 0.9
	board._unhandled_input(l2_press)
	await _wait_frames(runner, 1)
	runner.assert_true(not board._action_log_modal.visible, "L2 trigger closes ActionLogModal when open")

	var l2_release = InputEventJoypadMotion.new()
	l2_release.axis = JOY_AXIS_TRIGGER_LEFT
	l2_release.axis_value = 0.0
	board._unhandled_input(l2_release)
	board._unhandled_input(l2_press)
	await _wait_frames(runner, 2)
	runner.assert_true(board._action_log_modal.visible, "L2 trigger reopens ActionLogModal")
	runner.assert_true(board._action_log_modal._scroll_container.scroll_vertical == 0, "ActionLogModal resets scrollbar to top on reopen")
	board._action_log_modal.close_modal()
	await _wait_frames(runner, 1)

	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_bureaucracy_focus_retention_and_overlay(runner):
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
	state.players[active_seat].plants = [4]
	state.players[active_seat].built_cities = ["berlin"]
	state.players[active_seat].stored_resources = { coal = 4, oil = 0, garbage = 0, uranium = 0 }
	board._game_state = state
	board._refresh_all()
	board._tab_container.current_tab = 3
	await _wait_frames(runner, 2)

	var bureaucracy = board._bureaucracy_panel
	var focus_manager = VW.Chrome.get_focus_manager()
	var plant_button = bureaucracy._plant_buttons.get(4, null)
	runner.assert_true(plant_button != null and is_instance_valid(plant_button), "BureaucracyPanel builds focusable card button for plant #4")
	plant_button.grab_focus()
	await _wait_frames(runner, 1)
	plant_button.pressed.emit()
	await _wait_frames(runner, 2)

	var rebuilt_button = bureaucracy._plant_buttons.get(4, null)
	runner.assert_true(rebuilt_button != null and runner.get_viewport().gui_get_focus_owner() == rebuilt_button, "Toggling plant in BureaucracyPanel retains focus on the rebuilt plant card button")
	runner.assert_true(focus_manager._focus_overlay.visible, "Focus overlay remains visible after toggling plant in BureaucracyPanel")

	_press_ui_action(runner, "ui_down")
	await _wait_frames(runner, 2)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == bureaucracy._clear_button, "ui_down from plant card lands on Reset button in BureaucracyPanel")
	runner.assert_true(focus_manager._focus_overlay.visible, "Focus overlay is visible on BureaucracyPanel Reset button")

	var right_press = InputEventAction.new()
	right_press.action = "ui_right"
	right_press.pressed = true
	runner.get_viewport().push_input(right_press)
	var right_release = InputEventAction.new()
	right_release.action = "ui_right"
	right_release.pressed = false
	runner.get_viewport().push_input(right_release)
	await _wait_frames(runner, 2)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == bureaucracy._power_button, "ui_right from Reset lands on Power button in BureaucracyPanel")
	runner.assert_true(focus_manager._focus_overlay.visible, "Focus overlay is visible on BureaucracyPanel Power button")

	bureaucracy._clear_button.pressed.emit()
	await _wait_frames(runner, 2)
	var after_clear_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(after_clear_focus != null and after_clear_focus != bureaucracy._clear_button and VW.Chrome.is_control_focusable(after_clear_focus), "Pressing Reset in BureaucracyPanel moves focus cleanly to a valid focusable control")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_map_plaques_non_focusable_reticle_and_hotkeys(runner):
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

	var map_view = board._map_view
	var all_plaques_non_focusable = true
	for city_button in map_view._city_buttons.values():
		if city_button.focus_mode != Control.FOCUS_NONE:
			all_plaques_non_focusable = false
			break
	runner.assert_true(all_plaques_non_focusable, "All MapBoardView city plaques have FOCUS_NONE")
	runner.assert_true(map_view._reticle_overlay != null and map_view._reticle_overlay.get_index() > map_view._canvas.get_index() and map_view._reticle_overlay.z_index > 0, "MapBoardView reticle overlay renders above canvas and city plaques")

	var ClientMapView = load("res://script/instance/ui/client_map_view.gd")
	var client_map = ClientMapView.new()
	runner.get_tree().root.add_child(client_map)
	await _wait_frames(runner, 2)
	var germany_map = VW.Database.get_map("germany")
	client_map.set_state(germany_map, { phase = 4, step = 1, active_regions = state.active_regions, city_occupancy = {}, players = state.players }, 0, true)
	await _wait_frames(runner, 2)
	var client_plaques_non_focusable = true
	for city_button in client_map._city_buttons.values():
		if city_button.focus_mode != Control.FOCUS_NONE:
			client_plaques_non_focusable = false
			break
	runner.assert_true(client_plaques_non_focusable, "All ClientMapView city plaques have FOCUS_NONE")
	runner.assert_true(client_map._reticle_overlay != null and client_map._reticle_overlay.get_index() > client_map._canvas.get_index() and client_map._reticle_overlay.z_index > 0, "ClientMapView reticle overlay renders above canvas")
	VW.Chrome.push_focus_scope(client_map)
	var client_origin = client_map._camera_offset
	_move_stick(JOY_AXIS_LEFT_X, -0.8)
	client_map._process(0.2)
	_move_stick(JOY_AXIS_LEFT_X, 0.0)
	runner.assert_true(client_map._camera_offset.x > client_origin.x, "Left stick pans the client map")
	var client_zoom = client_map._camera_zoom
	_move_stick(JOY_AXIS_RIGHT_Y, -0.8)
	client_map._process(0.2)
	_move_stick(JOY_AXIS_RIGHT_Y, 0.0)
	runner.assert_true(client_map._camera_zoom > client_zoom, "Right stick zooms the client map")
	VW.Chrome.pop_focus_scope(client_map)
	client_map.queue_free()

	var target_city_id = ""
	for city_id in map_view._city_buttons.keys():
		if not map_view._city_buttons[city_id].disabled:
			target_city_id = city_id
			break
	runner.assert_true(target_city_id != "", "Phase 4 map has at least one buildable city")
	var target_city = germany_map.cities.get(target_city_id, null)
	map_view._done_button.grab_focus()
	await _wait_frames(runner, 1)

	VW.Chrome.set_gamepad_active(false)
	await _wait_frames(runner, 1)
	runner.assert_true(not map_view._reticle_overlay.reticle_visible, "MapBoardView hides target reticle when gamepad is inactive")

	VW.Chrome.set_gamepad_active(true)
	await _wait_frames(runner, 1)
	runner.assert_true(map_view._reticle_overlay.reticle_visible, "MapBoardView shows target reticle when gamepad is active")

	map_view._map_reticle_active = true
	map_view._done_button.release_focus()
	map_view._cursor_world_pos = target_city.position
	map_view._update_hovered_city_from_cursor()
	map_view._sync_reticle_overlay()
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == null, "Reticle mode clears UI focus")
	runner.assert_true(map_view._get_reticle_screen_position().distance_to(map_view._get_visible_map_center()) < 1.0, "Reticle mode centers reticle on visible map area")
	runner.assert_true(map_view._hovered_city_id == target_city_id, "Reticle cursor over buildable city sets hovered city")

	_press_ui_action(runner, "confirm_action")
	await _wait_frames(runner, 1)
	runner.assert_true(map_view._staged_cities.has(target_city_id), "confirm_action in reticle mode stages hovered city")
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == null, "confirm_action in reticle mode does not steal UI focus")

	_press_ui_action(runner, "ui_down")
	await _wait_frames(runner, 2)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() != null and not map_view._map_reticle_active, "Directional input exits reticle mode and restores UI focus")

	runner.assert_true(map_view._reset_cart_button.text.begins_with("Reset"), "MapBoardView reset button uses Reset label")
	runner.assert_true(map_view._purchase_button.text.begins_with("Purchase"), "MapBoardView purchase button uses Purchase label")
	runner.assert_true(map_view._done_button.text.begins_with("Pass"), "MapBoardView pass button uses Pass label")
	runner.assert_true(board._resource_market_panel._clear_button.text.begins_with("Reset"), "ResourceMarketPanel reset button uses Reset label")
	runner.assert_true(board._resource_market_panel._purchase_button.text.begins_with("Purchase"), "ResourceMarketPanel purchase button uses Purchase label")
	runner.assert_true(board._resource_market_panel._pass_button.text.begins_with("Pass"), "ResourceMarketPanel pass button uses Pass label")
	runner.assert_true(board._bureaucracy_panel._clear_button.text.begins_with("Reset"), "BureaucracyPanel reset button uses Reset label")
	runner.assert_true(board._bureaucracy_panel._power_button.text.begins_with("Power"), "BureaucracyPanel power button uses Power label")
	runner.assert_true(board._bureaucracy_panel._pass_button.text.begins_with("Pass"), "BureaucracyPanel pass button uses Pass label")
	runner.assert_true(board._plant_market_panel._pass_phase_button.text.begins_with("Pass"), "PlantMarketPanel pass phase button uses Pass label")

	_press_ui_action(runner, "reset_action")
	await _wait_frames(runner, 1)
	runner.assert_true(map_view._staged_cities.is_empty(), "reset_action hotkey clears staged cities in MapBoardView")

	var gamepad_pass_event = InputEventJoypadButton.new()
	gamepad_pass_event.button_index = JOY_BUTTON_B
	gamepad_pass_event.pressed = true
	runner.get_viewport().push_input(gamepad_pass_event)
	await _wait_frames(runner, 2)
	runner.assert_true(int(board._game_state.get("phase", 4)) == 5, "Gamepad JOY_BUTTON_B triggers pass_action in Phase 4")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _move_stick(axis, value):
	var motion = InputEventJoypadMotion.new()
	motion.device = 2
	motion.axis = axis
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func _test_map_zoom_focal_points_and_stable_pan(runner):
	VW.Chrome.set_gamepad_active(true)
	var focus_manager = VW.Chrome.get_focus_manager()
	focus_manager.reset_left_stick_state()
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

	var map_view = board._map_view
	var germany_map = VW.Database.get_map("germany")
	var berlin_city = germany_map.cities.get("berlin", null)
	var hamburg_city = germany_map.cities.get("hamburg", null)

	VW.Chrome.set_gamepad_active(false)
	await _wait_frames(runner, 1)
	var mouse_focal_point = Vector2(760.0, 310.0)
	var world_under_mouse_before = (mouse_focal_point - map_view._camera_offset) / max(0.01, map_view._camera_zoom)
	var zoom_before_mouse = map_view._camera_zoom
	var wheel_up_event = InputEventMouseButton.new()
	wheel_up_event.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up_event.pressed = true
	wheel_up_event.position = mouse_focal_point
	map_view._gui_input(wheel_up_event)
	var screen_after_wheel_up = world_under_mouse_before * map_view._camera_zoom + map_view._camera_offset
	runner.assert_true(
		map_view._camera_zoom > zoom_before_mouse and screen_after_wheel_up.distance_to(mouse_focal_point) < 0.5,
		"Mouse wheel scroll up zooms with current mouse position as focal point"
	)
	var wheel_down_event = InputEventMouseButton.new()
	wheel_down_event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down_event.pressed = true
	wheel_down_event.position = mouse_focal_point
	map_view._gui_input(wheel_down_event)
	var screen_after_wheel_down = world_under_mouse_before * map_view._camera_zoom + map_view._camera_offset
	runner.assert_true(
		is_equal_approx(map_view._camera_zoom, zoom_before_mouse) and screen_after_wheel_down.distance_to(mouse_focal_point) < 0.5,
		"Mouse wheel scroll down zooms out with current mouse position as focal point"
	)

	var drag_origin = map_view._camera_offset
	var mouse_button = InputEventMouseButton.new()
	mouse_button.button_index = MOUSE_BUTTON_LEFT
	mouse_button.pressed = true
	mouse_button.position = mouse_focal_point
	map_view._gui_input(mouse_button)
	var drag = InputEventMouseMotion.new()
	drag.position = mouse_focal_point + Vector2(32, 48)
	map_view._gui_input(drag)
	mouse_button.pressed = false
	map_view._gui_input(mouse_button)
	runner.assert_true(map_view._camera_offset == drag_origin + Vector2(32, 48) and not map_view._dragging, "Map Pan defaults to left click and drag")

	map_view._done_button.grab_focus()
	var pan_origin = map_view._camera_offset
	_move_stick(JOY_AXIS_LEFT_X, 0.7)
	_move_stick(JOY_AXIS_LEFT_Y, 0.6)
	runner.assert_true(map_view._done_button.has_focus(), "Map Pan does not navigate away from the focused control before panning")
	var initial_screen_delta = map_view.world_to_screen(hamburg_city.position) - map_view.world_to_screen(berlin_city.position)
	var all_pan_steps_stable = true
	for _pan_step in range(6):
		map_view._process(0.016)
		var render_offset = map_view.get_render_camera_offset()
		var current_screen_delta = map_view.world_to_screen(hamburg_city.position) - map_view.world_to_screen(berlin_city.position)
		if map_view._canvas.position != render_offset or render_offset != map_view._camera_offset.round() or current_screen_delta != initial_screen_delta:
			all_pan_steps_stable = false
			break
	_move_stick(JOY_AXIS_LEFT_X, 0.0)
	_move_stick(JOY_AXIS_LEFT_Y, 0.0)
	runner.assert_true(map_view._camera_offset.x < pan_origin.x and map_view._camera_offset.y < pan_origin.y and is_equal_approx(map_view._camera_zoom, zoom_before_mouse), "Left stick pans both axes without zooming")
	runner.assert_true(all_pan_steps_stable, "Left-stick map panning uses integer-snapped render transforms with invariant city/connection screen deltas")
	runner.assert_true(map_view._map_reticle_active and map_view._reticle_overlay.reticle_visible and runner.get_viewport().gui_get_focus_owner() == null, "Left-stick panning activates gamepad target reticle and releases UI focus")

	var zoom_before = map_view._camera_zoom
	var reticle_focal_point = map_view._get_reticle_screen_position()
	var world_under_reticle_before = (reticle_focal_point - map_view._camera_offset) / max(0.01, map_view._camera_zoom)
	_move_stick(JOY_AXIS_RIGHT_Y, -0.85)
	map_view._process(0.2)
	runner.assert_true(map_view._map_reticle_active and runner.get_viewport().gui_get_focus_owner() == null, "Right stick vertical on map view does not steal UI focus")
	var zoom_after_in = map_view._camera_zoom
	var reticle_screen_after_in = world_under_reticle_before * map_view._camera_zoom + map_view._camera_offset
	runner.assert_true(
		zoom_after_in > zoom_before and reticle_screen_after_in.distance_to(reticle_focal_point) < 0.5,
		"Gamepad right stick up zooms in around the target focal point"
	)

	_move_stick(JOY_AXIS_RIGHT_Y, 0.85)
	map_view._process(0.2)
	var reticle_screen_after_out = world_under_reticle_before * map_view._camera_zoom + map_view._camera_offset
	runner.assert_true(
		map_view._camera_zoom < zoom_after_in and reticle_screen_after_out.distance_to(reticle_focal_point) < 0.5,
		"Gamepad right stick down zooms out around the target focal point"
	)

	_move_stick(JOY_AXIS_RIGHT_Y, 0.0)
	focus_manager.reset_left_stick_state()

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_host_turn_progression_restores_focus_on_same_phase(runner):
	const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
	VW.Chrome.set_gamepad_active(true)
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var state = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var saved_id = str(state.get("game_id", ""))
	state.phase = 2
	state.round_number = 1
	state.turn_order = [0, 1]
	state.active_turn_position = 0
	var board = HostBoard.new()
	board.size = Vector2(1280, 720)
	runner.get_tree().root.add_child(board)
	VW.Chrome.push_focus_scope(board)
	await _wait_frames(runner, 3)

	board._tab_container.current_tab = 1
	await _wait_frames(runner, 2)
	var first_market_slot = board._plant_market_panel._actual_row.get_child(0)
	var first_market_card = first_market_slot.get_meta("card_button", first_market_slot)
	first_market_card.grab_focus()
	await _wait_frames(runner, 1)
	board._commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = int(state.actual_market[0]) })
	await _wait_frames(runner, 2)
	var auction_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(
		auction_focus != null
		and VW.Chrome.is_control_focusable(auction_focus)
		and board._plant_market_panel.is_ancestor_of(auction_focus),
		"HostBoard restores valid non-null focus inside PlantMarketPanel when Phase 2 auction progresses to next player"
	)

	state.auction = { active = false }
	state.phase = 3
	state.turn_order = [0, 1]
	state.active_turn_position = 1
	state.players[0].plants = [4]
	state.players[1].plants = [5]
	board._last_phase = 3
	board._last_turn_seat = GameEngine.active_seat(state)
	board._tab_container.current_tab = 2
	board._refresh_all()
	await _wait_frames(runner, 2)
	board._resource_market_panel._pass_button.grab_focus()
	await _wait_frames(runner, 1)
	board._commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})
	await _wait_frames(runner, 2)
	var resource_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(
		int(state.get("phase", 0)) == 3
		and resource_focus != null
		and VW.Chrome.is_control_focusable(resource_focus)
		and board._resource_market_panel.is_ancestor_of(resource_focus),
		"HostBoard restores valid non-null focus inside ResourceMarketPanel when Phase 3 turn advances"
	)

	state.phase = 4
	state.turn_order = [0, 1]
	state.active_turn_position = 1
	board._last_phase = 4
	board._last_turn_seat = GameEngine.active_seat(state)
	board._tab_container.current_tab = 0
	board._refresh_all()
	await _wait_frames(runner, 2)
	board._map_view._done_button.grab_focus()
	await _wait_frames(runner, 1)
	board._commit_local_action(NetworkProtocol.ACTION_PASS_PHASE, {})
	await _wait_frames(runner, 2)
	var map_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(
		int(state.get("phase", 0)) == 4
		and map_focus != null
		and VW.Chrome.is_control_focusable(map_focus)
		and board._map_view.is_ancestor_of(map_focus),
		"HostBoard restores valid non-null focus inside MapBoardView when Phase 4 turn advances"
	)

	state.phase = 5
	state.turn_order = [0, 1]
	state.active_turn_position = 0
	state.players[0].plants = [4]
	state.players[0].built_cities = ["berlin"]
	state.players[0].plant_resources = { "4": ["coal", "coal"] }
	state.players[0].stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
	state.players[1].plants = [5]
	state.players[1].built_cities = ["hamburg"]
	state.players[1].plant_resources = { "5": ["oil", "oil"] }
	state.players[1].stored_resources = { coal = 0, oil = 2, garbage = 0, uranium = 0 }
	board._last_phase = 5
	board._last_turn_seat = GameEngine.active_seat(state)
	board._tab_container.current_tab = 3
	board._refresh_all()
	await _wait_frames(runner, 2)
	board._bureaucracy_panel._on_plant_toggled(4)
	board._bureaucracy_panel._power_button.grab_focus()
	await _wait_frames(runner, 1)
	var bureaucracy_result = board._commit_local_action(NetworkProtocol.ACTION_POWER_PLANTS, { plants = [4] })
	await _wait_frames(runner, 2)
	var bureaucracy_focus = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(
		bool(bureaucracy_result.get("accepted", false))
		and int(state.get("phase", 0)) == 5
		and bureaucracy_focus != null
		and VW.Chrome.is_control_focusable(bureaucracy_focus)
		and board._bureaucracy_panel.is_ancestor_of(bureaucracy_focus),
		"HostBoard restores valid non-null focus inside BureaucracyPanel when Phase 5 turn advances (res=" + str(bureaucracy_result) + ", focus=" + str(bureaucracy_focus) + ")"
	)

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)
