extends ConfirmationDialog

var _waiting_for_release = false

func _ready():
	name = "HiddenInfoConfirmDialog"
	ok_button_text = "Confirm"
	cancel_button_text = "Cancel"
	VW.Chrome.attach_focus_ring(get_cancel_button())
	VW.Chrome.attach_focus_ring(get_ok_button())
	VW.Chrome.bind_action_hotkey_label(get_ok_button(), "Confirm", "permanent_action")
	window_input.connect(_on_window_input)

func show_confirmation(details, message, warning):
	var reasons = details.get("confirmation_reasons", [])
	var lines = []
	if typeof(reasons) == TYPE_ARRAY:
		for reason in reasons:
			lines.append("- " + str(reason))
	if lines.is_empty() and str(message) != "":
		lines.append("- " + str(message))
	lines.append("")
	lines.append(warning)
	dialog_text = "\n".join(lines)
	_waiting_for_release = Input.is_action_pressed("permanent_action")
	popup_centered()
	get_cancel_button().grab_focus()

func _on_window_input(event):
	if not visible or is_queued_for_deletion():
		return
	if event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		get_cancel_button().pressed.emit()
	elif event.is_action_released("permanent_action"):
		_waiting_for_release = false
	elif event.is_action_pressed("permanent_action") and not event.is_action("ui_accept"):
		set_input_as_handled()
		if not _waiting_for_release:
			get_ok_button().pressed.emit()
