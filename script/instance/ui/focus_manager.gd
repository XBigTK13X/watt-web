extends Node

signal input_mode_changed(gamepad_active)

const JOY_MOTION_THRESHOLD = 0.35
const LEFT_STICK_DEADZONE = 0.45
const LEFT_STICK_INITIAL_DELAY = 0.30
const LEFT_STICK_REPEAT_INTERVAL = 0.14
const FOCUS_SIDES = {
	Vector2.UP: SIDE_TOP,
	Vector2.DOWN: SIDE_BOTTOM,
	Vector2.LEFT: SIDE_LEFT,
	Vector2.RIGHT: SIDE_RIGHT
}

const FOCUS_SWIRL_SHADER_CODE = """
shader_type canvas_item;

uniform float speed = 2.4;
uniform vec2 rect_size = vec2(160.0, 44.0);
uniform float padding = 6.0;
uniform float corner_radius = 8.0;

void fragment() {
	vec2 pixel_pos = UV * rect_size;
	vec2 half_size = rect_size * 0.5;
	vec2 box_half = max(half_size - vec2(padding), vec2(2.0));
	float radius = min(corner_radius, min(box_half.x, box_half.y));
	vec2 local = abs(pixel_pos - half_size);
	vec2 q = local - (box_half - vec2(radius));
	float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;

	float core = 1.0 - smoothstep(1.2, 3.6, abs(dist));
	float inner_rim = 1.0 - smoothstep(0.0, 2.0, abs(dist));
	float glow = exp(-abs(dist) * 0.34) * 0.72;

	vec2 dir = pixel_pos - half_size;
	float angle = atan(dir.y, dir.x);
	float wave_primary = 0.5 + 0.5 * sin(angle * 2.0 - TIME * speed);
	float wave_secondary = 0.5 + 0.5 * cos(angle * 3.0 + TIME * (speed * 0.65));

	vec3 gold_color = vec3(1.0, 0.88, 0.28);
	vec3 amber_color = vec3(1.0, 0.58, 0.14);
	vec3 cyan_color = vec3(0.32, 0.94, 1.0);
	vec3 hot_core = vec3(1.0, 0.98, 0.84);

	vec3 swirl_rgb = mix(amber_color, gold_color, wave_primary);
	swirl_rgb = mix(swirl_rgb, cyan_color, pow(wave_secondary, 2.4) * 0.55);
	vec3 final_rgb = mix(swirl_rgb, hot_core, inner_rim * 0.65);

	float alpha = clamp(core * (0.90 + 0.10 * wave_primary) + glow * (0.45 + 0.40 * wave_secondary), 0.0, 1.0);
	COLOR = vec4(final_rgb, alpha);
}
"""

var _gamepad_active = false
var _focus_swirl_material = null
var _focus_layer = null
var _focus_overlay = null
var _last_valid_focus_owner = null
var _focus_scopes = []
var _subwindow_target = null
var _subwindow_layer = null
var _subwindow_overlay = null
var _left_stick_axes = Vector2.ZERO
var _left_stick_direction = Vector2.ZERO
var _left_stick_repeat_timer = 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Input.get_connected_joypads().size() > 0:
		_gamepad_active = true
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var viewport = get_viewport()
	if viewport != null and not viewport.gui_focus_changed.is_connected(_on_gui_focus_changed):
		viewport.gui_focus_changed.connect(_on_gui_focus_changed)
	_ensure_focus_overlay()

func _on_joy_connection_changed(_device, connected):
	if connected:
		set_gamepad_active(true)
	else:
		reset_left_stick_state()

func _on_gui_focus_changed(node):
	if is_control_focusable(node):
		_last_valid_focus_owner = node
	_update_focus_overlay()

