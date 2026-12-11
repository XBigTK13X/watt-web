extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")

func run(runner):
	_test_orientation_and_responsive_config(runner)
	_test_rich_action_visual_feedback(runner)
	_test_ui_button_eligibility(runner)
	_test_phase_five_bureaucracy_cart(runner)
	_test_round3_settings_audio_and_menus(runner)
	_test_controller_glyph_icons_and_settings(runner)

func _test_orientation_and_responsive_config(runner):
	runner.assert_true(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1920, "Base viewport width is 1920")
	runner.assert_true(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 1080, "Base viewport height is 1080")
	runner.assert_true(str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand", "Stretch aspect is expand")
	runner.assert_true(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR, "Handheld orientation is SCREEN_SENSOR (6)")
	runner.assert_true(VW.has_signal("viewport_layout_changed"), "VW exposes viewport_layout_changed signal")
	runner.assert_true(VW.LANDSCAPE_SCALE_SIZE == Vector2i(1920, 1080) and VW.PORTRAIT_SCALE_SIZE == Vector2i(580, 1030), "Orientation scale targets configured")
	runner.assert_true(VW.Chrome.clamped_panel_size(Vector2(1020, 700)).x <= max(240.0, VW.get_viewport_size().x - 32.0), "clamped_panel_size respects viewport width")

	var scene_paths = [
		"res://script/scene/game/main_menu.gd",
		"res://script/scene/game/settings_menu.gd",
		"res://script/scene/game/match_setup.gd",
		"res://script/scene/game/client_connect.gd",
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
		runner.assert_true(loaded_script != null, "Responsive script loads cleanly: " + script_path.get_file())

	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)
	runner.assert_true(VW.get_layout_policy() == VW.LayoutPolicy.HOST_LANDSCAPE, "Host layout policy defaults to HOST_LANDSCAPE")
	runner.assert_true(not VW.is_portrait(), "Host layout policy locks is_portrait() to false")
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)
	runner.assert_true(VW.get_layout_policy() == VW.LayoutPolicy.CLIENT_RESPONSIVE, "Client layout policy switches to CLIENT_RESPONSIVE")
	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)

	var ClientDashboardView = load("res://script/instance/ui/client_dashboard_view.gd")
	var ClientMapView = load("res://script/instance/ui/client_map_view.gd")
	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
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
	runner.assert_true(not dashboard._body_split.vertical, "ClientDashboardView uses two-column split in landscape")
	var action_children = dashboard._phase_actions_box.get_children()
	var card_count = 0
	for child in action_children:
		if child is TextureButton or child is Button:
			card_count += 1
	runner.assert_true(card_count >= 5, "ClientDashboardView Phase 2 renders actual market plant cards plus market button")
	dashboard.queue_free()

	var ClientScreen = load("res://script/scene/game/client_screen.gd")
	var client_screen = ClientScreen.new()
	runner.add_child(client_screen)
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
	runner.assert_true(int(merged.players[0].elektro) == 50 and int(merged.players[1].elektro) == 44, "ClientScreen preserves public Elektro for all players and own private Elektro")
	runner.assert_true(client_screen._plant_market_panel._actual_row.get_child_count() == 4, "ClientScreen PlantMarketPanel displays all 4 actual market cards")
	runner.assert_true(client_screen._plant_market_panel._futures_row.get_child_count() == 4, "ClientScreen PlantMarketPanel displays all 4 futures market cards")
	runner.assert_true(client_screen._plant_market_panel._actual_row.get_child(0).disabled, "ClientScreen PlantMarketPanel is read-only when another seat is active")
	client_screen.queue_free()

	for map_id in ["germany", "united_states"]:
		var map_def = VW.Database.get_map(map_id)
		var active_regions = map_def.regions.keys().slice(0, 3)
		for viewport_size in [Vector2(580, 900), Vector2(1800, 900)]:
			var fit = ClientMapView.compute_fit_transform(viewport_size, map_def, active_regions, false, 68.0, 90.0, 24.0)
			runner.assert_true(fit.zoom >= 0.25 and fit.zoom <= 2.2, "ClientMapView auto-fit zoom in bounds for " + map_id + " at " + str(viewport_size))
			var all_inside = true
			for city_id in map_def.cities.keys():
				var city = map_def.cities[city_id]
				if not active_regions.has(city.region_id):
					continue
				var screen_position = city.position * fit.zoom + fit.offset
				if screen_position.x < 23.0 or screen_position.x > viewport_size.x - 23.0 or screen_position.y < 67.0 or screen_position.y > viewport_size.y - 89.0:
					all_inside = false
					break
			runner.assert_true(all_inside, "ClientMapView auto-fit frames active cities inside safe bounds for " + map_id + " at " + str(viewport_size))

