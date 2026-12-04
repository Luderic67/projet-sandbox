class_name GroundMarks
extends RefCounted
## How a ground type receives the marks pressed into it (ADR-0014 §2): depth of the hollow, shadow tint,
## edge softness (world units), rim brightening, chance of water in a hollow.

var depth := 0.68
var shadow := Color("#bdab9e")
var soft := 0.05
var rim := 0.10
var water := 0.0


## The terre battue values, used by a type without a "marques" object.
static func default_marks() -> GroundMarks:
	return GroundMarks.new()


## From the JSON object "marques"; a missing or invalid field keeps the default value.
static func from_dict(d: Dictionary) -> GroundMarks:
	var m := GroundMarks.new()
	m.depth = _num(d.get("profondeur"), m.depth, 0.0, 1.0)
	m.soft = _num(d.get("flou"), m.soft, 0.0, 4.0)
	m.rim = _num(d.get("bourrelet"), m.rim, 0.0, 1.0)
	m.water = _num(d.get("eau"), m.water, 0.0, 1.0)
	var s = d.get("ombre")
	if typeof(s) == TYPE_STRING and Color.html_is_valid(s):
		m.shadow = Color(s)
	return m


## (depth, soft, rim, water), as sent to the shader.
func params() -> Vector4:
	return Vector4(depth, soft, rim, water)


static func _num(v, fallback: float, lo: float, hi: float) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return fallback
	return clampf(float(v), lo, hi)