func _ensure_focus_overlay():
	if _focus_layer != null and is_instance_valid(_focus_layer):
		return
	_focus_layer = CanvasLayer.new()
	_focus_layer.name = "_FocusOverlayLayer"
	_focus_layer.layer = 100
	add_child(_focus_layer)

	_focus_overlay = ColorRect.new()
	_focus_overlay.name = "_FocusOverlay"
	_focus_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_overlay.color = Color(1, 1, 1, 1)
	_focus_overlay.visible = false
	if _focus_swirl_material == null:
		var swirl_shader = Shader.new()
		swirl_shader.code = FOCUS_SWIRL_SHADER_CODE
		_focus_swirl_material = ShaderMaterial.new()
		_focus_swirl_material.shader = swirl_shader
	_focus_overlay.material = _focus_swirl_material
	_focus_layer.add_child(_focus_overlay)

func _process(delta):
	_tick_left_stick_repeat(delta)
	_update_focus_overlay()

func reset_left_stick_state():
	_left_stick_axes = Vector2.ZERO
	_left_stick_direction = Vector2.ZERO
	_left_stick_repeat_timer = 0.0

func _resolve_left_stick_direction(axes):
	var absolute_x = abs(axes.x)
	var absolute_y = abs(axes.y)
	if absolute_x < LEFT_STICK_DEADZONE and absolute_y < LEFT_STICK_DEADZONE:
		return Vector2.ZERO
	if absolute_y >= absolute_x:
		return Vector2.DOWN if axes.y > 0.0 else Vector2.UP
	return Vector2.RIGHT if axes.x > 0.0 else Vector2.LEFT

func _tick_left_stick_repeat(delta):
	if _left_stick_direction == Vector2.ZERO:
		return
	_left_stick_repeat_timer -= delta
	if _left_stick_repeat_timer <= 0.0:
		_left_stick_repeat_timer = LEFT_STICK_REPEAT_INTERVAL
		_handle_directional_input(_left_stick_direction)

func _handle_left_stick_motion(event):
	if event.axis == JOY_AXIS_LEFT_X:
		_left_stick_axes.x = event.axis_value
	elif event.axis == JOY_AXIS_LEFT_Y:
		_left_stick_axes.y = event.axis_value
	var viewport = get_viewport()
	if has_open_native_popup():
		return
	var next_direction = _resolve_left_stick_direction(_left_stick_axes)
	var focus_owner = viewport.gui_get_focus_owner() if viewport != null else null
	if next_direction != Vector2.ZERO and _should_pass_direction_to_control(focus_owner, next_direction):
		return
	if next_direction == Vector2.ZERO:
		_left_stick_direction = Vector2.ZERO
		_left_stick_repeat_timer = 0.0
		if viewport != null:
			viewport.set_input_as_handled()
		return
	if next_direction != _left_stick_direction:
		_left_stick_direction = next_direction
		_left_stick_repeat_timer = LEFT_STICK_INITIAL_DELAY
		_handle_directional_input(next_direction)
	elif viewport != null:
		viewport.set_input_as_handled()

func get_control_screen_rect(control):
	if control == null or not is_instance_valid(control) or not (control is Control):
		return Rect2()
	var canvas_transform = control.get_global_transform_with_canvas()
	return Rect2(canvas_transform * Vector2.ZERO, control.size * canvas_transform.get_scale())

func effective_global_rect(control):
	if control == null or not is_instance_valid(control) or not (control is Control):
		return Rect2()
	if control is TabBar:
		var tab_bar = control as TabBar
		if tab_bar.tab_count > 0 and tab_bar.current_tab >= 0 and tab_bar.current_tab < tab_bar.tab_count:
			var tab_rect = tab_bar.get_tab_rect(tab_bar.current_tab)
			var canvas_transform = tab_bar.get_global_transform_with_canvas()
			return Rect2(canvas_transform * tab_rect.position, tab_rect.size * canvas_transform.get_scale())
	return get_control_screen_rect(control)

func _find_focused_subwindow():
	var tree = get_tree()
	if tree == null or tree.root == null:
		return null
	return _find_focused_subwindow_recursive(tree.root, tree.root)

func _find_focused_subwindow_recursive(node, root_window):
	if node == null or not is_instance_valid(node):
		return null
	if node != root_window and node is Window and node.visible and not (node is PopupMenu):
		var focus_owner = node.gui_get_focus_owner()
		if focus_owner != null and is_instance_valid(focus_owner) and focus_owner is Control and focus_owner.is_visible_in_tree():
			return node
	for child in node.get_children():
		var found = _find_focused_subwindow_recursive(child, root_window)
		if found != null:
			return found
	return null

