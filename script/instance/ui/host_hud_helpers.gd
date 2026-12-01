extends RefCounted

const VisualFeedbackHelpers = preload("res://script/instance/ui/visual_feedback_helpers.gd")

static func update_action_feed_and_toast(board):
	var history = board._game_state.get("history", [])
	if not history.is_empty() and board._banner_label != null:
		var recent = history.slice(-2)
		board._banner_label.text = "  |  ".join(recent)
	var unseen = VisualFeedbackHelpers.collect_unseen_events(board._game_state, board._last_action_seq)
	if not unseen.events.is_empty():
		board._last_action_seq = int(unseen.next_seq)
		for event_data in unseen.events:
			play_sfx_for_action_event(str(event_data.get("message", "")), str(event_data.get("action_type", "")))
		var latest_event = unseen.events[unseen.events.size() - 1]
		play_action_arrow(board, latest_event)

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

static func _tab_index_for_event(event_data):
	var action_type = str(event_data.get("action_type", ""))
	if action_type in ["build_city", "frida_build", "robot_build"]:
		return 0
	if action_type in ["select_plant_for_auction", "place_bid", "pass_auction", "auction_won", "frida_claim", "frida_pass", "robot_pass", "market_removal", "market_cycle", "step_three", "step_three_deferred"]:
		return 1
	if action_type in ["buy_resource", "frida_resources", "robot_resources", "resource_refill"]:
		return 2
	if action_type == "power_plants":
		return 3
	var phase = int(event_data.get("phase", 1))
	if phase == 2:
		return 1
	if phase == 3:
		return 2
	if phase == 4:
		return 0
	if phase == 5:
		return 3
	return 0

static func _item_visual_for_event(board, event_data):
	var deck_id = str(board._game_state.get("deck_id", "base_game"))
	var plant_num = int(event_data.get("plant_number", 0))
	if plant_num <= 0:
		var powered = event_data.get("powered_plants", [])
		if powered is Array and not powered.is_empty():
			plant_num = int(powered[0])
	if plant_num > 0:
		var plant_def = VW.Database.get_plant(deck_id, plant_num)
		var card_texture = VW.Assets.get_plant_card_texture(deck_id, plant_def)
		if card_texture != null:
			return { texture = card_texture, size = Vector2(46, 60) }
	var resources_delta = event_data.get("resources_delta", {})
	if resources_delta is Dictionary and not resources_delta.is_empty():
		for resource_key in resources_delta.keys():
			var res_texture = VW.Assets.get_resource_texture(str(resource_key))
			if res_texture != null:
				return { texture = res_texture, size = Vector2(36, 36) }
	var resource_prices = event_data.get("resource_prices", [])
	if resource_prices is Array and not resource_prices.is_empty():
		var res_key = str(resource_prices[0].get("resource", ""))
		var res_texture = VW.Assets.get_resource_texture(res_key)
		if res_texture != null:
			return { texture = res_texture, size = Vector2(36, 36) }
	var player_color = str(event_data.get("player_color", ""))
	if player_color != "":
		return { texture = VW.Assets.get_house_texture(player_color), size = Vector2(32, 32) }
	return { texture = null, size = Vector2(32, 32) }

static func play_action_arrow(board, event_data):
	if board._action_arrow_overlay == null or not is_instance_valid(board._action_arrow_overlay):
		return
	var seat_index = int(event_data.get("seat_index", -1))
	if seat_index < 0:
		return
	var tab_index = _tab_index_for_event(event_data)
	var player_color = str(event_data.get("player_color", ""))
	var item_visual = _item_visual_for_event(board, event_data)
	board.call_deferred("_deferred_show_action_arrow", tab_index, seat_index, player_color, item_visual.texture, item_visual.size)