func _test_rich_action_visual_feedback(runner):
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

	var sequence_start = int(match_state.get("action_seq", 0))
	var nomination = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3, bid = 3 })
	runner.assert_true(nomination.accepted, "Visual feedback test: Phase 2 nomination accepted")
	var nomination_event = match_state.get("last_action_event", {})
	runner.assert_true(str(nomination_event.get("action_type", "")) == "select_plant_for_auction" and int(nomination_event.get("plant_number", 0)) == 3 and str(nomination_event.get("player_color", "")) == "red", "Visual feedback Phase 2 nomination populates plant_number and player_color")

	var bid_result = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 4 })
	runner.assert_true(bid_result.accepted, "Visual feedback test: Phase 2 bid accepted")
	var pass_result = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	runner.assert_true(pass_result.accepted, "Visual feedback test: Phase 2 pass accepted")
	var won_event = match_state.get("last_action_event", {})
	runner.assert_true(str(won_event.get("action_type", "")) == "auction_won" and int(won_event.get("plant_number", 0)) == 3 and int(won_event.get("elektro_delta", 0)) == -4 and int(won_event.get("seat_index", -1)) == 1, "Visual feedback auction_won populates plant_number and negative elektro_delta")

	var unseen = VisualFeedbackHelpers.collect_unseen_events(match_state, sequence_start)
	runner.assert_true(unseen.events.size() >= 4, "Visual feedback ring buffer preserves all multi-step Phase 2 events")

	var alice_nomination = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4, bid = 4 })
	runner.assert_true(alice_nomination.accepted and int(match_state.phase) == 3, "Visual feedback test: Phase 2 transitions to Phase 3")
	var phase_two_end_event = match_state.get("last_action_event", {})
	runner.assert_true(bool(phase_two_end_event.get("phase_changed", false)) and int(phase_two_end_event.get("to_phase", 0)) == 3, "Visual feedback marks phase_changed when entering Phase 3")

	var buy_result = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "oil", amount = 2 })
	runner.assert_true(buy_result.accepted, "Visual feedback test: Phase 3 resource buy accepted")
	var buy_event = match_state.get("last_action_event", {})
	runner.assert_true(int(buy_event.get("resources_delta", {}).get("oil", 0)) == 2 and not buy_event.get("resource_prices", []).is_empty() and int(buy_event.get("elektro_delta", 0)) < 0, "Visual feedback Phase 3 buy populates resources_delta, resource_prices, and elektro_delta")

	GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_BUY_RESOURCE, { resource = "coal", amount = 2 })
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(match_state.phase) == 4, "Visual feedback test: Phase 3 transitions to Phase 4")

	var active_regions = match_state.get("active_regions", [])
	var germany = VW.Database.get_map("germany")
	var target_city_id = ""
	for city_id in germany.cities.keys():
		if active_regions.is_empty() or active_regions.has(germany.cities[city_id].region_id):
			target_city_id = city_id
			break
	var build_result = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_BUILD_CITY, { city_id = target_city_id })
	runner.assert_true(build_result.accepted, "Visual feedback test: Phase 4 city build accepted")
	var build_event = match_state.get("last_action_event", {})
	runner.assert_true(str(build_event.get("city_id", "")) == target_city_id and not build_event.get("connection_path", []).is_empty() and int(build_event.get("elektro_delta", 0)) == -10, "Visual feedback Phase 4 build populates city_id, connection_path, and elektro_delta")

	GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PASS_PHASE, {})
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_PHASE, {})
	runner.assert_true(int(match_state.phase) == 5, "Visual feedback test: Phase 4 transitions to Phase 5")

	var power_result = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [4] })
	runner.assert_true(power_result.accepted, "Visual feedback test: Phase 5 power_plants accepted")
	var power_event = match_state.get("last_action_event", {})
	runner.assert_true(int(power_event.get("elektro_delta", 0)) == 10 and power_event.get("powered_plants", []).has(4) and int(power_event.get("resources_delta", {}).get("coal", 0)) == -2, "Visual feedback Phase 5 power_plants populates powered_plants, resources_delta, and positive elektro_delta")

	var host_board = HostBoard.new()
	host_board._game_state = match_state
	var network_payload = host_board._provide_network_state(1)
	runner.assert_true(network_payload.public_state.has("recent_action_events") and not network_payload.public_state.recent_action_events.is_empty(), "Host state_sync payload includes recent_action_events")
	runner.assert_true(network_payload.public_state.has("last_action_event") and int(network_payload.public_state.action_seq) > 0, "Host state_sync payload includes last_action_event and action_seq")

	var client_screen = ClientScreen.new()
	runner.add_child(client_screen)
	client_screen.apply_state(network_payload.public_state, network_payload.private_state)
	client_screen.apply_state(network_payload.public_state, network_payload.private_state)
	runner.assert_true(client_screen._last_action_seq == int(network_payload.public_state.action_seq), "ClientScreen tracks action_seq for visual feedback")
	client_screen.queue_free()
	host_board.queue_free()

