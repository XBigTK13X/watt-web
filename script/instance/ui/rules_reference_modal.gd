extends ColorRect

const GameEngine = preload("res://script/instance/rules/game_engine.gd")
const RechargedRules = preload("res://script/instance/rules/recharged_rules.gd")
const KoreaRules = preload("res://script/instance/rules/korea_rules.gd")
const IndiaRules = preload("res://script/instance/rules/india_rules.gd")
const AustraliaRules = preload("res://script/instance/rules/australia_rules.gd")
const ResourceLabels = preload("res://script/instance/rules/resource_labels.gd")
const ManhattanRules = preload("res://script/instance/rules/manhattan_rules.gd")
const ActionLogModal = preload("res://script/instance/ui/action_log_modal.gd")

const PHASE_TITLES = {
	1: "Phase 1: Turn Order",
	2: "Phase 2: Auction",
	3: "Phase 3: Resource Market",
	4: "Phase 4: Building",
	5: "Phase 5: Bureaucracy"
}

var _game_state = {}
var _viewer_seat = -1
var _active_filter = "all"
var _log_container = null
var _rules_label = null
var _filter_buttons = {}
var _embedded = false
var _previous_focus = null
var _close_button = null
var _menu_button = null
var _scroll_container = null
var _main_menu_callback = Callable()
var _include_action_log = true

static func open_modal(parent_node, game_state, viewer_seat = -1):
	var modal = new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.color = Color(0.02, 0.03, 0.05, 0.80)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var viewport = parent_node.get_viewport()
	modal._previous_focus = viewport.gui_get_focus_owner() if viewport != null else null
	parent_node.add_child(modal)
	modal._viewer_seat = int(viewer_seat)
	modal._build(game_state)
	VW.Chrome.push_focus_scope(modal, modal._previous_focus)
	modal.focus_default_control()
	return modal

static func create_embedded_panel(game_state, viewer_seat = -1, main_menu_callback = Callable(), include_action_log = true):
	var view = new()
	view.name = "System"
	view.color = Color(0.0, 0.0, 0.0, 0.0)
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view._embedded = true
	view._viewer_seat = int(viewer_seat)
	view._main_menu_callback = main_menu_callback
	view._include_action_log = bool(include_action_log)
	view._build(game_state)
	return view

func set_state(game_state, viewer_seat = -1):
	_game_state = game_state if game_state is Dictionary else {}
	_viewer_seat = int(viewer_seat)
	_refresh_rules_summary()
	_render_log_entries()

func _build(game_state):
	_game_state = game_state if game_state is Dictionary else {}
	var panel = null
	if _embedded:
		panel = VW.Chrome.panel_container(Vector2(0, 0))
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(panel)
	else:
		var center = CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		panel = VW.Chrome.panel_container(VW.Chrome.clamped_panel_size(Vector2(820, 580)))
		center.add_child(panel)
		VW.Chrome.connect_layout_listener(panel, func():
			if is_instance_valid(panel):
				panel.custom_minimum_size = VW.Chrome.clamped_panel_size(Vector2(820, 580))
		)

	var layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)

	var title_text = "Rules Reference & Turn Log" if _include_action_log else "Rules Reference"
	if _embedded and _main_menu_callback.is_valid():
		var system_top_row = HBoxContainer.new()
		system_top_row.add_theme_constant_override("separation", 8)
		layout.add_child(system_top_row)

		var title_label = Label.new()
		title_label.text = title_text
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.add_theme_font_size_override("font_size", 22)
		system_top_row.add_child(title_label)

		_menu_button = VW.Chrome.styled_button("Main Menu (Pause)", 14)
		_menu_button.custom_minimum_size = Vector2(160, 36)
		_menu_button.pressed.connect(_main_menu_callback)
		system_top_row.add_child(_menu_button)
	else:
		var title_label = Label.new()
		title_label.text = title_text
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_label.add_theme_font_size_override("font_size", 22)
		layout.add_child(title_label)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(_scroll_container, false, true)
	layout.add_child(_scroll_container)

	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	_scroll_container.add_child(content)

	_rules_label = Label.new()
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_rules_label)
	_refresh_rules_summary()

	if _include_action_log:
		var header_row = HBoxContainer.new()
		header_row.add_theme_constant_override("separation", 8)
		content.add_child(header_row)

		var log_header = Label.new()
		log_header.text = "Turn & Action Log"
		log_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		log_header.add_theme_font_size_override("font_size", 17)
		header_row.add_child(log_header)

		var filter_defs = [
			{ id = "all", label = "All" },
			{ id = "automa", label = "Automa" },
			{ id = "mine", label = "My Actions" }
		]
		for filter_def in filter_defs:
			var filter_id = str(filter_def.id)
			var button = VW.Chrome.styled_button(str(filter_def.label), 13)
			button.custom_minimum_size = Vector2(92, 34)
			button.pressed.connect(func():
				_active_filter = filter_id
				_update_filter_styles()
				_render_log_entries()
			)
			header_row.add_child(button)
			_filter_buttons[filter_id] = button

		_log_container = VBoxContainer.new()
		_log_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_log_container.add_theme_constant_override("separation", 6)
		content.add_child(_log_container)

		_update_filter_styles()
		_render_log_entries()

	if not _embedded:
		_close_button = VW.Chrome.styled_button("Close", 15)
		_close_button.pressed.connect(close_modal)
		layout.add_child(_close_button)

