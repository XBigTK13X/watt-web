extends RefCounted

const ACTION_SELECT_PLANT_FOR_AUCTION = "select_plant_for_auction"
const ACTION_PLACE_BID = "place_bid"
const ACTION_PASS_AUCTION = "pass_auction"
const ACTION_REPLACE_PLANT = "replace_plant"
const ACTION_BUY_RESOURCE = "buy_resource"
const ACTION_BUILD_CITY = "build_city"
const ACTION_POWER_PLANTS = "power_plants"
const ACTION_MOVE_RESOURCE = "move_resource"
const ACTION_SELL_URANIUM = "sell_uranium"
const ACTION_PASS_PHASE = "pass_phase"
const ACTION_UNDO = "undo"

const VALID_ACTIONS = [
	ACTION_SELECT_PLANT_FOR_AUCTION,
	ACTION_PLACE_BID,
	ACTION_PASS_AUCTION,
	ACTION_REPLACE_PLANT,
	ACTION_BUY_RESOURCE,
	ACTION_BUILD_CITY,
	ACTION_POWER_PLANTS,
	ACTION_MOVE_RESOURCE,
	ACTION_SELL_URANIUM,
	ACTION_PASS_PHASE,
	ACTION_UNDO
]

const MESSAGE_HANDSHAKE = "handshake"
const MESSAGE_HANDSHAKE_ACK = "handshake_ack"
const MESSAGE_ACTION_REQUEST = "action_request"
const MESSAGE_ACTION_RESULT = "action_result"
const MESSAGE_STATE_SYNC = "state_sync"
const MESSAGE_SEAT_CLAIM = "seat_claim"
const MESSAGE_SEAT_ASSIGNED = "seat_assigned"

const ERROR_UNKNOWN_ACTION = "UNKNOWN_ACTION"
const ERROR_NO_SEAT_ASSIGNED = "NO_SEAT_ASSIGNED"
const ERROR_NOT_YOUR_TURN = "NOT_YOUR_TURN"
const ERROR_INVALID_PHASE = "INVALID_PHASE"
const ERROR_INSUFFICIENT_ELEKTRO = "INSUFFICIENT_ELEKTRO"
const ERROR_ILLEGAL_ACTION = "ILLEGAL_ACTION"
const ERROR_CONFIRMATION_REQUIRED = "CONFIRMATION_REQUIRED"

const SPECTATOR_SEAT_INDEX = -2

static func is_valid_action_name(action_name):
	return VALID_ACTIONS.has(str(action_name))

static func build_handshake(device_id, device_name):
	return {
		type = MESSAGE_HANDSHAKE,
		device_id = str(device_id),
		device_name = str(device_name)
	}

static func build_action_request(request_id, action_name, parameters = {}, seat_index = -1):
	var payload = {
		type = MESSAGE_ACTION_REQUEST,
		request_id = str(request_id),
		action = str(action_name),
		parameters = parameters.duplicate(true)
	}
	if int(seat_index) >= 0:
		payload["seat_index"] = int(seat_index)
	return payload

static func build_seat_claim(seat_index):
	return {
		type = MESSAGE_SEAT_CLAIM,
		seat_index = int(seat_index)
	}

static func build_seat_assigned(seat_index, accepted, message = "", seats = []):
	return {
		type = MESSAGE_SEAT_ASSIGNED,
		seat_index = int(seat_index),
		accepted = bool(accepted),
		message = str(message),
		seats = seats.duplicate(true)
	}

static func build_action_result(request_id, accepted, error_code = "", message = "", details = {}):
	var payload = {
		type = MESSAGE_ACTION_RESULT,
		request_id = str(request_id),
		accepted = bool(accepted),
		error_code = str(error_code),
		message = str(message)
	}
	if typeof(details) == TYPE_DICTIONARY and not details.is_empty():
		payload["details"] = details.duplicate(true)
	return payload

static func build_state_sync(public_state, private_state):
	return {
		type = MESSAGE_STATE_SYNC,
		public_state = public_state.duplicate(true),
		private_state = private_state.duplicate(true)
	}

static func normalize_json_numbers(value):
	var value_type = typeof(value)
	if value_type == TYPE_FLOAT:
		var integer_value = int(value)
		if value == float(integer_value):
			return integer_value
		return value
	if value_type == TYPE_ARRAY:
		var normalized_array = []
		for item in value:
			normalized_array.append(normalize_json_numbers(item))
		return normalized_array
	if value_type == TYPE_DICTIONARY:
		var normalized_dictionary = {}
		for key in value.keys():
			normalized_dictionary[key] = normalize_json_numbers(value[key])
		return normalized_dictionary
	return value
