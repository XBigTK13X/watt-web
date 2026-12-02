extends Node

var AUDIO_TEST = "test/audio_test"
var BOOTSTRAP = "Bootstrap"
var CLIENT_CONNECT = "game/client_connect"
var CLIENT_PREVIEW = "dev/client_preview"
var CLIENT_SCREEN = "game/client_screen"
var DATABASE_TEST = "test/database_test"
var FRAMEWORK_TEST = "test/framework_test"
var HOST_BOARD = "game/host_board"
var INPUT_TEST = "test/input_test"
var MAIN_MENU = "game/main_menu"
var MATCH_SETUP = "game/match_setup"
var NETWORK_TEST = "test/network_test"
var RULES_TEST = "test/rules_test"
var SAVE_TEST = "test/save_test"
var SETTINGS_MENU = "game/settings_menu"
var UI_TEST = "test/ui_test"

var FIRST_SCENE = MAIN_MENU

func quit():
	if VW != null and VW.has_method("request_quit"):
		VW.request_quit("menu_quit", 0)
		return
	get_tree().quit(0)

func goto(scene_name):
	if scene_name == BOOTSTRAP:
		return call_deferred("bootstrap_again")
	var scene_path = "res://script/scene/" + scene_name + ".gd"
	call_deferred("_load_scene", scene_path)

func container():
	return get_node("/root/Container")

func bootstrap_again():
	var root = get_node("/root")
	var last_scene = root.get_node_or_null("Container")
	if last_scene != null:
		root.remove_child(last_scene)
		last_scene.call_deferred("free")
	return get_tree().change_scene_to_file("res://scene/Bootstrap/Bootstrap.tscn")

func _load_scene(scene_path):
	if VW != null and VW.Log != null:
		VW.Log.info("Loading scene: " + str(scene_path))
	var is_responsive_scene = (
		scene_path.ends_with("client_connect.gd")
		or scene_path.ends_with("client_screen.gd")
		or scene_path.ends_with("client_preview.gd")
		or scene_path.ends_with("main_menu.gd")
		or scene_path.ends_with("settings_menu.gd")
		or scene_path.ends_with("match_setup.gd")
	)
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE if is_responsive_scene else VW.LayoutPolicy.HOST_LANDSCAPE)
	if VW.ActionQueue != null:
		VW.ActionQueue.clear()
	if VW.Loading != null:
		VW.Loading.show_progress("Loading scene...", 5.0)
	var root = get_node("/root")
	var last_scene = root.get_node_or_null("Container")
	if last_scene != null:
		root.remove_child(last_scene)
		last_scene.call_deferred("free")

	var scene_script = load(scene_path)
	var current_container = scene_script.init_container()
	current_container.name = "Container"
	if current_container is Control:
		current_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		if VW.Assets != null:
			current_container.theme = VW.Assets.get_theme()
	current_container.set_script(scene_script)
	root.add_child(current_container)
	if VW.Loading != null:
		VW.Loading.call_deferred("hide_loading")