func _clear_subwindow_overlay():
	if _subwindow_layer != null and is_instance_valid(_subwindow_layer):
		_subwindow_layer.queue_free()
	_subwindow_layer = null
	_subwindow_overlay = null
	_subwindow_target = null

func _ensure_subwindow_overlay(target_window):
	if target_window == null or not is_instance_valid(target_window):
		_clear_subwindow_overlay()
		return
	if _subwindow_target == target_window and _subwindow_overlay != null and is_instance_valid(_subwindow_overlay):
		return
	_clear_subwindow_overlay()
	_subwindow_target = target_window
	_subwindow_layer = CanvasLayer.new()
	_subwindow_layer.name = "_SubwindowFocusOverlayLayer"
	_subwindow_layer.layer = 100
	target_window.add_child(_subwindow_layer)

	_subwindow_overlay = ColorRect.new()
	_subwindow_overlay.name = "_SubwindowFocusOverlay"
	_subwindow_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subwindow_overlay.color = Color(1, 1, 1, 1)
	_subwindow_overlay.visible = false
	if _focus_swirl_material == null:
		var swirl_shader = Shader.new()
		swirl_shader.code = FOCUS_SWIRL_SHADER_CODE
		_focus_swirl_material = ShaderMaterial.new()
		_focus_swirl_material.shader = swirl_shader
	_subwindow_overlay.material = _focus_swirl_material
	_subwindow_layer.add_child(_subwindow_overlay)

	if not target_window.window_input.is_connected(_on_subwindow_input):
		target_window.window_input.connect(_on_subwindow_input)
	var visibility_callable = _on_subwindow_visibility_changed.bind(target_window)
	if not target_window.visibility_changed.is_connected(visibility_callable):
		target_window.visibility_changed.connect(visibility_callable)
	var exit_callable = _on_subwindow_tree_exited.bind(target_window)
	if not target_window.tree_exited.is_connected(exit_callable):
		target_window.tree_exited.connect(exit_callable)

func _on_subwindow_visibility_changed(target_window):
	if target_window == _subwindow_target and (not is_instance_valid(target_window) or not target_window.visible):
		if _subwindow_overlay != null and is_instance_valid(_subwindow_overlay):
			_subwindow_overlay.visible = false

func _on_subwindow_tree_exited(target_window):
	if target_window == _subwindow_target:
		_subwindow_layer = null
		_subwindow_overlay = null
		_subwindow_target = null

func _on_subwindow_input(event):
	if event is InputEventJoypadButton and event.pressed:
		set_gamepad_active(true)
	elif event is InputEventJoypadMotion:
		if abs(event.axis_value) >= JOY_MOTION_THRESHOLD:
			set_gamepad_active(true)
		if event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y:
			return
		if event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y:
			_handle_left_stick_motion(event)
			return
	elif event is InputEventMouseButton and event.pressed:
		set_gamepad_active(false)
	elif event is InputEventScreenTouch and event.pressed:
		set_gamepad_active(false)
	elif event is InputEventKey and event.pressed:
		if _is_directional_or_tab_key(event.keycode):
			set_gamepad_active(true)
		elif not _is_navigation_or_virtual_key(event.keycode):
			set_gamepad_active(false)

func _apply_overlay_rect(overlay_node, target_rect):
	if target_rect.size.x <= 1.0 or target_rect.size.y <= 1.0:
		overlay_node.visible = false
		return
	var padding_amount = 6.0
	var padded_rect = target_rect.grow(padding_amount)
	overlay_node.position = padded_rect.position
	overlay_node.size = padded_rect.size
	if _focus_swirl_material != null:
		_focus_swirl_material.set_shader_parameter("rect_size", padded_rect.size)
		_focus_swirl_material.set_shader_parameter("padding", padding_amount)
	overlay_node.visible = true

