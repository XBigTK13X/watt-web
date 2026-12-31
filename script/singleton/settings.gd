extends Node

const ALL_GAMEPAD_DEVICES = -1
const GAMEPAD_LEFT_TRIGGER = 100
const GAMEPAD_RIGHT_TRIGGER = 101
const GAMEPAD_LEFT_STICK = 102
const GAMEPAD_RIGHT_STICK = 103
const GAMEPAD_LEFT_STICK_UP = 104
const GAMEPAD_LEFT_STICK_DOWN = 105
const GAMEPAD_RIGHT_STICK_UP = 106
const GAMEPAD_RIGHT_STICK_DOWN = 107
const GAMEPAD_STICKS = {
	GAMEPAD_LEFT_STICK: [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y],
	GAMEPAD_RIGHT_STICK: [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]
}
const GAMEPAD_ZOOM_AXES = {
	GAMEPAD_LEFT_STICK_UP: [JOY_AXIS_LEFT_Y, -1.0],
	GAMEPAD_LEFT_STICK_DOWN: [JOY_AXIS_LEFT_Y, 1.0],
	GAMEPAD_RIGHT_STICK_UP: [JOY_AXIS_RIGHT_Y, -1.0],
	GAMEPAD_RIGHT_STICK_DOWN: [JOY_AXIS_RIGHT_Y, 1.0]
}
const MOUSE_BUTTON_NAMES = {
	MOUSE_BUTTON_LEFT: "Left Click",
	MOUSE_BUTTON_RIGHT: "Right Click",
	MOUSE_BUTTON_MIDDLE: "Middle Click",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4",
	MOUSE_BUTTON_XBUTTON2: "Mouse 5"
}
const GAMEPAD_TRIGGER_AXES = {
	GAMEPAD_LEFT_TRIGGER: JOY_AXIS_TRIGGER_LEFT,
	GAMEPAD_RIGHT_TRIGGER: JOY_AXIS_TRIGGER_RIGHT
}
var _settings = null
var settings_path = "user://watt-web-settings.ini"

const DEFAULT_KEYBINDS = {
	"pan_up": KEY_W,
	"pan_down": KEY_S,
	"pan_left": KEY_A,
	"pan_right": KEY_D,
	"next_panel": KEY_TAB,
	"previous_panel": -1,
	"confirm_action": KEY_SPACE,
	"permanent_action": -1,
	"pass_action": KEY_P,
	"quick_bid": KEY_C,
	"reset_action": KEY_R,
	"undo_action": KEY_Z,
	"map_pan": MOUSE_BUTTON_LEFT,
	"zoom_in": KEY_EQUAL,
	"zoom_out": KEY_MINUS
}

const DEFAULT_GAMEPAD_BINDS = {
	"pan_up": JOY_BUTTON_DPAD_UP,
	"pan_down": JOY_BUTTON_DPAD_DOWN,
	"pan_left": JOY_BUTTON_DPAD_LEFT,
	"pan_right": JOY_BUTTON_DPAD_RIGHT,
	"next_panel": JOY_BUTTON_RIGHT_SHOULDER,
	"previous_panel": JOY_BUTTON_LEFT_SHOULDER,
	"confirm_action": JOY_BUTTON_A,
	"permanent_action": GAMEPAD_RIGHT_TRIGGER,
	"pass_action": JOY_BUTTON_B,
	"quick_bid": JOY_BUTTON_X,
	"reset_action": JOY_BUTTON_Y,
	"undo_action": JOY_BUTTON_BACK,
	"map_pan": GAMEPAD_LEFT_STICK,
	"zoom_in": GAMEPAD_RIGHT_STICK_UP,
	"zoom_out": GAMEPAD_RIGHT_STICK_DOWN
}

