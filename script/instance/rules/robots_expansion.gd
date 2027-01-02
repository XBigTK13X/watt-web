extends RefCounted

const RobotPhaseHelpers = preload("res://script/instance/rules/robot_phase_helpers.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")

const FIRST_CITY_LAST_CHOICE = "FIRST_CITY_LAST_CHOICE"
const FIRST_CITY_RANDOM_CHOICE = "FIRST_CITY_RANDOM_CHOICE"
const FIRST_CITY_EARLY_CHOICE_ALL = "FIRST_CITY_EARLY_CHOICE_ALL"
const FIRST_CITY_PLAYERS_CHOICE = "FIRST_CITY_PLAYERS_CHOICE"
const FIRST_CITY_BIDDING_CHOICE = "FIRST_CITY_BIDDING_CHOICE"
const FIRST_CITY_DECIDING_CHOICE = "FIRST_CITY_DECIDING_CHOICE"

const AUCTION_CHEAPEST_RESOURCES = "AUCTION_CHEAPEST_RESOURCES"
const AUCTION_FIRST_CHOICE_MIN_BID = "AUCTION_FIRST_CHOICE_MIN_BID"
const AUCTION_MOST_CITIES = "AUCTION_MOST_CITIES"
const AUCTION_HIGHEST_NUMBER = "AUCTION_HIGHEST_NUMBER"
const AUCTION_SECOND_SMALLEST = "AUCTION_SECOND_SMALLEST"
const AUCTION_ALL_PLANTS = "AUCTION_ALL_PLANTS"

const RESOURCE_NORMAL_AND_UNDER_5 = "RESOURCE_NORMAL_AND_UNDER_5"
const RESOURCE_ALL = "RESOURCE_ALL"
const RESOURCE_LAST_ALL_ELSE_NORMAL = "RESOURCE_LAST_ALL_ELSE_NORMAL"
const RESOURCE_NORMAL = "RESOURCE_NORMAL"
const RESOURCE_NORMAL_AND_LEAST_AVAILABLE = "RESOURCE_NORMAL_AND_LEAST_AVAILABLE"
const RESOURCE_ODD_NORMAL_EVEN_ALL = "RESOURCE_ODD_NORMAL_EVEN_ALL"

const BUILD_LAST_PLAYER_CHOOSES = "BUILD_LAST_PLAYER_CHOOSES"
const BUILD_MAX_FIRST_PLAYER = "BUILD_MAX_FIRST_PLAYER"
const BUILD_ONLY_SUPPLIED = "BUILD_ONLY_SUPPLIED"
const BUILD_STEP1_UNDER_7_NEVER_FIRST = "BUILD_STEP1_UNDER_7_NEVER_FIRST"
const BUILD_STEP_1_2_3 = "BUILD_STEP_1_2_3"
const BUILD_ALL_CITIES = "BUILD_ALL_CITIES"

const ABILITY_START_100_ELEKTRO = "ABILITY_START_100_ELEKTRO"
const ABILITY_ALWAYS_LAST_ORDER = "ABILITY_ALWAYS_LAST_ORDER"
const ABILITY_HALF_BID = "ABILITY_HALF_BID"
const ABILITY_CITIES_COST_10 = "ABILITY_CITIES_COST_10"
const ABILITY_FIRST_CITY_FREE = "ABILITY_FIRST_CITY_FREE"
const ABILITY_INCOME_PLUS_1 = "ABILITY_INCOME_PLUS_1"

const SLOT_ONE_POOL = [
	FIRST_CITY_LAST_CHOICE,
	FIRST_CITY_RANDOM_CHOICE,
	FIRST_CITY_EARLY_CHOICE_ALL,
	FIRST_CITY_PLAYERS_CHOICE,
	FIRST_CITY_BIDDING_CHOICE,
	FIRST_CITY_DECIDING_CHOICE
]

const SLOT_TWO_POOL = [
	AUCTION_CHEAPEST_RESOURCES,
	AUCTION_FIRST_CHOICE_MIN_BID,
	AUCTION_MOST_CITIES,
	AUCTION_HIGHEST_NUMBER,
	AUCTION_SECOND_SMALLEST,
	AUCTION_ALL_PLANTS
]