func _update_focus_overlay():
	if _focus_overlay == null or not is_instance_valid(_focus_overlay):
		return
	var subwindow = _find_focused_subwindow()
	if subwindow != null:
		_ensure_subwindow_overlay(subwindow)
	if not _gamepad_active:
		_focus_overlay.visible = false
		if _subwindow_overlay != null and is_instance_valid(_subwindow_overlay):
			_subwindow_overlay.visible = false
		return
	if subwindow != null:
		_focus_overlay.visible = false
		if _subwindow_overlay != null and is_instance_valid(_subwindow_overlay):
			var subwindow_focus_owner = subwindow.gui_get_focus_owner()
			_apply_overlay_rect(_subwindow_overlay, effective_global_rect(subwindow_focus_owner))
		return
	if _subwindow_overlay != null and is_instance_valid(_subwindow_overlay):
		_subwindow_overlay.visible = false
	var viewport = get_viewport()
	if viewport == null:
		_focus_overlay.visible = false
		return
	var focus_owner = viewport.gui_get_focus_owner()
	if focus_owner == null or not is_instance_valid(focus_owner) or not focus_owner.is_visible_in_tree():
		_focus_overlay.visible = false
		return
	_apply_overlay_rect(_focus_overlay, effective_global_rect(focus_owner))

func is_gamepad_active():
	return _gamepad_active

func set_gamepad_active(active):
	var next_state = bool(active)
	if _gamepad_active == next_state:
		return
	_gamepad_active = next_state
	input_mode_changed.emit(_gamepad_active)
	_update_focus_overlay()

func _is_directional_or_tab_key(keycode):
	return keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]

func _is_navigation_or_virtual_key(keycode):
	return keycode in [
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE,
		KEY_ESCAPE, KEY_BACKSPACE
	]

func _input(event):
	if event is InputEventJoypadButton and event.pressed:
		set_gamepad_active(true)
	elif event is InputEventJoypadMotion:
		if abs(event.axis_value) >= JOY_MOTION_THRESHOLD:
			set_gamepad_active(true)
		if event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y:
			return
		if event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y:
			_handle_left_stick_motion(event)
			return
	elif event is InputEventMouseButton and event.pressed:
		set_gamepad_active(false)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_sync_pointer_focus(event.position)
		return
	elif event is InputEventScreenTouch and event.pressed:
		set_gamepad_active(false)
		_sync_pointer_focus(event.position)
		return
	elif event is InputEventKey and event.pressed:
		var viewport = get_viewport()
		var focus_owner = viewport.gui_get_focus_owner() if viewport != null else null
		if (focus_owner is LineEdit or focus_owner is TextEdit) and focus_owner.is_editing():
			return
		if _is_directional_or_tab_key(event.keycode):
			set_gamepad_active(true)
		elif not _is_navigation_or_virtual_key(event.keycode):
			set_gamepad_active(false)

	var direction = _get_directional_input(event)
	if direction != Vector2.ZERO:
		_handle_directional_input(direction)

func _get_directional_input(event):
	if event.is_action_pressed("ui_left", true):
		return Vector2.LEFT
	if event.is_action_pressed("ui_right", true):
		return Vector2.RIGHT
	if event.is_action_pressed("ui_up", true):
		return Vector2.UP
	if event.is_action_pressed("ui_down", true):
		return Vector2.DOWN
	return Vector2.ZERO

func has_open_native_popup():
	var viewport = get_viewport()
	if viewport == null:
		return false
	var focus_owner = viewport.gui_get_focus_owner()
	if focus_owner is OptionButton:
		var popup = focus_owner.get_popup()
		if popup != null and is_instance_valid(popup) and popup.visible:
			return true
	var root_window = get_tree().root if get_tree() != null else null
	if root_window != null:
		return _has_visible_subwindow(root_window, root_window)
	return false

func _has_visible_subwindow(node, root_window):
	if node == null or not is_instance_valid(node):
		return false
	if node != root_window and node is Window and node.visible:
		return true
	for child in node.get_children():
		if _has_visible_subwindow(child, root_window):
			return true
	return false

