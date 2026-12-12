class_name WaterChoice
extends RefCounted
## What the player chose for a whole water body (ADR-0022 §4): the body is the one holding the anchor.

var anchor := Vector2.ZERO
## "" = let the game guess (sea or lake).
var type_id := ""
## "" = the default colour of the type.
var colour_id := ""


static func make(p_anchor: Vector2, p_type: String, p_colour: String) -> WaterChoice:
	var c := WaterChoice.new()
	c.anchor = p_anchor
	c.type_id = p_type
	c.colour_id = p_colour
	return c


func copy() -> WaterChoice:
	return make(anchor, type_id, colour_id)


func is_equal(o: WaterChoice) -> bool:
	return o != null and o.anchor == anchor and o.type_id == type_id and o.colour_id == colour_id


static func copy_all(list: Array) -> Array[WaterChoice]:
	var out: Array[WaterChoice] = []
	for c in list:
		out.append(c.copy())
	return out


static func same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal(b[i]):
			return false
	return true
