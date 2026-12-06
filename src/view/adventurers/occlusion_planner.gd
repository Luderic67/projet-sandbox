class_name OcclusionPlanner
extends RefCounted
## Characters passing behind the decor (ADR-0017 §5). The decor is drawn once, under every character; the elements
## that overlap a character and stand lower than its foot (« occluders ») are drawn again, in the right place among
## the characters: the result is a list of runs, sorted by the y of the foot, of characters and of occluders.

## How far an element's drawing may reach from its foot (the cell of the largest element at its largest size).
const REACH := 256.0


## bodies: the individuals in drawing order, {key_y: float, rect: Rect2}. Returns runs {kind: "corps", from, to}
## (body indices, to excluded) and {kind: "decor", items: [{layer_id, id}]}, in drawing order.
static func plan(bodies: Array[Dictionary], decor_view: DecorView, world: WorldData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if bodies.is_empty():
		return out
	var entries: Array = [] # [y, 0 body / 1 decor, payload]
	for i in bodies.size():
		entries.append([float(bodies[i]["key_y"]), 0, i])
	if decor_view != null and world != null:
		var all: Rect2 = bodies[0]["rect"]
		for b in bodies:
			all = all.merge(b["rect"])
		var area := all.grow(REACH)
		for l in world.layers:
			if not world.layer_visible(l):
				continue
			for it in l.decor.in_rect(area):
				var inst := decor_view.item_instance(l.id, it.id)
				if inst.is_empty():
					continue
				var box := _box(inst["transform"])
				for b in bodies:
					if it.pos.y > float(b["key_y"]) and box.intersects(b["rect"]):
						entries.append([it.pos.y, 1, {"layer_id": l.id, "id": it.id}])
						break
	entries.sort_custom(_before)
	for e in entries:
		var last: Dictionary = out[out.size() - 1] if not out.is_empty() else {}
		if e[1] == 0:
			if not last.is_empty() and last["kind"] == "corps" and last["to"] == e[2]:
				last["to"] = e[2] + 1
			else:
				out.append({"kind": "corps", "from": e[2], "to": e[2] + 1})
		else:
			if not last.is_empty() and last["kind"] == "decor":
				last["items"].append(e[2])
			else:
				out.append({"kind": "decor", "items": [e[2]]})
	return out


static func _before(u: Array, v: Array) -> bool:
	if u[0] != v[0]:
		return u[0] < v[0]
	if u[1] != v[1]:
		return u[1] < v[1]
	return u[1] == 0 and u[2] < v[2]


## The world box of an element's drawing cell.
static func _box(t: Transform2D) -> Rect2:
	var h := DecorAtlas.CELL / 2.0
	var r := Rect2(t * Vector2(-h, -h), Vector2.ZERO)
	for c in [Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
		r = r.expand(t * c)
	return r
