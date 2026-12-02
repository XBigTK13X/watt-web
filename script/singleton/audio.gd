extends Node

const SOUND_EFFECT_POOL_SIZE = 12
const MUSIC_DIR = "res://asset/generated/audio/music/"
const SOUND_DIR = "res://asset/generated/audio/sound/"
const MAX_TRACK_NUMBER = 9

signal music_track_changed(filename)

var _music_player = null
var _current_stream = null
var _current_music_path = ""
var _next_loop_stream = null
var _active_category = ""
var _session_track_queues = {}
var _last_played_by_category = {}
var _rng = RandomNumberGenerator.new()
var _root = null
var _state = States.Stopped
var _sound_effect_players = []
var _sound_effect_next_index = 0
var _cue_paths = {}
var _music_paths = {}
var _client_mode = false

enum States {
	Playing,
	Stopped
}

func _ready():
	_rng.randomize()

func _exit_tree():
	stop()

func is_audio_allowed():
	if _client_mode:
		return false
	if VW.Network != null and VW.Network.mode == VW.Network.Mode.CLIENT:
		return false
	return true

func set_client_mode(enabled):
	_client_mode = bool(enabled)
	if _client_mode:
		stop()

func _ensure_audio_buses():
	for bus_name in ["Music", "Sound", "Dialogue"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var bus_index = AudioServer.bus_count
			AudioServer.add_bus(bus_index)
			AudioServer.set_bus_name(bus_index, bus_name)
			AudioServer.set_bus_send(bus_index, &"Master")

func _resolve_bus(bus_name):
	if AudioServer.get_bus_index(bus_name) != -1:
		return bus_name
	return &"Master"

func _apply_bus_volume(bus_name, percent):
	var bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		return
	var clamped = clamp(int(percent), 0, 100)
	AudioServer.set_bus_mute(bus_index, clamped <= 0)
	if clamped > 0:
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(float(clamped) / 100.0))

func apply_volume_settings():
	if VW.Settings == null:
		return
	_ensure_audio_buses()
	_apply_bus_volume(&"Master", VW.Settings.master_volume_percent())
	_apply_bus_volume(&"Music", VW.Settings.music_volume_percent())
	_apply_bus_volume(&"Sound", VW.Settings.sound_effects_volume_percent())
	_apply_bus_volume(&"Dialogue", VW.Settings.dialogue_volume_percent())

func apply_preview_volumes(master_percent, music_percent, sound_effects_percent, dialogue_percent):
	_ensure_audio_buses()
	_apply_bus_volume(&"Master", master_percent)
	_apply_bus_volume(&"Music", music_percent)
	_apply_bus_volume(&"Sound", sound_effects_percent)
	_apply_bus_volume(&"Dialogue", dialogue_percent)

func register_cue(cue_name, resource_path):
	_cue_paths[str(cue_name)] = str(resource_path)

func register_music(track_name, resource_path):
	_music_paths[str(track_name)] = str(resource_path)

func register_default_cues():
	var default_cues = [
		"bid_placed",
		"auction_won",
		"resource_bought",
		"city_built",
		"phase_change",
		"turn_alert",
		"step_transition",
		"power_up",
		"action_invalid",
		"ui_click",
		"ui_hover"
	]
	for cue_name in default_cues:
		register_cue(cue_name, SOUND_DIR + cue_name + ".wav")

func _clear_sound_effect_pool():
	for player in _sound_effect_players:
		if is_instance_valid(player):
			player.stop()
			if player.get_parent() != null:
				player.get_parent().remove_child(player)
			player.queue_free()
	_sound_effect_players.clear()
	_sound_effect_next_index = 0

func _setup_sound_effect_pool(target_parent):
	_clear_sound_effect_pool()
	var sound_bus = _resolve_bus(&"Sound")
	for index in range(SOUND_EFFECT_POOL_SIZE):
		var player = AudioStreamPlayer.new()
		player.bus = sound_bus
		target_parent.add_child(player)
		_sound_effect_players.append(player)