func focus_default_control():
	if not _embedded and _close_button != null and is_instance_valid(_close_button):
		_close_button.call_deferred("grab_focus")
		return true
	if _embedded and _menu_button != null and is_instance_valid(_menu_button):
		_menu_button.call_deferred("grab_focus")
		return true
	var active_btn = _filter_buttons.get(_active_filter, null)
	if active_btn != null and is_instance_valid(active_btn):
		active_btn.call_deferred("grab_focus")
		return true
	return false

func try_gamepad_scroll_before_nav(_focus_owner, direction):
	if direction.y >= 0.0:
		return false
	if _scroll_container == null or not is_instance_valid(_scroll_container) or _scroll_container.scroll_vertical <= 0:
		return false
	return VW.Chrome.scroll_container_by(_scroll_container, direction)

func try_gamepad_scroll_fallback(_focus_owner, direction):
	if direction.y == 0.0:
		return false
	return VW.Chrome.scroll_container_by(_scroll_container, direction)

func close_modal():
	VW.Chrome.pop_focus_scope(self)
	if _previous_focus != null and is_instance_valid(_previous_focus) and _previous_focus is Control and _previous_focus.is_visible_in_tree():
		_previous_focus.call_deferred("grab_focus")
	queue_free()

func _input(event):
	if _embedded or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		close_modal()

