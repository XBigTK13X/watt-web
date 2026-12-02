extends Node

signal viewport_layout_changed

enum LayoutPolicy {
	HOST_LANDSCAPE,
	CLIENT_RESPONSIVE
}

const LANDSCAPE_SCALE_SIZE = Vector2i(1920, 1080)
const PORTRAIT_SCALE_SIZE = Vector2i(580, 1030)

var _layout_policy = LayoutPolicy.HOST_LANDSCAPE
var _is_shutting_down = false

var ActionQueue
var AssetCache
var Assets
var Audio
var Chrome
var Database
var DataStructure
var EventLog
var GameLibrary
var Loading
var Log
var Math
var Network
var Scenes
var Settings

func _ready():
	if get_tree() != null:
		get_tree().set_auto_accept_quit(false)
	if DisplayServer.get_name() != "headless" and OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	if get_tree() != null and get_tree().root != null:
		if not get_tree().root.size_changed.is_connected(_on_root_size_changed):
			get_tree().root.size_changed.connect(_on_root_size_changed)
		_update_orientation_scale()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit("wm_close_request", 0)
	elif what == NOTIFICATION_CRASH:
		if Log != null:
			Log.error("Crash notification received")
			Log.flush()

func is_shutting_down():
	return _is_shutting_down

func prepare_for_shutdown(reason = "user_request"):
	if _is_shutting_down:
		return false
	_is_shutting_down = true
	if Log != null:
		Log.info("Shutdown requested (" + str(reason) + ")")
	if GameLibrary != null and GameLibrary.has_method("save_active_game"):
		var saved = GameLibrary.save_active_game()
		if Log != null:
			Log.info("Shutdown step: save_active_game -> " + str(saved))
	if Network != null:
		if Network.has_method("set_action_validator"):
			Network.set_action_validator(Callable())
		if Network.has_method("set_state_provider"):
			Network.set_state_provider(Callable())
		if Network.has_method("stop_lan_discovery"):
			Network.stop_lan_discovery()
		if Network.has_method("stop_network"):
			Network.stop_network()
		if Log != null:
			Log.info("Shutdown step: network stopped")
	if Audio != null and Audio.has_method("stop"):
		Audio.stop()
		if Log != null:
			Log.info("Shutdown step: audio stopped")
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(false)
	return true

func request_quit(reason = "user_request", exit_code = 0):
	if not prepare_for_shutdown(reason):
		return
	if Log != null:
		Log.info("Shutdown step: exiting scene tree with code " + str(int(exit_code)))
		Log.close()
	if get_tree() != null:
		get_tree().quit(int(exit_code))

func set_layout_policy(policy):
	var normalized = LayoutPolicy.CLIENT_RESPONSIVE if policy == LayoutPolicy.CLIENT_RESPONSIVE else LayoutPolicy.HOST_LANDSCAPE
	if _layout_policy == normalized:
		return
	_layout_policy = normalized
	_update_orientation_scale()
	call_deferred("_emit_viewport_layout_changed")

func get_layout_policy():
	return _layout_policy

func _update_orientation_scale():
	if get_tree() == null or get_tree().root == null:
		return
	var root_window = get_tree().root
	var window_size = Vector2(root_window.size)
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return
	var target_size = LANDSCAPE_SCALE_SIZE
	if _layout_policy == LayoutPolicy.CLIENT_RESPONSIVE and window_size.x < window_size.y:
		target_size = PORTRAIT_SCALE_SIZE
	if root_window.content_scale_mode != Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
		root_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if root_window.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_EXPAND:
		root_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if root_window.content_scale_size != target_size:
		root_window.content_scale_size = target_size
	apply_ui_scale()

func apply_ui_scale():
	if get_tree() == null or get_tree().root == null:
		return
	var scale_percent = 100
	if Settings != null and Settings.has_method("ui_scale_percent"):
		scale_percent = Settings.ui_scale_percent()
	get_tree().root.content_scale_factor = float(scale_percent) / 100.0

func _on_root_size_changed():
	_update_orientation_scale()
	call_deferred("_emit_viewport_layout_changed")

func _emit_viewport_layout_changed():
	viewport_layout_changed.emit()

func get_viewport_size():
	if get_viewport() != null:
		return get_viewport().get_visible_rect().size
	return Vector2(1280, 720)

func is_portrait():
	if _layout_policy == LayoutPolicy.HOST_LANDSCAPE:
		return false
	var viewport_size = get_viewport_size()
	return viewport_size.x < 950.0 or viewport_size.x < viewport_size.y

func _singleton(file_name):
	var script_path = "res://script/singleton/" + file_name + ".gd"
	if not ResourceLoader.exists(script_path):
		return null
	var node = load(script_path).new()
	node.name = file_name
	add_child(node)
	return node

func reset():
	_is_shutting_down = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	Log = _singleton("log")
	Math = _singleton("math")
	DataStructure = _singleton("data_structure")
	EventLog = _singleton("event_log")
	Settings = _singleton("settings")
	ActionQueue = _singleton("action_queue")
	AssetCache = _singleton("asset_cache")
	Assets = _singleton("assets")
	Audio = _singleton("audio")
	Chrome = _singleton("chrome")
	Database = _singleton("database")
	GameLibrary = _singleton("game_library")
	Loading = _singleton("loading")
	Network = _singleton("network")
	Scenes = _singleton("scenes")
