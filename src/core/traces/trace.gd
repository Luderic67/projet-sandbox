class_name Trace
extends RefCounted
## A river, road or footpath drawn by the player (ADR-0020 §2).

## Unique in the world (WorldData.new_trace_id), -1 before being added.
var id := -1
var type_id := ""
## Colour of a river (data/water_colours.json, ADR-0022); "" is the default of its type.
var colour_id := ""
var points: Array[TracePoint] = []


func copy() -> Trace:
	var c := Trace.new()
	c.id = id
	c.type_id = type_id
	c.colour_id = colour_id
	for p in points:
		c.points.append(p.copy())
	return c


func is_equal(o: Trace) -> bool:
	if o == null or o.id != id or o.type_id != type_id or o.colour_id != colour_id or o.points.size() != points.size():
		return false
	for i in points.size():
		if not points[i].is_equal(o.points[i]):
			return false
	return true


## [[x, y, hx, hy, width], ...]; two more numbers (incoming handle) when it is not the mirror.
func to_array() -> Array:
	var out := []
	for p in points:
		var a := [p.pos.x, p.pos.y, p.handle.x, p.handle.y, p.width]
		if not p.is_symmetric():
			a.append_array([p.handle_in.x, p.handle_in.y])
		out.append(a)
	return out


## Returns null when the array is malformed.
static func from_array(p_id: int, p_type: String, a: Array) -> Trace:
	var t := Trace.new()
	t.id = p_id
	t.type_id = p_type
	for e in a:
		if typeof(e) != TYPE_ARRAY or not (e.size() == 5 or e.size() == 7):
			return null
		var p := TracePoint.make(Vector2(float(e[0]), float(e[1])), Vector2(float(e[2]), float(e[3])), float(e[4]))
		if e.size() == 7:
			p.handle_in = Vector2(float(e[5]), float(e[6]))
		t.points.append(p)
	return t
