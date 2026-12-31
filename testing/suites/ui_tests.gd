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
	_test_plant_market_polish(runner)
	_test_resource_cart_decrement_and_efficiency(runner)
	_test_bureaucracy_zero_payout_and_rearrangement_ui(runner)
	_test_map_building_cart_remaining_cash_and_auto_complete_ui(runner)
	_test_map_board_borders_slot_costs_dots_target_and_norfolk_raleigh(runner)
	await _test_host_header_thresholds_circle_arrow_and_swapped_notices(runner)
	await _test_frida_three_plant_layout_and_portrait_client_width(runner)
	await _test_final_standings_toggle_and_main_menu_timestamps(runner)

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
	var first_client_slot = client_screen._plant_market_panel._actual_row.get_child(0)
	var first_client_card = first_client_slot.get_meta("card_button", first_client_slot)
	runner.assert_true(first_client_card.disabled, "ClientScreen PlantMarketPanel is read-only when another seat is active")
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
	runner.assert_true(not ("_city_list_panel" in client_map), "ClientMapView no longer has a left city list column")
	VW.Chrome.set_gamepad_active(false)
	client_map._on_city_tapped(target_city_id)
	runner.assert_true(not client_map._reticle_overlay.reticle_visible, "ClientMapView hides target reticle when gamepad is inactive")
	VW.Chrome.set_gamepad_active(true)
	runner.assert_true(client_map._reticle_overlay.reticle_visible, "ClientMapView shows target reticle when gamepad is active")
	VW.Chrome.set_gamepad_active(false)
	runner.assert_true(not client_map._reticle_overlay.reticle_visible, "ClientMapView hides target reticle immediately when switching off gamepad")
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
	runner.assert_true(SeatRegistry.is_human_mode(SeatRegistry.CONTROL_HUMAN) and SeatRegistry.is_human_mode(SeatRegistry.CONTROL_LOCAL) and SeatRegistry.is_human_mode(SeatRegistry.CONTROL_REMOTE), "SeatRegistry treats human, local, and remote as human modes")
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
	runner.assert_true(resource_panel._pending_placements.size() == 1 and int(resource_panel._pending_placements[0].plant_number) == 5, "ResourceMarketPanel stages first coal onto highest-tie-break valid plant #5")
	var card_on_five = resource_panel._owned_plant_cards[5]
	var staged_pip = card_on_five.get_pip_control(0)
	runner.assert_true(staged_pip != null and staged_pip.get_node_or_null("CheckmarkOverlay") != null, "ResourceMarketPanel staged pip displays green checkmark overlay")
	resource_panel._on_staged_pip_activated(5, 0, card_on_five.get_slot_data_list()[0])
	runner.assert_true(int(resource_panel._pending_placements[0].plant_number) == 4, "Clicking green-checkmark staged pip cycles coal to next valid plant #4")
	var emitted_orders = []
	resource_panel.purchase_requested.connect(func(order):
		emitted_orders.append(order)
	)
	resource_panel._on_purchase_pressed()
	runner.assert_true(emitted_orders.size() == 1 and int(emitted_orders[0].placements[0].plant_number) == 4, "ResourceMarketPanel Purchase emits cycled plant_number=4 placement")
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
	var pad_buttons = settings_menu._gamepad_buttons
	_test_map_bindings(runner, settings_menu)
	runner.assert_true(pad_buttons["previous_panel"].get_index() == pad_buttons["next_panel"].get_index() + settings_menu._bindings_grid.columns, "Previous Panel immediately follows Next Panel")
	var permanent_button = pad_buttons["permanent_action"]
	runner.assert_true(permanent_button.icon == VW.Assets.get_gamepad_trigger_texture("right") and permanent_button.tooltip_text == "Right Trigger", "Permanent Action defaults to Right Trigger")
	settings_menu._on_bind_button_pressed("permanent_action", "gamepad")
	var button_event = InputEventJoypadButton.new()
	button_event.button_index = JOY_BUTTON_X
	button_event.pressed = true
	settings_menu._input(button_event)
	var trigger = InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	runner.assert_true(button_event.is_action_pressed("permanent_action") and not trigger.is_action_pressed("permanent_action"), "Rebinding Permanent Action removes the old trigger")
	settings_menu._on_bind_button_pressed("permanent_action", "gamepad")
	settings_menu._input(trigger)
	VW.Settings.load()
	runner.assert_true(trigger.is_action_pressed("permanent_action") and not button_event.is_action_pressed("permanent_action"), "Rebinding to Right Trigger persists after settings reload")
	runner.assert_true(permanent_button.icon == VW.Assets.get_gamepad_trigger_texture("right"), "Rebinding restores the trigger icon")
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

