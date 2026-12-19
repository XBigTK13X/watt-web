extends RefCounted

const MAX_UNDO_DEPTH = 50

static func ensure_undo_stack(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	if not state.has("undo_stack") or typeof(state.get("undo_stack")) != TYPE_ARRAY:
		state["undo_stack"] = []

static func sanitize_for_persistence(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	var keys_to_remove = []
	for key in state.keys():
		if str(key).begins_with("_"):
			keys_to_remove.append(key)
	for key in keys_to_remove:
		state.erase(key)

static func _copy_state_without_undo_stack(state):
	var snapshot = {}
	for key in state.keys():
		var key_string = str(key)
		if key_string == "undo_stack" or key_string.begins_with("_"):
			continue
		var value = state[key]
		if typeof(value) == TYPE_DICTIONARY or typeof(value) == TYPE_ARRAY:
			snapshot[key] = value.duplicate(true)
		else:
			snapshot[key] = value
	return snapshot

static func capture_snapshot(state, actor_seat, action_name, summary = ""):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	ensure_undo_stack(state)
	var snapshot = _copy_state_without_undo_stack(state)
	var undo_stack = state["undo_stack"]
	undo_stack.append({
		actor_seat = int(actor_seat),
		action_name = str(action_name),
		summary = str(summary),
		state_snapshot = snapshot
	})
	while undo_stack.size() > MAX_UNDO_DEPTH:
		undo_stack.pop_front()

static func discard_top_snapshot(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	var undo_stack = state.get("undo_stack", [])
	if typeof(undo_stack) == TYPE_ARRAY and not undo_stack.is_empty():
		undo_stack.pop_back()

static func clear_undo_stack(state):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return
	state["undo_stack"] = []

static func can_undo(state, requesting_seat = -1):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return false
	if bool(state.get("finished", false)):
		return false
	var undo_stack = state.get("undo_stack", [])
	if typeof(undo_stack) != TYPE_ARRAY or undo_stack.is_empty():
		return false
	if int(requesting_seat) >= 0:
		var top_entry = undo_stack[undo_stack.size() - 1]
		return int(top_entry.get("actor_seat", -1)) == int(requesting_seat)
	return true

static func top_undo_info(state):
	if not can_undo(state, -1):
		return {
			available = false,
			actor_seat = -1,
			action_name = "",
			summary = ""
		}
	var undo_stack = state.get("undo_stack", [])
	var top_entry = undo_stack[undo_stack.size() - 1]
	return {
		available = true,
		actor_seat = int(top_entry.get("actor_seat", -1)),
		action_name = str(top_entry.get("action_name", "")),
		summary = str(top_entry.get("summary", ""))
	}

static func undo_last_action(state, requesting_seat = -1):
	if not can_undo(state, requesting_seat):
		return {
			accepted = false,
			error_code = "ILLEGAL_ACTION",
			message = "Nothing to undo"
		}
	var previous_action_sequence = int(state.get("action_seq", 0))
	var undo_stack = state.get("undo_stack", []).duplicate(true)
	var entry = undo_stack.pop_back()
	var restored_snapshot = entry.get("state_snapshot", {}).duplicate(true)
	state.clear()
	for key in restored_snapshot.keys():
		state[key] = restored_snapshot[key]
	state["undo_stack"] = undo_stack
	var next_sequence = max(previous_action_sequence + 1, int(state.get("action_seq", 0)) + 1)
	state["action_seq"] = next_sequence
	state["last_action_at"] = int(Time.get_unix_time_from_system())
	var summary_text = str(entry.get("summary", entry.get("action_name", "action")))
	var undo_message = "Undid " + summary_text
	var undo_event = {
		id = next_sequence,
		seq = next_sequence,
		round = int(state.get("round_number", 1)),
		step = int(state.get("step", 1)),
		phase = int(state.get("phase", 1)),
		seat_index = int(entry.get("actor_seat", -1)),
		player_name = "",
		player_color = "",
		control_mode = "system",
		action_type = "undo",
		message = undo_message,
		summary = undo_message,
		detail = "",
		entry = undo_message
	}
	state["last_action_event"] = undo_event
	var recent_events = state.get("recent_action_events", [])
	if typeof(recent_events) != TYPE_ARRAY:
		recent_events = []
	recent_events.append(undo_event)
	if recent_events.size() > 24:
		recent_events.pop_front()
	state["recent_action_events"] = recent_events
	return {
		accepted = true,
		error_code = "",
		message = undo_message,
		actor_seat = int(entry.get("actor_seat", -1)),
		action_name = str(entry.get("action_name", ""))
	}

static func predict_hidden_info_reveal(state, seat_index, action_name, parameters = {}):
	if state == null or typeof(state) != TYPE_DICTIONARY:
		return {
			valid = false,
			reveals_hidden_info = false,
			reasons = [],
			error_code = "ILLEGAL_ACTION",
			message = "Invalid game state"
		}
	var engine = load("res://script/instance/rules/game_engine.gd")
	var dry_run_state = _copy_state_without_undo_stack(state)
	dry_run_state["_dry_run"] = true
	dry_run_state["_reveal_reasons"] = []
	var result = engine.apply_action(dry_run_state, seat_index, action_name, parameters)
	if not bool(result.get("accepted", false)):
		return {
			valid = false,
			reveals_hidden_info = false,
			reasons = [],
			error_code = str(result.get("error_code", "")),
			message = str(result.get("message", ""))
		}
	var reasons = dry_run_state.get("_reveal_reasons", [])
	return {
		valid = true,
		reveals_hidden_info = not reasons.is_empty(),
		reasons = reasons,
		error_code = "",
		message = ""
	}

static func detect_hidden_reveal_between(before_state, after_state):
	if before_state == null or after_state == null:
		return false
	if before_state.get("draw_pile", []) != after_state.get("draw_pile", []):
		return true
	if bool(after_state.get("step_three_pending", false)) and not bool(before_state.get("step_three_pending", false)):
		return true
	if bool(after_state.get("_rng_revealed", false)):
		return true
	var before_frida = before_state.get("frida_state", {})
	var after_frida = after_state.get("frida_state", {})
	if typeof(before_frida) == TYPE_DICTIONARY and typeof(after_frida) == TYPE_DICTIONARY:
		if int(before_frida.get("round_drawn", -1)) != int(after_frida.get("round_drawn", -1)):
			return true
		if before_frida.get("phase_cards", []) != after_frida.get("phase_cards", []):
			return true
		if before_frida.get("draw_pile", []) != after_frida.get("draw_pile", []):
			return true
	return false
