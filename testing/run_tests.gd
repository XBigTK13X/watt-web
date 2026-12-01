extends Node

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const PlantMarket = preload("res://script/instance/rules/plant_market.gd")
const MapGraph = preload("res://script/instance/rules/map_graph.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")

var _failures = 0

func _ready():
	call_deferred("_run_all")

func _assert_true(condition, label):
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		printerr("FAIL: " + label)

func _run_all():
	VW.reset()
	VW.Database.load_all()

	_test_maps_and_decks()
	_test_base_game_v1()
	_test_frida_automa()
	_test_robots_expansion()
	_test_networking_and_default_scene()
	_test_live_host_handshake_and_multi_seat()
	_test_multi_gamepad_input()
	_test_audio_music_cycling()
	_test_orientation_and_responsive_config()
	_test_structured_logging_and_automa_explanations()
	_test_spectator_client()
	_test_rich_action_visual_feedback()
	_test_ui_button_eligibility()

	print("Headless suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)

func _test_maps_and_decks():
	var germany = VW.Database.get_map("germany")
	var united_states = VW.Database.get_map("united_states")
	_assert_true(germany != null and germany.cities.size() == 42 and germany.is_adjacency_symmetric(), "Germany map 42 cities symmetric")
	_assert_true(united_states != null and united_states.cities.size() == 42 and united_states.is_adjacency_symmetric(), "United States map 42 cities symmetric")
	_assert_true(not VW.Database.list_maps().has("sample_map"), "sample_map hidden from default list_maps()")
	_assert_true(VW.Database.get_deck("base_game").cards.size() == 43, "base_game deck 43 cards")
	_assert_true(int(germany.player_count_info["5"].refill[1][3]) == 2 and int(germany.player_count_info["5"].refill[2][3]) == 3, "Germany 5P refill matches v1 rules")
	_assert_true(int(united_states.player_count_info["5"].refill[1][3]) == 2 and int(united_states.player_count_info["5"].refill[2][3]) == 3, "USA 5P refill matches v1 rules")

func _test_base_game_v1():
	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	_assert_true(match_state.active_regions.size() == 3, "2P Germany uses 3 active regions")
	_assert_true(match_state.actual_market == [3, 4, 5, 6] and match_state.futures_market == [7, 8, 9, 10], "Initial plant market 3-6 actual, 7-10 future")
	_assert_true(int(match_state.draw_pile[0]) == 13 and int(match_state.draw_pile[match_state.draw_pile.size() - 1]) == 0, "Plant 13 on top and Step 3 on bottom of draw pile")

	var pass_r1 = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	_assert_true(not pass_r1.accepted, "Round 1 mandatory buy blocks passing Phase 2")

	var nom = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	var bid = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 5 })
	var pas = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	_assert_true(nom.accepted and bid.accepted and pas.accepted and match_state.players[1].plants.has(4), "Phase 2 auction completes")
	_assert_true(GameEngine.active_seat(match_state) == 0, "Auctioneer retains turn when another player wins")
	_assert_true(ResourceMarket.can_store_resource(match_state.players[1], "base_game", "coal", 4), "Coal storage allows 4")
	_assert_true(not ResourceMarket.can_store_resource(match_state.players[1], "base_game", "coal", 5), "Coal storage blocks 5")

	var nom2 = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	_assert_true(nom2.accepted and int(match_state.phase) == 3, "Phase 2 completes after all buy in Round 1")

	match_state.phase = 2
	match_state.step = 1
	match_state.draw_pile = [0, 20, 21]
	PlantMarket.draw_replacement(match_state, 0)
	_assert_true(int(match_state.step) == 1 and bool(match_state.step_three_pending) and match_state.futures_market.has(0), "Step 3 card drawn in Phase 2 defers Step 3 until end of Phase 2")
	PlantMarket.finalize_step_three_if_pending(match_state)
	_assert_true(int(match_state.step) == 3 and not bool(match_state.step_three_pending) and match_state.futures_market.is_empty(), "Step 3 activates and clears futures market")

	var sample_map = VW.Database.get_map("sample_map")
	var sample_match = GameEngine.create_match({
		map_id = "sample_map",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	_assert_true(MapGraph.city_build_cost(sample_map, sample_match, 0, "alpha") == 10, "First city build cost is 10")

func _test_frida_automa():
	var frida_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Human", color = "yellow", control_mode = "local" },
			{ player_name = "Frida L", color = "red", control_mode = "automa_frida" },
			{ player_name = "Frida R", color = "blue", control_mode = "automa_frida" }
		]
	})
	_assert_true(frida_match.active_regions.size() == 3, "1P + 2 Frida uses 3P regions")
	var left_ran = AutomaController.take_turn_if_automa(frida_match)
	_assert_true(left_ran and frida_match.players[1].plants.size() == 1, "Frida Left claims Turn 1 plant before human")
	_assert_true(not frida_match.get("history", []).is_empty(), "Frida Turn 1 claim records action history")
	_assert_true(GameEngine.active_seat(frida_match) == 0, "Human acts after Frida Left in Turn 1")

	var frida_player = frida_match.players[1]
	frida_player.plants = [10]
	frida_match.actual_market = [5, 15, 16, 17]
	AutomaController._frida_claim_plant_directly(frida_match, 1, 5)
	_assert_true(frida_player.plants == [10, 5], "Frida tucks lower plant underneath top plant")
	AutomaController._frida_claim_plant_directly(frida_match, 1, 15)
	_assert_true(frida_player.plants == [15, 10, 5], "Frida places higher plant on top of stack")
	AutomaController._frida_claim_plant_directly(frida_match, 1, 16)
	_assert_true(frida_player.plants == [16, 15, 10], "Frida discards bottom plant when exceeding 3")

	var initial_coal = ResourceMarket.total_stock(frida_match.resource_market, "coal")
	frida_match.phase = 3
	frida_match.active_turn_position = frida_match.turn_order.find(1)
	frida_match.frida_state.phase_cards[1] = { resource1 = 1, resource2 = 1 }
	frida_player.plants = [4]
	AutomaController.take_turn_if_automa(frida_match)
	_assert_true(ResourceMarket.total_stock(frida_match.resource_market, "coal") < initial_coal, "Frida Phase 3 removes coal from market")
	_assert_true(int(frida_player.stored_resources.coal) == 0, "Frida does not store personal resource tokens")

