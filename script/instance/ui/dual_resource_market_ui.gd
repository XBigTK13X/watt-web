extends RefCounted

const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")

static func is_dual_market_mode(game_state):
	if game_state == null:
		return false
	var resource_markets = game_state.get("resource_markets", {})
	if typeof(resource_markets) != TYPE_DICTIONARY:
		return false
	return resource_markets.has(KoreaRules.MARKET_NORTH) and resource_markets.has(KoreaRules.MARKET_SOUTH)

static func active_player(game_state):
	if game_state == null:
		return null
	var game_engine = load("res://script/instance/rules/game_engine.gd")
	var players = game_state.get("players", [])
	var active_seat_index = game_engine.active_seat(game_state)
	if active_seat_index >= 0 and active_seat_index < players.size():
		return players[active_seat_index]
	return null

static func locked_market_id(game_state):
	var acting_player = active_player(game_state)
	if acting_player == null:
		return ""
	return str(acting_player.get("round_resource_market", "")).strip_edges().to_lower()

static func selected_market(game_state, selected_market_id):
	if game_state == null:
		return {}
	if is_dual_market_mode(game_state):
		var resource_markets = game_state.get("resource_markets", {})
		return resource_markets.get(selected_market_id, {})
	return game_state.get("resource_market", {})

static func initial_selection(game_state, current_selection):
	if not is_dual_market_mode(game_state):
		return ""
	var locked_market = locked_market_id(game_state)
	if locked_market != "":
		return locked_market
	if current_selection != KoreaRules.MARKET_NORTH and current_selection != KoreaRules.MARKET_SOUTH:
		return KoreaRules.MARKET_NORTH
	return str(current_selection)

static func apply_switcher_state(north_button, south_button, lock_label, selected_market_id, locked_market):
	var north_text = "North Market"
	var south_text = "South Market"
	if locked_market == KoreaRules.MARKET_NORTH:
		north_text += " (Locked)"
	elif locked_market == KoreaRules.MARKET_SOUTH:
		south_text += " (Locked)"
	if north_button != null and is_instance_valid(north_button):
		north_button.text = north_text
		north_button.modulate = Color(1.0, 0.88, 0.45) if selected_market_id == KoreaRules.MARKET_NORTH else Color(0.78, 0.82, 0.90)
	if south_button != null and is_instance_valid(south_button):
		south_button.text = south_text
		south_button.modulate = Color(1.0, 0.88, 0.45) if selected_market_id == KoreaRules.MARKET_SOUTH else Color(0.78, 0.82, 0.90)
	if lock_label != null and is_instance_valid(lock_label):
		if locked_market != "":
			lock_label.text = "Locked to " + KoreaRules.market_label(locked_market) + " market for this round"
		else:
			lock_label.text = "Choose North or South market; first purchase locks your market for this round"
