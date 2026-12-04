class_name CameraMath
extends RefCounted
## Pure camera computations (tested). "zoom" is Godot's Camera2D.zoom.x: > 1 means closer.

const ZOOM_MIN := 0.125
const ZOOM_MAX := 4.0
const ZOOM_STEP := 1.15
const PAN_SPEED := 1200.0 # screen pixels per second
const EDGE_MARGIN := 12.0


static func next_zoom(zoom: float, wheel_steps: int) -> float:
	return clampf(zoom * pow(ZOOM_STEP, wheel_steps), ZOOM_MIN, ZOOM_MAX)


## Camera position that keeps cursor_world at the same screen position after zooming.
static func zoom_towards(cam_pos: Vector2, old_zoom: float, new_zoom: float, cursor_world: Vector2) -> Vector2:
	return cursor_world - (cursor_world - cam_pos) * (old_zoom / new_zoom)


static func clamp_center(pos: Vector2, world_rect: Rect2) -> Vector2:
	return pos.clamp(world_rect.position, world_rect.end)


## Largest zoom that shows the whole rect in the viewport, clamped to the zoom range.
static func fit_zoom(r: Rect2, viewport_size: Vector2) -> float:
	return clampf(minf(viewport_size.x / r.size.x, viewport_size.y / r.size.y), ZOOM_MIN, ZOOM_MAX)