func _sync_pointer_focus(screen_position):
	if has_open_native_popup():
		return
	var viewport = get_viewport()
	if viewport == null:
		return
	var scope_root = get_active_scope()
	if scope_root == null:
		return
	var hit_result = _find_focusable_at_position(scope_root, screen_position, scope_root)
	if hit_result != null and hit_result.hit and hit_result.target != null:
		var target = hit_result.target
		if viewport.gui_get_focus_owner() != target:
			target.grab_focus()
		return
	var current_focus = viewport.gui_get_focus_owner()
	if current_focus == null or not is_control_focusable(current_focus):
		if _last_valid_focus_owner != null and is_control_focusable(_last_valid_focus_owner):
			if scope_root == _last_valid_focus_owner or scope_root.is_ancestor_of(_last_valid_focus_owner):
				_last_valid_focus_owner.grab_focus()

func _find_focusable_at_position(root_node, screen_position, scope_root):
	if root_node == null or not is_instance_valid(root_node):
		return null
	if root_node is CanvasItem and not root_node.visible:
		return null
	if root_node is CanvasLayer and not root_node.visible:
		return null
	if root_node is Control and root_node.clip_contents:
		if not get_control_screen_rect(root_node).has_point(screen_position):
			return null

	var children = root_node.get_children()
	if root_node is TabContainer and root_node.tabs_visible:
		var tab_bar = root_node.get_tab_bar()
		if tab_bar != null and is_instance_valid(tab_bar):
			children.append(tab_bar)

	var child_index = children.size() - 1
	while child_index >= 0:
		var hit_result = _find_focusable_at_position(children[child_index], screen_position, scope_root)
		if hit_result != null and hit_result.hit:
			return hit_result
		child_index -= 1

	if root_node is Control and root_node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		if get_control_screen_rect(root_node).has_point(screen_position):
			var nearest_focusable = _find_nearest_focusable_ancestor(root_node, scope_root)
			if nearest_focusable != null or root_node.mouse_filter == Control.MOUSE_FILTER_STOP:
				return { hit = true, target = nearest_focusable }
	return null

func _find_nearest_focusable_ancestor(start_control, scope_root):
	var cursor = start_control
	while cursor != null and is_instance_valid(cursor):
		if is_control_focusable(cursor):
			return cursor
		if cursor == scope_root:
			break
		cursor = cursor.get_parent()
	return null

func _should_pass_direction_to_control(focus_owner, direction):
	var viewport = get_viewport()
	if viewport != null and viewport.gui_is_dragging():
		return true
	if has_open_native_popup():
		return true
	if focus_owner == null or not is_instance_valid(focus_owner):
		return false
	if focus_owner is OptionButton:
		var popup = focus_owner.get_popup()
		if popup != null and is_instance_valid(popup) and popup.visible:
			return true
	if (focus_owner is LineEdit or focus_owner is TextEdit) and focus_owner.is_editing():
		return true
	if (focus_owner is HSlider or focus_owner is HScrollBar or focus_owner is SpinBox) and direction.x != 0.0:
		return true
	if (focus_owner is VSlider or focus_owner is VScrollBar) and direction.y != 0.0:
		return true
	if focus_owner is TabBar:
		if direction.x < 0.0 and focus_owner.current_tab > 0:
			return true
		if direction.x > 0.0 and focus_owner.current_tab < focus_owner.tab_count - 1:
			return true
	return false

