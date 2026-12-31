extends Node

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const NetworkProtocol = preload("res://script/instance/network/protocol.gd")
const UndoManager = preload("res://script/instance/rules/undo_manager.gd")

const GAMES_DIRECTORY = "user://games/"

var active_game = null

func _ensure_directory():
	if not DirAccess.dir_exists_absolute(GAMES_DIRECTORY):
		DirAccess.make_dir_recursive_absolute(GAMES_DIRECTORY)

func _game_path(game_id):
	return GAMES_DIRECTORY + str(game_id) + ".json"

func list_saved_games():
	_ensure_directory()
	var directory = DirAccess.open(GAMES_DIRECTORY)
	if directory == null:
		return []
	var games = []
	directory.list_dir_begin()
	var entry = directory.get_next()
	while entry != "":
		if not directory.current_is_dir() and entry.ends_with(".json"):
			var file = FileAccess.open(GAMES_DIRECTORY + entry, FileAccess.READ)
			if file != null:
				var parsed = NetworkProtocol.normalize_json_numbers(JSON.parse_string(file.get_as_text()))
				if typeof(parsed) == TYPE_DICTIONARY and parsed.has("game_id"):
					games.append(parsed)
		entry = directory.get_next()
	directory.list_dir_end()
	games.sort_custom(func(first, second):
		var first_time = max(int(first.get("last_action_at", 0)), int(first.get("updated_at", 0)))
		var second_time = max(int(second.get("last_action_at", 0)), int(second.get("updated_at", 0)))
		return first_time > second_time
	)
	return games

func create_new_game(config):
	active_game = GameEngine.create_match(config)
	var current_timestamp = int(Time.get_unix_time_from_system())
	if int(active_game.get("created_at", 0)) <= 0:
		active_game["created_at"] = current_timestamp
	if int(active_game.get("last_action_at", 0)) <= 0:
		active_game["last_action_at"] = int(active_game["created_at"])
	save_active_game(false)
	return active_game

func save_active_game(action_committed = false):
	if active_game == null:
		return false
	_ensure_directory()
	UndoManager.ensure_undo_stack(active_game)
	UndoManager.sanitize_for_persistence(active_game)
	var current_timestamp = int(Time.get_unix_time_from_system())
	active_game["updated_at"] = current_timestamp
	if action_committed:
		active_game["last_action_at"] = current_timestamp
	var file = FileAccess.open(_game_path(active_game.game_id), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(active_game, "\t"))
	return true

func resume_game(game_id):
	var path = _game_path(game_id)
	if not FileAccess.file_exists(path):
		return null
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed = NetworkProtocol.normalize_json_numbers(JSON.parse_string(file.get_as_text()))
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	active_game = parsed
	UndoManager.ensure_undo_stack(active_game)
	UndoManager.sanitize_for_persistence(active_game)
	GameEngine.resume_turn(active_game)
	if VW.Network != null and active_game.has("players"):
		VW.Network.seat_registry.configure_seats(active_game.players)
		VW.Network.broadcast_state()
	return active_game

func suspend_active_game():
	if active_game != null:
		save_active_game()
		active_game = null

func delete_saved_game(game_id):
	var path = _game_path(game_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if active_game != null and active_game.game_id == game_id:
		active_game = null
