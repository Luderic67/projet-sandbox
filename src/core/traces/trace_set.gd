class_name TraceSet
extends RefCounted
## The traces of one layer (ADR-0020 §2), indexed by id and by the chunks their bounds touch. Changes go
## through LayerData (add_trace, remove_trace, replace_trace), which emits trace_changed.

var _traces: Dictionary = {} # id -> Trace
var _bounds: Dictionary = {} # id -> Rect2
var _by_chunk: Dictionary = {} # Vector2i -> Dictionary(id -> true)


func add(t: Trace) -> void:
	if _traces.has(t.id):
		remove(t.id)
	_traces[t.id] = t
	var b := TraceGeometry.bounds(t)
	_bounds[t.id] = b
	for c in _chunks_of(b):
		if not _by_chunk.has(c):
			_by_chunk[c] = {}
		_by_chunk[c][t.id] = true


## The removed trace, null when absent.
func remove(id: int) -> Trace:
	var t: Trace = _traces.get(id)
	if t == null:
		return null
	for c in _chunks_of(_bounds[id]):
		if _by_chunk.has(c):
			_by_chunk[c].erase(id)
			if _by_chunk[c].is_empty():
				_by_chunk.erase(c)
	_traces.erase(id)
	_bounds.erase(id)
	return t


func get_trace(id: int) -> Trace:
	return _traces.get(id)


func has(id: int) -> bool:
	return _traces.has(id)


## Bounds as indexed (empty below two points).
func bounds_of(id: int) -> Rect2:
	return _bounds.get(id, Rect2())


func count() -> int:
	return _traces.size()


func is_empty() -> bool:
	return _traces.is_empty()


## Sorted by id.
func all() -> Array[Trace]:
	var ids := _traces.keys()
	ids.sort()
	var out: Array[Trace] = []
	for id in ids:
		out.append(_traces[id])
	return out


## Traces whose bounds touch the chunk.
func in_chunk(c: Vector2i) -> Array[Trace]:
	var out: Array[Trace] = []
	for id in _by_chunk.get(c, {}):
		out.append(_traces[id])
	return out


## Traces whose bounds intersect r.
func in_rect(r: Rect2) -> Array[Trace]:
	var seen := {}
	var out: Array[Trace] = []
	for c in _chunks_of(r):
		for id in _by_chunk.get(c, {}):
			if not seen.has(id) and (_bounds[id] as Rect2).intersects(r):
				seen[id] = true
				out.append(_traces[id])
	return out


static func _chunks_of(r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if r.size == Vector2.ZERO:
		return out
	var a := WorldData.chunk_coord_at(r.position)
	var b := WorldData.chunk_coord_at(r.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			out.append(Vector2i(x, y))
	return out