func _test_robots_expansion():
	var profiles = RobotsExpansion.create_random_profiles(2)
	_assert_true(profiles.size() == 2 and profiles[0].first_city != RobotsExpansion.FIRST_CITY_EARLY_CHOICE_ALL and profiles[1].first_city != RobotsExpansion.FIRST_CITY_EARLY_CHOICE_ALL, "2+ Robots exclude FIRST_CITY_EARLY_CHOICE_ALL")

	var robot_match = GameEngine.create_match({
		map_id = "united_states",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{
				player_name = "Robot 1",
				color = "red",
				control_mode = "automa_robots",
				robot_profile = RobotsExpansion.create_default_profile(0)
			},
			{
				player_name = "Robot 2",
				color = "blue",
				control_mode = "automa_robots",
				robot_profile = RobotsExpansion.create_default_profile(1)
			},
			{
				player_name = "Robot 3",
				color = "green",
				control_mode = "automa_robots",
				robot_profile = RobotsExpansion.create_default_profile(2)
			}
		]
	})
	_assert_true(int(robot_match.players[0].elektro) == 100, "ABILITY_START_100_ELEKTRO initializes Robot with 100E")
	GameEngine.determine_player_order(robot_match)
	_assert_true(int(robot_match.turn_order[robot_match.turn_order.size() - 1]) == 1, "ABILITY_ALWAYS_LAST_ORDER places Robot 2 last in turn order")

	var steps = 0
	while steps < 25 and not bool(robot_match.finished) and AutomaController.take_turn_if_automa(robot_match):
		steps += 1
	_assert_true(steps > 10 and int(robot_match.round_number) >= 2, "Robots expansion simulates full round cleanly")

func _test_networking_and_default_scene():
	var registry = SeatRegistry.new()
	registry.configure_seats([
		{ player_name = "Local", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
		{ player_name = "Remote", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE }
	])
	registry.assign_peer_to_seat(77, "phone_1", 1)
	registry.unbind_peer(77)
	_assert_true(registry.rebind_on_reconnect(88, "phone_1") == 1, "Seat hot-swap reconnects to seat 1")
	_assert_true(VW.Scenes.FIRST_SCENE == VW.Scenes.MAIN_MENU, "Default FIRST_SCENE is MAIN_MENU")

func _test_live_host_handshake_and_multi_seat():
	var HostBoardScript = load("res://script/scene/game/host_board.gd")
	var match_config = {
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "HostSeat", color = "red", control_mode = SeatRegistry.CONTROL_LOCAL },
			{ player_name = "GuestA", color = "blue", control_mode = SeatRegistry.CONTROL_REMOTE },
			{ player_name = "GuestB", color = "green", control_mode = SeatRegistry.CONTROL_REMOTE }
		]
	}
	var created_match = VW.GameLibrary.create_new_game(match_config)
	var host_board = HostBoardScript.new()
	add_child(host_board)

	_assert_true(VW.Network.mode == VW.Network.Mode.HOST, "HostBoard starts ENet Host mode")
	var state_for_seat_1 = VW.Network.build_state_payload_for_seat(1)
	var public_state = state_for_seat_1.get("public_state", {})
	var private_state_1 = state_for_seat_1.get("private_state", {})
	_assert_true(int(public_state.get("active_seat", -1)) == 0 and public_state.has("actual_market") and public_state.has("history"), "Host state provider populates public_state")
	_assert_true(int(private_state_1.get("seat_index", -1)) == 1 and int(private_state_1.get("elektro", 0)) == 50, "Host state provider populates per-seat private_state")

	var handshake_a = VW.Network.handle_host_message(101, NetworkProtocol.build_handshake("dev_a", "Phone A"))
	_assert_true(int(handshake_a.get("seat_index", -1)) == -1 and handshake_a.get("seats", []).size() == 3, "Handshake returns seat roster before claim")
	var handshake_b = VW.Network.handle_host_message(102, NetworkProtocol.build_handshake("dev_b", "Phone B"))
	_assert_true(int(handshake_b.get("seat_index", -1)) == -1, "Second client handshake starts unassigned")

	var claim_a = VW.Network.handle_host_message(101, NetworkProtocol.build_seat_claim(1))
	_assert_true(bool(claim_a.get("accepted", false)) and int(claim_a.get("seat_index", -1)) == 1, "Client A claims Seat 1")
	var steal_a = VW.Network.handle_host_message(102, NetworkProtocol.build_seat_claim(1))
	_assert_true(not bool(steal_a.get("accepted", true)), "Client B cannot steal occupied Seat 1")
	var switch_a = VW.Network.handle_host_message(101, NetworkProtocol.build_seat_claim(2))
	_assert_true(not bool(switch_a.get("accepted", true)), "Client A is locked to Seat 1")
	var claim_b = VW.Network.handle_host_message(102, NetworkProtocol.build_seat_claim(2))
	_assert_true(bool(claim_b.get("accepted", false)) and int(claim_b.get("seat_index", -1)) == 2, "Client B claims Seat 2")

	var unassigned_req = VW.Network.handle_host_message(103, NetworkProtocol.build_action_request("r0", NetworkProtocol.ACTION_PASS_PHASE, {}))
	_assert_true(not bool(unassigned_req.get("accepted", true)) and str(unassigned_req.get("error_code", "")) == NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Unassigned peer rejected with NO_SEAT_ASSIGNED")

	var out_of_seat_req = VW.Network.handle_host_message(101, NetworkProtocol.build_action_request("r1", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }, 2))
	_assert_true(not bool(out_of_seat_req.get("accepted", true)) and str(out_of_seat_req.get("error_code", "")) == NetworkProtocol.ERROR_NOT_YOUR_TURN, "Forced out-of-seat request rejected with NOT_YOUR_TURN")

	var out_of_turn_req = VW.Network.handle_host_message(101, NetworkProtocol.build_action_request("r2", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }))
	_assert_true(not bool(out_of_turn_req.get("accepted", true)) and str(out_of_turn_req.get("error_code", "")) == NetworkProtocol.ERROR_NOT_YOUR_TURN, "Client A out-of-turn request rejected with NOT_YOUR_TURN")

	var host_local_nom = host_board._commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	_assert_true(bool(host_local_nom.get("accepted", false)), "Host plays Seat 0 (Local)")
	_assert_true(GameEngine.active_seat(created_match) == 1, "Turn advances to Seat 1 (Guest A)")

	var remote_bid = VW.Network.handle_host_message(101, NetworkProtocol.build_action_request("r3", NetworkProtocol.ACTION_PASS_AUCTION, {}))
	_assert_true(bool(remote_bid.get("accepted", false)), "Client A commits action on its own turn")
	_assert_true(GameEngine.active_seat(created_match) == 2, "Turn advances to Seat 2 (Guest B)")

	var host_remote_pass = host_board._commit_local_action(NetworkProtocol.ACTION_PASS_AUCTION, {})
	_assert_true(bool(host_remote_pass.get("accepted", false)), "Host can act on behalf of Guest Seat 2")
	_assert_true(GameEngine.active_seat(created_match) == 1, "Auction resolves to Seat 0 and turn advances to Seat 1")

	var host_via_network = VW.Network.send_action_request(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4 })
	_assert_true(host_via_network != "" and bool(created_match.auction.active), "Host send_action_request uses active seat instead of hardcoded seat 0")

	remove_child(host_board)
	host_board.free()
	VW.Network.set_action_validator(Callable())
	VW.Network.set_state_provider(Callable())
	VW.Network.stop_network()
	VW.GameLibrary.delete_saved_game(created_match.game_id)
	_assert_true(VW.Network.mode == VW.Network.Mode.NONE, "stop_network resets Host mode to NONE")