func _handle_directional_input(direction):
	var viewport = get_viewport()
	if viewport == null:
		return
	var focus_owner = viewport.gui_get_focus_owner()
	if _should_pass_direction_to_control(focus_owner, direction):
		return
	set_gamepad_active(true)
	var scope_root = get_active_scope()
	if scope_root == null:
		return
	if focus_owner == null or not is_control_focusable(focus_owner) or (focus_owner != scope_root and not scope_root.is_ancestor_of(focus_owner)):
		ensure_valid_focus(scope_root, _last_valid_focus_owner)
		viewport.set_input_as_handled()
		return
	if _try_handle_scroll_before_navigation(focus_owner, scope_root, direction):
		viewport.set_input_as_handled()
		return
	var neighbor_path = focus_owner.get_focus_neighbor(FOCUS_SIDES[direction])
	var target = focus_owner.get_node_or_null(neighbor_path) if not neighbor_path.is_empty() else null
	if not is_control_focusable(target) or (target != scope_root and not scope_root.is_ancestor_of(target)):
		var candidates = _collect_focusable_candidates(scope_root, focus_owner)
		target = _find_spatial_target(focus_owner, direction, candidates)
	if target != null and is_instance_valid(target):
		target.grab_focus()
	else:
		_try_handle_scroll_fallback(focus_owner, scope_root, direction)
	viewport.set_input_as_handled()

func scroll_container_by(scroll_container, direction, step_pixels = 100):
	if scroll_container == null or not is_instance_valid(scroll_container) or not (scroll_container is ScrollContainer):
		return false
	if direction.y != 0.0 and scroll_container.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		var vertical_bar = scroll_container.get_v_scroll_bar()
		if vertical_bar != null and vertical_bar.max_value > vertical_bar.page:
			var max_vertical = max(0, int(ceil(vertical_bar.max_value - vertical_bar.page)))
			var previous_vertical = scroll_container.scroll_vertical
			var next_vertical = clampi(previous_vertical + int(sign(direction.y)) * int(step_pixels), 0, max_vertical)
			if next_vertical != previous_vertical:
				scroll_container.scroll_vertical = next_vertical
				return true
	if direction.x != 0.0 and scroll_container.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		var horizontal_bar = scroll_container.get_h_scroll_bar()
		if horizontal_bar != null and horizontal_bar.max_value > horizontal_bar.page:
			var max_horizontal = max(0, int(ceil(horizontal_bar.max_value - horizontal_bar.page)))
			var previous_horizontal = scroll_container.scroll_horizontal
			var next_horizontal = clampi(previous_horizontal + int(sign(direction.x)) * int(step_pixels), 0, max_horizontal)
			if next_horizontal != previous_horizontal:
				scroll_container.scroll_horizontal = next_horizontal
				return true
	return false

func _try_handle_scroll_before_navigation(focus_owner, scope_root, direction):
	var cursor = focus_owner
	while cursor != null and is_instance_valid(cursor):
		if cursor.has_method("try_gamepad_scroll_before_nav"):
			if bool(cursor.try_gamepad_scroll_before_nav(focus_owner, direction)):
				return true
		if cursor == scope_root:
			break
		cursor = cursor.get_parent()
	return false

func _try_handle_scroll_fallback(focus_owner, scope_root, direction):
	var cursor = focus_owner
	while cursor != null and is_instance_valid(cursor):
		if cursor.has_method("try_gamepad_scroll_fallback"):
			if bool(cursor.try_gamepad_scroll_fallback(focus_owner, direction)):
				return true
		if cursor is ScrollContainer:
			if scroll_container_by(cursor, direction):
				return true
		if cursor == scope_root:
			break
		cursor = cursor.get_parent()
	return false

func _collect_focusable_candidates(scope_root, source_control):
	var candidates = []
	_collect_candidates_recursive(scope_root, source_control, [], candidates)
	return candidates

func _collect_candidates_recursive(node, source_control, clip_rects, candidates):
	if node == null or not is_instance_valid(node):
		return
	if node is CanvasItem and not node.visible:
		return
	if node is CanvasLayer and not node.visible:
		return

	if is_control_focusable(node):
		var candidate_rect = effective_global_rect(node)
		if candidate_rect.size.x > 1.0 and candidate_rect.size.y > 1.0:
			var clipped_out = false
			for clip_rect in clip_rects:
				if not candidate_rect.intersects(clip_rect):
					clipped_out = true
					break
			if not clipped_out:
				candidates.append(node)

	var next_clip_rects = clip_rects
	if node is ScrollContainer:
		if source_control == null or not is_instance_valid(source_control) or not node.is_ancestor_of(source_control):
			next_clip_rects = clip_rects.duplicate()
			next_clip_rects.append(get_control_screen_rect(node))
	elif node is Control and node.clip_contents:
		next_clip_rects = clip_rects.duplicate()
		next_clip_rects.append(get_control_screen_rect(node))

	for child in node.get_children():
		_collect_candidates_recursive(child, source_control, next_clip_rects, candidates)
	if node is TabContainer and node.tabs_visible:
		var tab_bar = node.get_tab_bar()
		if tab_bar != null and is_instance_valid(tab_bar):
			_collect_candidates_recursive(tab_bar, source_control, next_clip_rects, candidates)

