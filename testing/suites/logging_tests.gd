extends RefCounted

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const AutomaController = preload("res://script/instance/rules/automa_controller.gd")
const RobotsExpansion = preload("res://script/instance/rules/robots_expansion.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const ActionLogModal = preload("res://script/instance/ui/action_log_modal.gd")

func run(runner):
	_test_action_log_is_scoped_to_match(runner)
	_test_structured_logging_and_automa_explanations(runner)

func _test_action_log_is_scoped_to_match(runner):
	VW.EventLog.clear_history()
	var frida_match = GameEngine.create_match({
		seats = [
			{ player_name = "Frida L", color = "red", control_mode = "automa_frida" },
			{ player_name = "Frida R", color = "blue", control_mode = "automa_frida" }
		]
	})
	AutomaController.take_turn_if_automa(frida_match)
	runner.assert_true(not VW.EventLog.get_structured_history().is_empty(), "Frida turn populates the global event log")

	var human_match = GameEngine.create_match({
		seats = [
			{ player_name = "Alice", color = "red", control_mode = "local" },
			{ player_name = "Bob", color = "blue", control_mode = "local" }
		]
	})
	runner.assert_true(ActionLogModal.structured_entries_for_render(human_match).is_empty(), "New human match starts with an empty action log after a Frida match")
	var plain_entries = ActionLogModal.structured_entries_for_render({ history = ["Alice placed a bid"] })
	runner.assert_true(plain_entries.size() == 1 and plain_entries[0].entry == "Alice placed a bid", "Plain history shows only the current match's entries")

func _test_structured_logging_and_automa_explanations(runner):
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
	runner.assert_true(has_auction_detail, "Structured log records auction win and Elektro remaining")
	runner.assert_true(has_resource_detail, "Structured log records Phase 3 unit prices and Elektro delta")
	runner.assert_true(has_build_detail, "Structured log records Phase 4 connection + slot + total cost")
	runner.assert_true(has_power_detail, "Structured log records Phase 5 fired plants and fuel burned")
	runner.assert_true(has_refill_detail, "Structured log records system resource refill")
	runner.assert_true(not VW.EventLog.get_structured_history().is_empty(), "VW.EventLog stores structured entries")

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
				var plant_number = int(frida_match.actual_market[0])
				GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_SELECT_PLANT_FOR_AUCTION, { plant_number = plant_number })
			else:
				GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		elif phase == 3 or phase == 4:
			GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_PASS_PHASE, {})
		elif phase == 5:
			GameEngine.apply_action(frida_match, seat, NetworkProtocol.ACTION_POWER_PLANTS, { plants = [] })
	var frida_phase_two = false
	var frida_phase_three = false
	var frida_phase_four = false
	var frida_phase_five = false
	for entry in frida_match.get("structured_history", []):
		if str(entry.get("control_mode", "")) != "automa_frida":
			continue
		var detail_text = str(entry.get("detail", ""))
		var phase_number = int(entry.get("phase", 0))
		if phase_number == 2 and detail_text.contains("Card ") and (detail_text.contains("(Left)") or detail_text.contains("(Right)")):
			frida_phase_two = true
		elif phase_number == 3 and detail_text.contains("Card ") and detail_text.contains("mode="):
			frida_phase_three = true
		elif phase_number == 4 and detail_text.contains("Card ") and detail_text.contains("dir="):
			frida_phase_four = true
		elif phase_number == 5 and detail_text.contains("standing #"):
			frida_phase_five = true
	runner.assert_true(frida_phase_two and frida_phase_three and frida_phase_four and frida_phase_five, "Frida logs card ID, side, reasoning, and outcomes across Phases 2-5")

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
	var robot_phase_two = false
	var robot_phase_three = false
	var robot_phase_four = false
	var robot_ability_start = false
	for entry in robot_match.get("structured_history", []):
		if str(entry.get("control_mode", "")) != "automa_robots":
			continue
		var detail_text = str(entry.get("detail", ""))
		if detail_text.contains("Slot 5 [Start with 100 Elektro]"):
			robot_ability_start = true
		if detail_text.contains("Slot 2 ["):
			robot_phase_two = true
		if detail_text.contains("Slot 3 ["):
			robot_phase_three = true
		if detail_text.contains("Slot 4 ["):
			robot_phase_four = true
	runner.assert_true(robot_ability_start and robot_phase_two and robot_phase_three and robot_phase_four, "Robots log Slot 2-5 tile names and reasoning across Phases 2-5")

	var HostBoard = load("res://script/scene/game/host_board.gd")
	var host_board = HostBoard.new()
	host_board._game_state = robot_match
	var seat_payload = host_board._provide_network_state(0)
	runner.assert_true(seat_payload.public_state.has("structured_history") and not seat_payload.public_state.structured_history.is_empty(), "Host state sync payload includes structured_history")
	var RulesReferenceModal = load("res://script/instance/ui/rules_reference_modal.gd")
	var modal = RulesReferenceModal.open_modal(runner, seat_payload.public_state, 0)
	runner.assert_true(modal._log_container.get_child_count() > 0, "RulesReferenceModal renders grouped structured log entries")
	modal._active_filter = "automa"
	modal._render_log_entries()
	runner.assert_true(modal._log_container.get_child_count() > 0, "RulesReferenceModal Automa filter renders automa entries")
	modal.queue_free()
	host_board.queue_free()