func _test_multi_gamepad_input():
	VW.Settings.load()
	VW.Settings.apply_keybinds()
	var confirm_events = InputMap.action_get_events("confirm_action")
	var has_all_devices_joypad = false
	for event in confirm_events:
		if event is InputEventJoypadButton and event.device == -1:
			has_all_devices_joypad = true
	_assert_true(has_all_devices_joypad, "Settings binds gamepad actions with device -1 (all devices)")

	for device_id in [0, 1, 2]:
		var button_a = InputEventJoypadButton.new()
		button_a.device = device_id
		button_a.button_index = JOY_BUTTON_A
		button_a.pressed = true
		_assert_true(button_a.is_action_pressed("confirm_action"), "Gamepad device " + str(device_id) + " triggers confirm_action")

		var button_b = InputEventJoypadButton.new()
		button_b.device = device_id
		button_b.button_index = JOY_BUTTON_B
		button_b.pressed = true
		_assert_true(button_b.is_action_pressed("pass_action"), "Gamepad device " + str(device_id) + " triggers pass_action")

		var button_x = InputEventJoypadButton.new()
		button_x.device = device_id
		button_x.button_index = JOY_BUTTON_X
		button_x.pressed = true
		_assert_true(button_x.is_action_pressed("quick_bid"), "Gamepad device " + str(device_id) + " triggers quick_bid")

		var button_rb = InputEventJoypadButton.new()
		button_rb.device = device_id
		button_rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
		button_rb.pressed = true
		_assert_true(button_rb.is_action_pressed("next_panel"), "Gamepad device " + str(device_id) + " triggers next_panel")

		var button_lb = InputEventJoypadButton.new()
		button_lb.device = device_id
		button_lb.button_index = JOY_BUTTON_LEFT_SHOULDER
		button_lb.pressed = true
		_assert_true(button_lb.is_action_pressed("previous_panel"), "Gamepad device " + str(device_id) + " triggers previous_panel")

		var button_dpad = InputEventJoypadButton.new()
		button_dpad.device = device_id
		button_dpad.button_index = JOY_BUTTON_DPAD_UP
		button_dpad.pressed = true
		_assert_true(button_dpad.is_action_pressed("pan_up"), "Gamepad device " + str(device_id) + " triggers pan_up")