const ACTION_DISPLAY_NAMES = {
	"pan_up": "Move Up",
	"pan_down": "Move Down",
	"pan_left": "Move Left",
	"pan_right": "Move Right",
	"zoom_in": "Map Zoom In",
	"zoom_out": "Map Zoom Out",
	"quick_bid": "Purchase / Bid / Power",
	"reset_action": "Reset",
	"pass_action": "Pass",
	"undo_action": "Undo"
}

const GAMEPAD_BUTTON_NAMES = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	GAMEPAD_LEFT_TRIGGER: "Left Trigger",
	GAMEPAD_RIGHT_TRIGGER: "Right Trigger",
	GAMEPAD_LEFT_STICK: "Left Stick",
	GAMEPAD_RIGHT_STICK: "Right Stick",
	GAMEPAD_LEFT_STICK_UP: "Left Stick + (Up)",
	GAMEPAD_LEFT_STICK_DOWN: "Left Stick - (Down)",
	GAMEPAD_RIGHT_STICK_UP: "Right Stick + (Up)",
	GAMEPAD_RIGHT_STICK_DOWN: "Right Stick - (Down)",
	JOY_BUTTON_DPAD_UP: "D-Pad Up",
	JOY_BUTTON_DPAD_DOWN: "D-Pad Down",
	JOY_BUTTON_DPAD_LEFT: "D-Pad Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Pad Right"
}

const DEFAULT_GAMEPAD_ICON_STYLE = "steam"

const GAMEPAD_ICON_STYLES = [
	{ "id": "steam", "label": "Steam Controller", "folder": "Steam Controller" },
	{ "id": "xbox", "label": "Xbox Series", "folder": "Xbox Series" },
	{ "id": "playstation", "label": "PlayStation Series", "folder": "PlayStation Series" },
	{ "id": "switch", "label": "Nintendo Switch", "folder": "Nintendo Switch" }
]

func load():
	var config = ConfigFile.new()
	var error = config.load(settings_path)
	if error == OK or error == ERR_FILE_NOT_FOUND:
		if not config.has_section_key("game", "audio_volume_master_percent"):
			config.set_value("game", "audio_volume_master_percent", 100)
		if not config.has_section_key("game", "audio_volume_music_percent"):
			config.set_value("game", "audio_volume_music_percent", 50)
		if not config.has_section_key("game", "audio_volume_sound_effects_percent"):
			config.set_value("game", "audio_volume_sound_effects_percent", 100)
		if not config.has_section_key("game", "audio_volume_dialogue_percent"):
			config.set_value("game", "audio_volume_dialogue_percent", 100)
		if not config.has_section_key("game", "show_inactive_regions"):
			config.set_value("game", "show_inactive_regions", false)
		if not config.has_section_key("game", "action_transition_delay_seconds"):
			config.set_value("game", "action_transition_delay_seconds", 1.2)
		if not config.has_section_key("display", "fullscreen"):
			config.set_value("display", "fullscreen", false)
		if not config.has_section_key("display", "ui_scale_percent"):
			config.set_value("display", "ui_scale_percent", 100)
		for action_name in DEFAULT_KEYBINDS.keys():
			if not config.has_section_key("controls", action_name):
				config.set_value("controls", action_name, DEFAULT_KEYBINDS[action_name])
		for action_name in DEFAULT_GAMEPAD_BINDS.keys():
			var unset_zoom = action_name in ["zoom_in", "zoom_out"] and config.get_value("gamepad_controls", action_name, -1) == -1
			if unset_zoom or not config.has_section_key("gamepad_controls", action_name):
				config.set_value("gamepad_controls", action_name, DEFAULT_GAMEPAD_BINDS[action_name])
		if not config.has_section_key("gamepad_controls", "icon_style"):
			config.set_value("gamepad_controls", "icon_style", DEFAULT_GAMEPAD_ICON_STYLE)
		config.save(settings_path)
	_settings = config
	apply_display_settings()
	apply_keybinds()

