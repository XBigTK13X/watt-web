extends Node

signal message_logged(message)

const MAX_HISTORY = 200
var _history = []
var _structured_history = []

func notify(message, structured_entry = {}):
	var text = str(message)
	if message is Dictionary:
		structured_entry = message
		text = str(structured_entry.get("entry", structured_entry.get("summary", "")))
	if text == "":
		return
	_history.append(text)
	if _history.size() > MAX_HISTORY:
		_history.pop_front()
	var entry_record = structured_entry.duplicate(true) if structured_entry is Dictionary and not structured_entry.is_empty() else {
		id = 0,
		round = 0,
		step = 0,
		phase = 0,
		seat_index = -1,
		actor_name = "Engine",
		actor_color = "",
		control_mode = "system",
		action_type = "system",
		summary = text,
		detail = "",
		entry = text
	}
	_structured_history.append(entry_record)
	if _structured_history.size() > MAX_HISTORY:
		_structured_history.pop_front()
	message_logged.emit(text)

func get_history():
	return _history.duplicate()

func get_structured_history():
	return _structured_history.duplicate(true)

func clear_history():
	_history.clear()
	_structured_history.clear()
