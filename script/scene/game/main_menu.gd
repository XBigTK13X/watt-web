extends Control

static func init_container():
	return Control.new()

var _games_list = null
var _root_margin = null
var _outer_box = null
var _title_label = null
var _subtitle_label = null
var _library_header = null
var _content_row = null
var _menu_grid = null
var _menu_buttons = []
var _game_rows = []
var _delete_dialog = null

func _ready():
	VW.Database.ensure_loaded()
	if VW.Network != null and VW.Network.mode != VW.Network.Mode.NONE:
		VW.Network.stop_network()
	VW.Audio.set_client_mode(false)
	VW.Audio.play_menu_music()
	_build_gui()
	VW.Chrome.connect_layout_listener(self, _update_responsive_layout)

func _build_gui():
	VW.Chrome.add_backdrop(self)
	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_margin.add_theme_constant_override("margin_left", 40)
	_root_margin.add_theme_constant_override("margin_right", 40)
	_root_margin.add_theme_constant_override("margin_top", 32)
	_root_margin.add_theme_constant_override("margin_bottom", 32)
	add_child(_root_margin)

	var main_panel = VW.Chrome.panel_container(Vector2.ZERO)
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_margin.add_child(main_panel)

	_outer_box = VBoxContainer.new()
	_outer_box.add_theme_constant_override("separation", 20)
	main_panel.add_child(_outer_box)

	_title_label = Label.new()
	_title_label.text = "WATT WEB"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 40)
	_title_label.add_theme_color_override("font_color", Color(0.96, 0.77, 0.26))
	_outer_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "Host Control & Stored Matches"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 18)
	_outer_box.add_child(_subtitle_label)

	_content_row = BoxContainer.new()
	_content_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_row.add_theme_constant_override("separation", 24)
	_outer_box.add_child(_content_row)

	_menu_grid = GridContainer.new()
	_menu_grid.columns = 1
	_menu_grid.custom_minimum_size = Vector2(280, 0)
	_menu_grid.add_theme_constant_override("h_separation", 12)
	_menu_grid.add_theme_constant_override("v_separation", 12)
	_content_row.add_child(_menu_grid)

	var new_match_button = VW.Chrome.styled_button("New Match")
	new_match_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_match_button.pressed.connect(func(): VW.Scenes.goto(VW.Scenes.MATCH_SETUP))
	_menu_grid.add_child(new_match_button)
	_menu_buttons.append(new_match_button)

	var client_button = VW.Chrome.styled_button("Join as Client")
	client_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	client_button.pressed.connect(func():
		VW.Settings.change("game", "audio_volume_music_percent", 0)
		VW.Audio.apply_volume_settings()
		VW.Scenes.goto(VW.Scenes.CLIENT_CONNECT)
	)
	_menu_grid.add_child(client_button)
	_menu_buttons.append(client_button)

	var settings_button = VW.Chrome.styled_button("Settings")
	settings_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_button.pressed.connect(func(): VW.Scenes.goto(VW.Scenes.SETTINGS_MENU))
	_menu_grid.add_child(settings_button)
	_menu_buttons.append(settings_button)

	var quit_button = VW.Chrome.styled_button("Quit")
	quit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_button.pressed.connect(func(): VW.Scenes.quit())
	_menu_grid.add_child(quit_button)
	_menu_buttons.append(quit_button)

	var library_panel = VW.Chrome.panel_container(Vector2.ZERO, Color(0.08, 0.10, 0.14, 0.95), Color(0.45, 0.52, 0.64, 0.9))
	library_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	library_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_row.add_child(library_panel)

	var library_box = VBoxContainer.new()
	library_box.add_theme_constant_override("separation", 12)
	library_panel.add_child(library_box)

	_library_header = Label.new()
	_library_header.text = "Stored Games (Resume or Manage)"
	_library_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_library_header.add_theme_font_size_override("font_size", 20)
	library_box.add_child(_library_header)

	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VW.Chrome.configure_scroll_container(scroll, false, true)
	library_box.add_child(scroll)

	_games_list = VBoxContainer.new()
	_games_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_games_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_games_list)

	_refresh_games_list()

	var version_text = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	var version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.text = "v" + version_text if not version_text.is_empty() else ""
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.add_theme_font_size_override("font_size", 14)
	version_label.add_theme_color_override("font_color", Color(0.75, 0.71, 0.62))
	_outer_box.add_child(version_label)

	new_match_button.call_deferred("grab_focus")