func change(section, key, value):
	if _settings == null:
		return
	_settings.set_value(section, key, value)
	_settings.save(settings_path)

func get_value(section, key, default_value = null):
	if _settings == null:
		return default_value
	return _settings.get_value(section, key, default_value)

func master_volume_percent():
	return int(get_value("game", "audio_volume_master_percent", 100))

func music_volume_percent():
	return int(get_value("game", "audio_volume_music_percent", 50))

func sound_effects_volume_percent():
	return int(get_value("game", "audio_volume_sound_effects_percent", 100))

func dialogue_volume_percent():
	return int(get_value("game", "audio_volume_dialogue_percent", 100))

func fullscreen():
	return bool(get_value("display", "fullscreen", false))

func ui_scale_percent():
	return clamp(int(get_value("display", "ui_scale_percent", 100)), 80, 160)

func show_inactive_regions():
	return bool(get_value("game", "show_inactive_regions", false))

func action_transition_delay_seconds():
	return clamp(float(get_value("game", "action_transition_delay_seconds", 1.2)), 0.0, 3.0)

func apply_display_settings():
	if _settings == null or DisplayServer.get_name() == "headless":
		return
	if fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	if VW != null and VW.has_method("apply_ui_scale"):
		VW.apply_ui_scale()

func get_all_bindable_actions():
	var actions = []
	for action_name in DEFAULT_KEYBINDS.keys():
		if not actions.has(action_name):
			actions.append(action_name)
	for action_name in DEFAULT_GAMEPAD_BINDS.keys():
		if not actions.has(action_name):
			actions.append(action_name)
	return actions

func get_keybinds():
	var binds = {}
	for action_name in get_all_bindable_actions():
		var default_code = DEFAULT_KEYBINDS.get(action_name, -1)
		var code = default_code
		if _settings != null:
			code = int(_settings.get_value("controls", action_name, default_code))
		binds[action_name] = code
	return binds

func get_gamepad_binds():
	var binds = {}
	for action_name in get_all_bindable_actions():
		var default_code = DEFAULT_GAMEPAD_BINDS.get(action_name, -1)
		var button_index = default_code
		if _settings != null:
			button_index = int(_settings.get_value("gamepad_controls", action_name, default_code))
		binds[action_name] = button_index
	return binds

func gamepad_button_name(button_index):
	var idx = int(button_index)
	if idx < 0:
		return "Unbound"
	if GAMEPAD_BUTTON_NAMES.has(idx):
		return GAMEPAD_BUTTON_NAMES[idx]
	return "Button " + str(idx)

func action_display_name(action_name):
	if ACTION_DISPLAY_NAMES.has(action_name):
		return ACTION_DISPLAY_NAMES[action_name]
	return str(action_name).replace("_", " ").capitalize()

func get_gamepad_icon_styles():
	return GAMEPAD_ICON_STYLES.duplicate(true)

func _normalize_gamepad_icon_style(style_id):
	var cleaned = str(style_id).strip_edges().to_lower()
	for style_entry in GAMEPAD_ICON_STYLES:
		if style_entry["id"] == cleaned:
			return cleaned
	return DEFAULT_GAMEPAD_ICON_STYLE

func gamepad_icon_style():
	return _normalize_gamepad_icon_style(get_value("gamepad_controls", "icon_style", DEFAULT_GAMEPAD_ICON_STYLE))

func set_gamepad_icon_style(style_id):
	var normalized_style = _normalize_gamepad_icon_style(style_id)
	change("gamepad_controls", "icon_style", normalized_style)
	if VW != null and VW.Chrome != null and VW.Chrome.has_method("refresh_hotkey_labels"):
		VW.Chrome.refresh_hotkey_labels()
	return normalized_style

func reset_bindings_to_default():
	if _settings == null:
		return
	for action_name in get_all_bindable_actions():
		_settings.set_value("controls", action_name, DEFAULT_KEYBINDS.get(action_name, -1))
		_settings.set_value("gamepad_controls", action_name, DEFAULT_GAMEPAD_BINDS.get(action_name, -1))
	_settings.save(settings_path)
	apply_keybinds()

