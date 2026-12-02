extends Node

const LOG_DIRECTORY = "user://logs/"
const SESSION_LOG_PATH = "user://logs/session.log"
const PREVIOUS_SESSION_LOG_PATH = "user://logs/session.previous.log"

var warnings = {}
var _log_file = null
var _log_path = SESSION_LOG_PATH

func _ready():
	open_log_file(SESSION_LOG_PATH)
	_log_startup_banner()

func _exit_tree():
	close()

func open_log_file(target_path = SESSION_LOG_PATH):
	close()
	_log_path = str(target_path)
	var parent_directory = _log_path.get_base_dir()
	if parent_directory != "" and not DirAccess.dir_exists_absolute(parent_directory):
		DirAccess.make_dir_recursive_absolute(parent_directory)
	if _log_path == SESSION_LOG_PATH and FileAccess.file_exists(SESSION_LOG_PATH):
		if FileAccess.file_exists(PREVIOUS_SESSION_LOG_PATH):
			DirAccess.remove_absolute(PREVIOUS_SESSION_LOG_PATH)
		DirAccess.rename_absolute(SESSION_LOG_PATH, PREVIOUS_SESSION_LOG_PATH)
	_log_file = FileAccess.open(_log_path, FileAccess.WRITE)
	return _log_file != null

func is_file_logging_active():
	return _log_file != null

func get_log_file_path():
	return ProjectSettings.globalize_path(_log_path)

func get_engine_log_path():
	var engine_log_setting = str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/watt-web.log"))
	return ProjectSettings.globalize_path(engine_log_setting)

func info(message):
	var text = str(message)
	var formatted = _format_line("INFO", text)
	print(formatted)
	_write_line(formatted)

func warn(message):
	var text = str(message)
	if not warnings.has(text):
		warnings[text] = true
		var formatted = _format_line("WARN", text)
		print(formatted)
		_write_line(formatted)
		return true
	return false

func error(message):
	var text = str(message)
	var formatted = _format_line("ERROR", text)
	printerr(formatted)
	_write_line(formatted)

func flush():
	if _log_file != null:
		_log_file.flush()

func close():
	if _log_file != null:
		_log_file.flush()
		_log_file.close()
		_log_file = null

func _format_line(level, message):
	var timestamp = Time.get_datetime_string_from_system(false, true)
	return "[" + timestamp + "] [" + str(level) + "] " + str(message)

func _write_line(line):
	if _log_file != null:
		_log_file.store_line(line)
		_log_file.flush()

func _log_startup_banner():
	var app_version = str(ProjectSettings.get_setting("application/config/version", "unknown"))
	var operating_system_name = OS.get_name()
	var display_driver = DisplayServer.get_name()
	var renderer_name = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	info("Watt Web v" + app_version + " starting on " + operating_system_name + " (display=" + display_driver + ", renderer=" + renderer_name + ")")
	if display_driver != "headless":
		info("Video adapter: " + RenderingServer.get_video_adapter_name() + " (" + RenderingServer.get_video_adapter_vendor() + ")")
	info("Session log: " + get_log_file_path())
	info("Engine log: " + get_engine_log_path())