func _test_audio_music_cycling():
	_assert_true(VW.Audio.format_music_prefix("menu") == "Menu", "Audio prefix formats menu")
	_assert_true(VW.Audio.format_music_prefix("united_states") == "United States", "Audio prefix formats united_states")
	_assert_true(VW.Audio.format_music_prefix("uk_ireland") == "UK Ireland", "Audio prefix formats uk_ireland")
	_assert_true(VW.Audio.format_music_prefix("baden_wurttemberg") == "Baden Wurttemberg", "Audio prefix formats baden_wurttemberg")

	var tracks = ["t1", "t2", "t3"]
	var cycle_one = []
	for ii in range(3):
		cycle_one.append(VW.Audio._next_track_for_category("germany", tracks))
	var unique_cycle_one = {}
	for path in cycle_one:
		unique_cycle_one[path] = true
	_assert_true(unique_cycle_one.size() == 3, "Map music plays all 3 tracks before repeating")

	var first_of_cycle_two = VW.Audio._next_track_for_category("germany", tracks)
	_assert_true(first_of_cycle_two != cycle_one[2], "Map music does not repeat immediately across cycle boundary")

	var menu_first = VW.Audio._next_track_for_category("menu", ["m1", "m2", "m3"])
	_assert_true(menu_first.begins_with("m"), "Menu music maintains independent session cycle")

func _test_orientation_and_responsive_config():
	_assert_true(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1920, "Base viewport width is 1920")
	_assert_true(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 1080, "Base viewport height is 1080")
	_assert_true(str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand", "Stretch aspect is expand")
	_assert_true(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR, "Handheld orientation is SCREEN_SENSOR (6)")
	_assert_true(VW.has_signal("viewport_layout_changed"), "VW exposes viewport_layout_changed signal")
	_assert_true(VW.LANDSCAPE_SCALE_SIZE == Vector2i(1920, 1080) and VW.PORTRAIT_SCALE_SIZE == Vector2i(580, 1030), "Orientation scale targets configured")
	_assert_true(VW.Chrome.clamped_panel_size(Vector2(1020, 700)).x <= max(240.0, VW.get_viewport_size().x - 32.0), "clamped_panel_size respects viewport width")

	var scene_paths = [
		"res://script/scene/game/main_menu.gd",
		"res://script/scene/game/settings_menu.gd",
		"res://script/scene/game/match_setup.gd",
		"res://script/scene/game/client_screen.gd",
		"res://script/scene/game/host_board.gd",
		"res://script/instance/ui/plant_market_panel.gd",
		"res://script/instance/ui/resource_market_panel.gd",
		"res://script/instance/ui/player_summary_strip.gd",
		"res://script/instance/ui/client_dashboard_view.gd",
		"res://script/instance/ui/client_map_view.gd",
		"res://script/instance/ui/map_board_view.gd",
		"res://script/instance/ui/rules_reference_modal.gd"
	]
	for script_path in scene_paths:
		var loaded_script = load(script_path)
		_assert_true(loaded_script != null, "Responsive script loads cleanly: " + script_path.get_file())

	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)
	_assert_true(VW.get_layout_policy() == VW.LayoutPolicy.HOST_LANDSCAPE, "Host layout policy defaults to HOST_LANDSCAPE")
	_assert_true(not VW.is_portrait(), "Host layout policy locks is_portrait() to false")
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)
	_assert_true(VW.get_layout_policy() == VW.LayoutPolicy.CLIENT_RESPONSIVE, "Client layout policy switches to CLIENT_RESPONSIVE")
	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)

	var ClientDashboardView = load("res://script/instance/ui/client_dashboard_view.gd")
	var ClientMapView = load("res://script/instance/ui/client_map_view.gd")
	var dashboard = ClientDashboardView.new()
	add_child(dashboard)
	var sample_public = {
		map_id = "germany",
		deck_id = "base_game",
		step = 1,
		phase = 2,
		round_number = 1,
		active_seat = 0,
		actual_market = [3, 4, 5, 6],
		auction = { active = false }
	}
	var sample_private = {
		seat_index = 0,
		player_name = "Tester",
		elektro = 50,
		plants = [3],
		stored_resources = { coal = 1, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(sample_public, sample_private)
	_assert_true(not dashboard._body_split.vertical, "ClientDashboardView uses two-column split in landscape")
	var action_children = dashboard._phase_actions_box.get_children()
	var card_count = 0
	for child in action_children:
		if child is TextureButton or child is Button:
			card_count += 1
	_assert_true(card_count >= 5, "ClientDashboardView Phase 2 renders actual market plant cards plus market button")
	dashboard.queue_free()

	var ClientScreen = load("res://script/scene/game/client_screen.gd")
	var client_screen = ClientScreen.new()
	add_child(client_screen)
	var client_public = {
		map_id = "germany",
		deck_id = "base_game",
		step = 1,
		phase = 2,
		round_number = 1,
		active_seat = 0,
		turn_order = [0, 1],
		active_regions = ["north", "west", "east"],
		actual_market = [3, 4, 5, 6],
		futures_market = [7, 8, 9, 10],
		resource_market = ResourceMarket.create_market([1, 3, 7, 14]),
		city_occupancy = {},
		players = [
			{ seat_index = 0, player_name = "Host", color = "red", control_mode = "local", elektro = 50, plants = [5], stored_resources = { coal = 1, oil = 0, garbage = 0, uranium = 0 }, built_cities = [] },
			{ seat_index = 1, player_name = "Guest", color = "blue", control_mode = "remote", elektro = 44, plants = [4], stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }, built_cities = [] }
		],
		auction = { active = false }
	}
	var client_private = {
		seat_index = 1,
		player_name = "Guest",
		color = "blue",
		elektro = 44,
		plants = [4],
		stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 },
		built_cities = []
	}
	client_screen.apply_state(client_public, client_private)
	var merged = client_screen._build_merged_client_state(client_public, client_private)
	_assert_true(int(merged.players[0].elektro) == 50 and int(merged.players[1].elektro) == 44, "ClientScreen preserves public Elektro for all players and own private Elektro")
	_assert_true(client_screen._plant_market_panel._actual_row.get_child_count() == 4, "ClientScreen PlantMarketPanel displays all 4 actual market cards")
	_assert_true(client_screen._plant_market_panel._futures_row.get_child_count() == 4, "ClientScreen PlantMarketPanel displays all 4 futures market cards")
	_assert_true(client_screen._plant_market_panel._actual_row.get_child(0).disabled, "ClientScreen PlantMarketPanel is read-only when another seat is active")
	client_screen.queue_free()

	for map_id in ["germany", "united_states"]:
		var map_def = VW.Database.get_map(map_id)
		var active_regions = map_def.regions.keys().slice(0, 3)
		for viewport_size in [Vector2(580, 900), Vector2(1800, 900)]:
			var fit = ClientMapView.compute_fit_transform(viewport_size, map_def, active_regions, false, 68.0, 90.0, 24.0)
			_assert_true(fit.zoom >= 0.25 and fit.zoom <= 2.2, "ClientMapView auto-fit zoom in bounds for " + map_id + " at " + str(viewport_size))
			var all_inside = true
			for city_id in map_def.cities.keys():
				var city = map_def.cities[city_id]
				if not active_regions.has(city.region_id):
					continue
				var screen_pos = city.position * fit.zoom + fit.offset
				if screen_pos.x < 23.0 or screen_pos.x > viewport_size.x - 23.0 or screen_pos.y < 67.0 or screen_pos.y > viewport_size.y - 89.0:
					all_inside = false
					break
			_assert_true(all_inside, "ClientMapView auto-fit frames active cities inside safe bounds for " + map_id + " at " + str(viewport_size))