func _find_spatial_target(source_control, direction, candidates):
	var source_rect = effective_global_rect(source_control)
	var source_center = source_rect.get_center()
	var best_candidate = null
	var best_score = INF

	for candidate in candidates:
		if candidate == source_control:
			continue
		var target_rect = get_control_screen_rect(candidate) if candidate is TabBar else effective_global_rect(candidate)
		var target_center = target_rect.get_center()
		var primary_delta = 0.0
		var primary_gap = 0.0
		var secondary_gap = 0.0
		var secondary_center_delta = 0.0
		var secondary_nearest_delta = 0.0

		if direction.x != 0.0:
			var axis_sign = sign(direction.x)
			primary_delta = (target_center.x - source_center.x) * axis_sign
			if primary_delta <= 1.0:
				continue
			if axis_sign > 0.0 and target_rect.position.x < source_rect.position.x - 1.0:
				continue
			if axis_sign < 0.0 and target_rect.end.x > source_rect.end.x + 1.0:
				continue
			primary_gap = max(0.0, target_rect.position.x - source_rect.end.x) if axis_sign > 0.0 else max(0.0, source_rect.position.x - target_rect.end.x)
			secondary_gap = max(0.0, max(source_rect.position.y - target_rect.end.y, target_rect.position.y - source_rect.end.y))
			secondary_center_delta = abs(target_center.y - source_center.y)
			secondary_nearest_delta = abs(clamp(source_center.y, target_rect.position.y, target_rect.end.y) - source_center.y)
		else:
			var axis_sign = sign(direction.y)
			primary_delta = (target_center.y - source_center.y) * axis_sign
			if primary_delta <= 1.0:
				continue
			if axis_sign > 0.0 and target_rect.position.y < source_rect.position.y - 1.0:
				continue
			if axis_sign < 0.0 and target_rect.end.y > source_rect.end.y + 1.0:
				continue
			primary_gap = max(0.0, target_rect.position.y - source_rect.end.y) if axis_sign > 0.0 else max(0.0, source_rect.position.y - target_rect.end.y)
			secondary_gap = max(0.0, max(source_rect.position.x - target_rect.end.x, target_rect.position.x - source_rect.end.x))
			secondary_center_delta = abs(target_center.x - source_center.x)
			secondary_nearest_delta = abs(clamp(source_center.x, target_rect.position.x, target_rect.end.x) - source_center.x)

		var skip_cone = source_control is TabBar and direction.y != 0.0
		if not skip_cone and secondary_gap > 0.0 and secondary_center_delta > primary_delta * 0.85:
			continue

		var score = 0.0
		if secondary_gap <= 0.0:
			score = primary_gap + secondary_nearest_delta * 0.25 + secondary_center_delta * 0.01
		else:
			score = 10000.0 + primary_gap + secondary_gap * 3.0 + secondary_center_delta * 0.25

		if score < best_score:
			best_score = score
			best_candidate = candidate

	return best_candidate

func push_focus_scope(scope_control, restore_focus_control = null):
	if scope_control == null or not is_instance_valid(scope_control):
		return
	var existing_index = _find_scope_index(scope_control)
	if existing_index >= 0:
		_focus_scopes.remove_at(existing_index)
	else:
		scope_control.tree_exited.connect(func():
			pop_focus_scope(scope_control)
		, CONNECT_ONE_SHOT)
	_focus_scopes.append({ scope = scope_control, restore = restore_focus_control })

