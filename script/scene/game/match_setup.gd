extends Control

const SetupSeatsStep = preload("res://script/instance/ui/setup_seats_step.gd")
const SetupRulesetStep = preload("res://script/instance/ui/setup_ruleset_step.gd")
const SetupMapStep = preload("res://script/instance/ui/setup_map_step.gd")
const SetupDeckStep = preload("res://script/instance/ui/setup_deck_step.gd")
const SetupRegionsStep = preload("res://script/instance/ui/setup_regions_step.gd")
const SetupConfirmStep = preload("res://script/instance/ui/setup_confirm_step.gd")

static func init_container():
	return Control.new()

const MAX_SEATS = SetupSeatsStep.MAX_SEATS
const FRIDA_NAMES = SetupSeatsStep.FRIDA_NAMES
const ROBOT_NAME = SetupSeatsStep.ROBOT_NAME
const RADIO_OPTIONS = SetupSeatsStep.RADIO_OPTIONS

const STEP_SEATS = 0
const STEP_RULESET = 1
const STEP_MAP = 2
const STEP_DECK = 3
const STEP_REGIONS = 4
const STEP_CONFIRM = 5
const STEP_TITLES = [
	"1. Seats",
	"2. Ruleset",
	"3. Map",
	"4. Deck",
	"5. Regions",
	"6. Confirm"
]

var _panel = null
var _title_label = null
var _step_indicator_bar = null
var _step_indicator_items = []
var _step_container = null
var _seats_step = null
var _ruleset_step = null
var _map_step = null
var _deck_step = null
var _regions_step = null
var _confirm_step = null
var _back_button = null
var _next_button = null
var _current_step = STEP_SEATS
var _pending_match_config = {}
var _step_active_style = null
var _step_complete_style = null
var _step_pending_style = null

func _ready():
	VW.Database.ensure_loaded()
	_init_step_styles()
	_build_gui()

func _init_step_styles():
	_step_active_style = StyleBoxFlat.new()
	_step_active_style.bg_color = Color(0.86, 0.66, 0.18, 1.0)
	_step_active_style.border_color = Color(1.0, 0.90, 0.48, 1.0)
	_step_active_style.set_border_width_all(2)
	_step_active_style.set_corner_radius_all(5)
	_step_active_style.content_margin_left = 10
	_step_active_style.content_margin_right = 10
	_step_active_style.content_margin_top = 5
	_step_active_style.content_margin_bottom = 5

	_step_complete_style = StyleBoxFlat.new()
	_step_complete_style.bg_color = Color(0.14, 0.22, 0.18, 0.92)
	_step_complete_style.border_color = Color(0.45, 0.80, 0.52, 0.85)
	_step_complete_style.set_border_width_all(1)
	_step_complete_style.set_corner_radius_all(5)
	_step_complete_style.content_margin_left = 10
	_step_complete_style.content_margin_right = 10
	_step_complete_style.content_margin_top = 5
	_step_complete_style.content_margin_bottom = 5

	_step_pending_style = StyleBoxFlat.new()
	_step_pending_style.bg_color = Color(0.11, 0.14, 0.20, 0.85)
	_step_pending_style.border_color = Color(0.28, 0.34, 0.44, 0.70)
	_step_pending_style.set_border_width_all(1)
	_step_pending_style.set_corner_radius_all(5)
	_step_pending_style.content_margin_left = 10
	_step_pending_style.content_margin_right = 10
	_step_pending_style.content_margin_top = 5
	_step_pending_style.content_margin_bottom = 5