func _test_structured_logging_and_automa_explanations():
	VW.EventLog.clear_history()
	var human_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	GameEngine.apply_action(human_match, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4, bid = 4 })
	GameEngine.apply_action(human_match, 1, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(human_match, 1, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 5, bid = 5 })
	var map_def = VW.Database.get_map("germany")
	var first_city = ""
	for city_id in map_def.cities.keys():
		if human_match.active_regions.has(map_def.cities[city_id].region_id):
			first_city = city_id
			break
	var round_one_guard = 0
	var built_one = false
	while int(human_match.round_number) == 1 and round_one_guard < 30:
		round_one_guard += 1
		var seat = GameEngine.active_seat(human_match)
		var phase = int(human_match.phase)
		if phase == 3:
			GameEngine.apply_action(human_match, seat, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 2 })
			GameEngine.apply_action(human_match, seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		elif phase == 4:
			if not built_one:
				GameEngine.apply_action(human_match, seat, NetworkProtocol.ACTION_BUILD_CITY, { city_id = first_city })
				built_one = true
			GameEngine.apply_action(human_match, seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		elif phase == 5:
			var player_plants = human_match.players[seat].plants
			GameEngine.apply_action(human_match, seat, NetworkProtocol.ACTION_POWER_PLANTS, { plants = player_plants })

	var human_logs = human_match.get("structured_history", [])
	var has_auction_detail = false
	var has_resource_detail = false
	var has_build_detail = false
	var has_power_detail = false
	var has_refill_detail = false
	for entry in human_logs:
		var summary_text = str(entry.get("summary", ""))
		var detail_text = str(entry.get("detail", ""))
		if str(entry.get("action_type", "")) == "auction_won" and detail_text.contains("Elektro remaining"):
			has_auction_detail = true
		if str(entry.get("action_type", "")) == NetworkProtocol.ACTION_BUY_RESOURCE and detail_text.contains("Units:") and detail_text.contains("->"):
			has_resource_detail = true
		if str(entry.get("action_type", "")) == NetworkProtocol.ACTION_BUILD_CITY and detail_text.contains("Connection") and detail_text.contains("Slot"):
			has_build_detail = true
		if str(entry.get("action_type", "")) == "power_plants" and detail_text.contains("Fired:") and detail_text.contains("Fuel burned:"):
			has_power_detail = true
		if str(entry.get("action_type", "")) == "resource_refill" and summary_text.contains("Refilled resource market"):
			has_refill_detail = true
	_assert_true(has_auction_detail, "Structured log records auction win and Elektro remaining")
	_assert_true(has_resource_detail, "Structured log records Phase 3 unit prices and Elektro delta")
	_assert_true(has_build_detail, "Structured log records Phase 4 connection + slot + total cost")
	_assert_true(has_power_detail, "Structured log records Phase 5 fired plants and fuel burned")
	_assert_true(has_refill_detail, "Structured log records system resource refill")
	_assert_true(not VW.EventLog.get_structured_history().is_empty(), "VW.EventLog stores structured entries")

	var frida_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		seats = [
			{ player_name = "Frida L", color = "purple", control_mode = "automa_frida" },
			{ player_name = "Human", color = "red", control_mode = "local" },
			{ player_name = "Frida R", color = "green", control_mode = "automa_frida" }
		]
	})
	var frida_guard = 0
	while int(frida_match.round_number) <= 2 and frida_guard < 120:
		frida_guard += 1
		if AutomaController.take_turn_if_automa(frida_match):
			continue
		var seat = GameEngine.active_seat(frida_match)
		var phase = int(frida_match.phase)
		if phase == 2:
			if bool(frida_match.auction.active):
				GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_PASS_AUCTION, {})
			elif int(frida_match.round_number) == 1:
				var plant_num = int(frida_match.actual_market[0])
				GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = plant_num })
			else:
				GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		elif phase == 3 or phase == 4:
			GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		elif phase == 5:
			GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	var frida_p2 = false
	var frida_p3 = false
	var frida_p4 = false
	var frida_p5 = false
	for entry in frida_match.get("structured_history", []):
		if str(entry.get("control_mode", "")) != "automa_frida":
			continue
		var detail_text = str(entry.get("detail", ""))
		var phase_num = int(entry.get("phase", 0))
		if phase_num == 2 and detail_text.contains("Card ") and (detail_text.contains("(Left)") or detail_text.contains("(Right)")):
			frida_p2 = true
		elif phase_num == 3 and detail_text.contains("Card ") and detail_text.contains("mode="):
			frida_p3 = true
		elif phase_num == 4 and detail_text.contains("Card ") and detail_text.contains("dir="):
			frida_p4 = true
		elif phase_num == 5 and detail_text.contains("standing #"):
			frida_p5 = true
	_assert_true(frida_p2 and frida_p3 and frida_p4 and frida_p5, "Frida logs card ID, side, reasoning, and outcomes across Phases 2-5")

	var robot_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{
				player_name = "Robot Alpha",
				color = "red",
				control_mode = "automa_robots",
				robot_profile = {
					first_city = RobotsExpansion.FIRST_CITY_RANDOM_CHOICE,
					auction = RobotsExpansion.AUCTION_CHEAPEST_RESOURCES,
					resource = RobotsExpansion.RESOURCE_ODD_NORMAL_EVEN_ALL,
					build = RobotsExpansion.BUILD_STEP_1_2_3,
					ability = RobotsExpansion.ABILITY_START_100_ELEKTRO
				}
			},
			{
				player_name = "Robot Beta",
				color = "blue",
				control_mode = "automa_robots",
				robot_profile = {
					first_city = RobotsExpansion.FIRST_CITY_LAST_CHOICE,
					auction = RobotsExpansion.AUCTION_MOST_CITIES,
					resource = RobotsExpansion.RESOURCE_NORMAL_AND_UNDER_5,
					build = RobotsExpansion.BUILD_ONLY_SUPPLIED,
					ability = RobotsExpansion.ABILITY_HALF_BID
				}
			},
			{
				player_name = "Robot Gamma",
				color = "green",
				control_mode = "automa_robots",
				robot_profile = {
					first_city = RobotsExpansion.FIRST_CITY_PLAYERS_CHOICE,
					auction = RobotsExpansion.AUCTION_HIGHEST_NUMBER,
					resource = RobotsExpansion.RESOURCE_NORMAL_AND_LEAST_AVAILABLE,
					build = RobotsExpansion.BUILD_ALL_CITIES,
					ability = RobotsExpansion.ABILITY_INCOME_PLUS_1
				}
			}
		]
	})
	var robot_guard = 0
	while int(robot_match.round_number) <= 2 and robot_guard < 160:
		robot_guard += 1
		if not AutomaController.take_turn_if_automa(robot_match):
			break
	var robot_p2 = false
	var robot_p3 = false
	var robot_p4 = false
	var robot_ability_start = false
	for entry in robot_match.get("structured_history", []):
		if str(entry.get("control_mode", "")) != "automa_robots":
			continue
		var detail_text = str(entry.get("detail", ""))
		if detail_text.contains("Slot 5 [Start with 100 Elektro]"):
			robot_ability_start = true
		if detail_text.contains("Slot 2 ["):
			robot_p2 = true
		if detail_text.contains("Slot 3 ["):
			robot_p3 = true
		if detail_text.contains("Slot 4 ["):
			robot_p4 = true
	_assert_true(robot_ability_start and robot_p2 and robot_p3 and robot_p4, "Robots log Slot 2-5 tile names and reasoning across Phases 2-5")

	var HostBoard = load("res://script/scene/game/host_board.gd")
	var host_board = HostBoard.new()
	host_board._game_state = robot_match
	var seat_payload = host_board._provide_network_state(0)
	_assert_true(seat_payload.public_state.has("structured_history") and not seat_payload.public_state.structured_history.is_empty(), "Host state sync payload includes structured_history")
	var RulesReferenceModal = load("res://script/instance/ui/rules_reference_modal.gd")
	var modal = RulesReferenceModal.open_modal(self, seat_payload.public_state, 0)
	_assert_true(modal._log_container.get_child_count() > 0, "RulesReferenceModal renders grouped structured log entries")
	modal._active_filter = "automa"
	modal._render_log_entries()
	_assert_true(modal._log_container.get_child_count() > 0, "RulesReferenceModal Automa filter renders automa entries")
	modal.queue_free()
	host_board.queue_free()

