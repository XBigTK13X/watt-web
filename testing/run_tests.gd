extends Node

const RulesTests = preload("res://testing/suites/rules_tests.gd")
const AutoPassTests = preload("res://testing/suites/auto_pass_tests.gd")
const RulesE2ETests = preload("res://testing/suites/rules_e2e_tests.gd")
const NetworkTests = preload("res://testing/suites/network_tests.gd")
const EnetLoopbackTests = preload("res://testing/suites/enet_loopback_tests.gd")
const AutomaE2ETests = preload("res://testing/suites/automa_e2e_tests.gd")
const IntegrationE2ETests = preload("res://testing/suites/integration_e2e_tests.gd")
const PlatformTests = preload("res://testing/suites/platform_tests.gd")
const LoggingTests = preload("res://testing/suites/logging_tests.gd")
const UiTests = preload("res://testing/suites/ui_tests.gd")
const GamepadFocusTests = preload("res://testing/suites/gamepad_focus_tests.gd")
const FocusManagerTests = preload("res://testing/suites/focus_manager_tests.gd")
const HostGamepadNavTests = preload("res://testing/suites/host_gamepad_nav_tests.gd")
const UndoTests = preload("res://testing/suites/undo_tests.gd")
const MatchSetupTests = preload("res://testing/suites/match_setup_tests.gd")
const RechargedTests = preload("res://testing/suites/recharged_tests.gd")
const ExpansionMapsTests = preload("res://testing/suites/expansion_maps_tests.gd")
const IndiaAustraliaTests = preload("res://testing/suites/india_australia_tests.gd")
const ManhattanTests = preload("res://testing/suites/manhattan_tests.gd")

var _failures = 0

func _ready():
	call_deferred("_run_all")

func assert_true(condition, label):
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		printerr("FAIL: " + label)

func _run_all():
	VW.reset()
	VW.Database.load_all()

	var suites = [
		RulesTests.new(),
		AutoPassTests.new(),
		RulesE2ETests.new(),
		NetworkTests.new(),
		EnetLoopbackTests.new(),
		AutomaE2ETests.new(),
		IntegrationE2ETests.new(),
		PlatformTests.new(),
		LoggingTests.new(),
		UiTests.new(),
		GamepadFocusTests.new(),
		FocusManagerTests.new(),
		HostGamepadNavTests.new(),
		UndoTests.new(),
		MatchSetupTests.new(),
		RechargedTests.new(),
		ExpansionMapsTests.new(),
		IndiaAustraliaTests.new(),
		ManhattanTests.new()
	]
	for suite in suites:
		await suite.run(self)

	print("Headless suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)