func _test_map_bindings(runner, settings_menu):
	for direction in ["up", "down", "left", "right"]:
		runner.assert_true(VW.Settings.action_display_name("pan_" + direction) == "Move " + direction.capitalize(), "Movement label uses Move " + direction.capitalize())
	var key_buttons = settings_menu._keybind_buttons
	var pad_buttons = settings_menu._gamepad_buttons
	runner.assert_true(key_buttons["map_pan"].text == "Left Click" and pad_buttons["map_pan"].tooltip_text == "Left Stick", "Map Pan shows the mouse and whole-stick defaults")
	runner.assert_true(VW.Settings.action_display_name("zoom_in") == "Map Zoom In" and VW.Settings.action_display_name("zoom_out") == "Map Zoom Out", "Map Zoom labels identify the map controls")
	runner.assert_true(pad_buttons["zoom_in"].tooltip_text == "Right Stick + (Up)" and pad_buttons["zoom_out"].tooltip_text == "Right Stick - (Down)", "Map Zoom shows opposite right stick directions")
	var zoom_key = InputEventKey.new()
	zoom_key.pressed = true
	zoom_key.keycode = KEY_EQUAL
	runner.assert_true(zoom_key.is_action_pressed("zoom_in"), "Equals zooms in")
	zoom_key.keycode = KEY_MINUS
	runner.assert_true(zoom_key.is_action_pressed("zoom_out"), "Minus zooms out")

	var drag_button = InputEventMouseButton.new()
	drag_button.button_index = MOUSE_BUTTON_MIDDLE
	drag_button.pressed = true
	settings_menu._on_bind_button_pressed("map_pan", "keyboard")
	settings_menu._input(drag_button)
	var motion = InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_RIGHT_X
	motion.axis_value = -0.8
	settings_menu._on_bind_button_pressed("map_pan", "gamepad")
	settings_menu._input(motion)
	motion.axis = JOY_AXIS_LEFT_Y
	settings_menu._on_bind_button_pressed("zoom_in", "gamepad")
	settings_menu._input(motion)
	motion.axis_value = 0.8
	settings_menu._on_bind_button_pressed("zoom_out", "gamepad")
	settings_menu._input(motion)
	VW.Settings.load()
	runner.assert_true(drag_button.is_action_pressed("map_pan") and key_buttons["map_pan"].text == "Middle Click", "Map Pan mouse remapping persists")
	runner.assert_true(motion.is_action_pressed("zoom_out") and not motion.is_action_pressed("map_pan"), "Rebinding zoom out captures left stick down")
	motion.axis_value = -0.8
	runner.assert_true(motion.is_action_pressed("zoom_in") and not motion.is_action_pressed("zoom_out"), "Rebinding zoom in captures left stick up")
	motion.axis = JOY_AXIS_RIGHT_Y
	runner.assert_true(motion.is_action_pressed("map_pan") and not motion.is_action_pressed("zoom_in"), "Map Pan captures the whole stick from horizontal motion")
	settings_menu._on_reset_bindings_pressed()
	runner.assert_true(not drag_button.is_action_pressed("map_pan") and motion.is_action_pressed("zoom_in") and not motion.is_action_pressed("map_pan"), "Reset restores the default map controls")

func _test_plant_market_polish(runner):
	const PlantMarketPanel = preload("res://script/instance/ui/plant_market_panel.gd")
	const OwnedPlantCard = preload("res://script/instance/ui/owned_plant_card.gd")

	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" },
			{ player_name = "Carol", color = "green", control_mode = "local" }
		]
	})
	match_state.actual_market = [3, 4, 5, 6]
	match_state.futures_market = [7, 8, 9, 10]

	var plant_panel = PlantMarketPanel.new()
	runner.add_child(plant_panel)
	plant_panel.set_state(match_state)

	var empty_summary_label = plant_panel._round_summary_row.find_child("round_summary_empty_label", true, false)
	runner.assert_true(empty_summary_label != null, "PlantMarketPanel round summary shows empty state before any plant is won")

	var card_three_initial = plant_panel._plant_cards.get(3, null)
	runner.assert_true(card_three_initial != null, "PlantMarketPanel renders Plant #3 card")
	var initial_style = card_three_initial.get_theme_stylebox("normal") as StyleBoxFlat
	var market_card_rounded = (
		initial_style != null
		and initial_style.corner_radius_top_left > 0
		and initial_style.corner_radius_top_left == initial_style.corner_radius_top_right
		and initial_style.corner_radius_top_left == initial_style.corner_radius_bottom_left
		and initial_style.corner_radius_top_left == initial_style.corner_radius_bottom_right
	)
	runner.assert_true(market_card_rounded, "PlantMarketPanel applies consistent rounded corners to market plant card styles")

	var power_badge = card_three_initial.find_child("power_output_badge", true, false)
	runner.assert_true(power_badge == null, "Market plant card renders power output natively in card art without an overlay badge")

	var owned_card = OwnedPlantCard.new()
	runner.add_child(owned_card)
	owned_card.setup(VW.Database.get_plant("base_game", 5), "base_game", { card_size = Vector2(124, 162), stored_tokens = [] })
	var owned_frame = owned_card.find_child("CardFrame", true, false)
	var owned_style = owned_frame.get_theme_stylebox("panel") as StyleBoxFlat if owned_frame != null else null
	var owned_card_rounded = (
		owned_style != null
		and owned_style.corner_radius_top_left > 0
		and owned_style.corner_radius_top_left == owned_style.corner_radius_top_right
		and owned_style.corner_radius_top_left == owned_style.corner_radius_bottom_left
		and owned_style.corner_radius_top_left == owned_style.corner_radius_bottom_right
	)
	runner.assert_true(owned_card_rounded, "OwnedPlantCard applies consistent rounded corners to card frame style")
	var owned_power_badge = owned_card.find_child("power_output_badge", true, false)
	runner.assert_true(owned_power_badge == null, "OwnedPlantCard renders power output natively in card art without an overlay badge")
	owned_card.queue_free()

	var futures_card_ten = plant_panel._plant_cards.get(10, null)
	runner.assert_true(futures_card_ten != null and futures_card_ten.modulate.a < 0.85, "Futures Market card stays dimmed and unhighlighted")

	var nominate_result = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3, bid = 3 })
	runner.assert_true(nominate_result.accepted, "Plant Market polish test: Alice nominates Plant #3 at 3E")
	plant_panel.set_state(match_state)

	var active_card = plant_panel._plant_cards.get(3, null)
	var inactive_card = plant_panel._plant_cards.get(4, null)
	var active_slot = active_card.get_parent() if active_card != null else null
	var inactive_slot = inactive_card.get_parent() if inactive_card != null else null
	var overlay = active_slot.find_child("active_auction_house_overlay", true, false) if active_slot != null else null
	var house_icon = active_slot.find_child("active_auction_house_icon", true, false) if active_slot != null else null
	var overlay_above_card = overlay != null and active_card.find_child("active_auction_house_overlay", true, false) == null and overlay.get_index() < active_card.get_index()
	runner.assert_true(overlay_above_card and house_icon != null and str(overlay.get_meta("player_color", "")) == "red" and house_icon.texture == VW.Assets.get_house_texture("red"), "Active auction plant card displays colored house badge above card rather than overlaid")
	runner.assert_true(inactive_slot != null and inactive_slot.find_child("active_auction_house_overlay", true, false) == null, "Non-auctioned market plant card does not show active auction house badge")

	var raise_result = GameEngine.apply_action(match_state, 1, NetworkProtocol.ACTION_PLACE_BID, { amount = 5 })
	runner.assert_true(raise_result.accepted, "Plant Market polish test: Bob raises bid to 5E")
	plant_panel.set_state(match_state)

	var raised_card = plant_panel._plant_cards.get(3, null)
	var raised_slot = raised_card.get_parent() if raised_card != null else null
	var raised_overlay = raised_slot.find_child("active_auction_house_overlay", true, false) if raised_slot != null else null
	var raised_bid_label = raised_slot.find_child("active_auction_bid_label", true, false) if raised_slot != null else null
	var raised_currency_icon = raised_slot.find_child("active_auction_currency_icon", true, false) if raised_slot != null else null
	runner.assert_true(raised_overlay != null and str(raised_overlay.get_meta("player_color", "")) == "blue" and raised_bid_label != null and raised_bid_label.text == "5" and raised_currency_icon != null and raised_currency_icon.texture is Texture2D, "Active auction house badge above card updates to new high bidder color, numeric bid value, and Elektro icon")

	var alice_marker = plant_panel._auction_bidders_row.find_child("bidder_marker_0", true, false)
	var bob_marker = plant_panel._auction_bidders_row.find_child("bidder_marker_1", true, false)
	var carol_marker = plant_panel._auction_bidders_row.find_child("bidder_marker_2", true, false)
	var alice_bid_label = alice_marker.find_child("bid_value_label", true, false) if alice_marker != null else null
	var bob_bid_label = bob_marker.find_child("bid_value_label", true, false) if bob_marker != null else null
	var bob_currency_icon = bob_marker.find_child("bid_currency_icon", true, false) if bob_marker != null else null
	var carol_bid_label = carol_marker.find_child("bid_value_label", true, false) if carol_marker != null else null
	runner.assert_true(alice_bid_label != null and alice_bid_label.text == "3E", "PlantMarketPanel displays Alice's current bid marker (3E)")
	runner.assert_true(bob_bid_label != null and bob_bid_label.text == "5E" and bool(bob_marker.get_meta("is_high_bidder", false)) and bob_currency_icon != null and bob_currency_icon.texture is Texture2D, "PlantMarketPanel displays Bob's high bid marker with compact currency symbol under color indicator")
	runner.assert_true(carol_bid_label != null and carol_bid_label.text == "--E", "PlantMarketPanel displays participating bidder without bid as --E")

	GameEngine.apply_action(match_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_PASS_AUCTION, {})
	plant_panel.set_state(match_state)

	var bob_purchase = plant_panel._round_summary_row.find_child("round_purchase_3", true, false)
	var bob_purchase_label = bob_purchase.find_child("round_purchase_label", true, false) if bob_purchase != null else null
	runner.assert_true(bob_purchase != null and bob_purchase_label != null and bob_purchase_label.text.contains("Bob") and bob_purchase_label.text.contains("#3") and bob_purchase_label.text.contains("5E"), "PlantMarketPanel bottom round summary displays Bob winning Plant #3 for 5E")

	GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 4, bid = 4 })
	GameEngine.apply_action(match_state, 2, NetworkProtocol.ACTION_PASS_AUCTION, {})
	plant_panel.set_state(match_state)

	var alice_purchase = plant_panel._round_summary_row.find_child("round_purchase_4", true, false)
	var alice_purchase_label = alice_purchase.find_child("round_purchase_label", true, false) if alice_purchase != null else null
	runner.assert_true(plant_panel._round_summary_row.get_child_count() == 2 and alice_purchase != null and alice_purchase_label != null and alice_purchase_label.text.contains("Alice") and alice_purchase_label.text.contains("#4") and alice_purchase_label.text.contains("4E"), "PlantMarketPanel bottom round summary accumulates multiple winners during the current round")
	plant_panel.queue_free()