func _update_responsive_layout():
	if _content_row == null or not is_instance_valid(_content_row):
		return
	var viewport_width = get_viewport_rect().size.x
	var is_portrait = VW.is_portrait()
	var is_narrow = is_portrait or (viewport_width > 0.0 and viewport_width < 720.0)
	_root_margin.add_theme_constant_override("margin_left", 10 if is_narrow else 40)
	_root_margin.add_theme_constant_override("margin_right", 10 if is_narrow else 40)
	_root_margin.add_theme_constant_override("margin_top", 10 if is_narrow else 32)
	_root_margin.add_theme_constant_override("margin_bottom", 10 if is_narrow else 32)
	if _outer_box != null and is_instance_valid(_outer_box):
		_outer_box.add_theme_constant_override("separation", 10 if is_narrow else 20)
	if _title_label != null and is_instance_valid(_title_label):
		_title_label.add_theme_font_size_override("font_size", 28 if is_narrow else 40)
	if _subtitle_label != null and is_instance_valid(_subtitle_label):
		_subtitle_label.add_theme_font_size_override("font_size", 14 if is_narrow else 18)
	if _library_header != null and is_instance_valid(_library_header):
		_library_header.add_theme_font_size_override("font_size", 16 if is_narrow else 20)
	_content_row.add_theme_constant_override("separation", 12 if is_narrow else 24)
	_content_row.vertical = is_portrait
	_menu_grid.columns = 2 if is_portrait else 1
	_menu_grid.add_theme_constant_override("h_separation", 8 if is_narrow else 12)
	_menu_grid.add_theme_constant_override("v_separation", 8 if is_narrow else 12)
	_menu_grid.custom_minimum_size = Vector2.ZERO if is_portrait else Vector2(280, 0)
	_menu_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
	for button in _menu_buttons:
		if is_instance_valid(button):
			button.custom_minimum_size = Vector2(0, 44 if is_narrow else 52)
			button.add_theme_font_size_override("font_size", 15 if is_narrow else 18)
	for row_entry in _game_rows:
		if not is_instance_valid(row_entry.row):
			continue
		row_entry.row.vertical = is_portrait
		if is_instance_valid(row_entry.info_label):
			row_entry.info_label.clip_text = not is_portrait
			row_entry.info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_portrait else TextServer.AUTOWRAP_OFF
		if is_instance_valid(row_entry.timestamp_label):
			row_entry.timestamp_label.clip_text = not is_portrait
			row_entry.timestamp_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_portrait else TextServer.AUTOWRAP_OFF
		if is_instance_valid(row_entry.buttons_row):
			row_entry.buttons_row.alignment = BoxContainer.ALIGNMENT_BEGIN if is_portrait else BoxContainer.ALIGNMENT_END
		if is_instance_valid(row_entry.resume_button):
			row_entry.resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
			row_entry.resume_button.custom_minimum_size = Vector2(0 if is_portrait else 110, 40)
		if is_instance_valid(row_entry.delete_button):
			row_entry.delete_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
			row_entry.delete_button.custom_minimum_size = Vector2(0 if is_portrait else 96, 40)

func _refresh_games_list():
	var viewport = get_viewport()
	var current_focus = viewport.gui_get_focus_owner() if viewport != null else null
	var had_focus_in_list = current_focus != null and is_instance_valid(current_focus) and (_games_list == current_focus or _games_list.is_ancestor_of(current_focus))
	_game_rows.clear()
	for child in _games_list.get_children():
		_games_list.remove_child(child)
		child.queue_free()
	var saved_games = VW.GameLibrary.list_saved_games()
	if saved_games.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No stored games yet. Click 'New Match' to start."
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_games_list.add_child(empty_label)
		if had_focus_in_list and not _menu_buttons.is_empty():
			_menu_buttons[0].call_deferred("grab_focus")
		return
	var is_portrait = VW.is_portrait()
	for game_entry in saved_games:
		var row_panel = VW.Chrome.panel_container(Vector2(0, 64), Color(0.14, 0.17, 0.23, 0.95), Color(0.35, 0.42, 0.54, 0.9))
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_games_list.add_child(row_panel)

		var row = BoxContainer.new()
		row.vertical = is_portrait
		row.add_theme_constant_override("separation", 10)
		row_panel.add_child(row)

		var info_column = VBoxContainer.new()
		info_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_column.add_theme_constant_override("separation", 3)
		row.add_child(info_column)

		var info_label = Label.new()
		info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_label.clip_text = not is_portrait
		info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_portrait else TextServer.AUTOWRAP_OFF
		info_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var seat_total = game_entry.get("players", []).size()
		var step_num = int(game_entry.get("step", 1))
		var phase_num = int(game_entry.get("phase", 1))
		var match_title = str(game_entry.get("title", "Match"))
		info_label.text = match_title + " | " + str(seat_total) + " seats | Step " + str(step_num) + " Phase " + str(phase_num)
		info_column.add_child(info_label)

		var timestamp_label = Label.new()
		timestamp_label.name = "MatchTimestampLabel"
		timestamp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		timestamp_label.clip_text = not is_portrait
		timestamp_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_portrait else TextServer.AUTOWRAP_OFF
		timestamp_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		timestamp_label.add_theme_font_size_override("font_size", 13)
		timestamp_label.add_theme_color_override("font_color", Color(0.75, 0.79, 0.86))
		timestamp_label.text = format_match_timestamps_line(game_entry)
		info_column.add_child(timestamp_label)

		var buttons_row = HBoxContainer.new()
		buttons_row.add_theme_constant_override("separation", 10)
		buttons_row.alignment = BoxContainer.ALIGNMENT_BEGIN if is_portrait else BoxContainer.ALIGNMENT_END
		row.add_child(buttons_row)

		var game_id = str(game_entry.get("game_id", ""))
		var resume_button = VW.Chrome.styled_button("Resume", 15)
		resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
		resume_button.custom_minimum_size = Vector2(0 if is_portrait else 110, 40)
		VW.Chrome.pass_drag_to_scroll(resume_button)
		resume_button.pressed.connect(_on_resume_pressed.bind(game_id))
		buttons_row.add_child(resume_button)

		var delete_button = VW.Chrome.styled_button("Delete", 15)
		delete_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_portrait else Control.SIZE_FILL
		delete_button.custom_minimum_size = Vector2(0 if is_portrait else 96, 40)
		VW.Chrome.pass_drag_to_scroll(delete_button)
		delete_button.pressed.connect(_on_delete_pressed.bind(game_id, match_title))
		buttons_row.add_child(delete_button)

		_game_rows.append({
			row = row,
			info_label = info_label,
			timestamp_label = timestamp_label,
			buttons_row = buttons_row,
			resume_button = resume_button,
			delete_button = delete_button
		})
	if had_focus_in_list:
		var fallback = _menu_buttons[0] if not _menu_buttons.is_empty() else null
		VW.Chrome.ensure_valid_focus(_games_list, fallback)