const SLOT_THREE_POOL = [
	RESOURCE_NORMAL_AND_UNDER_5,
	RESOURCE_ALL,
	RESOURCE_LAST_ALL_ELSE_NORMAL,
	RESOURCE_NORMAL,
	RESOURCE_NORMAL_AND_LEAST_AVAILABLE,
	RESOURCE_ODD_NORMAL_EVEN_ALL
]

const SLOT_FOUR_POOL = [
	BUILD_LAST_PLAYER_CHOOSES,
	BUILD_MAX_FIRST_PLAYER,
	BUILD_ONLY_SUPPLIED,
	BUILD_STEP1_UNDER_7_NEVER_FIRST,
	BUILD_STEP_1_2_3,
	BUILD_ALL_CITIES
]

const SLOT_FIVE_POOL = [
	ABILITY_START_100_ELEKTRO,
	ABILITY_ALWAYS_LAST_ORDER,
	ABILITY_HALF_BID,
	ABILITY_CITIES_COST_10,
	ABILITY_FIRST_CITY_FREE,
	ABILITY_INCOME_PLUS_1
]

static func create_default_profile(robot_index):
	var idx = int(robot_index) % 6
	return {
		first_city = SLOT_ONE_POOL[idx],
		auction = SLOT_TWO_POOL[idx],
		resource = SLOT_THREE_POOL[idx],
		build = SLOT_FOUR_POOL[idx],
		ability = SLOT_FIVE_POOL[idx]
	}

static func create_random_profiles(robot_count):
	var pool_one = SLOT_ONE_POOL.duplicate()
	if robot_count >= 2:
		pool_one.erase(FIRST_CITY_EARLY_CHOICE_ALL)
	var pool_two = SLOT_TWO_POOL.duplicate()
	var pool_three = SLOT_THREE_POOL.duplicate()
	var pool_four = SLOT_FOUR_POOL.duplicate()
	var pool_five = SLOT_FIVE_POOL.duplicate()
	pool_one.shuffle()
	pool_two.shuffle()
	pool_three.shuffle()
	pool_four.shuffle()
	pool_five.shuffle()
	var profiles = []
	for index in range(robot_count):
		profiles.append({
			first_city = pool_one.pop_back() if not pool_one.is_empty() else SLOT_ONE_POOL[0],
			auction = pool_two.pop_back() if not pool_two.is_empty() else SLOT_TWO_POOL[0],
			resource = pool_three.pop_back() if not pool_three.is_empty() else SLOT_THREE_POOL[0],
			build = pool_four.pop_back() if not pool_four.is_empty() else SLOT_FOUR_POOL[0],
			ability = pool_five.pop_back() if not pool_five.is_empty() else SLOT_FIVE_POOL[0]
		})
	return profiles

const TILE_LABELS = {
	FIRST_CITY_LAST_CHOICE: "First City: Last Choice",
	FIRST_CITY_RANDOM_CHOICE: "First City: Random Region",
	FIRST_CITY_EARLY_CHOICE_ALL: "First City: Early Choice All",
	FIRST_CITY_PLAYERS_CHOICE: "First City: Players' Choice",
	FIRST_CITY_BIDDING_CHOICE: "First City: Bidding Choice",
	FIRST_CITY_DECIDING_CHOICE: "First City: Deciding Choice",
	AUCTION_CHEAPEST_RESOURCES: "Cheapest Resources",
	AUCTION_FIRST_CHOICE_MIN_BID: "First Choice (Min Bid)",
	AUCTION_MOST_CITIES: "Most Cities",
	AUCTION_HIGHEST_NUMBER: "Highest Number",
	AUCTION_SECOND_SMALLEST: "Second Smallest",
	AUCTION_ALL_PLANTS: "All Plants (+1E)",
	RESOURCE_NORMAL_AND_UNDER_5: "Normal + Under 5E",
	RESOURCE_ALL: "Buy All Possible",
	RESOURCE_LAST_ALL_ELSE_NORMAL: "Last: Buy All / Else Normal",
	RESOURCE_NORMAL: "Normal Supply Only",
	RESOURCE_NORMAL_AND_LEAST_AVAILABLE: "Normal + Least Available",
	RESOURCE_ODD_NORMAL_EVEN_ALL: "Odd Normal / Even All",
	BUILD_LAST_PLAYER_CHOOSES: "No Pass-Through Available Cities",
	BUILD_MAX_FIRST_PLAYER: "Cap at First Human Cities",
	BUILD_ONLY_SUPPLIED: "Only Supplied Cities",
	BUILD_STEP1_UNDER_7_NEVER_FIRST: "Never Trigger Step 2",
	BUILD_STEP_1_2_3: "Build 1/2/3 by Step",
	BUILD_ALL_CITIES: "Build All Affordable",
	ABILITY_START_100_ELEKTRO: "Start with 100 Elektro",
	ABILITY_ALWAYS_LAST_ORDER: "Always Last in Turn Order",
	ABILITY_HALF_BID: "Half Bid",
	ABILITY_CITIES_COST_10: "Cities Cost 10E",
	ABILITY_FIRST_CITY_FREE: "First City Free",
	ABILITY_INCOME_PLUS_1: "Income +1 Tier"
}