func _test_resource_cart_decrement_and_efficiency(runner):
	const ResourceMarketPanel = preload("res://script/instance/ui/resource_market_panel.gd")
	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	match_state.phase = 3
	match_state.turn_order = [0, 1]
	match_state.active_turn_position = 0
	match_state.players[0].plants = [4, 12, 15]
	match_state.players[0].plant_resources = { "4": [], "12": [], "15": [] }
	match_state.players[0].stored_resources = { coal = 0, oil = 0, garbage = 0, uranium = 0 }
	match_state.players[0].elektro = 50

	var resource_panel = ResourceMarketPanel.new()
	runner.add_child(resource_panel)
	resource_panel.set_state(VW.Database.get_map("germany"), match_state)
	runner.assert_true(resource_panel._remove_one_button != null and resource_panel._remove_one_button.disabled, "ResourceMarketPanel Remove One button starts disabled when cart is empty")

	resource_panel._on_resource_row_activated("coal")
	resource_panel._on_resource_row_activated("coal")
	resource_panel._on_resource_row_activated("oil")
	runner.assert_true(
		resource_panel._pending_placements.size() == 3
		and int(resource_panel._pending_placements[0].plant_number) == 15
		and int(resource_panel._pending_placements[1].plant_number) == 15
		and int(resource_panel._pending_placements[2].plant_number) == 12,
		"ResourceMarketPanel stages coal onto most efficient Plant #15 and oil onto hybrid Plant #12"
	)
	runner.assert_true(
		int(resource_panel._pending_cart["coal"]) == 2
		and int(resource_panel._pending_cart["oil"]) == 1
		and resource_panel._cart_total_cost() == 5
		and not resource_panel._remove_one_button.disabled,
		"ResourceMarketPanel enables Remove One button and tracks cart counts and cost (5E)"
	)

	resource_panel._on_remove_one_pressed()
	runner.assert_true(
		int(resource_panel._pending_cart["coal"]) == 2
		and int(resource_panel._pending_cart["oil"]) == 0
		and resource_panel._cart_total_count() == 2
		and resource_panel._cart_total_cost() == 2
		and not resource_panel._remove_one_button.disabled,
		"Remove One decrements last-added oil without clearing coal and updates total cost to 2E"
	)

	resource_panel._on_remove_one_pressed()
	runner.assert_true(
		int(resource_panel._pending_cart["coal"]) == 1
		and resource_panel._cart_total_count() == 1
		and resource_panel._cart_total_cost() == 1,
		"Second Remove One decrements coal count to 1 and total cost to 1E"
	)

	resource_panel._on_remove_one_pressed()
	runner.assert_true(
		resource_panel._cart_total_count() == 0
		and resource_panel._cart_total_cost() == 0
		and resource_panel._remove_one_button.disabled
		and resource_panel._clear_button.disabled
		and resource_panel._purchase_button.disabled,
		"Final Remove One empties cart and disables Remove One, Reset, and Purchase buttons"
	)
	resource_panel.queue_free()