func _build_gui():
	VW.Chrome.add_backdrop(self)

	_panel = VW.Chrome.panel_container(Vector2(0, 0))
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	_panel.add_child(layout)

	_title_label = Label.new()
	_title_label.text = "New Game"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 26)
	layout.add_child(_title_label)

	_step_indicator_bar = HBoxContainer.new()
	_step_indicator_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_step_indicator_bar.add_theme_constant_override("separation", 8)
	layout.add_child(_step_indicator_bar)

	_step_indicator_items.clear()
	for step_index in range(STEP_TITLES.size()):
		var step_pill = PanelContainer.new()
		step_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pill_label = Label.new()
		pill_label.text = STEP_TITLES[step_index]
		pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill_label.add_theme_font_size_override("font_size", 14)
		step_pill.add_child(pill_label)
		_step_indicator_bar.add_child(step_pill)
		_step_indicator_items.append({ panel = step_pill, label = pill_label })

	_step_container = Control.new()
	_step_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_step_container)

	_seats_step = SetupSeatsStep.new()
	_seats_step.set_anchors_preset(Control.PRESET_FULL_RECT)
	_step_container.add_child(_seats_step)

	_ruleset_step = SetupRulesetStep.new()
	_ruleset_step.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ruleset_step.visible = false
	_ruleset_step.ruleset_activated.connect(func(_ruleset_id):
		if _current_step == STEP_RULESET:
			_on_next_pressed()
	)
	_step_container.add_child(_ruleset_step)

	_map_step = SetupMapStep.new()
	_map_step.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_step.visible = false
	_map_step.map_activated.connect(func(_map_id):
		if _current_step == STEP_MAP:
			_on_next_pressed()
	)
	_step_container.add_child(_map_step)

	_deck_step = SetupDeckStep.new()
	_deck_step.set_anchors_preset(Control.PRESET_FULL_RECT)
	_deck_step.visible = false
	_deck_step.deck_activated.connect(func(_deck_id):
		if _current_step == STEP_DECK:
			_on_next_pressed()
	)
	_step_container.add_child(_deck_step)

	_regions_step = SetupRegionsStep.new()
	_regions_step.set_anchors_preset(Control.PRESET_FULL_RECT)
	_regions_step.visible = false
	_regions_step.validity_changed.connect(func(_is_valid):
		if _current_step == STEP_REGIONS:
			_refresh_navigation_buttons()
	)
	_step_container.add_child(_regions_step)

	_confirm_step = SetupConfirmStep.new()
	_confirm_step.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_step.visible = false
	_step_container.add_child(_confirm_step)

	var buttons_row = HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", 18)
	layout.add_child(buttons_row)

	_back_button = VW.Chrome.styled_button("Cancel")
	_back_button.pressed.connect(_on_back_pressed)
	buttons_row.add_child(_back_button)

	_next_button = VW.Chrome.styled_button("Next: Choose Ruleset")
	_next_button.pressed.connect(_on_next_pressed)
	buttons_row.add_child(_next_button)

	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)
	go_to_step(STEP_SEATS)

func _update_responsive_layout():
	if _panel == null or not is_instance_valid(_panel):
		return
	var is_portrait = VW.is_portrait()
	for step_item in _step_indicator_items:
		if is_instance_valid(step_item.label):
			step_item.label.add_theme_font_size_override("font_size", 11 if is_portrait else 14)
	if _seats_step != null and is_instance_valid(_seats_step):
		_seats_step.update_responsive_layout()
	if _ruleset_step != null and is_instance_valid(_ruleset_step):
		_ruleset_step.update_responsive_layout()
	if _map_step != null and is_instance_valid(_map_step):
		_map_step.update_responsive_layout()
	if _deck_step != null and is_instance_valid(_deck_step):
		_deck_step.update_responsive_layout()
	if _regions_step != null and is_instance_valid(_regions_step):
		_regions_step.update_responsive_layout()
	if _confirm_step != null and is_instance_valid(_confirm_step):
		_confirm_step.update_responsive_layout()

func go_to_step(step_index):
	_current_step = clampi(int(step_index), STEP_SEATS, STEP_CONFIRM)
	_seats_step.visible = (_current_step == STEP_SEATS)
	_ruleset_step.visible = (_current_step == STEP_RULESET)
	_map_step.visible = (_current_step == STEP_MAP)
	_deck_step.visible = (_current_step == STEP_DECK)
	_regions_step.visible = (_current_step == STEP_REGIONS)
	_confirm_step.visible = (_current_step == STEP_CONFIRM)

	if _current_step == STEP_MAP:
		_map_step.configure_for_ruleset(_ruleset_step.get_selected_ruleset())
	elif _current_step == STEP_REGIONS:
		var selected_map_id = _map_step.get_selected_map_id()
		var map_definition = VW.Database.get_map(selected_map_id)
		_regions_step.configure(map_definition, _seats_step.get_seat_count(), true, _ruleset_step.get_selected_ruleset())
	elif _current_step == STEP_CONFIRM:
		_pending_match_config = build_pending_match_config()
		var confirm_map_definition = VW.Database.get_map(str(_pending_match_config.get("map_id", "")))
		_confirm_step.populate(_pending_match_config, confirm_map_definition, _deck_step.get_selected_deck_label())

	_refresh_step_indicators()
	_refresh_navigation_buttons()
	_focus_active_step()