func _test_spectator_client():
	VW.Network.stop_network()
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var host_board = HostBoard.new()
	host_board._game_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Host Seat", color = "red", control_mode = "local" },
			{ player_name = "Remote Seat", color = "blue", control_mode = "local" }
		]
	})
	VW.Network.mode = VW.Network.Mode.HOST
	VW.Network.seat_registry.configure_seats(host_board._game_state.players)
	VW.Network.set_state_provider(Callable(host_board, "_provide_network_state"))
	VW.Network.set_action_validator(Callable(host_board, "_validate_and_apply_network_action"))

	var ack = VW.Network.handle_host_message(301, NetworkProtocol.build_handshake("spectator-dev", "Tablet Spectator"))
	_assert_true(int(ack.get("seat_index", -99)) == -1, "Spectator handshake starts unassigned")

	var spectator_assigned = VW.Network.handle_host_message(301, NetworkProtocol.build_seat_claim(NetworkProtocol.SPECTATOR_SEAT_INDEX))
	_assert_true(bool(spectator_assigned.get("accepted", false)) and int(spectator_assigned.get("seat_index", 0)) == NetworkProtocol.SPECTATOR_SEAT_INDEX, "Client can join as spectator")
	_assert_true(VW.Network.seat_registry.get_seat_for_peer(301) == null, "Spectator does not occupy any player seat")

	var denied_action = VW.Network.handle_host_message(301, NetworkProtocol.build_action_request("req_spec_1", NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 }, 0))
	_assert_true(not bool(denied_action.get("accepted", true)) and str(denied_action.get("error_code", "")) == NetworkProtocol.ERROR_NO_SEAT_ASSIGNED, "Spectator action request is rejected")

	var state_payload = host_board._provide_network_state(-1)
	var ClientScreen = load("res://script/scene/game/client_screen.gd")
	var client_screen = ClientScreen.new()
	add_child(client_screen)
	client_screen.apply_state(state_payload.public_state, { spectator = true, seat_index = NetworkProtocol.SPECTATOR_SEAT_INDEX, legal_actions = [] })
	_assert_true(client_screen._plant_market_panel._read_only and client_screen._resource_market_panel._read_only, "Spectator ClientScreen locks Plant and Resource markets to read-only")
	_assert_true(client_screen._plant_market_panel._actual_row.get_child_count() == 4, "Spectator ClientScreen displays full actual plant market")
	_assert_true(client_screen._dashboard_view._status_label.text.begins_with("Spectator (Read-Only)"), "Spectator Dashboard displays Spectator Read-Only status")
	client_screen.queue_free()

	VW.Network.stop_network()
	host_board.queue_free()