func _test_bureaucracy_zero_payout_and_rearrangement_ui(runner):
	const BureaucracyPanel = preload("res://script/instance/ui/bureaucracy_panel.gd")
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
	match_state.players[0].plants = [4, 8, 3]
	match_state.players[0].built_cities = ["berlin", "hamburg", "munich"]
	match_state.players[0].plant_resources = {
		"4": ["coal", "coal"],
		"8": ["coal", "coal"],
		"3": ["oil"]
	}
	ResourceMarket.sync_stored_resources_from_plants(match_state.players[0])

	var panel = BureaucracyPanel.new()
	runner.add_child(panel)
	panel.set_state(match_state)
	runner.assert_true(panel._cart_summary_label.text.contains("Powering 0 / 3 cities") and panel._cart_summary_label.text.contains("+10 elektro"), "BureaucracyPanel shows +10 elektro payout preview when powering 0 cities")
	runner.assert_true(panel._plant_buttons[8].disabled, "Plant #8 starts disabled with only 2 of 3 required coal")

	var moved_payloads = []
	panel.move_resource_requested.connect(func(payload):
		moved_payloads.append(payload)
		var result = GameEngine.apply_action(match_state, 0, NetworkProtocol.ACTION_MOVE_RESOURCE, payload)
		if bool(result.get("accepted", false)):
			panel.set_state(match_state)
	)

	panel._on_pip_activated(4, 0, { resource = "coal" })
	runner.assert_true(panel._pending_move_source != null and int(panel._pending_move_source.plant_number) == 4, "Clicking a movable coal pip on Plant #4 enters resource move mode")
	runner.assert_true(not panel._plant_buttons[8].disabled and panel._plant_buttons[3].disabled, "Move mode enables compatible Plant #8 as drop target and disables incompatible Plant #3")

	panel._on_plant_toggled(8)
	runner.assert_true(moved_payloads.size() == 1 and int(moved_payloads[0].from_plant) == 4 and int(moved_payloads[0].to_plant) == 8 and str(moved_payloads[0].resource) == "coal", "Clicking compatible target Plant #8 emits move_resource_requested")
	runner.assert_true(panel._pending_move_source == null and not panel._plant_buttons[8].disabled and panel._plant_buttons[4].disabled, "After moving coal from #4 to #8, Plant #8 becomes powerable and Plant #4 becomes disabled")

	panel._on_plant_toggled(8)
	runner.assert_true(panel._cart_summary_label.text.contains("Powering 2 / 3 cities") and panel._cart_summary_label.text.contains("+33 elektro"), "Selecting newly fueled Plant #8 updates live payout preview to +33 elektro")
	panel.queue_free()

func _test_map_building_cart_remaining_cash_and_auto_complete_ui(runner):
	const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
	const ClientMapView = preload("res://script/instance/ui/client_map_view.gd")
	var germany = VW.Database.get_map("germany")
	var match_state = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		active_regions = ["region_1", "region_2", "region_3"],
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	match_state.phase = 4
	match_state.step = 1
	match_state.turn_order = [0, 1]
	match_state.active_turn_position = 1
	match_state.players[0].elektro = 50
	match_state.players[1].elektro = 50

	var map_view = MapBoardView.new()
	runner.add_child(map_view)
	map_view.set_state(germany, match_state)

	map_view._toggle_stage_city("flensburg")
	runner.assert_true(
		map_view._cart_label.text.contains("Total: 10 elektro")
		and map_view._cart_label.text.contains("Remaining: 40 elektro"),
		"MapBoardView cart displays total (10) and remaining cash (40) after staging first city"
	)

	map_view._toggle_stage_city("hamburg")
	runner.assert_true(
		map_view._cart_label.text.contains("Total: 32 elektro")
		and map_view._cart_label.text.contains("Remaining: 18 elektro")
		and not map_view._purchase_button.disabled,
		"MapBoardView cart displays multi-hop total (32) and remaining cash (18) for turn-1 multi-city cart"
	)

	var purchased_batches = []
	map_view.purchase_cities_requested.connect(func(city_ids):
		purchased_batches.append(city_ids)
		var result = GameEngine.apply_action(match_state, GameEngine.active_seat(match_state), NetworkProtocol.ACTION_BUILD_CITY, {
			city_ids = city_ids,
			end_phase = true
		})
		if bool(result.get("accepted", false)):
			map_view.set_state(germany, match_state)
	)

	map_view._on_purchase_pressed()
	runner.assert_true(
		purchased_batches.size() == 1
		and purchased_batches[0] == ["flensburg", "hamburg"]
		and int(match_state.players[1].elektro) == 18
		and match_state.players[1].built_cities.size() == 2
		and GameEngine.active_seat(match_state) == 0
		and map_view._staged_cities.is_empty(),
		"Confirming MapBoardView purchase builds multi-hop cart, advances active turn to seat 0, and clears cart"
	)
	map_view.queue_free()

	var client_map = ClientMapView.new()
	runner.add_child(client_map)
	var public_state = {
		map_id = "germany",
		phase = 4,
		step = 1,
		active_seat = 0,
		active_regions = ["region_1", "region_2", "region_3"],
		city_occupancy = match_state.city_occupancy.duplicate(true),
		players = match_state.players.duplicate(true)
	}
	var private_state = {
		seat_index = 0,
		elektro = 50,
		built_cities = []
	}
	client_map.update_state(public_state, private_state)
	client_map._toggle_stage_city("bremen")
	client_map._toggle_stage_city("hannover")
	runner.assert_true(
		client_map._cart_label.text.contains("30 elektro")
		and client_map._cart_label.text.contains("Remaining: 20 elektro"),
		"ClientMapView cart displays total (30) and remaining cash (20) after staging cities"
	)
	client_map.queue_free()