func _on_resume_pressed(game_id):
	if VW.GameLibrary.resume_game(game_id) != null:
		VW.Scenes.goto(VW.Scenes.HOST_BOARD)

func _on_delete_pressed(game_id, game_title = "Match"):
	if _delete_dialog != null and is_instance_valid(_delete_dialog):
		_delete_dialog.queue_free()
	var dialog = ConfirmationDialog.new()
	dialog.name = "DeleteConfirmDialog"
	dialog.title = "Delete Saved Game"
	dialog.dialog_text = "Delete \"" + str(game_title) + "\"? This cannot be undone."
	dialog.ok_button_text = "Delete"
	dialog.confirmed.connect(func():
		VW.GameLibrary.delete_saved_game(game_id)
		_refresh_games_list()
		if is_instance_valid(dialog):
			dialog.queue_free()
		var fallback = _menu_buttons[0] if not _menu_buttons.is_empty() else null
		VW.Chrome.ensure_valid_focus(self, fallback)
	)
	dialog.canceled.connect(func():
		if is_instance_valid(dialog):
			dialog.queue_free()
		var fallback = _menu_buttons[0] if not _menu_buttons.is_empty() else null
		VW.Chrome.ensure_valid_focus(self, fallback)
	)
	dialog.window_input.connect(func(event):
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			dialog.get_viewport().set_input_as_handled()
			dialog.canceled.emit()
	)
	add_child(dialog)
	_delete_dialog = dialog
	dialog.popup_centered()
	var cancel_btn = dialog.get_cancel_button()
	if cancel_btn != null:
		VW.Chrome.attach_focus_ring(cancel_btn)
		cancel_btn.call_deferred("grab_focus")
	var ok_btn = dialog.get_ok_button()
	if ok_btn != null:
		VW.Chrome.attach_focus_ring(ok_btn)

static func format_match_timestamp(unix_time):
	var numeric_time = int(unix_time)
	if numeric_time <= 0:
		return "Unknown"
	var timezone = Time.get_time_zone_from_system()
	var bias_minutes = int(timezone.get("bias", 0))
	var local_unix = numeric_time + bias_minutes * 60
	var datetime = Time.get_datetime_dict_from_unix_time(local_unix)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(datetime.get("year", 0)),
		int(datetime.get("month", 0)),
		int(datetime.get("day", 0)),
		int(datetime.get("hour", 0)),
		int(datetime.get("minute", 0))
	]

static func format_match_timestamps_line(game_entry):
	var created_time = int(game_entry.get("created_at", 0))
	var last_action_time = int(game_entry.get("last_action_at", 0))
	if last_action_time <= 0:
		last_action_time = int(game_entry.get("updated_at", 0))
	return "Created: " + format_match_timestamp(created_time) + " | Last Action: " + format_match_timestamp(last_action_time)