func _test_ui_button_eligibility(runner):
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
	runner.add_child(plant_panel)
	plant_panel.set_state(match_state)
	runner.assert_true(not plant_panel._plant_cards[3].disabled and not plant_panel._plant_cards[4].disabled, "PlantMarketPanel enables affordable nomination cards")
	runner.assert_true(plant_panel._plant_cards[5].disabled and plant_panel._plant_cards[6].disabled, "PlantMarketPanel disables unaffordable nomination cards")
	plant_panel.queue_free()

	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_phase_two = {
		phase = 2,
		round_number = 1,
		deck_id = "base_game",
		active_seat = 0,
		actual_market = [3, 4, 5, 6],
		auction = { active = false },
		frida_surcharge = 2
	}
	var private_phase_two = {
		seat_index = 0,
		elektro = 5,
		plants = [],
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(public_phase_two, private_phase_two)
	var phase_two_buttons = dashboard._phase_actions_box.get_children()
	runner.assert_true(phase_two_buttons.size() >= 4 and not phase_two_buttons[0].disabled and phase_two_buttons[1].disabled, "ClientDashboardView nomination respects Frida surcharge affordability")

	match_state.phase = 3
	match_state.players[0].plants = [4]
	match_state.players[0].elektro = 3
	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(VW.Database.get_map("germany"), match_state)
	var coal_button = resource_panel._track_grid.find_child("row_button_coal", true, false)
	var oil_button = resource_panel._track_grid.find_child("row_button_oil", true, false)
	var garbage_button = resource_panel._track_grid.find_child("row_button_garbage", true, false)
	var uranium_button = resource_panel._track_grid.find_child("row_button_uranium", true, false)
	runner.assert_true(coal_button != null and not coal_button.disabled, "ResourceMarketPanel enables coal button when player has coal plant and can afford it")
	runner.assert_true(oil_button.disabled and garbage_button.disabled and uranium_button.disabled, "ResourceMarketPanel disables resource buttons player cannot hold")
	resource_panel._on_resource_row_activated("coal")
	resource_panel._on_resource_row_activated("coal")
	resource_panel._on_resource_row_activated("coal")
	var coal_button_after = resource_panel._track_grid.find_child("row_button_coal", true, false)
	runner.assert_true(coal_button_after != null and coal_button_after.disabled, "ResourceMarketPanel disables coal button once cart exhausts Elektro")
	resource_panel.queue_free()

	var public_phase_three = {
		phase = 3,
		round_number = 1,
		deck_id = "base_game",
		active_seat = 0,
		resource_market = match_state.resource_market
	}
	var private_phase_three = {
		seat_index = 0,
		elektro = 5,
		plants = [4],
		stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(public_phase_three, private_phase_three)
	var phase_three_buttons = dashboard._phase_actions_box.get_children()
	runner.assert_true(phase_three_buttons.size() >= 4 and not phase_three_buttons[0].disabled and phase_three_buttons[1].disabled and phase_three_buttons[2].disabled and phase_three_buttons[3].disabled, "ClientDashboardView Phase 3 disables resources player cannot store")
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
	runner.add_child(map_board)
	map_board.set_state(germany, match_state)
	runner.assert_true(map_board._city_buttons.has(target_city_id) and map_board._city_buttons[target_city_id].disabled, "MapBoardView disables city button when player cannot afford it")
	match_state.players[0].elektro = 50
	map_board.set_state(germany, match_state)
	runner.assert_true(map_board._city_buttons.has(target_city_id) and not map_board._city_buttons[target_city_id].disabled, "MapBoardView enables city button when player can afford it")
	map_board.queue_free()

	var client_map = ClientMapView.new()
	runner.add_child(client_map)
	var public_phase_four = {
		map_id = "germany",
		phase = 4,
		step = 1,
		active_seat = 0,
		active_regions = active_regions,
		city_occupancy = match_state.city_occupancy,
		players = match_state.players
	}
	client_map.update_state(public_phase_four, { seat_index = 0, elektro = 5, built_cities = [] })
	client_map._on_city_tapped(target_city_id)
	runner.assert_true(client_map._build_button.visible and client_map._build_button.disabled, "ClientMapView disables Build button when player cannot afford city")
	client_map.update_state(public_phase_four, { seat_index = 0, elektro = 50, built_cities = [] })
	runner.assert_true(client_map._build_button.visible and not client_map._build_button.disabled, "ClientMapView enables Build button when player can afford city")
	client_map.update_state(public_phase_four, { seat_index = 0, elektro = 50, built_cities = [target_city_id] })
	runner.assert_true(client_map._city_list_panel.visible, "ClientMapView left city list column is always visible")
	var client_list_excludes_built = true
	var client_list_sorted = true
	var client_prev_name = ""
	for child in client_map._city_list_box.get_children():
		var cid = str(child.get_meta("city_id", ""))
		if cid == target_city_id:
			client_list_excludes_built = false
		var city_obj = germany.cities.get(cid, null)
		if city_obj != null:
			if client_prev_name != "" and client_prev_name.naturalnocasecmp_to(str(city_obj.name)) > 0:
				client_list_sorted = false
			client_prev_name = str(city_obj.name)
	runner.assert_true(client_list_excludes_built, "ClientMapView city list excludes cities built by seated client")
	runner.assert_true(client_list_sorted, "ClientMapView city list is alphabetically sorted")
	client_map.queue_free()

	var main_menu_script = load("res://script/scene/game/main_menu.gd")
	var main_menu = main_menu_script.new()
	runner.add_child(main_menu)
	var version_label = main_menu.find_child("VersionLabel", true, false)
	var expected_version = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	runner.assert_true(version_label != null and version_label.text == "v" + expected_version and not expected_version.is_empty(), "MainMenu displays project version string")
	main_menu.queue_free()

func _test_round3_settings_audio_and_menus(runner):
	var SettingsScript = load("res://script/singleton/settings.gd")
	var temp_settings_path = "user://test_round3_settings_" + str(Time.get_ticks_usec()) + ".ini"
	var fresh_settings = SettingsScript.new()
	fresh_settings.settings_path = temp_settings_path
	fresh_settings.load()
	runner.assert_true(fresh_settings.music_volume_percent() == 50, "Fresh settings default music volume to 50%")
	if FileAccess.file_exists(temp_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_settings_path))
	fresh_settings.free()

	var AudioScript = load("res://script/singleton/audio.gd")
	var audio_a = AudioScript.new()
	var audio_b = AudioScript.new()
	var sample_tracks = [
		"res://asset/generated/audio/music/Menu 01.wav",
		"res://asset/generated/audio/music/Menu 02.wav",
		"res://asset/generated/audio/music/Menu 03.wav"
	]
	var first_pick = audio_a._next_track_for_category("menu", sample_tracks)
	var second_pick = audio_b._next_track_for_category("menu", sample_tracks)
	runner.assert_true(sample_tracks.has(first_pick) and sample_tracks.has(second_pick), "Audio track picker returns valid tracks")
	runner.assert_true(first_pick != second_pick, "Fresh Audio instance avoids repeating previous session track")
	audio_a.free()
	audio_b.free()

	var MatchSetupScript = load("res://script/scene/game/match_setup.gd")
	var labels = []
	for option in MatchSetupScript.RADIO_OPTIONS:
		labels.append(str(option.label))
	runner.assert_true(labels == ["Human", "Frida", "Robot"], "MatchSetup RADIO_OPTIONS uses Human, Frida, Robot")

	var SeatRegistry = load("res://script/instance/network/seat_registry.gd")
	var registry = SeatRegistry.new()
	registry.configure_seats([
		{ player_name = "H1", color = "red", control_mode = SeatRegistry.CONTROL_HUMAN },
		{ player_name = "L1", color = "blue", control_mode = SeatRegistry.CONTROL_LOCAL },
		{ player_name = "R1", color = "green", control_mode = SeatRegistry.CONTROL_REMOTE }
	])
	runner.assert_true(registry.is_human_mode(SeatRegistry.CONTROL_HUMAN) and registry.is_human_mode(SeatRegistry.CONTROL_LOCAL) and registry.is_human_mode(SeatRegistry.CONTROL_REMOTE), "SeatRegistry treats human, local, and remote as human modes")
	runner.assert_true(registry.assign_peer_to_seat(10, "dev10", 0), "Remote client can claim a Human seat")

	var ClientConnect = load("res://script/scene/game/client_connect.gd")
	var client_connect = ClientConnect.new()
	runner.add_child(client_connect)
	runner.assert_true(client_connect._connection_panel != null and client_connect._seat_selection_panel != null and client_connect._host_ip_input != null, "ClientConnect hosts connection and seat selection panels")
	client_connect.queue_free()

	var ClientScreen = load("res://script/scene/game/client_screen.gd")
	var client_screen = ClientScreen.new()
	runner.add_child(client_screen)
	runner.assert_true(client_screen.get("_connection_panel") == null and client_screen.get("_seat_selection_panel") == null, "ClientScreen excludes connection and seat selection panels")
	runner.assert_true(client_screen._log_tab_button != null and client_screen._log_view != null, "ClientScreen exposes Action Log tab and embedded log view")
	client_screen.queue_free()

func _test_phase_five_bureaucracy_cart(runner):
	const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
	const ClientDashboardView = preload("res://script/instance/ui/client_dashboard_view.gd")

	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	match_state.phase = 5
	match_state.turn_order = [0, 1]
	match_state.active_turn_position = 0
	match_state.players[0].plants = [4, 8, 9]
	match_state.players[0].built_cities = ["berlin", "hamburg", "munich"]
	match_state.players[0].plant_resources = {
		"4": ["coal", "coal"],
		"8": ["coal", "coal", "coal"],
		"9": []
	}
	match_state.players[0].stored_resources = { coal = 5, oil = 0, garbage = 0, uranium = 0 }

	var panel = BureaucracyPanel.new()
	runner.add_child(panel)
	panel.set_state(match_state)
	runner.assert_true(not panel._plant_buttons[4].disabled and not panel._plant_buttons[8].disabled and panel._plant_buttons[9].disabled, "BureaucracyPanel enables plants with sufficient fuel and disables plants without fuel")
	runner.assert_true(panel._power_button.disabled and panel._clear_button.disabled and not panel._pass_button.disabled, "BureaucracyPanel disables Power and Clear until at least one plant is selected")

	panel._on_plant_toggled(4)
	runner.assert_true(int(panel._resource_overlay_counts.get("coal", 0)) == 2, "BureaucracyPanel marks 2 coal tokens for removal when Plant #4 is selected")
	runner.assert_true(not panel._plant_buttons[8].disabled, "BureaucracyPanel keeps Plant #8 enabled when Plant #8 has its own 3 coal")
	runner.assert_true(not panel._power_button.disabled and not panel._clear_button.disabled and panel._cart_summary_label.text.contains("+22 elektro"), "BureaucracyPanel enables Power and shows +22 elektro payout")

	panel._on_clear_pressed()
	runner.assert_true(int(panel._resource_overlay_counts.get("coal", 0)) == 0 and panel._power_button.disabled and not panel._plant_buttons[8].disabled, "BureaucracyPanel Clear resets selected plants and red X overlays")

	var emitted_payload = [{}]
	var passed_signal = [false]
	panel.power_plants_requested.connect(func(payload):
		emitted_payload[0] = payload
	)
	panel.pass_requested.connect(func():
		passed_signal[0] = true
	)
	panel._on_plant_toggled(8)
	panel._on_power_pressed()
	runner.assert_true(emitted_payload[0].get("plants", []) == [8], "BureaucracyPanel Power emits selected plants")
	panel._on_pass_pressed()
	runner.assert_true(passed_signal[0], "BureaucracyPanel Pass emits pass_requested")
	runner.assert_true(panel._payments_grid != null and panel._payments_grid.get_child_count() == 21, "BureaucracyPanel hosts 21-cell PAYMENTS grid")
	panel.queue_free()

	_test_resources_and_plants_ui(runner)

	var dashboard = ClientDashboardView.new()
	runner.add_child(dashboard)
	var public_phase_five = {
		phase = 5,
		step = 1,
		deck_id = "base_game",
		active_seat = 0,
		end_game_triggered = false
	}
	var private_phase_five = {
		seat_index = 0,
		player_name = "Alice",
		color = "red",
		elektro = 40,
		plants = [4, 9],
		built_cities = ["berlin"],
		stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
	}
	dashboard.update_state(public_phase_five, private_phase_five)
	dashboard._on_phase_five_plant_toggled(4)
	runner.assert_true(dashboard._phase_hint_label.text.contains("+22 elektro"), "ClientDashboardView Phase 5 cart displays payout for selected plants")
	dashboard.queue_free()

func _test_resources_and_plants_ui(runner):
	const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")
	const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
	const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
	const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")

	var plant_four = VW.Database.get_plant("base_game", 4)
	var plant_eight = VW.Database.get_plant("base_game", 8)
	var plant_thirteen = VW.Database.get_plant("base_game", 13)
	var card_four = OwnedPlantCard.new()
	runner.add_child(card_four)
	card_four.setup(plant_four, "base_game", {
		slots = [
			{ resource = "coal", checked = false, interactive = false },
			{ resource = "coal", checked = true, interactive = true },
			{ resource = "", checked = false, interactive = false },
			{ resource = "", checked = false, interactive = false }
		]
	})
	var pip_one = card_four.get_pip_control(1)
	runner.assert_true(card_four.get_pip_count() == 4 and pip_one != null and pip_one.get_node_or_null("CheckmarkOverlay") != null, "OwnedPlantCard renders 4 pips for cost-2 coal plant with CheckmarkOverlay")
	card_four.queue_free()

	var card_eight = OwnedPlantCard.new()
	runner.add_child(card_eight)
	card_eight.setup(plant_eight, "base_game", { stored_tokens = [] })
	runner.assert_true(card_eight.get_pip_count() == 6, "OwnedPlantCard renders 6 pips for cost-3 plant")
	card_eight.queue_free()

	var card_eco = OwnedPlantCard.new()
	runner.add_child(card_eco)
	card_eco.setup(plant_thirteen, "base_game", { stored_tokens = [] })
	runner.assert_true(card_eco.get_pip_count() == 0, "OwnedPlantCard renders 0 pips for ecological plant")
	card_eco.queue_free()

	var market_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	market_state.players[0].plants = [4, 5]
	market_state.players[0].plant_resources = { "4": ["coal"], "5": [] }
	market_state.players[0].stored_resources = { coal = 1, oil = 0, garbage = 0, uranium = 0 }
	var plant_panel = PlantMarketPanel.new()
	runner.add_child(plant_panel)
	plant_panel.set_state(market_state)
	var has_payments_in_plant_market = plant_panel.find_child("PAYMENTS (Bureaucracy Income)", true, false) != null
	runner.assert_true(not has_payments_in_plant_market, "PlantMarketPanel no longer contains PAYMENTS table")
	runner.assert_true(plant_panel._owned_plants_row.get_child_count() == 2 and plant_panel._owned_plants_row.get_child(0) is OwnedPlantCard, "PlantMarketPanel renders OwnedPlantCard widgets beneath market")
	runner.assert_true(plant_panel._owned_content_row.get_child(0) == plant_panel._pass_phase_button and plant_panel._owned_content_row.get_child(1) == plant_panel._owned_plants_row, "PlantMarketPanel places Pass Phase 2 button to the left of owned plants")
	runner.assert_true(not plant_panel._pass_phase_button.visible, "PlantMarketPanel hides Pass Phase 2 button in Round 1")
	market_state.round_number = 2
	plant_panel.set_state(market_state)
	runner.assert_true(plant_panel._pass_phase_button.visible and not plant_panel._pass_phase_button.disabled, "PlantMarketPanel shows Pass Phase 2 button in Round 2+")
	market_state.round_number = 1
	plant_panel.queue_free()

	market_state.phase = 3
	market_state.turn_order = [0, 1]
	market_state.active_turn_position = 0
	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(VW.Database.get_map("germany"), market_state)
	resource_panel._on_resource_row_activated("coal")
	runner.assert_true(resource_panel._pending_placements.size() == 1 and int(resource_panel._pending_placements[0].plant_number) == 4, "ResourceMarketPanel stages first coal onto first valid plant #4")
	var card_on_four = resource_panel._owned_plant_cards[4]
	var staged_pip = card_on_four.get_pip_control(1)
	runner.assert_true(staged_pip != null and staged_pip.get_node_or_null("CheckmarkOverlay") != null, "ResourceMarketPanel staged pip displays green checkmark overlay")
	resource_panel._on_staged_pip_activated(4, 1, card_on_four.get_slot_data_list()[1])
	runner.assert_true(int(resource_panel._pending_placements[0].plant_number) == 5, "Clicking green-checkmark staged pip cycles coal to next valid plant #5")
	var emitted_orders = []
	resource_panel.purchase_requested.connect(func(order):
		emitted_orders.append(order)
	)
	resource_panel._on_purchase_pressed()
	runner.assert_true(emitted_orders.size() == 1 and int(emitted_orders[0].placements[0].plant_number) == 5, "ResourceMarketPanel Purchase emits cycled plant_number=5 placement")
	resource_panel._on_clear_pressed()
	runner.assert_true(resource_panel._pending_placements.is_empty(), "ResourceMarketPanel Reset clears staged placements")
	resource_panel.queue_free()

	var hybrid_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	hybrid_state.phase = 5
	hybrid_state.turn_order = [0, 1]
	hybrid_state.active_turn_position = 0
	hybrid_state.players[0].plants = [5]
	hybrid_state.players[0].built_cities = ["berlin", "hamburg"]
	hybrid_state.players[0].plant_resources = { "5": ["coal", "coal", "oil", "oil"] }
	hybrid_state.players[0].stored_resources = { coal = 2, oil = 2, garbage = 0, uranium = 0 }
	var bureaucracy_panel = BureaucracyPanel.new()
	runner.add_child(bureaucracy_panel)
	bureaucracy_panel.set_state(hybrid_state)
	bureaucracy_panel._on_plant_toggled(5)
	bureaucracy_panel._on_hybrid_pip_activated(5, 0, {})
	bureaucracy_panel._on_hybrid_pip_activated(5, 1, {})
	var hybrid_payload = [{}]
	bureaucracy_panel.power_plants_requested.connect(func(payload):
		hybrid_payload[0] = payload
	)
	bureaucracy_panel._on_power_pressed()
	runner.assert_true(hybrid_payload[0].get("fuel_allocations", {}).get("5", []) == ["coal", "coal"], "BureaucracyPanel hybrid pip allocation emits exact 2 coal selection")
	bureaucracy_panel.queue_free()

func _test_controller_glyph_icons_and_settings(runner):
	runner.assert_true(VW.Settings.gamepad_icon_style() == "steam", "Controller icon style defaults to steam")
	for style_id in ["xbox", "playstation", "switch", "steam"]:
		VW.Settings.set_gamepad_icon_style(style_id)
		VW.Settings.load()
		runner.assert_true(VW.Settings.gamepad_icon_style() == style_id, "Controller icon style persists across reload: " + style_id)

	for style_id in ["steam", "xbox", "playstation", "switch"]:
		for button_index in VW.Settings.GAMEPAD_BUTTON_NAMES.keys():
			var button_texture = VW.Assets.get_gamepad_button_texture(button_index, style_id)
			runner.assert_true(button_texture is Texture2D, "Gamepad button glyph exists for " + style_id + " button " + str(button_index))
		for trigger_side in ["left", "right"]:
			var trigger_texture = VW.Assets.get_gamepad_trigger_texture(trigger_side, style_id)
			runner.assert_true(trigger_texture is Texture2D, "Gamepad trigger glyph exists for " + style_id + " " + trigger_side)
	runner.assert_true(VW.Assets.get_gamepad_button_texture(-1, "steam") == null, "Unbound gamepad button returns null glyph")

	VW.Settings.set_gamepad_icon_style("steam")
	VW.Chrome.set_gamepad_active(true)
	var action_button = VW.Chrome.styled_button("Undo", 14)
	var trigger_button = VW.Chrome.styled_button("Action Log", 14)
	runner.add_child(action_button)
	runner.add_child(trigger_button)
	VW.Chrome.bind_action_hotkey_label(action_button, "Undo", "undo_action")
	VW.Chrome.bind_trigger_hotkey_label(trigger_button, "Action Log", "left")
	runner.assert_true(action_button.text == "Undo" and action_button.icon is Texture2D, "Gamepad mode shows glyph icon and plain text on action hotkey button")
	runner.assert_true(trigger_button.text == "Action Log" and trigger_button.icon is Texture2D, "Gamepad mode shows trigger glyph icon and plain text on trigger hotkey button")
	var steam_action_icon = action_button.icon
	var steam_trigger_icon = trigger_button.icon

	VW.Settings.set_gamepad_icon_style("xbox")
	runner.assert_true(action_button.icon != steam_action_icon and action_button.icon is Texture2D, "Changing icon style swaps action hotkey button glyph")
	runner.assert_true(trigger_button.icon != steam_trigger_icon and trigger_button.icon is Texture2D, "Changing icon style swaps trigger hotkey button glyph")

	VW.Chrome.set_gamepad_active(false)
	runner.assert_true(action_button.icon == null and action_button.text.contains("["), "Keyboard mode clears icon and restores key hint on action button")
	runner.assert_true(trigger_button.icon == null and trigger_button.text == "Action Log", "Keyboard mode clears icon and leaves plain text on trigger button")
	action_button.queue_free()
	trigger_button.queue_free()

	VW.Settings.set_gamepad_icon_style("steam")
	var SettingsMenu = load("res://script/scene/game/settings_menu.gd")
	var settings_menu = SettingsMenu.new()
	runner.add_child(settings_menu)
	runner.assert_true(settings_menu._gamepad_icon_style_selector != null and settings_menu._gamepad_icon_style_selector.selected == 0, "SettingsMenu mounts Controller Icons selector defaulting to Steam Controller")
	var undo_pad_button = settings_menu._gamepad_buttons["undo_action"]
	var steam_settings_icon = undo_pad_button.icon
	runner.assert_true(undo_pad_button.text == "" and steam_settings_icon is Texture2D, "SettingsMenu bound gamepad button shows glyph icon with empty text")

	settings_menu._gamepad_icon_style_selector.select(2)
	settings_menu._on_gamepad_icon_style_selected(2)
	runner.assert_true(VW.Settings.gamepad_icon_style() == "playstation", "Selecting PlayStation Series updates gamepad_icon_style")
	runner.assert_true(undo_pad_button.icon != steam_settings_icon and undo_pad_button.icon is Texture2D, "Selecting PlayStation Series updates SettingsMenu gamepad icons live")

	settings_menu._on_bind_button_pressed("undo_action", "gamepad")
	runner.assert_true(undo_pad_button.icon == null and undo_pad_button.text == "Press a button...", "Listening for gamepad rebind clears icon and shows prompt")
	settings_menu._cancel_listening()
	runner.assert_true(undo_pad_button.text == "" and undo_pad_button.icon is Texture2D, "Canceling gamepad rebind restores glyph icon")
	settings_menu.queue_free()

	VW.Settings.set_gamepad_icon_style("steam")
	VW.Chrome.set_gamepad_active(false)
