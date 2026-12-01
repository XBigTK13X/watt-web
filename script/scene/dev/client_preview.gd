extends Control

const ClientScreen = preload("res://script/scene/game/client_screen.gd")

static func init_container():
	return Control.new()

func _ready():
	VW.set_layout_policy(VW.LayoutPolicy.CLIENT_RESPONSIVE)
	VW.Database.ensure_loaded()
	var client = ClientScreen.new()
	client.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(client)

	const ResourceMarket = preload("res://script/instance/rules/resource_market.gd")
	var mock_public = {
		map_id = "germany",
		deck_id = "base_game",
		step = 1,
		phase = 2,
		round_number = 1,
		active_seat = 1,
		turn_order = [0, 1],
		active_regions = ["north", "west", "east"],
		actual_market = [3, 4, 5, 6],
		futures_market = [7, 8, 9, 10],
		resource_market = ResourceMarket.create_market([1, 3, 7, 14]),
		city_occupancy = {},
		players = [
			{ seat_index = 0, player_name = "Host Local", color = "red", control_mode = "local", plants = [5], stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }, built_cities = [] },
			{ seat_index = 1, player_name = "Android Player", color = "blue", control_mode = "remote", plants = [4, 13], stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }, built_cities = [] }
		],
		auction = { active = false }
	}
	var mock_private = {
		seat_index = 1,
		player_name = "Android Player",
		color = "blue",
		elektro = 46,
		plants = [4, 13],
		stored_resources = { coal = 2, oil = 0, garbage = 0, uranium = 0 }
	}
	client.call_deferred("apply_state", mock_public, mock_private)