func _refresh_step_indicators():
	for step_index in range(_step_indicator_items.size()):
		var step_item = _step_indicator_items[step_index]
		if step_index == _current_step:
			step_item.panel.add_theme_stylebox_override("panel", _step_active_style)
			step_item.label.add_theme_color_override("font_color", Color(0.08, 0.09, 0.12, 1.0))
		elif step_index < _current_step:
			step_item.panel.add_theme_stylebox_override("panel", _step_complete_style)
			step_item.label.add_theme_color_override("font_color", Color(0.86, 0.96, 0.88, 1.0))
		else:
			step_item.panel.add_theme_stylebox_override("panel", _step_pending_style)
			step_item.label.add_theme_color_override("font_color", Color(0.62, 0.67, 0.76, 0.90))

func _refresh_navigation_buttons():
	if _back_button == null or _next_button == null:
		return
	if _current_step == STEP_SEATS:
		_back_button.text = "Cancel"
		_next_button.text = "Next: Choose Ruleset"
		_next_button.disabled = false
	elif _current_step == STEP_RULESET:
		_back_button.text = "Back"
		_next_button.text = "Next: Choose Map"
		_next_button.disabled = false
	elif _current_step == STEP_MAP:
		_back_button.text = "Back"
		_next_button.text = "Next: Choose Deck"
		_next_button.disabled = (_map_step.get_selected_map_id() == "")
	elif _current_step == STEP_DECK:
		_back_button.text = "Back"
		_next_button.text = "Next: Pick Regions"
		_next_button.disabled = (_deck_step.get_selected_deck_id() == "")
	elif _current_step == STEP_REGIONS:
		_back_button.text = "Back"
		_next_button.text = "Next: Confirm"
		_next_button.disabled = not _regions_step.is_selection_valid()
	else:
		_back_button.text = "Back"
		_next_button.text = "Start Match"
		_next_button.disabled = false

func _focus_active_step():
	if _current_step == STEP_SEATS:
		_seats_step.focus_default_control()
	elif _current_step == STEP_RULESET:
		_ruleset_step.focus_default_control()
	elif _current_step == STEP_MAP:
		_map_step.focus_default_control()
	elif _current_step == STEP_DECK:
		_deck_step.focus_default_control()
	elif _current_step == STEP_REGIONS:
		_regions_step.focus_default_control()
	else:
		if _next_button != null and is_instance_valid(_next_button):
			_next_button.call_deferred("grab_focus")

func _on_back_pressed():
	if _current_step == STEP_SEATS:
		VW.Scenes.goto(VW.Scenes.MAIN_MENU)
		return
	go_to_step(_current_step - 1)

func _on_next_pressed():
	if _current_step == STEP_SEATS:
		_seats_step.remember_human_names()
		_seats_step.sync_seat_rows()
		go_to_step(STEP_RULESET)
		return
	if _current_step == STEP_RULESET:
		go_to_step(STEP_MAP)
		return
	if _current_step == STEP_MAP:
		if _map_step.get_selected_map_id() == "":
			return
		go_to_step(STEP_DECK)
		return
	if _current_step == STEP_DECK:
		if _deck_step.get_selected_deck_id() == "":
			return
		go_to_step(STEP_REGIONS)
		return
	if _current_step == STEP_REGIONS:
		if not _regions_step.is_selection_valid():
			return
		go_to_step(STEP_CONFIRM)
		return
	_start_match()

func build_pending_match_config():
	var pending_config = {
		map_id = _map_step.get_selected_map_id(),
		ruleset = _ruleset_step.get_selected_ruleset(),
		deck_id = _deck_step.get_selected_deck_id(),
		seats = _seats_step.build_seat_configs(),
		active_regions = _regions_step.get_chosen_regions()
	}
	if _regions_step.preblock_mode:
		pending_config["blocked_spaces"] = _regions_step.get_blocked_spaces()
	return pending_config

func _start_match():
	_seats_step.save_settings()
	_ruleset_step.save_settings()
	_map_step.save_settings()
	_deck_step.save_settings()
	_pending_match_config = build_pending_match_config()
	_launch_match_with_config(_pending_match_config)

func _launch_match_with_config(match_config):
	VW.Network.seat_registry.configure_seats(match_config.seats)
	VW.GameLibrary.create_new_game(match_config)
	VW.Scenes.goto(VW.Scenes.HOST_BOARD)

func try_gamepad_scroll_fallback(_focus_owner, direction):
	if direction.y == 0.0:
		return false
	if _current_step == STEP_RULESET and _ruleset_step != null and is_instance_valid(_ruleset_step):
		return _ruleset_step.scroll_by_direction(direction)
	if _current_step == STEP_MAP and _map_step != null and is_instance_valid(_map_step):
		return _map_step.scroll_detail_by_direction(direction)
	if _current_step == STEP_CONFIRM and _confirm_step != null and is_instance_valid(_confirm_step):
		return _confirm_step.scroll_by_direction(direction)
	return false

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_on_back_pressed()