func apply_keybinds():
	if _settings == null:
		return
	var keybinds = get_keybinds()
	var gamepad_binds = get_gamepad_binds()
	for action_name in get_all_bindable_actions():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var existing_events = InputMap.action_get_events(action_name)
		for event in existing_events:
			if event is InputEventKey or event is InputEventMouseButton:
				InputMap.action_erase_event(action_name, event)
		var key_code = int(keybinds.get(action_name, -1))
		if action_name == "map_pan":
			var mouse_event = InputEventMouseButton.new()
			mouse_event.button_index = key_code
			InputMap.action_add_event(action_name, mouse_event)
		elif key_code >= 0:
			var key_event = InputEventKey.new()
			key_event.keycode = key_code
			InputMap.action_add_event(action_name, key_event)
		_sync_gamepad_action(action_name, int(gamepad_binds.get(action_name, -1)))
	_sync_gamepad_action("ui_accept", int(gamepad_binds.get("confirm_action", -1)))
	_sync_gamepad_action("ui_cancel", int(gamepad_binds.get("pass_action", -1)))
	_ensure_ui_all_gamepad_devices()
	if VW != null and VW.Chrome != null and VW.Chrome.has_method("refresh_hotkey_labels"):
		VW.Chrome.refresh_hotkey_labels()

func _ensure_ui_all_gamepad_devices():
	for ui_action_name in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel"]:
		if not InputMap.has_action(ui_action_name):
			continue
		for event in InputMap.action_get_events(ui_action_name):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				event.device = ALL_GAMEPAD_DEVICES

func _sync_gamepad_action(action_name, binding):
	if not InputMap.has_action(action_name):
		return
	for event in InputMap.action_get_events(action_name):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			InputMap.action_erase_event(action_name, event)
	if action_name == "map_pan":
		var axes = GAMEPAD_STICKS[binding]
		_bind_map_axis(action_name, "pan_left", axes[0], -1.0)
		_bind_map_axis(action_name, "pan_right", axes[0], 1.0)
		_bind_map_axis(action_name, "pan_up", axes[1], -1.0)
		_bind_map_axis(action_name, "pan_down", axes[1], 1.0)
		return
	if action_name in ["zoom_in", "zoom_out"]:
		if GAMEPAD_ZOOM_AXES.has(binding):
			var axis = GAMEPAD_ZOOM_AXES[binding]
			_bind_map_axis(action_name, action_name, axis[0], axis[1])
			return
		_reset_map_axis(action_name, action_name)
	if binding < 0:
		return
	var joypad_event
	if GAMEPAD_TRIGGER_AXES.has(binding):
		joypad_event = InputEventJoypadMotion.new()
		joypad_event.axis = GAMEPAD_TRIGGER_AXES[binding]
		joypad_event.axis_value = 1.0
	else:
		joypad_event = InputEventJoypadButton.new()
		joypad_event.button_index = binding
	joypad_event.device = ALL_GAMEPAD_DEVICES
	InputMap.action_add_event(action_name, joypad_event)

func _reset_map_axis(action_name, direction):
	var axis_action = "map_stick_" + direction
	if not InputMap.has_action(axis_action):
		InputMap.add_action(axis_action, InputMap.action_get_deadzone(action_name))
	InputMap.action_erase_events(axis_action)
	return axis_action

func _bind_map_axis(action_name, direction, axis, value):
	var axis_action = _reset_map_axis(action_name, direction)
	var motion = InputEventJoypadMotion.new()
	motion.device = ALL_GAMEPAD_DEVICES
	motion.axis = axis
	motion.axis_value = value
	InputMap.action_add_event(action_name, motion)
	InputMap.action_add_event(axis_action, motion)