func setup(root):
	_root = root
	_rng.randomize()
	_ensure_audio_buses()
	register_default_cues()
	var target_parent = root if root != null else self
	if _music_player != null:
		_music_player.stop()
		if _music_player.get_parent() != null:
			_music_player.get_parent().remove_child(_music_player)
		_music_player.queue_free()
	_current_stream = null
	_current_music_path = ""
	_next_loop_stream = null
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = _resolve_bus(&"Music")
	_music_player.finished.connect(_on_music_finished)
	target_parent.add_child(_music_player)
	_setup_sound_effect_pool(target_parent)
	apply_volume_settings()
	_state = States.Stopped

func stop():
	_state = States.Stopped
	_active_category = ""
	_next_loop_stream = null
	_current_music_path = ""
	_current_stream = null
	if _music_player != null:
		_music_player.stop()
	for player in _sound_effect_players:
		if is_instance_valid(player):
			player.stop()
	music_track_changed.emit(get_current_music_filename())

func get_current_music_filename():
	if _current_music_path == "":
		return "None"
	return _current_music_path.get_file()

func cycle_music_track():
	if not is_audio_allowed():
		return false
	if _music_player == null:
		setup(_root if _root != null else self)
	var category = _active_category if _active_category != "" else "menu"
	var next_path = _next_track_for_category(category)
	if next_path == "" or not ResourceLoader.exists(next_path):
		return false
	var stream = load(next_path)
	if stream == null:
		return false
	_disable_stream_loop(stream)
	_active_category = category
	_current_music_path = next_path
	play(stream, null)
	music_track_changed.emit(get_current_music_filename())
	return true

func _disable_stream_loop(stream):
	if stream is AudioStreamOggVorbis:
		stream.loop = false
	elif stream is AudioStreamMP3:
		stream.loop = false
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED

func format_music_prefix(category_id):
	var safe_id = str(category_id).strip_edges().to_lower()
	if safe_id == "":
		return ""
	var parts = safe_id.split("_", false)
	var titled_parts = []
	for part in parts:
		if part == "uk":
			titled_parts.append("UK")
		else:
			titled_parts.append(part.capitalize())
	return " ".join(titled_parts)

func get_tracks_for_category(category_id):
	var safe_id = str(category_id).strip_edges().to_lower()
	var prefix = format_music_prefix(safe_id)
	var tracks = []
	if prefix != "":
		for index in range(1, MAX_TRACK_NUMBER + 1):
			var suffix = str(index).pad_zeros(2)
			var wav_path = MUSIC_DIR + prefix + " " + suffix + ".wav"
			var ogg_path = MUSIC_DIR + prefix + " " + suffix + ".ogg"
			if ResourceLoader.exists(wav_path):
				tracks.append(wav_path)
			elif ResourceLoader.exists(ogg_path):
				tracks.append(ogg_path)
	return tracks

func _shuffle_paths(paths):
	var shuffled = paths.duplicate()
	for ii in range(shuffled.size() - 1, 0, -1):
		var swap_index = _rng.randi_range(0, ii)
		var temp = shuffled[ii]
		shuffled[ii] = shuffled[swap_index]
		shuffled[swap_index] = temp
	return shuffled

func _next_track_for_category(category_id, available_tracks = null):
	var safe_id = str(category_id).strip_edges().to_lower()
	var tracks = available_tracks if available_tracks != null else get_tracks_for_category(safe_id)
	if tracks.is_empty():
		return ""
	var queue = []
	for existing_path in _session_track_queues.get(safe_id, []):
		if tracks.has(existing_path):
			queue.append(existing_path)
	if queue.is_empty():
		queue = _shuffle_paths(tracks)
		var last_path = str(_last_played_by_category.get(safe_id, ""))
		if last_path == "" and VW.Settings != null:
			last_path = str(VW.Settings.get_value("audio", "last_track_" + safe_id, ""))
		if queue.size() > 1 and queue[queue.size() - 1] == last_path:
			var first = queue[0]
			queue[0] = queue[queue.size() - 1]
			queue[queue.size() - 1] = first
	var selected = str(queue.pop_back())
	_session_track_queues[safe_id] = queue
	_last_played_by_category[safe_id] = selected
	if VW.Settings != null:
		VW.Settings.change("audio", "last_track_" + safe_id, selected)
	return selected

