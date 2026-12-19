extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")

func run(runner):
	await _test_spatial_row_boundary_no_drift(runner)
	await _test_spatial_shuffled_tree_order(runner)
	await _test_spatial_perpendicular_beats_diagonal(runner)
	await _test_spatial_scroll_container_offscreen(runner)
	await _test_modal_focus_scope_isolation_and_restore(runner)
	await _test_pointer_and_touch_sync_across_scenes(runner)
	await _test_settings_slider_and_tabs_spatial(runner)
	await _test_host_board_panels_spatial(runner)
	await _test_subwindow_focus_overlay(runner)
	await _test_plant_market_tab_down_focuses_leftmost(runner)
	await _test_left_stick_deadzone_and_repeat_throttling(runner)
	await _test_restore_focus_skips_queued_deletion_controls(runner)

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

func _push_mouse_click(root_node, screen_position):
	var viewport = root_node.get_viewport()
	var press_event = InputEventMouseButton.new()
	press_event.button_index = MOUSE_BUTTON_LEFT
	press_event.pressed = true
	press_event.position = screen_position
	press_event.global_position = screen_position
	viewport.push_input(press_event)
	var release_event = InputEventMouseButton.new()
	release_event.button_index = MOUSE_BUTTON_LEFT
	release_event.pressed = false
	release_event.position = screen_position
	release_event.global_position = screen_position
	viewport.push_input(release_event)

func _push_touch_press(root_node, screen_position):
	var viewport = root_node.get_viewport()
	var touch_event = InputEventScreenTouch.new()
	touch_event.index = 0
	touch_event.pressed = true
	touch_event.position = screen_position
	viewport.push_input(touch_event)
	var release_event = InputEventScreenTouch.new()
	release_event.index = 0
	release_event.pressed = false
	release_event.position = screen_position
	viewport.push_input(release_event)

func _make_positioned_button(label_text, position_value, size_value = Vector2(100, 40)):
	var button = Button.new()
	button.text = label_text
	button.position = position_value
	button.size = size_value
	button.focus_mode = Control.FOCUS_ALL
	return button

func _test_spatial_row_boundary_no_drift(runner):
	VW.Chrome.set_gamepad_active(true)
	var container = Control.new()
	container.size = Vector2(800, 600)
	runner.get_tree().root.add_child(container)

	var row1_right = _make_positioned_button("R1C3", Vector2(300, 60))
	var row2_left = _make_positioned_button("R2C1", Vector2(100, 160))
	var row2_right = _make_positioned_button("R2C2", Vector2(260, 160))
	var row3_right = _make_positioned_button("R3C3", Vector2(300, 260))

	container.add_child(row1_right)
	container.add_child(row2_left)
	container.add_child(row2_right)
	container.add_child(row3_right)
	VW.Chrome.push_focus_scope(container)
	await _wait_frames(runner, 2)

	row2_right.grab_focus()
	await _wait_frames(runner, 1)
	_push_action(runner, "ui_right")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == row2_right, "Spatial solver keeps focus on rightmost control of Row 2 instead of drifting to Row 1 or Row 3")

	VW.Chrome.pop_focus_scope(container)
	container.queue_free()
	await _wait_frames(runner, 2)

func _test_spatial_shuffled_tree_order(runner):
	VW.Chrome.set_gamepad_active(true)
	var container = Control.new()
	container.size = Vector2(800, 600)
	runner.get_tree().root.add_child(container)

	var top_left = _make_positioned_button("TL", Vector2(100, 100))
	var top_right = _make_positioned_button("TR", Vector2(300, 100))
	var bottom_left = _make_positioned_button("BL", Vector2(100, 220))
	var bottom_right = _make_positioned_button("BR", Vector2(300, 220))

	container.add_child(bottom_right)
	container.add_child(top_left)
	container.add_child(bottom_left)
	container.add_child(top_right)
	VW.Chrome.push_focus_scope(container)
	await _wait_frames(runner, 2)

	top_left.grab_focus()
	await _wait_frames(runner, 1)
	_push_action(runner, "ui_right")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == top_right, "Spatial solver moves right by coordinates despite shuffled tree order")

	_push_action(runner, "ui_down")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == bottom_right, "Spatial solver moves down by coordinates despite shuffled tree order")

	_push_action(runner, "ui_left")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == bottom_left, "Spatial solver moves left by coordinates despite shuffled tree order")

	_push_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == top_left, "Spatial solver moves up by coordinates despite shuffled tree order")

	VW.Chrome.pop_focus_scope(container)
	container.queue_free()
	await _wait_frames(runner, 2)

