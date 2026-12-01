extends RefCounted

const RobotPhaseHelpers = preload("res://script/instance/rules/robot_phase_helpers.gd")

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
		var plant = VW.Database.get_plant(state.deck_id, int(plant_number))
		if plant != null:
			total += int(plant.cities_powered)
	return total


static func filter_auction_candidates(state, player):
	return RobotPhaseHelpers.filter_auction_candidates(state, player)

static func max_bid_for_plant(state, player, plant_number):
	return RobotPhaseHelpers.max_bid_for_plant(state, player, plant_number)

static func select_auction_target(state, player):
	return RobotPhaseHelpers.select_auction_target(state, player)

static func execute_phase_three(state, player):
	RobotPhaseHelpers.execute_phase_three(state, player)

static func pick_next_city(state, player):
	return RobotPhaseHelpers.pick_next_city(state, player)

static func select_plants_to_power(state, player):
	return RobotPhaseHelpers.select_plants_to_power(state, player)

static func _city_cost_for_robot(map_definition, state, player, city_id, forbid_pass_through_available = false):
	return RobotPhaseHelpers._city_cost_for_robot(map_definition, state, player, city_id, forbid_pass_through_available)