func _play_category_music(category_id):
	if not is_audio_allowed():
		return false
	if _music_player == null:
		setup(_root if _root != null else self)
	var safe_id = str(category_id).strip_edges().to_lower()
	if safe_id == "":
		return false
	if _state == States.Playing and _active_category == safe_id and _music_player.playing:
		return true
	var resource_path = _next_track_for_category(safe_id)
	if resource_path == "" or not ResourceLoader.exists(resource_path):
		return false
	var stream = load(resource_path)
	if stream == null:
		return false
	_disable_stream_loop(stream)
	_active_category = safe_id
	_current_music_path = resource_path
	play(stream, null)
	music_track_changed.emit(get_current_music_filename())
	return true

func _on_music_finished():
	if not is_audio_allowed() or _state != States.Playing or _music_player == null:
		return
	if _active_category != "":
		var next_path = _next_track_for_category(_active_category)
		if next_path != "" and ResourceLoader.exists(next_path):
			var next_stream = load(next_path)
			if next_stream != null:
				_disable_stream_loop(next_stream)
				_current_music_path = next_path
				_current_stream = next_stream
				_music_player.stream = next_stream
				_music_player.play()
				music_track_changed.emit(get_current_music_filename())
				return
	if _next_loop_stream == null:
		return
	var loop_stream = _next_loop_stream
	_current_stream = loop_stream
	_music_player.stream = loop_stream
	_music_player.play()

func play_music(track_name):
	if str(track_name) == "menu_theme":
		return play_menu_music()
	if not is_audio_allowed():
		return false
	if _music_player == null:
		setup(_root if _root != null else self)
	if _music_paths.is_empty():
		register_default_cues()
	var resource_path = _music_paths.get(str(track_name), "")
	if resource_path == "" or not ResourceLoader.exists(resource_path):
		return false
	if _state == States.Playing and _current_music_path == resource_path and _music_player.playing:
		return true
	var stream = load(resource_path)
	if stream == null:
		return false
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_active_category = ""
	_current_music_path = resource_path
	play(stream, stream)
	music_track_changed.emit(get_current_music_filename())
	return true

func play_menu_music():
	return _play_category_music("menu")

func play_map_music(map_id):
	var safe_id = str(map_id).strip_edges().to_lower()
	if safe_id == "":
		return play_menu_music()
	return _play_category_music(safe_id)

func play(audio_stream, loop_stream = null):
	if not is_audio_allowed():
		return
	if _music_player == null:
		setup(_root if _root != null else self)
	apply_volume_settings()
	_next_loop_stream = loop_stream
	if audio_stream != _current_stream:
		_current_stream = audio_stream
		_music_player.stream = audio_stream
		_music_player.play()
		_state = States.Playing
	elif _state != States.Playing:
		_music_player.play()
		_state = States.Playing

func _acquire_sound_effect_player():
	for player in _sound_effect_players:
		if is_instance_valid(player) and not player.playing:
			return player
	if _sound_effect_players.is_empty():
		return null
	var player = _sound_effect_players[_sound_effect_next_index]
	_sound_effect_next_index = (_sound_effect_next_index + 1) % _sound_effect_players.size()
	if is_instance_valid(player):
		player.stop()
		return player
	return null

func play_sound_effect(cue_name):
	if not is_audio_allowed():
		return false
	if _sound_effect_players.is_empty():
		setup(_root if _root != null else self)
	if _sound_effect_players.is_empty():
		return false
	var master_percent = 100
	var volume_percent = 100
	if VW.Settings != null:
		master_percent = VW.Settings.master_volume_percent()
		volume_percent = VW.Settings.sound_effects_volume_percent()
	if master_percent <= 0 or volume_percent <= 0:
		return false
	var resource_path = _cue_paths.get(str(cue_name), "")
	if resource_path == "" or not ResourceLoader.exists(resource_path):
		return false
	var stream = load(resource_path)
	if stream == null:
		return false
	var player = _acquire_sound_effect_player()
	if player == null:
		return false
	apply_volume_settings()
	player.volume_db = 0.0
	player.stream = stream
	player.play()
	return true