static func tile_label(tile_id):
	return str(TILE_LABELS.get(str(tile_id), str(tile_id)))

static func bid_cap_description(state, player, plant_number):
	var profile = player.get("robot_profile", {})
	var auction_rule = str(profile.get("auction", AUCTION_CHEAPEST_RESOURCES))
	var base_num = int(plant_number)
	if auction_rule == AUCTION_CHEAPEST_RESOURCES:
		return "#" + str(base_num) + " + 5 = " + str(base_num + 5) + " elektro"
	if auction_rule == AUCTION_MOST_CITIES:
		return "#" + str(base_num) + " + 10 = " + str(base_num + 10) + " elektro"
	if auction_rule == AUCTION_HIGHEST_NUMBER:
		var cities = player.get("built_cities", []).size()
		return "#" + str(base_num) + " + " + str(cities) + " cities = " + str(base_num + cities) + " elektro"
	if auction_rule == AUCTION_ALL_PLANTS:
		return "#" + str(base_num) + " + 1 = " + str(base_num + 1) + " elektro"
	return "min bid #" + str(base_num) + " = " + str(base_num) + " elektro"

static func has_ability(player, ability_name):
	var profile = player.get("robot_profile", {})
	return str(profile.get("ability", "")) == ability_name

static func effective_bid_cost(player, bid_amount):
	if has_ability(player, ABILITY_HALF_BID):
		return int(floor(float(bid_amount) / 2.0))
	return int(bid_amount)

static func total_power_capacity(state, player):
	var total = 0
	for plant_number in player.get("plants", []):
		var plant = VW.Database.get_plant_for_state(state, int(plant_number))
		if plant != null:
			total += AustraliaRules.effective_cities_powered(state, plant)
	return total


static func filter_auction_candidates(state, player):
	return RobotPhaseHelpers.filter_auction_candidates(state, player)

static func max_bid_for_plant(state, player, plant_number):
	return RobotPhaseHelpers.max_bid_for_plant(state, player, plant_number)

static func select_auction_target(state, player):
	return RobotPhaseHelpers.select_auction_target(state, player)

static func execute_phase_three(state, player):
	RobotPhaseHelpers.execute_phase_three(state, player)

static func execute_phase_three_with_report(state, player, market_id_override = "", max_tokens = -1):
	return RobotPhaseHelpers.execute_phase_three_with_report(state, player, market_id_override, max_tokens)

static func select_phase_three_market(state, player):
	return RobotPhaseHelpers.select_phase_three_market(state, player)

static func pick_next_city(state, player):
	return RobotPhaseHelpers.pick_next_city(state, player)

static func pick_next_city_with_reason(state, player):
	return RobotPhaseHelpers.pick_next_city_with_reason(state, player)

static func select_plants_to_power(state, player):
	return RobotPhaseHelpers.select_plants_to_power(state, player)

static func _city_cost_for_robot(map_definition, state, player, city_id, forbid_pass_through_available = false, apply_global_cap = true):
	return RobotPhaseHelpers._city_cost_for_robot(map_definition, state, player, city_id, forbid_pass_through_available, apply_global_cap)