func _refresh_rules_summary():
	if _rules_label == null or not is_instance_valid(_rules_label):
		return
	var map_id = str(_game_state.get("map_id", "germany"))
	var map_def = VW.Database.get_map(map_id)
	var ruleset_id = str(_game_state.get("ruleset", "original")).strip_edges().to_lower()
	if ruleset_id != "original" and ruleset_id != "recharged":
		ruleset_id = "original"
	var ruleset_label = "Recharged" if ruleset_id == "recharged" else "Original"
	var seat_count = _game_state.get("players", []).size()
	var step = int(_game_state.get("step", 1))
	var info = GameEngine._player_count_info(map_def, seat_count, ruleset_id)
	var map_rule_overrides = map_def.rule_overrides if map_def != null else {}
	var dual_market_active = KoreaRules.is_dual_market_state(_game_state) or KoreaRules.dual_market_enabled_overrides(map_rule_overrides)
	var refill = info.get("refill", [[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]])
	var step_rates = []
	if dual_market_active:
		step_rates = KoreaRules.refill_rates_for_step(info, KoreaRules.MARKET_NORTH, step)
	elif typeof(refill) == TYPE_ARRAY and not refill.is_empty():
		step_rates = refill[clamp(step - 1, 0, refill.size() - 1)]
	if step_rates.is_empty():
		step_rates = [0, 0, 0, 0]
	var map_rules_summary = map_def.get_rules_summary_for_ruleset(ruleset_id) if map_def != null else ""
	if map_rules_summary.strip_edges() == "":
		map_rules_summary = "Standard base game rules."
	var resource_labels = ResourceLabels.resolve(map_def, _game_state)
	var refill_labels = [
		ResourceLabels.display_name("coal", resource_labels),
		ResourceLabels.display_name("oil", resource_labels),
		ResourceLabels.display_name("garbage", resource_labels),
		ResourceLabels.display_name("uranium", resource_labels)
	]
	var step_two_threshold_text = str(int(info.get("step_two_cities", 7))) + " cities"
	if map_def != null and typeof(map_def.rule_overrides) == TYPE_DICTIONARY and bool(map_def.rule_overrides.get("step_two_on_first_step_three_draw", false)):
		step_two_threshold_text = "1st Step 3 card draw (connected cities disabled)"
	if map_def != null and typeof(map_def.rule_overrides) == TYPE_DICTIONARY and bool(map_def.rule_overrides.get("permanent_step_one", false)):
		step_two_threshold_text = "disabled (permanent Step 1)"
	elif map_def != null and typeof(map_def.rule_overrides) == TYPE_DICTIONARY and bool(map_def.rule_overrides.get("step_two_when_all_cities_occupied", false)):
		step_two_threshold_text += " (or all active-region cities occupied)"
	var end_game_threshold = GameEngine.end_game_city_threshold(_game_state, map_def)
	var refill_summary_text = ""
	if dual_market_active:
		var north_step_rates = KoreaRules.refill_rates_for_step(info, KoreaRules.MARKET_NORTH, step)
		var south_step_rates = KoreaRules.refill_rates_for_step(info, KoreaRules.MARKET_SOUTH, step)
		refill_summary_text = (
			"\nCurrent Step " + str(step) + " Refill (" + " / ".join(refill_labels) + "):" +
			"\n  North: " + str(int(north_step_rates[0])) + " / " + str(int(north_step_rates[1])) + " / " + str(int(north_step_rates[2])) + " / " + str(int(north_step_rates[3])) +
			"\n  South: " + str(int(south_step_rates[0])) + " / " + str(int(south_step_rates[1])) + " / " + str(int(south_step_rates[2])) + " / " + str(int(south_step_rates[3]))
		)
	else:
		refill_summary_text = (
			"\nCurrent Step " + str(step) + " Refill (" + " / ".join(refill_labels) + "): " +
			str(int(step_rates[0])) + " / " + str(int(step_rates[1])) + " / " + str(int(step_rates[2])) + " / " + str(int(step_rates[3]))
		)
	var rules_text = (
		"Ruleset: " + ruleset_label +
		" | Map: " + (map_def.display_name if map_def != null else map_id) +
		" | Seats: " + str(seat_count) +
		" | Active Regions: " + str(int(info.get("regions", 3))) +
		"\nMap Rules: " + map_rules_summary +
		"\nStep 2 Threshold: " + step_two_threshold_text +
		" | End-Game Threshold: " + str(end_game_threshold) + " cities" +
		refill_summary_text
	)
	var rule_overrides = map_def.rule_overrides if map_def != null else {}
	var map_rule_extra_lines = []
	if map_def != null and str(map_def.id) == "south_africa":
		map_rule_extra_lines.append("Plant Removal: Plant #07 is removed from the game before market and deck setup.")
		map_rule_extra_lines.append("Starting market: Coal 1..8, Oil 4..8, Garbage 5..8, and Uranium 12..16 (21 Garbage and 11 Uranium tokens in play).")
		map_rule_extra_lines.append("Coal Storage Space (8 Elektro): starts empty, receives burned Coal in Phase 5, supplies Phase 5 Coal resupply, and sells Coal for 8 Elektro when Coal market spaces 1..8 are depleted; currently " + str(RechargedRules.coal_storage_count(_game_state)) + " coal stored.")
		map_rule_extra_lines.append("4 twin metropolises: Cape Town, Durban, Johannesburg, and Pretoria each have two city spaces joined by a 0 Elektro connection.")
		map_rule_extra_lines.append("6 international flags: Zimbabwe, Mozambique, Botswana, Namibia, Eswatini, and Lesotho each cost a flat 30 Elektro including the single house (0 building cost + 30 Elektro connection), accept only one player, are available from Step 1, cannot be a first city, and update connected cities immediately.")
	if map_def != null and str(map_def.id) == "baden_wurttemberg":
		map_rule_extra_lines.append("Swapped Phase 1/2: Phase 1 is Auction Power Plants and Phase 2 is Determine Player Order; Round 1 starts from the random order and rearranges player order after the first auction before Phases 3-4")
		if ruleset_id != "recharged":
			map_rule_extra_lines.append("No-Purchase Removal: if no power plant is sold in an auction round, remove the 2 lowest-numbered market plants and draw 2 replacements")
			map_rule_extra_lines.append("City-Count Plant Obsolescence: disabled (connecting cities never removes low-numbered plants)")
		map_rule_extra_lines.append("5 Transregional Cities: Strasbourg, Basel, Ludwigshafen, Nürnberg, and Augsburg are locked in Step 1, cost 15 Elektro in Step 2, accept a second house for 20 Elektro in Step 3, and reject a third house")
		map_rule_extra_lines.append("Custom Step 2 Thresholds: 9 cities (2 players), 6 cities (3-5 players), and 5 cities (6 players); Phase 5 uses the Baden-Württemberg Resource Supply Table")
	if map_def != null and str(map_def.id) == "north_america":
		map_rule_extra_lines.append("7 regions across 49 cities (3/3/4/5/5 active for 2-6 players)")
		map_rule_extra_lines.append("9-space resource track: spaces 1..9 for Coal, Oil, Garbage, and Uranium (Coal 4/4/4/2/2/2/2/2/2, Oil 2/2/2/2/2/2/2/2/4, Garbage 3/3/3/3/3/3/3/3/0, Uranium 1/1/1/1/1/1/2/2/2; 24/24/24/12 supply pools)")
		map_rule_extra_lines.append("Starting market: Coal 2..9, Oil 4..9, Garbage 3..8, Uranium 9")
		map_rule_extra_lines.append("New York and Mexico City are 0 Elektro twin metropolises: each has two city spaces joined by a 0 Elektro internal connection, with at most 1 house in each of the two spaces")
	if map_def != null and str(map_def.id) == "europe":
		map_rule_extra_lines.append("7 regions across 49 cities (3/3/4/5/5 active for 2-6 players)")
		map_rule_extra_lines.append("9-space resource track: spaces 1..9 for Coal, Oil, Garbage, and Uranium (Coal 4/4/4/2/2/2/2/2/2, Oil 2/2/2/2/2/2/2/2/4, Garbage 3/3/3/3/3/3/3/3/0, Uranium 1/1/1/1/1/1/2/2/2; 24/24/24/12 supply pools)")
		map_rule_extra_lines.append("Starting market: Coal 2..9, Oil 3..9, Garbage 3..8, Uranium 8..9")
		map_rule_extra_lines.append("Opening market: 4 Current and 5 Future plants (9 total) in Step 1; at the start of Step 2 the lowest Current Market plant is removed without replacement, reducing the market to 4 Current and 4 Future plants (8 total)")
		if ruleset_id == "recharged":
			map_rule_extra_lines.append("No Plug Card on Draw Stack: draw 9 plug-back plants into the opening market and start the shuffled draw stack directly without a plug-back card on top, with the Step 3 card underneath")
	if map_def != null and str(map_def.id) == "middle_east":
		map_rule_extra_lines.append("6 regions across 42 cities (3/3/4/5/5 active for 2-6 players)")
		map_rule_extra_lines.append("Natural Gas replaces Coal; starting market Natural Gas 2..8, Oil 2..8, Garbage 8, Uranium 12..16; pools 24 Natural Gas, 24 Oil, 21 Garbage, and 11 Uranium tokens")
		map_rule_extra_lines.append("Garbage and Uranium minimum price 2 Elektro (Space 1 capacity 0); Oil Space 1 has unlimited capacity")
		map_rule_extra_lines.append("Phase 5 Oil shortage relocation: if supply cannot fill the full Oil refill amount, relocate Oil tokens one by one from the most expensive occupied spaces (8..2) directly onto Space 1 (1 Elektro), stopping if all Oil tokens are already on Space 1")
		map_rule_extra_lines.append("Step 1 Garbage & Nuclear filter: during setup and Step 1, Garbage and Nuclear plants stay in the Future Market and are immediately removed from the Current Market with a replacement draw; plug-back plants #06, #11, and #14 are removed from the game and larger plants go face down beneath the draw stack")
		map_rule_extra_lines.append("Step 2 trigger: connected cities do NOT trigger Step 2; the 1st Step 3 card draw queues Step 2 for the start of the next phase, reshuffles the remaining draw stack with the Step 3 card underneath, and removes the 2 lowest Current Market plants one after another with a replacement draw between them")
		map_rule_extra_lines.append("Step 3 trigger: the 2nd Step 3 card draw triggers Step 3 at the start of the next phase")
		map_rule_extra_lines.append("Step 2 Phase 5: tuck the 2 largest Future Market plants beneath the draw stack one after another with a replacement draw between them")
		var oil_space_one_count = 0
		var live_market = _game_state.get("resource_market", {})
		if typeof(live_market) == TYPE_DICTIONARY:
			for oil_bin in live_market.get("oil", []):
				if typeof(oil_bin) == TYPE_DICTIONARY and int(oil_bin.get("price", 0)) == 1:
					oil_space_one_count = int(oil_bin.get("amount", 0))
		map_rule_extra_lines.append("Step 3 Card Draws: " + str(int(_game_state.get("step_three_card_draws", 0))) + " / 2 (1st draw triggers Step 2; 2nd draw triggers Step 3)")
		map_rule_extra_lines.append("Oil Space 1: " + str(oil_space_one_count) + " Oil token(s) (unlimited)")
	var protected_fuel_types = rule_overrides.get("protect_fuel_types_from_removal", [])
	if typeof(protected_fuel_types) == TYPE_ARRAY and not protected_fuel_types.is_empty():
		var protected_fuel_names = []
		for raw_protected_fuel in protected_fuel_types:
			protected_fuel_names.append(ResourceLabels.display_name(str(raw_protected_fuel), resource_labels))
		map_rule_extra_lines.append("Plant Removal Protection: all " + ", ".join(protected_fuel_names) + " plants are protected from random removal during setup")
	var initial_market_override = rule_overrides.get("initial_market_plants", [])
	var top_cards_override = rule_overrides.get("top_cards", [])
	var show_top_cards = typeof(top_cards_override) == TYPE_ARRAY and not top_cards_override.is_empty()
	if ruleset_id == "recharged" and typeof(initial_market_override) == TYPE_ARRAY and not initial_market_override.is_empty():
		show_top_cards = false
	if show_top_cards:
		var top_card_labels = []
		for raw_top_card in top_cards_override:
			top_card_labels.append("#" + str(int(raw_top_card)).pad_zeros(2))
		map_rule_extra_lines.append("Top of Draw Deck: Plants " + ", ".join(top_card_labels) + " are stacked on top of the draw deck in order (" + top_card_labels[0] + " on top)")
	if bool(rule_overrides.get("skip_ecological_on_highest_tuck", false)):
		map_rule_extra_lines.append("Ecological Tuck Protection: during Phase 5 Steps 1-2 the highest non-ecological market plant is tucked beneath the draw deck instead of an Ecological plant; if every market plant is Ecological, no plant is tucked")
	if dual_market_active:
		map_rule_extra_lines.append(
			"Divided Resource Markets: North has Coal 1..8, Oil 3..8, Garbage 7..8, and no Uranium; South has Coal 1..8, Oil 3..8, Garbage 7..8, and Uranium 14..16. "
			+ "Each player may buy from only one market per round (the first purchase locks the market even if the other market has the resource), and Phase 5 restocks North first and then South from the shared supply pool"
		)
	var nuclear_allowed_regions = rule_overrides.get("nuclear_allowed_regions", [])
	if typeof(nuclear_allowed_regions) == TYPE_ARRAY and not nuclear_allowed_regions.is_empty():
		var nuclear_ban_reason = str(rule_overrides.get("nuclear_ban_reason", "")).strip_edges()
		if nuclear_ban_reason == "":
			nuclear_ban_reason = "Nuclear plants require at least 1 city in an allowed region"
		map_rule_extra_lines.append("Regional Nuclear Ban: " + nuclear_ban_reason)
	var city_resource_discounts = rule_overrides.get("city_resource_discounts", {})
	if typeof(city_resource_discounts) == TYPE_DICTIONARY and not city_resource_discounts.is_empty():
		var discount_lines = []
		for raw_city_key in city_resource_discounts.keys():
			var discount_entry = city_resource_discounts[raw_city_key]
			if typeof(discount_entry) != TYPE_DICTIONARY:
				continue
			var discount_label = str(discount_entry.get("label", "")).strip_edges()
			if discount_label == "":
				discount_label = str(raw_city_key).capitalize() + " discount"
			var discount_resource = str(discount_entry.get("resource", "")).strip_edges().to_lower()
			var discount_resource_label = ResourceLabels.display_name(discount_resource, resource_labels)
			var discount_amount = int(discount_entry.get("discount", 0))
			var minimum_price = int(discount_entry.get("min_price", 1))
			discount_lines.append(discount_label + " (-" + str(discount_amount) + " Elektro per " + discount_resource_label + " token, minimum " + str(minimum_price) + " Elektro)")
		if not discount_lines.is_empty():
			map_rule_extra_lines.append("City Resource Discount: " + "; ".join(discount_lines))
	var reserve_plants = rule_overrides.get("step_two_reserve_plants", [])
	if typeof(reserve_plants) == TYPE_ARRAY and not reserve_plants.is_empty():
		var reserve_labels = []
		for raw_reserve_plant in reserve_plants:
			reserve_labels.append("Plant #" + str(int(raw_reserve_plant)))
		map_rule_extra_lines.append("Step 2 Wind Power Reserve: " + ", ".join(reserve_labels) + " injected on top of the draw deck when Step 2 begins")
		var live_reserve_plants = _game_state.get("step_two_reserve_plants", [])
		if typeof(live_reserve_plants) == TYPE_ARRAY and not live_reserve_plants.is_empty():
			var live_reserve_labels = []
			for raw_live_reserve in live_reserve_plants:
				live_reserve_labels.append("Plant #" + str(int(raw_live_reserve)))
			map_rule_extra_lines.append("Wind Power Reserve Status: " + ", ".join(live_reserve_labels) + " remaining until Step 2")
		else:
			map_rule_extra_lines.append("Wind Power Reserve Status: injected into draw deck")
	var region_plant_substitutions = rule_overrides.get("region_plant_substitutions", {})
	if typeof(region_plant_substitutions) == TYPE_DICTIONARY and not region_plant_substitutions.is_empty():
		var substitution_parts = []
		for raw_region_id in region_plant_substitutions.keys():
			var regional_cards = region_plant_substitutions.get(raw_region_id, [])
			if typeof(regional_cards) != TYPE_ARRAY:
				continue
			var plant_labels = []
			for raw_card in regional_cards:
				if typeof(raw_card) != TYPE_DICTIONARY:
					continue
				var substitution_number = int(raw_card.get("number", 0))
				if substitution_number > 0:
					plant_labels.append("#" + str(substitution_number).pad_zeros(2))
			if not plant_labels.is_empty():
				var region_label = str(raw_region_id)
				if map_def != null and map_def.regions.has(raw_region_id):
					var region_info = map_def.regions[raw_region_id]
					if typeof(region_info) == TYPE_DICTIONARY:
						var configured_region_name = str(region_info.get("display_name", "")).strip_edges()
						if configured_region_name != "":
							region_label = configured_region_name
				substitution_parts.append(region_label + " (" + ", ".join(plant_labels) + ")")
		if not substitution_parts.is_empty():
			map_rule_extra_lines.append("Regional Plant Substitutions: " + "; ".join(substitution_parts))
	var active_plant_overrides = _game_state.get("plant_overrides", {})
	if typeof(active_plant_overrides) == TYPE_DICTIONARY and not active_plant_overrides.is_empty():
		var active_override_numbers = []
		for raw_override_key in active_plant_overrides.keys():
			active_override_numbers.append(int(raw_override_key))
		active_override_numbers.sort()
		var active_override_labels = []
		for override_number in active_override_numbers:
			active_override_labels.append("#" + str(override_number).pad_zeros(2))
		map_rule_extra_lines.append("Active Substituted Plants: " + ", ".join(active_override_labels))
	if bool(rule_overrides.get("step_two_when_all_cities_occupied", false)):
		map_rule_extra_lines.append("Full-Map Step 2 Trigger: Step 2 also triggers when every city in the active regions has at least 1 house")
	if bool(rule_overrides.get("two_player_end_game_all_cities", false)):
		map_rule_extra_lines.append("Dynamic 2-Player End-Game Threshold: 2-player games end when a player connects all cities in the active regions (18..22 cities)")
	var step_three_cards_underneath = max(0, int(rule_overrides.get("step_three_cards_underneath", 0)))
	if step_three_cards_underneath > 0:
		map_rule_extra_lines.append("Early Step 3: Step 3 card is placed " + str(step_three_cards_underneath) + " plants above the bottom of the draw deck (" + str(step_three_cards_underneath) + " plants underneath); when drawn, shuffle them with cycled high plants")
	if bool(rule_overrides.get("contiguous_per_island", false)):
		map_rule_extra_lines.append("Two-Island Region Contiguity: regions may be selected on both Great Britain and Ireland as long as all chosen regions on each island form one connected group")
	var second_network_crossing_cost = max(0, int(rule_overrides.get("second_network_crossing_cost", 0)))
	if second_network_crossing_cost > 0:
		map_rule_extra_lines.append("Dual-Island Networks (" + str(second_network_crossing_cost) + " Elektro sea crossing): once per game a player with no cities on the other island may pay " + str(second_network_crossing_cost) + " Elektro plus city slot cost to start a second network there; later cities trace normal paths on that island")
	if str(rule_overrides.get("connection_cost_mode", "")).strip_edges().to_lower() == "district_cost":
		map_rule_extra_lines.append("Flat District Costs: each district has a printed district cost; connecting pays the sum of entered intermediate district costs plus the destination district cost (excluding districts already in your network) plus the cheapest available slot cost. Dotted borders across the Weser and Lesum rivers add no cost. Small districts have only 2 slots (8 and 14 Elektro) and cannot accept a third house even in Step 3")
	var resource_pool_limits = rule_overrides.get("resource_pool_limits", {})
	if typeof(resource_pool_limits) == TYPE_DICTIONARY and not resource_pool_limits.is_empty():
		map_rule_extra_lines.append(
			"Reduced Resource Pool (" + ResourceLabels.display_name("coal", resource_labels) + " / " + ResourceLabels.display_name("oil", resource_labels) + " / " + ResourceLabels.display_name("garbage", resource_labels) + " / " + ResourceLabels.display_name("uranium", resource_labels) + "): " +
			str(int(resource_pool_limits.get("coal", 24))) + " / " + str(int(resource_pool_limits.get("oil", 24))) + " / " + str(int(resource_pool_limits.get("garbage", 24))) + " / " + str(int(resource_pool_limits.get("uranium", 12))) + " maximum tokens in play"
		)
	if bool(rule_overrides.get("allow_non_adjacent_regions", false)):
		var region_counts = []
		for seat_key in ["2", "3", "4", "5", "6"]:
			var seat_info = map_def.player_count_info.get(seat_key, {}) if map_def != null else {}
			region_counts.append(seat_key + "P: " + str(int(seat_info.get("regions", 0))))
		map_rule_extra_lines.append("Non-Adjacent Region Selection: any required number of regions may be chosen regardless of adjacency (" + ", ".join(region_counts) + ")")
	if bool(rule_overrides.get("nuclear_plants_are_uranium_mines", false)):
		map_rule_extra_lines.append("Uranium Mines (Nuclear Power Plants): Nuclear cards act as Uranium Mines that power 0 cities, store 0 fuel, do not count toward max_plants, count for turn-order tiebreakers, and are never bid on or bought by Robots")
		map_rule_extra_lines.append("Uranium Export Market: separate 12-space track starts with 1 token on every space; standard Uranium market stays empty and unbuyable in Phase 3")
		map_rule_extra_lines.append("Phase 5 Uranium Sales: in reverse turn order each mine owner may sell all output for sum(printed mine cities) x highest available export space, then places 1 token per owned mine on the highest available spaces; foreign demand removes tokens from cheapest spaces; the end-game final sale adds Elektro to tiebreaker money")
		var export_price = AustraliaRules.highest_available_export_space(_game_state)
		var export_tokens = AustraliaRules.export_market_token_count(_game_state)
		var export_price_text = (str(export_price) + " Elektro") if export_price > 0 else "0 Elektro (market full)"
		map_rule_extra_lines.append("Uranium Export Status: highest available export price " + export_price_text + " | Export tokens: " + str(export_tokens) + " / " + str(AustraliaRules.EXPORT_MARKET_SPACE_COUNT))
	if bool(rule_overrides.get("step_three_co2_tax", false)):
		map_rule_extra_lines.append("Step 3 CO2 Tax: Coal/Oil/Garbage tracks use 10 spaces (1..10); spaces 9-10 are locked in Steps 1-2; when Step 3 begins spaces 1-2 disable, spaces 9-10 unlock, and the 6 cheapest tokens of each resource shift from spaces 1-2 onto spaces 9-10")
	var global_connection_cap = AustraliaRules.global_connection_cost_cap_for_overrides(rule_overrides)
	if global_connection_cap > 0:
		map_rule_extra_lines.append("Global Connection Cap: any city in the active regions can be reached for city slot cost + min(printed path cost, " + str(global_connection_cap) + " Elektro); Robots use a virtual " + str(global_connection_cap) + "E connection with random active-region city selection when no printed path costs less than " + str(global_connection_cap) + "E")
	var step_max_prices = IndiaRules.step_max_prices(rule_overrides)
	if not step_max_prices.is_empty():
		map_rule_extra_lines.append("Step-Gated Resource Market Prices: Step 1 spaces 1.." + str(int(step_max_prices[0])) + ", Step 2 spaces 1.." + str(int(step_max_prices[min(1, step_max_prices.size() - 1)])) + ", Step 3 spaces 1.." + str(int(step_max_prices[step_max_prices.size() - 1])) + "; locked spaces cannot be purchased but are still refilled from the highest space downward")
	if bool(rule_overrides.get("round_robin_single_token_buy", false)):
		map_rule_extra_lines.append("Round-Robin Single-Token Phase 3: in reverse turn order each player buys at most 1 resource token per turn; after buying, the turn advances to the next seat, and a player who passes cannot buy again until next round")
	var garbage_extra_firing_cost = IndiaRules.garbage_extra_firing_cost_for_overrides(rule_overrides)
	if garbage_extra_firing_cost > 0:
		map_rule_extra_lines.append("Low-Efficiency Garbage Plants: pure Garbage plants require " + str(garbage_extra_firing_cost) + " extra Garbage token to fire (for example Plant #24 needs 3 Garbage) while storage capacity stays 2 x printed fuel cost")
	if bool(rule_overrides.get("grid_outage_enabled", false)):
		map_rule_extra_lines.append("Grid Overload / Power Outage: if more than 2 x players new cities are built in Phase 4 (above 4 for 2P, 6 for 3P, 8 for 4P, 10 for 5P, 12 for 6P), every player loses 3 Elektro per connected city from their Phase 5 payout; if the end game triggers in the same Phase 4, one cash-paying Bureaucracy with the outage penalty is resolved before final standings")
		var outage_active = bool(_game_state.get("grid_outage_active", false))
		var round_new_cities = int(_game_state.get("round_new_cities_built", 0))
		var outage_limit = seat_count * 2
		var outage_status_label = "ACTIVE (-3 Elektro per connected city in Phase 5)" if outage_active else "normal"
		map_rule_extra_lines.append("Grid Power Outage Status: " + outage_status_label + " | Phase 4 new cities built: " + str(round_new_cities) + " / " + str(outage_limit))
	elif bool(_game_state.get("grid_outage_active", false)):
		map_rule_extra_lines.append("Grid Power Outage Status: active this round (" + str(int(_game_state.get("round_new_cities_built", 0))) + " new cities built in Phase 4); all players lose 3 Elektro per connected city in Phase 5")
	if bool(rule_overrides.get("mandatory_max_powering", false)):
		map_rule_extra_lines.append("Mandatory Maximum Powering: each player must power at least min(connected cities, maximum powerable cities) using free fuel redistribution; under-powering submissions and passes are rejected")
	if bool(rule_overrides.get("disable_random_plant_removals", false)):
		map_rule_extra_lines.append("Fixed Plant Removals: all Nuclear plants are removed with zero additional random removals (11, 17, 23, 28, 34, 36, 38, 39, and 46 for all player counts, plus 31 and 50 for 2-4 players)")
	if bool(rule_overrides.get("restricted_starting_cities", false)):
		var starting_city_names = []
		if map_def != null:
			for city_id in map_def.cities.keys():
				var city_definition = map_def.cities[city_id]
				if typeof(city_definition) == TYPE_DICTIONARY and bool(city_definition.get("is_starting_city", false)):
					starting_city_names.append(str(city_definition.get("name", city_id)))
		starting_city_names.sort()
		var configured_networks = max(0, int(rule_overrides.get("max_separate_networks", 2)))
		map_rule_extra_lines.append("Dual Networks & Restricted Starting Cities (" + str(configured_networks) + " networks): every network must start in " + ", ".join(starting_city_names) + "; Round 1 allows 0-2 houses only in designated starting cities with no edge expansion; from Round 2 players may expand from built cities or start a 1st or 2nd network in an open starting city for 0 connection cost")
		map_rule_extra_lines.append("Custom City Slots: starting cities have 10/10/20 Elektro slots (Steps 1/1/3); early small cities have 2 slots at 10/15 Elektro (Steps 1/2); Step 2 small cities have 2 slots at 15/20 Elektro (Steps 2/3, locked in Step 1)")
		map_rule_extra_lines.append("Default Starting Cities variant: disabled on this map")
	if bool(rule_overrides.get("permanent_step_one", false)):
		map_rule_extra_lines.append("Permanent Step 1: the entire game runs in Step 1; Step 2 and Step 3 never begin")
	if bool(rule_overrides.get("manhattan_preblock_spaces", false)):
		var blocked_cities = _game_state.get("blocked_cities", {})
		var blocked_count = blocked_cities.size() if typeof(blocked_cities) == TYPE_DICTIONARY else 0
		map_rule_extra_lines.append("Pre-Game Space Blocking: 2-4 players block spaces with 14 neutral houses per unchosen color (28 for 2-3 players, 14 for 4 players) using quota 3x10E, 3x15E, 2x20E, 2x25E, 2x30E, 2x35E; 5-6 players use all spaces; blocked spaces cannot be built on but may be transited; currently blocked spaces: " + str(blocked_count))
	if bool(rule_overrides.get("discounted_plant_grants_bonus_buy", false)):
		map_rule_extra_lines.append("Discounted Plant Bonus Buy: buying the discounted power plant allows that player to buy 1 additional plant during the same Phase 2; a non-discounted purchase still allows only 1 plant")
	if str(rule_overrides.get("connection_cost_mode", "")).strip_edges().to_lower() == "manhattan_transit":
		map_rule_extra_lines.append("Transit Pathfinding (5 Elektro per transited space): the first house may be built on any empty unblocked space at printed cost; directly adjacent expansion pays 0 connection cost; non-adjacent expansion pays 5 Elektro for each intermediate transited space (blocked, occupied, or empty) plus the destination printed building cost")
	if str(rule_overrides.get("deck_mode", "")).strip_edges().to_lower() == "manhattan_recharged":
		map_rule_extra_lines.append("Manhattan Power Plant Deck: the Step 3 card is removed, Plants #20, #22, and #37 are removed for 2-3 players, 4 of 13 plug-back plants are removed, the remaining 9 plug cards are stacked atop the socket stack, and the top 8 plants are dealt ascending into a 4 Actual / 4 Future market")
	if str(rule_overrides.get("deck_lifecycle_mode", "")).strip_edges().to_lower() == "manhattan_three_stage":
		map_rule_extra_lines.append("Manhattan Three-Stage Deck: Stage 1 Phase 5 discards the 2 largest Future plants; after the 1st depletion the discard pile is reshuffled and Phase 5 tucks the 1 largest Future plant under the stack; after the 2nd depletion the entire market is buyable from the next round and Phase 5 removes the smallest plant out of play")
		var deck_stage_label = ManhattanRules.deck_stage_label(_game_state)
		var deck_depletions = int(_game_state.get("deck_depletion_count", 0))
		var discard_pile_count = ManhattanRules.deck_discard_count(_game_state)
		var all_buyable = bool(_game_state.get("all_market_buyable", false))
		map_rule_extra_lines.append("Manhattan Deck Stage: " + deck_stage_label + " (depletion count " + str(deck_depletions) + ") | Discard pile: " + str(discard_pile_count) + " plant(s) | Entire market buyable: " + ("yes" if all_buyable else ("next round" if bool(_game_state.get("all_market_buyable_next_round", false)) else "no")))
	var configured_actual_market_size = max(1, int(rule_overrides.get("actual_market_size", 4)))
	var configured_futures_market_size = max(1, int(rule_overrides.get("futures_market_size", 4)))
	var configured_step_three_market_size = max(1, int(rule_overrides.get("step_three_market_size", 6)))
	var configured_step_two_lowest_removal = bool(rule_overrides.get("step_two_remove_lowest_without_replacement", false))
	if (configured_actual_market_size != 4 or configured_futures_market_size != 4 or configured_step_three_market_size != 6) and not configured_step_two_lowest_removal:
		map_rule_extra_lines.append(
			"Restricted Plant Market: " + str(configured_actual_market_size) + " Actual and " + str(configured_futures_market_size) +
			" Futures plants in Steps 1-2, " + str(configured_step_three_market_size) + " plants in Step 3"
		)
	var configured_deck_mode = str(rule_overrides.get("deck_mode", "")).strip_edges().to_lower()
	if configured_deck_mode == "plug_socket":
		map_rule_extra_lines.append("Restricted Power Plant Deck: Plants #06 and #14 are removed; the top 6 plants form the restricted market and Step 3 sits at the bottom of the stack")
	if configured_deck_mode == "china_planned":
		map_rule_extra_lines.append("Planned-Economy Deck: remaining plants #05..#30 appear in ascending order, #31..#35 are shuffled with Step 3, and #36..#50 are shuffled at the bottom")
	if bool(rule_overrides.get("no_future_market", false)):
		map_rule_extra_lines.append("No Future Market: all power plants are in the Current Market and immediately available for auction")
	if bool(rule_overrides.get("no_mid_phase_two_refill_before_step_three", false)):
		map_rule_extra_lines.append("Deferred Phase 2 Refill: no replacement plant is drawn when a plant is bought in Steps 1-2; the market is refilled in Phase 5")
	if configured_deck_mode == "china_planned":
		map_rule_extra_lines.append("Phase-5-Only Step 3: the Step 3 card activates only in Phase 5, removes the smallest market plant, fills the market to 4 plants, and resumes mid-auction replacements")
	if bool(rule_overrides.get("disable_city_count_removal", false)) and (map_def == null or str(map_def.id) != "baden_wurttemberg"):
		map_rule_extra_lines.append("City-Count Plant Obsolescence: disabled (connecting cities never removes low plants)")
	if bool(rule_overrides.get("disable_no_buy_removal", false)):
		map_rule_extra_lines.append("No-Purchase Phase 2 Removal: disabled (all players passing does not remove a plant)")
	if bool(rule_overrides.get("remove_smallest_on_first_pass", false)):
		map_rule_extra_lines.append("First-Pass Market Removal: starting in Round 2, the first pass instead of opening a Phase 2 auction removes the smallest Actual Market plant and draws a replacement")
	if not map_rule_extra_lines.is_empty():
		rules_text += "\n" + "\n".join(map_rule_extra_lines)
	if ruleset_id == "recharged":
		var discount_token = _game_state.get("discount_token", {})
		var discount_active = typeof(discount_token) == TYPE_DICTIONARY and bool(discount_token.get("active", false))
		var discount_text = "aside"
		if discount_active:
			discount_text = "on Plant #" + str(int(discount_token.get("plant_number", 0))) + " (min bid 1 Elektro)"
		var discount_disabled = RechargedRules.discount_token_disabled(_game_state)
		var discount_note = "Discount Token: disabled on this map - no discount marker is placed" if discount_disabled else ("Discount Token: " + discount_text + " - lowest Current Market plant opens at 1 Elektro; if unbought it is removed at the end of Phase 2; city-count obsolescence is disabled")
		var recharged_start_resources = map_def.get_start_resources_for_ruleset("recharged") if map_def != null else [1, 3, 6, 14]
		var recharged_garbage_start = int(recharged_start_resources[2]) if recharged_start_resources.size() > 2 else 6
		var recharged_notes = [
			"Recharged Rules: Plug/Socket deck setup (13 plug cards 03..15, 29 socket cards 16..50); starting " + ResourceLabels.display_name("garbage", resource_labels) + " at " + str(recharged_garbage_start) + " Elektro",
			discount_note,
			"Max Power Plants Owned: " + str(int(info.get("max_plants", 3)))
		]
		if bool(_game_state.get("uranium_restock_disabled", false)):
			var phase_out_plant = RechargedRules.phase_out_plant_for_deck(_game_state)
			var phase_out_label = RechargedRules.phase_out_status_label(_game_state)
			recharged_notes.append(phase_out_label + " active: buying Plant #" + str(phase_out_plant) + " halted all further Uranium resupply")
		if RechargedRules.usa_coal_storage_active(_game_state) and (map_def == null or str(map_def.id) != "south_africa"):
			recharged_notes.append(RechargedRules.coal_storage_space_title(_game_state) + ": " + str(RechargedRules.coal_storage_count(_game_state)) + " coal stored; buy at 8 Elektro each when market Coal spaces 1..8 are depleted")
		var trust_state = _game_state.get("trust", {})
		if typeof(trust_state) == TYPE_DICTIONARY and trust_state.has("houses_total"):
			recharged_notes.append(
				"Against the Trust: always 2nd in player order, " + str(int(trust_state.get("houses_total", 16))) + " total houses (" + str(int(trust_state.get("supply_houses", 0))) + " in supply), plants " + str(trust_state.get("plants", [])) + "; Trust cannot win"
			)
		rules_text += "\n" + "\n".join(recharged_notes)
	_rules_label.text = rules_text

func _update_filter_styles():
	for filter_id in _filter_buttons.keys():
		var button = _filter_buttons[filter_id]
		if is_instance_valid(button):
			button.modulate = Color(1.0, 0.88, 0.45) if filter_id == _active_filter else Color(0.82, 0.86, 0.92)

func _render_log_entries():
	if not _include_action_log or _log_container == null:
		return
	ActionLogModal.render_log_entries(_log_container, _game_state, _viewer_seat, _active_filter)