func _test_spatial_perpendicular_beats_diagonal(runner):
	VW.Chrome.set_gamepad_active(true)
	var container = Control.new()
	container.size = Vector2(800, 600)
	runner.get_tree().root.add_child(container)

	var source_button = _make_positioned_button("Source", Vector2(100, 200))
	var diagonal_button = _make_positioned_button("Diagonal", Vector2(220, 120))
	var aligned_button = _make_positioned_button("Aligned", Vector2(320, 200))

	container.add_child(source_button)
	container.add_child(diagonal_button)
	container.add_child(aligned_button)
	VW.Chrome.push_focus_scope(container)
	await _wait_frames(runner, 2)

	source_button.grab_focus()
	await _wait_frames(runner, 1)
	_push_action(runner, "ui_right")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == aligned_button, "Spatial solver prefers perpendicularly aligned control over closer diagonal control")

	VW.Chrome.pop_focus_scope(container)
	container.queue_free()
	await _wait_frames(runner, 2)

func _test_spatial_scroll_container_offscreen(runner):
	VW.Chrome.set_gamepad_active(true)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(60, 60)
	scroll.size = Vector2(260, 140)
	VW.Chrome.configure_scroll_container(scroll, false, true)
	runner.get_tree().root.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	var buttons = []
	for item_index in range(8):
		var button = Button.new()
		button.text = "Item " + str(item_index)
		button.custom_minimum_size = Vector2(220, 44)
		button.focus_mode = Control.FOCUS_ALL
		vbox.add_child(button)
		buttons.append(button)

	VW.Chrome.push_focus_scope(scroll)
	await _wait_frames(runner, 2)
	buttons[0].grab_focus()
	await _wait_frames(runner, 1)

	for _step in range(7):
		_push_action(runner, "ui_down")
		await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[7], "Spatial solver reaches off-screen items inside shared ScrollContainer via ui_down")

	for _step in range(7):
		_push_action(runner, "ui_up")
		await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[0], "Spatial solver returns to top item inside shared ScrollContainer via ui_up")

	VW.Chrome.pop_focus_scope(scroll)
	scroll.queue_free()
	await _wait_frames(runner, 2)

func _test_modal_focus_scope_isolation_and_restore(runner):
	VW.Chrome.set_gamepad_active(true)
	var root_box = Control.new()
	root_box.size = Vector2(800, 600)
	runner.get_tree().root.add_child(root_box)

	var background_left = _make_positioned_button("BgLeft", Vector2(80, 200))
	var background_right = _make_positioned_button("BgRight", Vector2(560, 200))
	root_box.add_child(background_left)
	root_box.add_child(background_right)

	var modal_panel = PanelContainer.new()
	modal_panel.position = Vector2(240, 160)
	modal_panel.size = Vector2(240, 140)
	var modal_button = _make_positioned_button("ModalBtn", Vector2(260, 200))
	modal_panel.add_child(modal_button)
	root_box.add_child(modal_panel)
	await _wait_frames(runner, 2)

	background_left.grab_focus()
	await _wait_frames(runner, 1)

	VW.Chrome.push_focus_scope(modal_panel, background_left)
	modal_button.grab_focus()
	await _wait_frames(runner, 1)

	_push_action(runner, "ui_right")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == modal_button, "Active modal focus scope prevents ui_right from leaving modal")

	_push_action(runner, "ui_left")
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == modal_button, "Active modal focus scope prevents ui_left from leaving modal")

	VW.Chrome.pop_focus_scope(modal_panel)
	await _wait_frames(runner, 2)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == background_left, "pop_focus_scope restores previous focus control")

	root_box.queue_free()
	await _wait_frames(runner, 2)

