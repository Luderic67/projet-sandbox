class_name CameraController
extends Camera2D
## Pans (keys, middle-drag, optional screen edges) and zooms towards the cursor, or follows a moving target until the
## player pans by hand (zooming does not stop it). No game logic.

## Emitted when following stops, by hand or because the target is gone.
signal follow_stopped

var edge_pan_enabled := false
var world_rect := Rect2(0, 0, 16384, 16384)

var _dragging := false
var _follow := Callable()


func _ready() -> void:
	_ensure_pan_actions()


func frame_rect(r: Rect2) -> void:
	var z := CameraMath.fit_zoom(r, get_viewport_rect().size)
	zoom = Vector2(z, z)
	position = CameraMath.clamp_center(r.get_center(), world_rect)


## Keeps the camera on target() each frame — a Vector2, or Vector2.INF to stop.
func follow(target: Callable) -> void:
	_follow = target


func stop_follow() -> void:
	if _follow.is_valid():
		_follow = Callable()
		follow_stopped.emit()


func is_following() -> bool:
	return _follow.is_valid()


## Moves the camera by hand (world units): stops following.
func pan_by(world_delta: Vector2) -> void:
	stop_follow()
	position = CameraMath.clamp_center(position + world_delta, world_rect)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			get_viewport().set_input_as_handled()
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var steps := 1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			_zoom_at_cursor(steps)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		pan_by(-(event as InputEventMouseMotion).relative / zoom.x)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var dir := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if edge_pan_enabled and not _dragging:
		dir += _edge_direction()
	if dir != Vector2.ZERO:
		pan_by(dir.limit_length(1.0) * CameraMath.PAN_SPEED / zoom.x * delta)
	elif _follow.is_valid():
		var p = _follow.call()
		if not p is Vector2 or p == Vector2.INF:
			stop_follow()
		else:
			position = CameraMath.clamp_center(p, world_rect)


func _zoom_at_cursor(steps: int) -> void:
	var old_zoom := zoom.x
	var new_zoom := CameraMath.next_zoom(old_zoom, steps)
	if is_equal_approx(old_zoom, new_zoom):
		return
	var cursor_world := get_global_mouse_position()
	zoom = Vector2(new_zoom, new_zoom)
	position = CameraMath.clamp_center(CameraMath.zoom_towards(position, old_zoom, new_zoom, cursor_world), world_rect)


func _edge_direction() -> Vector2:
	var vp := get_viewport()
	var m := vp.get_mouse_position()
	var size := vp.get_visible_rect().size
	if not Rect2(Vector2.ZERO, size).has_point(m):
		return Vector2.ZERO
	var d := Vector2.ZERO
	if m.x < CameraMath.EDGE_MARGIN: d.x -= 1
	elif m.x > size.x - CameraMath.EDGE_MARGIN: d.x += 1
	if m.y < CameraMath.EDGE_MARGIN: d.y -= 1
	elif m.y > size.y - CameraMath.EDGE_MARGIN: d.y += 1
	return d


## Pan actions: WASD by *physical* position (so ZQSD on AZERTY) + arrows.
## Created at runtime if project.godot lacks them.
static func _ensure_pan_actions() -> void:
	var keys := {
		"pan_left": [KEY_A, KEY_LEFT],
		"pan_right": [KEY_D, KEY_RIGHT],
		"pan_up": [KEY_W, KEY_UP],
		"pan_down": [KEY_S, KEY_DOWN],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
