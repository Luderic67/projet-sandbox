class_name DecorSet
extends RefCounted
## The decor elements of one layer (ADR-0015 §1), indexed by id and by the chunk of their foot.
## Changes go through LayerData (add_decor, remove_decor, replace_decor), which emits decor_changed.

var _items: Dictionary = {} # id -> DecorItem
var _by_chunk: Dictionary = {} # Vector2i -> Dictionary(id -> true)


func add(item: DecorItem) -> void:
	if _items.has(item.id):
		remove(item.id)
	_items[item.id] = item
	var c := WorldData.chunk_coord_at(item.pos)
	if not _by_chunk.has(c):
		_by_chunk[c] = {}
	_by_chunk[c][item.id] = true


## The removed element, null when absent.
func remove(id: int) -> DecorItem:
	var item: DecorItem = _items.get(id)
	if item == null:
		return null
	_items.erase(id)
	var c := WorldData.chunk_coord_at(item.pos)
	if _by_chunk.has(c):
		_by_chunk[c].erase(id)
		if _by_chunk[c].is_empty():
			_by_chunk.erase(c)
	return item


func get_item(id: int) -> DecorItem:
	return _items.get(id)


func has(id: int) -> bool:
	return _items.has(id)


## Sorted.
func ids() -> PackedInt32Array:
	var out := PackedInt32Array(_items.keys())
	out.sort()
	return out


func count() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()


## Elements whose foot is in the chunk.
func in_chunk(c: Vector2i) -> Array[DecorItem]:
	var out: Array[DecorItem] = []
	for id in _by_chunk.get(c, {}):
		out.append(_items[id])
	return out


## Elements whose foot is in the rectangle.
func in_rect(r: Rect2) -> Array[DecorItem]:
	var out: Array[DecorItem] = []
	var r0 := WorldData.chunk_coord_at(r.position)
	var r1 := WorldData.chunk_coord_at(r.end)
	for cy in range(r0.y, r1.y + 1):
		for cx in range(r0.x, r1.x + 1):
			for id in _by_chunk.get(Vector2i(cx, cy), {}):
				var it: DecorItem = _items[id]
				if r.has_point(it.pos):
					out.append(it)
	return out


## Elements whose foot is within radius of p.
func in_circle(p: Vector2, radius: float) -> Array[DecorItem]:
	var out: Array[DecorItem] = []
	for it in in_rect(Rect2(p - Vector2(radius, radius), Vector2(radius, radius) * 2.0)):
		if it.pos.distance_to(p) <= radius:
			out.append(it)
	return out


## True when an element's foot is closer than dist to p.
func any_within(p: Vector2, dist: float) -> bool:
	for it in in_rect(Rect2(p - Vector2(dist, dist), Vector2(dist, dist) * 2.0)):
		if it.pos.distance_to(p) < dist:
			return true
	return false


## The element in front under p: among those whose mass circle (rayon × taille) contains p, the lowest foot.
## -1 when none.
func pick(p: Vector2, registry: DecorTypeRegistry) -> int:
	var reach := 0.0
	for d in registry.defs():
		reach = maxf(reach, d.rayon)
	reach *= DecorItem.MAX_TAILLE
	var best: DecorItem = null
	for it in in_circle(p, reach):
		var d := registry.get_def(it.type_id)
		var r := (d.rayon if d != null else 8.0) * it.taille
		if it.pos.distance_to(p) > r:
			continue
		if best == null or it.pos.y > best.pos.y or (it.pos.y == best.pos.y and it.id > best.id):
			best = it
	return best.id if best != null else -1


## All the elements, sorted by id.
func all() -> Array[DecorItem]:
	var out: Array[DecorItem] = []
	for id in ids():
		out.append(_items[id])
	return out