func _test_pointer_and_touch_sync_across_scenes(runner):
	var focus_manager = VW.Chrome.get_focus_manager()
	var viewport = runner.get_viewport()

	var MainMenu = load("res://script/scene/game/main_menu.gd")
	var main_menu = MainMenu.new()
	runner.get_tree().root.add_child(main_menu)
	await _wait_frames(runner, 3)

	var settings_button = main_menu._settings_button
	_push_mouse_click(runner, focus_manager.effective_global_rect(settings_button).get_center())
	await _wait_frames(runner, 1)
	runner.assert_true(viewport.gui_get_focus_owner() == settings_button, "Rule 1: Mouse click on MAIN_MENU Settings button sets focus owner")
	runner.assert_true(not VW.Chrome.is_gamepad_active(), "Rule 1: Mouse click switches gamepad_active to false")

	_push_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	runner.assert_true(viewport.gui_get_focus_owner() == main_menu._join_button, "Rule 1: Subsequent ui_up moves from mouse-clicked MAIN_MENU button")

	_push_mouse_click(runner, Vector2(4, 4))
	await _wait_frames(runner, 1)
	runner.assert_true(viewport.gui_get_focus_owner() == main_menu._join_button, "Rule 1: Clicking empty background preserves current focus owner")
	main_menu.queue_free()
	await _wait_frames(runner, 2)

	var MatchSetup = load("res://script/scene/game/match_setup.gd")
	var setup = MatchSetup.new()
	runner.get_tree().root.add_child(setup)
	await _wait_frames(runner, 3)

	VW.Chrome.set_gamepad_active(true)
	var name_input = setup._seat_rows[0].name_input
	_push_mouse_click(runner, focus_manager.effective_global_rect(name_input).get_center())
	await _wait_frames(runner, 2)
	runner.assert_true(viewport.gui_get_focus_owner() == name_input, "Rule 1: Mouse click on LineEdit while gamepad_active focuses LineEdit")
	runner.assert_true(name_input.is_editing(), "Rule 1: Mouse click on LineEdit enters editing mode cleanly")

	_push_touch_press(runner, focus_manager.effective_global_rect(setup._launch_match_button).get_center())
	await _wait_frames(runner, 1)
	runner.assert_true(viewport.gui_get_focus_owner() == setup._launch_match_button, "Rule 1: Touch press on MATCH_SETUP button sets focus owner")
	setup.queue_free()
	await _wait_frames(runner, 2)

	var SettingsMenu = load("res://script/scene/game/settings_menu.gd")
	var settings_menu = SettingsMenu.new()
	runner.get_tree().root.add_child(settings_menu)
	await _wait_frames(runner, 3)

	var tab_bar = settings_menu._tab_bar
	var tab_rect = tab_bar.get_tab_rect(1)
	var canvas_transform = tab_bar.get_global_transform_with_canvas()
	var second_tab_center = Rect2(canvas_transform * tab_rect.position, tab_rect.size * canvas_transform.get_scale()).get_center()
	_push_mouse_click(runner, second_tab_center)
	await _wait_frames(runner, 2)
	runner.assert_true(viewport.gui_get_focus_owner() == tab_bar, "Rule 1: Clicking SETTINGS_MENU TabBar tab keeps focus on TabBar")
	settings_menu.queue_free()
	await _wait_frames(runner, 2)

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

	var host_tab_bar = board._tab_container.get_tab_bar()
	var market_tab_rect = host_tab_bar.get_tab_rect(1)
	var host_tab_transform = host_tab_bar.get_global_transform_with_canvas()
	var market_tab_center = Rect2(host_tab_transform * market_tab_rect.position, market_tab_rect.size * host_tab_transform.get_scale()).get_center()
	_push_mouse_click(runner, market_tab_center)
	await _wait_frames(runner, 2)
	runner.assert_true(board._tab_container.current_tab == 1, "Rule 1: Clicking HOST_BOARD Plant Market tab switches to Plant Market")
	runner.assert_true(viewport.gui_get_focus_owner() == host_tab_bar, "Rule 1: Clicking HOST_BOARD TabBar tab keeps focus on TabBar")

	var active_seat = GameEngine.active_seat(state)
	state.phase = 3
	state.players[active_seat].plants = [3]
	board._game_state = state
	board._refresh_all()
	board._tab_container.current_tab = 2
	await _wait_frames(runner, 2)

	var oil_row_button = board._resource_market_panel._track_grid.find_child("row_button_oil", true, false)
	_push_mouse_click(runner, focus_manager.effective_global_rect(oil_row_button).get_center())
	await _wait_frames(runner, 2)
	runner.assert_true(viewport.gui_get_focus_owner() == oil_row_button, "Rule 1: Clicking ResourceTrackGrid row focuses that row button")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_settings_slider_and_tabs_spatial(runner):
	VW.Chrome.set_gamepad_active(true)
	var SettingsMenu = load("res://script/scene/game/settings_menu.gd")
	var menu = SettingsMenu.new()
	runner.get_tree().root.add_child(menu)
	await _wait_frames(runner, 3)

	var sliders = menu.find_children("*", "HSlider", true, false)
	runner.assert_true(sliders.size() > 0, "SETTINGS_MENU contains HSlider controls")
	if sliders.size() > 0:
		var slider = sliders[0]
		slider.grab_focus()
		await _wait_frames(runner, 1)
		var initial_value = slider.value
		_push_action(runner, "ui_left")
		await _wait_frames(runner, 1)
		runner.assert_true(slider.value < initial_value, "SETTINGS_MENU HSlider adjusts value on ui_left")
		runner.assert_true(runner.get_viewport().gui_get_focus_owner() == slider, "SETTINGS_MENU HSlider keeps focus during ui_left")
		_push_action(runner, "ui_up")
		await _wait_frames(runner, 1)
		runner.assert_true(runner.get_viewport().gui_get_focus_owner() != slider, "SETTINGS_MENU HSlider moves spatially on ui_up")

	menu.queue_free()
	await _wait_frames(runner, 2)

