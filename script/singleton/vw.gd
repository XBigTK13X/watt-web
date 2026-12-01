extends Node

signal viewport_layout_changed

enum LayoutPolicy {
	HOST_LANDSCAPE,
	CLIENT_RESPONSIVE
}

const LANDSCAPE_SCALE_SIZE = Vector2i(1920, 1080)
const PORTRAIT_SCALE_SIZE = Vector2i(580, 1030)

var _layout_policy = LayoutPolicy.HOST_LANDSCAPE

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
	if DisplayServer.get_name() != "headless" and OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	if get_tree() != null and get_tree().root != null:
		if not get_tree().root.size_changed.is_connected(_on_root_size_changed):
			get_tree().root.size_changed.connect(_on_root_size_changed)
		_update_orientation_scale()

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