func _test_map_board_borders_slot_costs_dots_target_and_norfolk_raleigh(runner):
	const MapBoardView = preload("res://script/instance/ui/map_board_view.gd")
	const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")
	var united_states = VW.Database.get_map("united_states")
	var match_state = GameEngine.create_match({
		map_id = "united_states",
		deck_id = "base_game",
		active_regions = ["region_4", "region_5", "region_6"],
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	match_state.phase = 4
	match_state.step = 1
	match_state.turn_order = [0, 1]
	match_state.active_turn_position = 0
	match_state.players[0].built_cities = ["raleigh"]
	match_state.players[1].built_cities = ["norfolk"]
	match_state.city_occupancy["raleigh"] = [0]
	match_state.city_occupancy["norfolk"] = [1]

	var map_view = MapBoardView.new()
	runner.add_child(map_view)
	map_view.set_state(united_states, match_state)

	var expected_red = VisualFeedbackHelpers.player_color("red")
	var expected_blue = VisualFeedbackHelpers.player_color("blue")
	var raleigh_plaque = map_view._city_plaques.get("raleigh", null)
	var raleigh_style = raleigh_plaque.get_theme_stylebox("panel") if raleigh_plaque != null else null
	runner.assert_true(
		raleigh_style is StyleBoxFlat
		and raleigh_style.border_color.is_equal_approx(expected_red)
		and raleigh_style.border_width_left == 3,
		"MapBoardView draws active player's owned city with active player's color border"
	)

	var atlanta_plaque = map_view._city_plaques.get("atlanta", null)
	var atlanta_slot_label = atlanta_plaque.find_child("SlotCostLabel_10", true, false) if atlanta_plaque != null else null
	runner.assert_true(
		atlanta_slot_label is Label and atlanta_slot_label.text == "10" and atlanta_plaque.get_meta("slot_costs", []) == [10],
		"Step 1 empty city plaque displays building slot cost 10"
	)

	match_state.active_turn_position = 1
	match_state.step = 2
	map_view.set_state(united_states, match_state)
	var norfolk_plaque = map_view._city_plaques.get("norfolk", null)
	var norfolk_style = norfolk_plaque.get_theme_stylebox("panel") if norfolk_plaque != null else null
	var norfolk_slot_15 = norfolk_plaque.find_child("SlotCostLabel_15", true, false) if norfolk_plaque != null else null
	runner.assert_true(
		norfolk_style is StyleBoxFlat and norfolk_style.border_color.is_equal_approx(expected_blue),
		"Switching active turn updates owned city border to new active player's color"
	)
	runner.assert_true(
		norfolk_slot_15 is Label and norfolk_slot_15.text == "15",
		"Step 2 city with one house displays building slot cost 15"
	)

	match_state.step = 3
	match_state.city_occupancy["savannah"] = [0, 1]
	map_view.set_state(united_states, match_state)
	var savannah_plaque = map_view._city_plaques.get("savannah", null)
	var savannah_slot_20 = savannah_plaque.find_child("SlotCostLabel_20", true, false) if savannah_plaque != null else null
	var miami_plaque = map_view._city_plaques.get("miami", null)
	runner.assert_true(
		savannah_slot_20 is Label and savannah_slot_20.text == "20" and miami_plaque.get_meta("slot_costs", []) == [10, 15, 20],
		"Step 3 cities display slot cost 20 for third slot and 10/15/20 when empty"
	)

	map_view._set_zoom(1.0)
	var normal_dot_radius = map_view.get_connection_badge_radius()
	map_view._set_zoom(0.5)
	var zoomed_out_dot_radius = map_view.get_connection_badge_radius()
	runner.assert_true(
		normal_dot_radius >= 24.0 and zoomed_out_dot_radius >= 14.0,
		"Connection dot badge radius is enlarged and retains minimum readability when zoomed out"
	)

	map_view._reticle_overlay.is_buildable = true
	var buildable_ring_color = map_view._reticle_overlay.get_ring_color()
	map_view._reticle_overlay.is_buildable = false
	var default_ring_color = map_view._reticle_overlay.get_ring_color()
	runner.assert_true(
		buildable_ring_color.r >= 0.95 and buildable_ring_color.g >= 0.90 and buildable_ring_color.b <= 0.30
		and default_ring_color.is_equal_approx(buildable_ring_color),
		"Map reticle highlight ring uses bright shiny yellow"
	)

	var raleigh_city = united_states.cities.get("raleigh", null)
	var norfolk_city = united_states.cities.get("norfolk", null)
	var norfolk_raleigh_layout = map_view.get_connection_layout(raleigh_city, norfolk_city, "raleigh", "norfolk")
	var badge_position = norfolk_raleigh_layout.badge_position
	var raleigh_rect = Rect2(raleigh_city.position - map_view.CITY_PLAQUE_HALF_EXTENT, map_view.CITY_PLAQUE_HALF_EXTENT * 2.0)
	var norfolk_rect = Rect2(norfolk_city.position - map_view.CITY_PLAQUE_HALF_EXTENT, map_view.CITY_PLAQUE_HALF_EXTENT * 2.0)
	runner.assert_true(
		not map_view._overlaps_any_city(badge_position, map_view.CONNECTION_BADGE_BASE_RADIUS)
		and not raleigh_rect.intersects(norfolk_rect),
		"Norfolk-Raleigh connection cost badge and city plaques do not overlap or occlude each other"
	)
	map_view.queue_free()

func _test_host_header_thresholds_circle_arrow_and_swapped_notices(runner):
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var previous_active_game = VW.GameLibrary.active_game

	var four_player_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" },
			{ player_name = "Carol", color = "green", control_mode = "local" },
			{ player_name = "Dave", color = "yellow", control_mode = "local" }
		]
	})
	four_player_match.actual_market = [3, 4, 5, 6]
	four_player_match.futures_market = [7, 8, 9, 10]
	VW.GameLibrary.active_game = four_player_match

	var host_board = HostBoard.new()
	host_board.size = Vector2(1920, 1080)
	runner.add_child(host_board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame

	runner.assert_true(
		host_board._stage_label.text.contains("Step 2: 7")
		and host_board._stage_label.text.contains("End: 17")
		and not host_board._stage_label.text.contains(".0"),
		"Host header displays 4-player step and end-game city thresholds as integers without decimals"
	)

	var turn_index = host_board._turn_label.get_index()
	var houses_index = host_board._turn_order_houses_row.get_index()
	var stage_index = host_board._stage_label.get_index()
	var turn_rect = host_board._turn_label.get_global_rect()
	var houses_rect = host_board._turn_order_houses_row.get_global_rect()
	var stage_rect = host_board._stage_label.get_global_rect()
	runner.assert_true(
		turn_index < houses_index
		and stage_index > houses_index
		and host_board._turn_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT
		and host_board._stage_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT
		and turn_rect.position.x < houses_rect.position.x
		and stage_rect.position.x > houses_rect.position.x,
		"Host header swaps top-left and top-right HUD notices so turn notice is on left and stage notice is on right"
	)

	var active_seat = GameEngine.active_seat(four_player_match)
	var icon_rect_large = host_board._get_turn_order_icon_local_rect(active_seat)
	var sample_house_texture = VW.Assets.get_house_texture("red")
	host_board._deferred_show_action_arrow(1, active_seat, "red", sample_house_texture, Vector2(46, 60))
	var circle_large = host_board._action_arrow_overlay.get_active_action_circle_info()
	runner.assert_true(
		circle_large.active
		and icon_rect_large.size.x > 0.0
		and circle_large.center.distance_to(icon_rect_large.get_center()) <= 0.5
		and circle_large.radius >= icon_rect_large.size.length() * 0.5
		and abs(circle_large.source_center.x - icon_rect_large.get_center().x) <= 0.5
		and circle_large.source_center.y > icon_rect_large.get_center().y
		and circle_large.has_arrow
		and abs(circle_large.line_start.x - circle_large.tip_position.x) <= 0.5
		and circle_large.tip_position.y < circle_large.line_start.y,
		"Action circle centers on active player icon and aligns action indicator directly below it with an upward arrow at 1920x1080"
	)

	host_board.size = Vector2(1280, 720)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var icon_rect_resized = host_board._get_turn_order_icon_local_rect(active_seat)
	var circle_resized = host_board._action_arrow_overlay.get_active_action_circle_info()
	runner.assert_true(
		circle_resized.active
		and circle_resized.center.distance_to(icon_rect_resized.get_center()) <= 0.5
		and circle_resized.radius >= icon_rect_resized.size.length() * 0.5
		and abs(circle_resized.source_center.x - icon_rect_resized.get_center().x) <= 0.5
		and circle_resized.source_center.y > icon_rect_resized.get_center().y
		and circle_resized.has_arrow,
		"Action circle and aligned upward action indicator stay locked to active player header icon after viewport resize"
	)

	var indicator_before = host_board._action_arrow_overlay.get_active_turn_indicator_state()
	host_board._action_arrow_overlay._process(0.25)
	var indicator_after = host_board._action_arrow_overlay.get_active_turn_indicator_state()
	runner.assert_true(
		indicator_before.visible
		and indicator_before.seat_index == active_seat
		and abs(indicator_before.tip_position.x - icon_rect_resized.get_center().x) <= 0.5
		and indicator_before.tip_position.y <= icon_rect_resized.position.y
		and abs(indicator_after.tip_position.y - indicator_before.tip_position.y) > 0.1,
		"Bobbing active-turn arrow is visible above active player header icon and animates smoothly"
	)

	var nominate_result = host_board._commit_local_action(NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = 3 })
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var next_seat = GameEngine.active_seat(four_player_match)
	var next_icon_rect = host_board._get_turn_order_icon_local_rect(next_seat)
	var indicator_next = host_board._action_arrow_overlay.get_active_turn_indicator_state()
	runner.assert_true(
		bool(nominate_result.get("accepted", false))
		and next_seat == 1
		and indicator_next.visible
		and indicator_next.seat_index == 1
		and abs(indicator_next.tip_position.x - next_icon_rect.get_center().x) <= 0.5,
		"Bobbing active-turn arrow moves above the next active player icon when turn advances"
	)

	four_player_match.players[2].elektro = 4
	host_board._commit_local_action(NetworkProtocol.ACTION_PLACE_BID, { amount = 4 })
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var badge = host_board._turn_order_house_icons[2].get_node_or_null("AutoPassBadge")
	var public_state = host_board._provide_network_state(-1).public_state
	runner.assert_true(
		badge != null and badge.is_visible_in_tree()
		and badge.get_global_rect().intersects(host_board._turn_order_house_icons[2].get_global_rect())
		and public_state.players[2].auto_pass_round == 1
		and host_board._turn_order_house_icons[0].get_node_or_null("AutoPassBadge") == null,
		"Only the auto-passed house has a visible Elektro reminder and the host shares its round"
	)
	four_player_match.round_number = 2
	host_board._refresh_all()
	runner.assert_true(host_board._turn_order_house_icons[2].get_node_or_null("AutoPassBadge") == null, "The header reminder expires next round")

	four_player_match.finished = true
	host_board._update_turn_banner_and_controls()
	var indicator_finished = host_board._action_arrow_overlay.get_active_turn_indicator_state()
	runner.assert_true(not indicator_finished.visible, "Bobbing active-turn arrow hides when match is complete")

	runner.remove_child(host_board)
	host_board.free()

	var two_player_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	VW.GameLibrary.active_game = two_player_match
	var two_player_board = HostBoard.new()
	two_player_board.size = Vector2(1600, 900)
	runner.add_child(two_player_board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var two_player_seat = GameEngine.active_seat(two_player_match)
	var two_player_icon_rect = two_player_board._get_turn_order_icon_local_rect(two_player_seat)
	two_player_board._deferred_show_action_arrow(1, two_player_seat, "red", null, Vector2(36, 36))
	var two_player_circle = two_player_board._action_arrow_overlay.get_active_action_circle_info()
	runner.assert_true(
		two_player_board._stage_label.text.contains("Step 2: 10")
		and two_player_board._stage_label.text.contains("End: 21")
		and not two_player_board._stage_label.text.contains(".0")
		and two_player_circle.active
		and two_player_circle.center.distance_to(two_player_icon_rect.get_center()) <= 0.5
		and two_player_circle.radius >= two_player_icon_rect.size.length() * 0.5,
		"2-player host header formats integer thresholds (10/21) and centers action circle on active icon"
	)
	runner.remove_child(two_player_board)
	two_player_board.free()

	VW.GameLibrary.active_game = previous_active_game

func _collect_horizontal_overflow_controls(node, max_right_x, results, skip_scroll_children = false):
	if node == null or not is_instance_valid(node):
		return
	if node is CanvasItem and not node.visible:
		return
	if node is Control:
		if node.name == "_world_root" or node.name == "MapCanvas":
			return
		var rect = node.get_global_rect()
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			if rect.position.x < -2.0 or rect.end.x > max_right_x + 2.0:
				results.append(str(node.get_class()) + ":" + str(node.name) + " (" + str(rect.position.x) + ".." + str(rect.end.x) + " > " + str(max_right_x) + ")")
		if node is ScrollContainer and node.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return
	for child in node.get_children():
		_collect_horizontal_overflow_controls(child, max_right_x, results, skip_scroll_children)

func _test_frida_three_plant_layout_and_portrait_client_width(runner):
	const HostBoard = preload("res://script/scene/game/host_board.gd")
	const ClientScreen = preload("res://script/scene/game/client_screen.gd")
	var previous_active_game = VW.GameLibrary.active_game
	var previous_policy = VW.layout_policy
	var previous_window_size = runner.get_window().size

	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)
	var frida_match = GameEngine.create_match({
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Frida", color = "purple", control_mode = "automa_frida" }
		]
	})
	frida_match.players[1].plants = [4, 5, 8]
	frida_match.players[1].plant_resources = {
		"4": ["coal", "coal"],
		"5": ["coal", "oil"],
		"8": ["coal", "coal", "coal"]
	}
	frida_match.players[1].stored_resources = { coal = 6, oil = 1, garbage = 0, uranium = 0 }
	frida_match.frida_state = {
		draw_pile = [{ id = "F04" }, { id = "F05" }],
		discard_pile = [{ id = "F06" }],
		phase_cards = [{ id = "F01" }, { id = "F02" }, { id = "F03" }]
	}
	VW.GameLibrary.active_game = frida_match

	var host_board = HostBoard.new()
	host_board.size = Vector2(1280, 720)
	runner.add_child(host_board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	host_board._tab_container.current_tab = 4
	host_board._player_strip._player_tabs.current_tab = 1
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame

	var frida_tab_scroll = host_board._player_strip._player_tabs.get_tab_control(1)
	var frida_page_margin = frida_tab_scroll.get_child(0)
	var frida_header_card = host_board._player_strip._seat_header_cards.get(1, null)
	var frida_plant_cards = host_board._player_strip._seat_plant_cards.get(1, {})
	var plant_card_list = frida_plant_cards.values()
	var single_row_plants = plant_card_list.size() == 3
	if single_row_plants:
		var base_top_y = plant_card_list[0].get_global_rect().position.y
		for card_index in range(1, plant_card_list.size()):
			if abs(plant_card_list[card_index].get_global_rect().position.y - base_top_y) > 4.0:
				single_row_plants = false
	var frida_content_height = frida_page_margin.get_combined_minimum_size().y
	var frida_available_height = frida_tab_scroll.size.y
	runner.assert_true(
		frida_header_card != null
		and frida_header_card.size.x < 460.0
		and single_row_plants
		and frida_content_height <= frida_available_height + 2.0,
		"Frida 3-plant player view narrows left header, fits all 3 plants on one row, and stays within vertical bounds (" + str(frida_content_height) + " <= " + str(frida_available_height) + ")"
	)

	runner.remove_child(host_board)
	host_board.free()

	var portrait_size = Vector2(390, 844)
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)
	runner.get_window().size = Vector2i(int(portrait_size.x), int(portrait_size.y))
	VW.viewport_layout_changed.emit()
	await runner.get_tree().process_frame

	var client_screen = ClientScreen.new()
	client_screen.size = portrait_size
	runner.add_child(client_screen)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame

	var client_public = {
		map_id = "germany",
		deck_id = "base_game",
		step = 1,
		phase = 2,
		round_number = 2,
		active_seat = 1,
		turn_order = [0, 1],
		active_regions = ["region_1", "region_2", "region_3"],
		actual_market = [3, 4, 5, 6],
		futures_market = [7, 8, 9, 10],
		resource_market = ResourceMarket.create_market([1, 3, 7, 14]),
		city_occupancy = {},
		auction = { active = false },
		players = [
			{ seat_index = 0, player_name = "Alice", color = "red", control_mode = "local", elektro = 50, plants = [3], stored_resources = { coal = 1, oil = 0, garbage = 0, uranium = 0 }, built_cities = [] },
			{ seat_index = 1, player_name = "Android Portrait Player", color = "blue", control_mode = "remote", elektro = 50, plants = [4, 5, 13], stored_resources = { coal = 2, oil = 1, garbage = 0, uranium = 0 }, built_cities = ["berlin"] }
		]
	}
	var client_private = {
		seat_index = 1,
		player_name = "Android Portrait Player",
		color = "blue",
		elektro = 50,
		plants = [4, 5, 13],
		stored_resources = { coal = 2, oil = 1, garbage = 0, uranium = 0 },
		built_cities = ["berlin"],
		can_undo = true,
		undo_summary = "Bid on Plant #4"
	}

	var portrait_overflows = []
	client_screen.apply_state(client_public, client_private)
	client_screen._switch_view(0)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	_collect_horizontal_overflow_controls(client_screen, portrait_size.x, portrait_overflows)

	client_public.phase = 4
	client_screen.apply_state(client_public, client_private)
	client_screen._switch_view(1)
	client_screen._map_view._on_city_tapped("berlin")
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	_collect_horizontal_overflow_controls(client_screen, portrait_size.x, portrait_overflows)

	client_public.phase = 2
	client_screen.apply_state(client_public, client_private)
	client_screen._switch_view(4)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	_collect_horizontal_overflow_controls(client_screen, portrait_size.x, portrait_overflows)

	runner.assert_true(
		portrait_overflows.is_empty(),
		"Client portrait viewport (390x844) has zero controls overflowing horizontal width: " + ", ".join(portrait_overflows)
	)

	runner.remove_child(client_screen)
	client_screen.free()
	runner.get_window().size = previous_window_size
	VW.set_layout_policy(previous_policy)
	VW.GameLibrary.active_game = previous_active_game