func _test_host_board_panels_spatial(runner):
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

	board._tab_container.current_tab = 1
	await _wait_frames(runner, 2)
	var market_cards = []
	for plant_number in state.get("actual_market", []):
		var card_node = board._plant_market_panel._plant_cards.get(int(plant_number), null)
		if card_node != null and not card_node.disabled:
			market_cards.append(card_node)
	runner.assert_true(market_cards.size() >= 2, "HOST_BOARD Plant Market has multiple focusable cards")
	if market_cards.size() >= 2:
		var focus_manager = VW.Chrome.get_focus_manager()
		var first_rect = focus_manager.effective_global_rect(market_cards[0])
		var second_rect = focus_manager.effective_global_rect(market_cards[1])
		var move_action = "ui_right" if second_rect.get_center().x > first_rect.get_center().x and abs(second_rect.get_center().y - first_rect.get_center().y) < first_rect.size.y * 0.5 else "ui_down"
		market_cards[0].grab_focus()
		await _wait_frames(runner, 1)
		_push_action(runner, move_action)
		await _wait_frames(runner, 1)
		runner.assert_true(runner.get_viewport().gui_get_focus_owner() == market_cards[1], "HOST_BOARD Plant Market navigates spatially between cards without focus_neighbor_*")

	var active_seat = GameEngine.active_seat(state)
	state.phase = 5
	state.players[active_seat].plants = [3, 4]
	state.players[active_seat].built_cities = ["berlin", "hamburg"]
	state.players[active_seat].stored_resources = { coal = 4, oil = 4, garbage = 0, uranium = 0 }
	board._game_state = state
	board._refresh_all()
	board._tab_container.current_tab = 3
	await _wait_frames(runner, 2)

	var pass_button = board._bureaucracy_panel._pass_button
	pass_button.grab_focus()
	await _wait_frames(runner, 1)
	_push_action(runner, "ui_up")
	await _wait_frames(runner, 1)
	var after_bureaucracy_up = runner.get_viewport().gui_get_focus_owner()
	runner.assert_true(after_bureaucracy_up != null and after_bureaucracy_up != pass_button, "HOST_BOARD Bureaucracy ui_up navigates spatially from footer")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _test_subwindow_focus_overlay(runner):
	var MainMenu = load("res://script/scene/game/main_menu.gd")
	var menu = MainMenu.new()
	runner.get_tree().root.add_child(menu)
	VW.Chrome.push_focus_scope(menu)
	await _wait_frames(runner, 3)

	VW.Chrome.set_gamepad_active(true)
	menu._on_delete_pressed("nonexistent_test_id", "Test Match")
	await _wait_frames(runner, 3)

	var focus_manager = VW.Chrome.get_focus_manager()
	var subwindow = menu._delete_dialog
	runner.assert_true(subwindow != null and subwindow.visible, "DeleteConfirmDialog is visible when opened")
	runner.assert_true(focus_manager._subwindow_overlay != null and is_instance_valid(focus_manager._subwindow_overlay) and focus_manager._subwindow_overlay.visible, "FocusManager shows subwindow focus overlay on ConfirmationDialog")
	runner.assert_true(not focus_manager._focus_overlay.visible, "FocusManager hides main viewport overlay while subwindow overlay is active")

	var dialog_focus = subwindow.gui_get_focus_owner()
	if dialog_focus != null:
		var button_rect = focus_manager.effective_global_rect(dialog_focus)
		var overlay_rect = Rect2(focus_manager._subwindow_overlay.position, focus_manager._subwindow_overlay.size)
		runner.assert_true(overlay_rect.encloses(button_rect), "Subwindow focus overlay encloses the focused dialog button")

	subwindow.canceled.emit()
	await _wait_frames(runner, 3)
	runner.assert_true(focus_manager._subwindow_overlay == null or not is_instance_valid(focus_manager._subwindow_overlay) or not focus_manager._subwindow_overlay.visible, "Subwindow focus overlay hides/cleans up after dialog closes")

	VW.Chrome.pop_focus_scope(menu)
	menu.queue_free()
	await _wait_frames(runner, 2)