func _test_rich_action_visual_feedback():
	var VisualFeedbackHelpers = load("res://script/instance/ui/visual_feedback_helpers.gd")
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var ClientScreen = load("res://script/scene/game/client_screen.gd")
	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})

	var seq_start = int(match_state.get("action_seq", 0))
	var nom = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3, bid = 3 })
	_assert_true(nom.accepted, "Visual feedback test: Phase 2 nomination accepted")
	var nom_event = match_state.get("last_action_event", {})
	_assert_true(str(nom_event.get("action_type", "")) == "select_plant_for_auction" and int(nom_event.get("plant_number", 0)) == 3 and str(nom_event.get("player_color", "")) == "red", "Visual feedback Phase 2 nomination populates plant_number and player_color")

	var bid = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 4 })
	_assert_true(bid.accepted, "Visual feedback test: Phase 2 bid accepted")
	var pass_res = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	_assert_true(pass_res.accepted, "Visual feedback test: Phase 2 pass accepted")
	var won_event = match_state.get("last_action_event", {})
	_assert_true(str(won_event.get("action_type", "")) == "auction_won" and int(won_event.get("plant_number", 0)) == 3 and int(won_event.get("elektro_delta", 0)) == -4 and int(won_event.get("seat_index", -1)) == 1, "Visual feedback auction_won populates plant_number and negative elektro_delta")

	var unseen = VisualFeedbackHelpers.collect_unseen_events(match_state, seq_start)
	_assert_true(unseen.events.size() >= 4, "Visual feedback ring buffer preserves all multi-step Phase 2 events")

	var alice_nom = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4, bid = 4 })
	_assert_true(alice_nom.accepted and int(match_state.phase) == 3, "Visual feedback test: Phase 2 transitions to Phase 3")
	var phase_two_end_event = match_state.get("last_action_event", {})
	_assert_true(bool(phase_two_end_event.get("phase_changed", false)) and int(phase_two_end_event.get("to_phase", 0)) == 3, "Visual feedback marks phase_changed when entering Phase 3")

	var buy_res = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "oil", amount = 2 })
	_assert_true(buy_res.accepted, "Visual feedback test: Phase 3 resource buy accepted")
	var buy_event = match_state.get("last_action_event", {})
	_assert_true(int(buy_event.get("resources_delta", {}).get("oil", 0)) == 2 and not buy_event.get("resource_prices", []).is_empty() and int(buy_event.get("elektro_delta", 0)) < 0, "Visual feedback Phase 3 buy populates resources_delta, resource_prices, and elektro_delta")

	GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 2 })
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	_assert_true(int(match_state.phase) == 4, "Visual feedback test: Phase 3 transitions to Phase 4")

	var active_regions = match_state.get("active_regions", [])
	var germany = VW.Database.get_map("germany")
	var target_city_id = ""
	for city_id in germany.cities.keys():
		if active_regions.is_empty() or active_regions.has(germany.cities[city_id].region_id):
			target_city_id = city_id
			break
	var build_res = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = target_city_id })
	_assert_true(build_res.accepted, "Visual feedback test: Phase 4 city build accepted")
	var build_event = match_state.get("last_action_event", {})
	_assert_true(str(build_event.get("city_id", "")) == target_city_id and not build_event.get("connection_path", []).is_empty() and int(build_event.get("elektro_delta", 0)) == -10, "Visual feedback Phase 4 build populates city_id, connection_path, and elektro_delta")

	GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	_assert_true(int(match_state.phase) == 5, "Visual feedback test: Phase 4 transitions to Phase 5")

	var power_res = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [4] })
	_assert_true(power_res.accepted, "Visual feedback test: Phase 5 power_plants accepted")
	var power_event = match_state.get("last_action_event", {})
	_assert_true(int(power_event.get("elektro_delta", 0)) == 10 and power_event.get("powered_plants", []).has(4) and int(power_event.get("resources_delta", {}).get("coal", 0)) == -2, "Visual feedback Phase 5 power_plants populates powered_plants, resources_delta, and positive elektro_delta")

	var host_board = HostBoard.new()
	host_board._game_state = match_state
	var network_payload = host_board._provide_network_state(1)
	_assert_true(network_payload.public_state.has("recent_action_events") and not network_payload.public_state.recent_action_events.is_empty(), "Host state_sync payload includes recent_action_events")
	_assert_true(network_payload.public_state.has("last_action_event") and int(network_payload.public_state.action_seq) > 0, "Host state_sync payload includes last_action_event and action_seq")

	var client_screen = ClientScreen.new()
	add_child(client_screen)
	client_screen.apply_state(network_payload.public_state, network_payload.private_state)
	client_screen.apply_state(network_payload.public_state, network_payload.private_state)
	_assert_true(client_screen._last_action_seq == int(network_payload.public_state.action_seq), "ClientScreen tracks action_seq for visual feedback")
	client_screen.queue_free()
	host_board.queue_free()

