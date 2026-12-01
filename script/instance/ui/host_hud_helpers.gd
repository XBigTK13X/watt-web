extends RefCounted

static func update_action_feed_and_toast(board):
	var history = board._game_state.get("history", [])
	if not history.is_empty() and board._banner_label != null:
		var recent = history.slice(-2)
		board._banner_label.text = "  |  ".join(recent)
	var seq = int(board._game_state.get("action_seq", 0))
	if seq > board._last_action_seq:
		board._last_action_seq = seq
		var event_data = board._game_state.get("last_action_event", {})
		play_sfx_for_action_event(str(event_data.get("message", "")), str(event_data.get("action_type", "")))
		var text = str(event_data.get("entry", ""))
		if text != "":
			play_action_toast(board, text)

static func play_sfx_for_action_event(message_text, action_type = ""):
	if message_text == "" and action_type == "":
		return
	if action_type == "auction_won" or action_type == "frida_claim" or message_text.begins_with("Won Plant #") or message_text.begins_with("Claimed Plant #"):
		VW.Audio.play_sound_effect("auction_won")
	elif action_type == "select_plant_for_auction" or action_type == "place_bid" or message_text.begins_with("Bid ") or message_text.begins_with("Opened auction"):
		VW.Audio.play_sound_effect("bid_placed")
	elif action_type == "buy_resource" or action_type == "robot_resources" or message_text.begins_with("Bought "):
		VW.Audio.play_sound_effect("resource_bought")
	elif action_type == "build_city" or message_text.begins_with("Built "):
		VW.Audio.play_sound_effect("city_built")
	elif action_type == "power_plants" or message_text.begins_with("Powered ") or message_text.contains(" powered "):
		VW.Audio.play_sound_effect("power_up")

static func play_action_toast(board, message):
	if board._toast_panel == null or board._toast_label == null:
		return
	board._toast_label.text = message
	board._toast_panel.visible = true
	board._toast_panel.modulate = Color(1, 1, 1, 0.0)
	board._toast_panel.scale = Vector2(0.96, 0.96)
	if board._toast_tween != null and board._toast_tween.is_valid():
		board._toast_tween.kill()
	board._toast_tween = board.create_tween()
	board._toast_tween.set_parallel(true)
	board._toast_tween.tween_property(board._toast_panel, "modulate:a", 1.0, 0.16)
	board._toast_tween.tween_property(board._toast_panel, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	board._toast_tween.chain().tween_interval(1.4)
	board._toast_tween.chain().tween_property(board._toast_panel, "modulate:a", 0.0, 0.35)
	board._toast_tween.chain().tween_callback(func():
		if is_instance_valid(board._toast_panel):
			board._toast_panel.visible = false
	)