func _test_plant_market_tab_down_focuses_leftmost(runner):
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

	board._tab_container.current_tab = 1
	await _wait_frames(runner, 2)
	var tab_bar = board._tab_container.get_tab_bar()
	tab_bar.grab_focus()
	await _wait_frames(runner, 1)

	_push_action(runner, "ui_down")
	await _wait_frames(runner, 2)

	var focus_manager = VW.Chrome.get_focus_manager()
	var focused = runner.get_viewport().gui_get_focus_owner()
	var leftmost_card = null
	var leftmost_x = INF
	for plant_number in state.get("actual_market", []):
		var card_node = board._plant_market_panel._plant_cards.get(int(plant_number), null)
		if card_node != null and not card_node.disabled:
			var card_x = focus_manager.effective_global_rect(card_node).position.x
			if card_x < leftmost_x:
				leftmost_x = card_x
				leftmost_card = card_node
	runner.assert_true(focused != null and focused == leftmost_card, "Pressing ui_down from Plant Market TabBar focuses the leftmost Actual Market plant card")

	VW.Chrome.pop_focus_scope(board)
	board.queue_free()
	VW.GameLibrary.suspend_active_game()
	if saved_id != "":
		VW.GameLibrary.delete_saved_game(saved_id)
	await _wait_frames(runner, 2)

func _push_left_stick_motion(root_node, axis_id, axis_value):
	var motion_event = InputEventJoypadMotion.new()
	motion_event.axis = axis_id
	motion_event.axis_value = axis_value
	root_node.get_viewport().push_input(motion_event)