func pop_focus_scope(scope_control):
	var existing_index = _find_scope_index(scope_control)
	if existing_index < 0:
		return
	var entry = _focus_scopes[existing_index]
	_focus_scopes.remove_at(existing_index)
	var restore_control = entry.restore
	if restore_control != null and is_instance_valid(restore_control) and is_control_focusable(restore_control):
		restore_control.call_deferred("grab_focus")

func _find_scope_index(scope_control):
	for scope_index in range(_focus_scopes.size()):
		if _focus_scopes[scope_index].scope == scope_control:
			return scope_index
	return -1

func get_active_scope():
	var scope_index = _focus_scopes.size() - 1
	while scope_index >= 0:
		var scope = _focus_scopes[scope_index].scope
		if scope == null or not is_instance_valid(scope):
			_focus_scopes.remove_at(scope_index)
			scope_index -= 1
			continue
		if scope is CanvasItem and not scope.is_visible_in_tree():
			scope_index -= 1
			continue
		if scope is CanvasLayer and not scope.visible:
			scope_index -= 1
			continue
		return scope
	return get_viewport()

func is_control_in_active_scope(control):
	if control == null or not is_instance_valid(control):
		return false
	if has_open_native_popup():
		return false
	var active_scope = get_active_scope()
	if active_scope == null or not is_instance_valid(active_scope):
		return true
	return active_scope == control or active_scope.is_ancestor_of(control)

func is_control_focusable(control):
	if control == null or not is_instance_valid(control):
		return false
	if control.is_queued_for_deletion():
		return false
	if not (control is Control):
		return false
	if not control.is_visible_in_tree():
		return false
	if control.focus_mode == Control.FOCUS_NONE:
		return false
	if "disabled" in control and bool(control.disabled):
		return false
	return true

func find_first_focusable(root_control):
	if root_control == null or not is_instance_valid(root_control) or root_control.is_queued_for_deletion():
		return null
	var queue = [root_control]
	while not queue.is_empty():
		var current = queue.pop_front()
		if not is_instance_valid(current) or current.is_queued_for_deletion():
			continue
		if current is CanvasItem and not current.visible:
			continue
		if current is CanvasLayer and not current.visible:
			continue
		if is_control_focusable(current):
			return current
		for child in current.get_children():
			queue.append(child)
		if current is TabContainer and current.tabs_visible:
			var tab_bar = current.get_tab_bar()
			if tab_bar != null and is_instance_valid(tab_bar):
				queue.append(tab_bar)
	return null

func restore_focus_in_container(container_control, fallback_control = null):
	if container_control != null and is_instance_valid(container_control) and not container_control.is_queued_for_deletion():
		if container_control.is_visible_in_tree() and container_control.has_method("focus_default_control"):
			var focus_result = container_control.focus_default_control()
			var focused = focus_result if typeof(focus_result) == TYPE_BOOL else (focus_result != null)
			if focused:
				var viewport = get_viewport()
				var current_owner = viewport.gui_get_focus_owner() if viewport != null else null
				if is_control_focusable(current_owner):
					return current_owner
		var first_focusable = find_first_focusable(container_control)
		if first_focusable != null:
			first_focusable.grab_focus()
			return first_focusable
	if is_control_focusable(fallback_control):
		fallback_control.grab_focus()
		return fallback_control
	return null

func focus_first_valid(candidates):
	for candidate in candidates:
		if is_control_focusable(candidate):
			candidate.call_deferred("grab_focus")
			return candidate
	return null

func ensure_valid_focus(root_control, fallback_control = null):
	var viewport = get_viewport()
	if viewport != null:
		var current = viewport.gui_get_focus_owner()
		if is_control_focusable(current):
			if root_control == null or not is_instance_valid(root_control) or root_control == current or root_control.is_ancestor_of(current):
				return current
	if is_control_focusable(fallback_control):
		if root_control == null or not is_instance_valid(root_control) or root_control == fallback_control or root_control.is_ancestor_of(fallback_control):
			fallback_control.call_deferred("grab_focus")
			return fallback_control
	var found = find_first_focusable(root_control)
	if found != null:
		found.call_deferred("grab_focus")
	return found
