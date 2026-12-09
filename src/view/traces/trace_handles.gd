class_name TraceHandles
extends Node2D
## The handles of the chosen river or path (spec « Tracer une rivière ou un chemin », maquette eau-chemins): its
## points as white discs, the chosen one bigger, dark and ringed; on the chosen point, its two curvature handles
## (small discs on a line) and its two width bars, across the trace. Sizes are in screen pixels.

const PAPER := Color("#f4f1ea")
const INK := Color(11 / 255.0, 15 / 255.0, 20 / 255.0, 0.6)
const POINT_R := 8.0
const CHOSEN_R := 11.0
const CURVE_R := 6.0
const BAR := Vector2(8.0, 18.0) # across the bar, along it
const HIT_R := 11.0

var trace: Trace
var index := -1
var zoom := 1.0


func _init() -> void:
	z_index = 3


## Shows these handles (or none when t is null), sized for the camera's zoom.
func show_trace(t: Trace, i: int, z: float) -> void:
	trace = t
	index = i
	zoom = maxf(z, 0.0001)
	visible = t != null
	queue_redraw()


## The direction across the trace at this point (from its curvature handle).
static func normal_of(tp: TracePoint) -> Vector2:
	var d := tp.handle if tp.handle != Vector2.ZERO else -tp.handle_in
	if d == Vector2.ZERO:
		d = Vector2.RIGHT
	return d.normalized().orthogonal()


## Where the width bar of this point is, on one side (1 or -1): half the width away, across the trace.
func width_handle(tp: TracePoint, side: float) -> Vector2:
	return tp.pos + normal_of(tp) * tp.width * 0.5 * side


## The handle under p: {"index", "part"} (TraceDrag), the nearest within reach; empty when none.
func hit(p: Vector2) -> Dictionary:
	if trace == null:
		return {}
	var best := {}
	var best_d := HIT_R / zoom
	var consider := func(at: Vector2, i: int, part: int) -> void:
		var d := at.distance_to(p)
		if d <= best_d:
			best_d = d
			best.clear()
			best["index"] = i
			best["part"] = part
	for i in trace.points.size():
		consider.call(trace.points[i].pos, i, TraceDrag.POINT)
	if index >= 0 and index < trace.points.size():
		var tp: TracePoint = trace.points[index]
		if tp.handle != Vector2.ZERO:
			consider.call(tp.pos + tp.handle, index, TraceDrag.HANDLE_OUT)
		if tp.handle_in != Vector2.ZERO:
			consider.call(tp.pos + tp.handle_in, index, TraceDrag.HANDLE_IN)
		consider.call(width_handle(tp, 1.0), index, TraceDrag.WIDTH)
		consider.call(width_handle(tp, -1.0), index, TraceDrag.WIDTH)
	return best


func _draw() -> void:
	if trace == null:
		return
	var s := 1.0 / zoom
	if index >= 0 and index < trace.points.size():
		var tp: TracePoint = trace.points[index]
		for h in [tp.handle, tp.handle_in]:
			if h != Vector2.ZERO:
				draw_line(tp.pos, tp.pos + h, Color(PAPER, 0.75), 1.5 * s, true)
				draw_circle(tp.pos + h, (CURVE_R + 2.0) * s, INK)
				draw_circle(tp.pos + h, CURVE_R * s, Color(PAPER, 0.92))
		var n := normal_of(tp)
		for side in [1.0, -1.0]:
			_bar(width_handle(tp, side), n, s)
	for i in trace.points.size():
		var at: Vector2 = trace.points[i].pos
		if i == index:
			draw_circle(at, CHOSEN_R * s, PAPER)
			draw_circle(at, (CHOSEN_R - 4.0) * s, Color("#0b0f14"))
		else:
			draw_circle(at, (POINT_R + 2.0) * s, INK)
			draw_circle(at, POINT_R * s, PAPER)


## A small rounded bar across the trace, its long side along it (n is across).
func _bar(at: Vector2, n: Vector2, s: float) -> void:
	draw_set_transform(at, n.angle(), Vector2.ONE)
	var r := Rect2(-BAR * 0.5 * s, BAR * s)
	draw_rect(r.grow(2.0 * s), INK)
	draw_rect(r, PAPER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