func _test_left_stick_deadzone_and_repeat_throttling(runner):
	VW.Chrome.set_gamepad_active(true)
	var focus_manager = VW.Chrome.get_focus_manager()
	focus_manager.reset_left_stick_state()

	var scroll = ScrollContainer.new()
	scroll.position = Vector2(40, 40)
	scroll.size = Vector2(260, 260)
	VW.Chrome.configure_scroll_container(scroll, false, true)
	runner.get_tree().root.add_child(scroll)

	var list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(list_box)

	var buttons = []
	for item_index in range(6):
		var button = Button.new()
		button.text = "City " + str(item_index)
		button.custom_minimum_size = Vector2(220, 36)
		button.focus_mode = Control.FOCUS_ALL
		list_box.add_child(button)
		buttons.append(button)

	VW.Chrome.push_focus_scope(scroll)
	await _wait_frames(runner, 2)
	buttons[0].grab_focus()
	await _wait_frames(runner, 1)

	_push_left_stick_motion(runner, JOY_AXIS_LEFT_Y, 0.25)
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[0], "Left stick motion inside deadzone does not move focus")

	_push_left_stick_motion(runner, JOY_AXIS_LEFT_Y, 0.85)
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[1], "Left stick crossing deadzone moves focus one step immediately")

	for jitter_value in [0.84, 0.86, 0.82, 0.88, 0.85]:
		_push_left_stick_motion(runner, JOY_AXIS_LEFT_Y, jitter_value)
	await _wait_frames(runner, 1)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[1], "Rapid left-stick jitter events do not fling focus before initial repeat delay")

	focus_manager._tick_left_stick_repeat(0.10)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[1], "Focus stays throttled during initial repeat delay")

	focus_manager._tick_left_stick_repeat(0.22)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[2], "Focus advances one step after initial repeat delay elapses")

	focus_manager._tick_left_stick_repeat(0.05)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[2], "Focus stays throttled during repeat interval")

	focus_manager._tick_left_stick_repeat(0.10)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[3], "Focus advances one step after repeat interval elapses")

	_push_left_stick_motion(runner, JOY_AXIS_LEFT_Y, 0.0)
	await _wait_frames(runner, 1)
	focus_manager._tick_left_stick_repeat(0.50)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == buttons[3], "Releasing left stick stops repeat movement")

	focus_manager.reset_left_stick_state()
	VW.Chrome.pop_focus_scope(scroll)
	scroll.queue_free()
	await _wait_frames(runner, 2)

func _test_restore_focus_skips_queued_deletion_controls(runner):
	VW.Chrome.set_gamepad_active(true)
	var focus_manager = VW.Chrome.get_focus_manager()
	var container = Control.new()
	container.size = Vector2(500, 300)
	runner.get_tree().root.add_child(container)

	var dying_button = _make_positioned_button("Dying", Vector2(20, 20))
	var survivor_button = _make_positioned_button("Survivor", Vector2(160, 20))
	container.add_child(dying_button)
	container.add_child(survivor_button)
	VW.Chrome.push_focus_scope(container)
	await _wait_frames(runner, 2)

	dying_button.grab_focus()
	await _wait_frames(runner, 1)
	dying_button.queue_free()
	runner.assert_true(not focus_manager.is_control_focusable(dying_button), "FocusManager treats queue_free controls as non-focusable immediately")
	var restored = focus_manager.restore_focus_in_container(container)
	runner.assert_true(restored == survivor_button and runner.get_viewport().gui_get_focus_owner() == survivor_button, "restore_focus_in_container moves focus to surviving control instead of dying control")
	await _wait_frames(runner, 2)
	runner.assert_true(runner.get_viewport().gui_get_focus_owner() == survivor_button, "Restored focus remains valid after queued deletion completes")

	VW.Chrome.pop_focus_scope(container)
	container.queue_free()
	await _wait_frames(runner, 2)
