extends Node

const RulesTests = preload("res://testing/suites/rules_tests.gd")
const NetworkTests = preload("res://testing/suites/network_tests.gd")
const PlatformTests = preload("res://testing/suites/platform_tests.gd")
const LoggingTests = preload("res://testing/suites/logging_tests.gd")
const UiTests = preload("res://testing/suites/ui_tests.gd")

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
		NetworkTests.new(),
		PlatformTests.new(),
		LoggingTests.new(),
		UiTests.new()
	]
	for suite in suites:
		suite.run(self)

	print("Headless suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)
