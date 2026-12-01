extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")
const HostBoardScript = preload("res://script/scene/game/host_board.gd")
const ClientScreenScript = preload("res://script/scene/game/client_screen.gd")

func run(runner):
	_test_save_and_resume_integrity(runner)
	_test_multi_gamepad_host_routing(runner)
	await _test_responsive_scene_instantiation(runner)

func _test_save_and_resume_integrity(runner):
	VW.Network.stop_network()
	var created = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var game_id = str(created.game_id)

	GameEngine.apply_action(created, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	GameEngine.apply_action(created, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(created, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	runner.assert_true(int(created.phase) == 3, "Match advances to Phase 3 before save")

	var buy_res = GameEngine.apply_action(created, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "oil", amount = 2 })
	runner.assert_true(buy_res.accepted, "Seat 0 buys 2 oil before save")

	var saved_ok = VW.GameLibrary.save_active_game()
	runner.assert_true(saved_ok, "VW.GameLibrary saves mid-match state to disk")
	var expected_json = JSON.stringify(JSON.parse_string(JSON.stringify(VW.GameLibrary.active_game)))

	VW.GameLibrary.suspend_active_game()
	runner.assert_true(VW.GameLibrary.active_game == null, "suspend_active_game clears in-memory active_game")

	var reloaded = VW.GameLibrary.resume_game(game_id)
	runner.assert_true(reloaded != null, "VW.GameLibrary reloads saved match from disk")
	runner.assert_true(JSON.stringify(reloaded) == expected_json, "Reloaded state matches saved state identically")

	GameEngine.apply_action(reloaded, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(reloaded, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(reloaded.phase) == 4, "Resumed match advances to Phase 4")

	var map_def = VW.Database.get_map(str(reloaded.map_id))
	var buildable_city_id = ""
	for cid in map_def.cities.keys():
		if reloaded.active_regions.has(map_def.cities[cid].region_id):
			buildable_city_id = cid
			break
	var build_res = GameEngine.apply_action(reloaded, 0, NetworkProtocol.ACTION_BUILD_CITY, { city_id = buildable_city_id })
	runner.assert_true(build_res.accepted, "Resumed match builds city in Phase 4")
	GameEngine.apply_action(reloaded, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(reloaded, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(reloaded.phase) == 5, "Resumed match advances to Phase 5")

	GameEngine.apply_action(reloaded, 1, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	var power_res = GameEngine.apply_action(reloaded, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [3] })
	runner.assert_true(power_res.accepted and int(reloaded.round_number) == 2 and int(reloaded.phase) == 2, "Resumed match completes Round 1 Phase 5 and advances to Round 2 Phase 2")

	VW.GameLibrary.delete_saved_game(game_id)

func _test_multi_gamepad_host_routing(runner):
	VW.Settings.load()
	VW.Settings.apply_keybinds()

	var non_all_devices = 0
	var joypad_bindings_found = 0
	for action_name in InputMap.get_actions():
		if str(action_name).begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action_name):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				joypad_bindings_found += 1
				if event.device != -1:
					non_all_devices += 1
	runner.assert_true(joypad_bindings_found > 0 and non_all_devices == 0, "All joypad bindings in InputMap target DEVICE_ID_ALL_DEVICES (-1)")

	VW.Network.stop_network()
	var created = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Host", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
			{ player_name = "Guest", color = "blue", control_mode = SeatRegistry.CONTROL_LOCAL }
		]
	})
	var host_board = HostBoardScript.new()
	runner.add_child(host_board)

	for device_id in [0, 1, 2]:
		var before_tab = int(host_board._tab_container.current_tab)
		var next_event = InputEventJoypadButton.new()
		next_event.device = device_id
		next_event.button_index = JOY_BUTTON_RIGHT_SHOULDER
		next_event.pressed = true
		host_board._unhandled_input(next_event)
		var expected_tab = (before_tab + 1) % host_board._tab_container.get_tab_count()
		runner.assert_true(int(host_board._tab_container.current_tab) == expected_tab, "HostBoard routes next_panel from gamepad device " + str(device_id))

	runner.remove_child(host_board)
	host_board.free()
	VW.Network.stop_network()
	VW.GameLibrary.delete_saved_game(created.game_id)

func _test_responsive_scene_instantiation(runner):
	VW.Network.stop_network()
	var original_root_size = runner.get_tree().root.size
	var created = VW.GameLibrary.create_new_game({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Host", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
			{ player_name = "Guest", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE }
		]
	})

	var host_board = HostBoardScript.new()
	runner.add_child(host_board)
	for landscape_size in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		runner.get_tree().root.size = landscape_size
		VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)
		host_board.size = Vector2(landscape_size.x, landscape_size.y)
		await runner.get_tree().process_frame
		var host_rects_valid = host_board.size.x > 0 and host_board.size.y > 0 and host_board._tab_container.size.x > 0 and host_board._map_view.size.x > 0 and host_board._plant_market_panel.size.x > 0 and host_board._resource_market_panel.size.x > 0
		runner.assert_true(host_rects_valid, "HOST_BOARD lays out non-zero rects at " + str(landscape_size.x) + "x" + str(landscape_size.y))

	var payload = VW.Network.build_state_payload_for_seat(1)
	runner.remove_child(host_board)
	host_board.free()
	VW.Network.stop_network()

	var client_screen = ClientScreenScript.new()
	runner.add_child(client_screen)
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)

	runner.get_tree().root.size = Vector2i(580, 1030)
	client_screen.size = Vector2(580, 1030)
	client_screen.apply_state(payload.public_state, payload.private_state)
	await runner.get_tree().process_frame
	var portrait_valid = client_screen.size.x > 0 and client_screen.size.y > 0 and client_screen._dashboard_view.size.x > 0 and client_screen._dashboard_view.size.y > 0 and client_screen._dashboard_view._body_split.vertical
	runner.assert_true(portrait_valid, "CLIENT_SCREEN lays out valid portrait rects at 580x1030")

	runner.get_tree().root.size = Vector2i(1280, 720)
	client_screen.size = Vector2(1280, 720)
	client_screen.apply_state(payload.public_state, payload.private_state)
	await runner.get_tree().process_frame
	var landscape_valid = client_screen.size.x > 0 and client_screen.size.y > 0 and client_screen._dashboard_view.size.x > 0 and client_screen._dashboard_view.size.y > 0 and not client_screen._dashboard_view._body_split.vertical
	runner.assert_true(landscape_valid, "CLIENT_SCREEN lays out valid landscape rects at 1280x720")

	runner.remove_child(client_screen)
	client_screen.free()
	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)
	runner.get_tree().root.size = original_root_size
	VW.GameLibrary.delete_saved_game(created.game_id)