func _test_final_standings_toggle_and_main_menu_timestamps(runner):
	var HostBoard = load("res://script/scene/game/host_board.gd")
	var MainMenu = load("res://script/scene/game/main_menu.gd")
	var previous_active_game = VW.GameLibrary.active_game
	var previous_window_size = runner.get_window().size
	var previous_policy = VW.layout_policy

	VW.set_layout_policy(VW.LayoutPolicy.HOST_LANDSCAPE)
	runner.get_window().size = Vector2i(1280, 720)
	VW.viewport_layout_changed.emit()

	var finished_match = GameEngine.create_match({
		title = "End Game Toggle Match",
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	finished_match["finished"] = true
	finished_match["standings"] = [
		{ seat_index = 0, player_name = "Alice", powered_cities = 17, elektro = 84, built_cities = 17 },
		{ seat_index = 1, player_name = "Bob", powered_cities = 15, elektro = 92, built_cities = 16 }
	]
	VW.GameLibrary.active_game = finished_match

	var host_board = HostBoard.new()
	host_board.size = Vector2(1280, 720)
	runner.add_child(host_board)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame

	runner.assert_true(host_board._end_game_modal != null and is_instance_valid(host_board._end_game_modal) and host_board._end_game_modal.visible, "Final standings modal is shown on finished match")
	runner.assert_true(host_board._standings_toggle_button != null and host_board._standings_toggle_button.visible, "Standings toggle button is visible on finished match")

	var hide_button = host_board._end_game_modal.get_meta("hide_button", null)
	runner.assert_true(hide_button != null and is_instance_valid(hide_button), "Final standings modal exposes Inspect Board hide button")
	hide_button.pressed.emit()
	await runner.get_tree().process_frame

	runner.assert_true(not host_board._end_game_modal.visible, "Clicking Inspect Board hides final standings modal")
	runner.assert_true(host_board._standings_toggle_button.text == "Show Standings", "Header toggle switches to Show Standings when modal is hidden")
	runner.assert_true(bool(host_board._game_state.get("finished", false)) and host_board._game_state.get("standings", []).size() == 2, "Hiding standings modal preserves end-game state")

	host_board._tab_container.current_tab = 1
	await runner.get_tree().process_frame
	runner.assert_true(host_board._tab_container.current_tab == 1 and not host_board._end_game_modal.visible, "Player can switch tabs and inspect markets while standings modal is hidden")

	host_board._standings_toggle_button.pressed.emit()
	await runner.get_tree().process_frame
	runner.assert_true(host_board._end_game_modal.visible, "Clicking Show Standings restores final standings modal")
	runner.assert_true(host_board._standings_toggle_button.text == "Hide Standings", "Header toggle switches back to Hide Standings when modal is restored")
	runner.assert_true(bool(host_board._game_state.get("finished", false)) and host_board._game_state.get("standings", []).size() == 2, "Restoring standings modal preserves end-game standings")

	runner.remove_child(host_board)
	host_board.free()

	var modern_match = VW.GameLibrary.create_new_game({
		title = "Modern Timestamp Match",
		map_id = "germany",
		deck_id = "base_game",
		preserve_initial_order = true,
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	var modern_id = str(modern_match.get("game_id", ""))
	modern_match["created_at"] = 1700000000
	modern_match["last_action_at"] = 1700003600
	VW.GameLibrary.save_active_game(false)

	var legacy_id = "match_legacy_no_timestamps"
	var legacy_path = VW.GameLibrary.GAMES_DIRECTORY + legacy_id + ".json"
	var legacy_payload = {
		game_id = legacy_id,
		title = "Legacy Save Match",
		map_id = "germany",
		deck_id = "base_game",
		step = 2,
		phase = 3,
		players = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	}
	var legacy_file = FileAccess.open(legacy_path, FileAccess.WRITE)
	if legacy_file != null:
		legacy_file.store_string(JSON.stringify(legacy_payload, "\t"))
		legacy_file.close()

	var main_menu = MainMenu.new()
	main_menu.size = Vector2(1280, 720)
	runner.add_child(main_menu)
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame

	var found_modern_text = ""
	var found_legacy_text = ""
	for row_entry in main_menu._game_rows:
		var info_text = str(row_entry.info_label.text)
		var timestamp_text = str(row_entry.timestamp_label.text)
		if info_text.begins_with("Modern Timestamp Match"):
			found_modern_text = timestamp_text
		elif info_text.begins_with("Legacy Save Match"):
			found_legacy_text = timestamp_text

	runner.assert_true(found_modern_text.contains("Created: ") and found_modern_text.contains("Last Action: ") and not found_modern_text.contains("Unknown"), "Main menu renders formatted Created and Last Action timestamps for saved matches")
	runner.assert_true(found_legacy_text == "Created: Unknown | Last Action: Unknown", "Main menu handles legacy saves missing timestamps gracefully")

	runner.remove_child(main_menu)
	main_menu.free()
	VW.GameLibrary.delete_saved_game(modern_id)
	VW.GameLibrary.delete_saved_game(legacy_id)
	runner.get_window().size = previous_window_size
	VW.set_layout_policy(previous_policy)
	VW.GameLibrary.active_game = previous_active_game