func _test_ui_button_eligibility():
	const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
	const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
	const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")
	const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
	const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")

	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	match_state.phase = 2
	match_state.actual_market = [3, 4, 5, 6]
	match_state.turn_order = [0, 1]
	match_state.active_turn_index = 0
	match_state.players[0].elektro = 4

	var plant_panel = PlantMarketPanel.new()
	add_child(plant_panel)
	plant_panel.set_state(match_state)
	_assert_true(not plant_panel._plant_cards[3].disabled and not plant_panel._plant_cards[4].disabled, "PlantMarketPanel enables affordable nomination cards")
	_assert_true(plant_panel._plant_cards[5].disabled and plant_panel._plant_cards[6].disabled, "PlantMarketPanel disables unaffordable nomination cards")
	plant_panel.queue_free()

	var dashboard = ClientDashboardView.new()
	add_child(dashboard)
	var public_phase2 = {
		phase = 2,
		round_number = 1,
		deck_id = "base_game",
		active_seat = 0,
		actual_market = [3, 4, 5, 6],
		auction = { active = false },
		frida_surcharge = 2
	}
	var private_phase2 = {
		seat_index = 0,
		elektro = 5,
		plants = [],
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(public_phase2, private_phase2)
	var phase2_buttons = dashboard._phase_actions_box.get_children()
	_assert_true(phase2_buttons.size() >= 4 and not phase2_buttons[0].disabled and phase2_buttons[1].disabled, "ClientDashboardView nomination respects Frida surcharge affordability")

	match_state.phase = 3
	match_state.players[0].plants = [4]
	match_state.players[0].elektro = 3
	var resource_panel = ResourceMarketPanel.new()
	add_child(resource_panel)
	resource_panel.set_state(match_state)
	var coal_button = resource_panel._track_grid.find_child("row_button_coal", true, false)
	var oil_button = resource_panel._track_grid.find_child("row_button_oil", true, false)
	var garbage_button = resource_panel._track_grid.find_child("row_button_garbage", true, false)
	var uranium_button = resource_panel._track_grid.find_child("row_button_uranium", true, false)
	_assert_true(coal_button != null and not coal_button.disabled, "ResourceMarketPanel enables coal button when player has coal plant and can afford it")
	_assert_true(oil_button.disabled and garbage_button.disabled and uranium_button.disabled, "ResourceMarketPanel disables resource buttons player cannot hold")
	resource_panel._on_resource_row_activated("coal")
	resource_panel._on_resource_row_activated("coal")
	resource_panel._on_resource_row_activated("coal")
	var coal_button_after = resource_panel._track_grid.find_child("row_button_coal", true, false)
	_assert_true(coal_button_after != null and coal_button_after.disabled, "ResourceMarketPanel disables coal button once cart exhausts Elektro")
	resource_panel.queue_free()

	var public_phase3 = {
		phase = 3,
		round_number = 1,
		deck_id = "base_game",
		active_seat = 0,
		resource_market = match_state.resource_market
	}
	var private_phase3 = {
		seat_index = 0,
		elektro = 5,
		plants = [4],
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(public_phase3, private_phase3)
	var phase3_buttons = dashboard._phase_actions_box.get_children()
	_assert_true(phase3_buttons.size() >= 4 and not phase3_buttons[0].disabled and phase3_buttons[1].disabled and phase3_buttons[2].disabled and phase3_buttons[3].disabled, "ClientDashboardView Phase 3 disables resources player cannot store")
	dashboard.queue_free()

	var germany = VW.Database.get_map("germany")
	var active_regions = match_state.get("active_regions", [])
	var target_city_id = ""
	for city_id in germany.cities.keys():
		if active_regions.is_empty() or active_regions.has(germany.cities[city_id].region_id):
			target_city_id = city_id
			break

	match_state.phase = 4
	match_state.players[0].elektro = 5
	var map_board = MapBoardView.new()
	add_child(map_board)
	map_board.set_state(germany, match_state)
	_assert_true(map_board._city_buttons.has(target_city_id) and map_board._city_buttons[target_city_id].disabled, "MapBoardView disables city button when player cannot afford it")
	match_state.players[0].elektro = 50
	map_board.set_state(germany, match_state)
	_assert_true(map_board._city_buttons.has(target_city_id) and not map_board._city_buttons[target_city_id].disabled, "MapBoardView enables city button when player can afford it")
	map_board.queue_free()

	var client_map = ClientMapView.new()
	add_child(client_map)
	var public_phase4 = {
		map_id = "germany",
		phase = 4,
		step = 1,
		active_seat = 0,
		active_regions = active_regions,
		city_occupancy = match_state.city_occupancy,
		players = match_state.players
	}
	client_map.update_state(public_phase4, { seat_index = 0, elektro = 5, built_cities = [] })
	client_map._on_city_tapped(target_city_id)
	_assert_true(client_map._build_button.visible and client_map._build_button.disabled, "ClientMapView disables Build button when player cannot afford city")
	client_map.update_state(public_phase4, { seat_index = 0, elektro = 50, built_cities = [] })
	_assert_true(client_map._build_button.visible and not client_map._build_button.disabled, "ClientMapView enables Build button when player can afford city")
	client_map.queue_free()
