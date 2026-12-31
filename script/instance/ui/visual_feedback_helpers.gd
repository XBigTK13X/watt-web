extends RefCounted

const GameConstants = preload("res://script/generated/game_constants.gd")
const SeatRegistry = preload("res://script/instance/network/seat_registry.gd")

class AutoPassBadge:
	extends Control

	func _draw():
		var center = size * 0.5
		var radius = center.x
		var ink = Color(0.08, 0.09, 0.12)
		var red = Color(1.0, 0.22, 0.18)
		draw_circle(center, radius + 1.0, ink, true, -1.0, true)
		var texture = VW.Assets.get_ui_texture("elektro_badge")
		if texture != null:
			draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
		var diagonal = Vector2(1, -1).normalized() * (radius - 1.0)
		draw_line(center - diagonal, center + diagonal, ink, 4.0, true)
		draw_line(center - diagonal, center + diagonal, red, 2.2, true)
		draw_arc(center, radius, 0.0, TAU, 32, red, 1.6, true)

static func add_auto_pass_badge(house, player, state):
	if not SeatRegistry.is_human_mode(player.get("control_mode", SeatRegistry.CONTROL_LOCAL)):
		return
	if int(player.get("auto_pass_round", -1)) != int(state.get("round_number", 1)):
		return
	var badge = AutoPassBadge.new()
	badge.name = "AutoPassBadge"
	badge.tooltip_text = "Auto-passed this round due to insufficient Elektro"
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	house.add_child(badge)
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.size = Vector2(17, 17)
	badge.position = Vector2(house.size.x - 14, -6)

static func player_color(color_name, brighten_black = true):
	var key = str(color_name).to_lower()
	var base = GameConstants.PLAYER_COLORS.get(key, Color(0.94, 0.80, 0.34, 1.0))
	if brighten_black and key == "black":
		return Color(0.62, 0.68, 0.78, 1.0)
	return base

static func collect_unseen_events(state_data, last_seen_seq):
	if state_data == null or state_data.is_empty():
		return { next_seq = last_seen_seq, events = [] }
	var recent = state_data.get("recent_action_events", [])
	var events = []
	var max_seq = int(last_seen_seq)
	if recent is Array and not recent.is_empty():
		for entry in recent:
			if not (entry is Dictionary):
				continue
			var seq = int(entry.get("seq", entry.get("id", 0)))
			if seq > int(last_seen_seq):
				events.append(entry)
				max_seq = max(max_seq, seq)
	else:
		var last_event = state_data.get("last_action_event", {})
		if last_event is Dictionary and not last_event.is_empty():
			var seq = int(last_event.get("seq", last_event.get("id", state_data.get("action_seq", 0))))
			if seq > int(last_seen_seq):
				events.append(last_event)
				max_seq = max(max_seq, seq)
	events.sort_custom(func(first, second):
		return int(first.get("seq", first.get("id", 0))) < int(second.get("seq", second.get("id", 0)))
	)
	return { next_seq = max_seq, events = events }

static func format_elektro_delta(delta):
	var amount = int(delta)
	if amount > 0:
		return "+" + str(amount) + " E"
	return str(amount) + " E"

static func pulse_control(control, peak_scale = Vector2(1.08, 1.08), tint_color = Color(1.15, 1.15, 1.15, 1.0), duration = 0.45):
	if control == null or not is_instance_valid(control) or not control.is_inside_tree():
		return
	var base_modulate = control.get_meta("pulse_base_modulate", control.modulate)
	control.set_meta("pulse_base_modulate", base_modulate)
	var peak_tint = Color(tint_color.r, tint_color.g, tint_color.b, tint_color.a * base_modulate.a)
	control.pivot_offset = control.size * 0.5
	var tween = control.create_tween()
	tween.set_parallel(true)
	tween.tween_property(control, "scale", peak_scale, duration * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate", peak_tint, duration * 0.35)
	tween.chain().set_parallel(true)
	tween.tween_property(control, "scale", Vector2(1.0, 1.0), duration * 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate", base_modulate, duration * 0.65)
