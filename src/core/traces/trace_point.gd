class_name TracePoint
extends RefCounted
## One point of a trace (ADR-0020 §2).

var pos := Vector2.ZERO
## Outgoing curvature handle, relative to pos.
var handle := Vector2.ZERO
## Incoming curvature handle, relative to pos. Opposite of handle, except after a point was inserted
## (the split keeps the curve exactly, which needs different lengths on both sides).
var handle_in := Vector2.ZERO
var width := 0.0


static func make(p: Vector2, h: Vector2, w: float) -> TracePoint:
	var tp := TracePoint.new()
	tp.pos = p
	tp.handle = h
	tp.handle_in = -h
	tp.width = w
	return tp


func is_symmetric() -> bool:
	return handle_in.is_equal_approx(-handle)


## Sets both handles, mirrored.
func set_handle(h: Vector2) -> void:
	handle = h
	handle_in = -h


func copy() -> TracePoint:
	var c := TracePoint.new()
	c.pos = pos
	c.handle = handle
	c.handle_in = handle_in
	c.width = width
	return c


func is_equal(o: TracePoint) -> bool:
	return pos.is_equal_approx(o.pos) and handle.is_equal_approx(o.handle) and handle_in.is_equal_approx(o.handle_in) and is_equal_approx(width, o.width)
