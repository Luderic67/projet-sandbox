class_name LayerData
extends RefCounted
## A landscape layer (ADR-0013). Sparse: it only stores the chunks where it holds something. A layer chunk
## is a palier-1 ChunkData whose palette may hold the reserved type ChunkData.TRANSPARENT, plus an
## optional details image (RGBA8 256², one detail kind per channel: 7-bit density, 1 distribution bit).
## Exposes the chunk API the palier-1 tools used on WorldData, so they work on a layer unchanged.

## Weights, palette or details of a layer chunk changed (paint, undo, generation, load).
signal chunk_ground_changed(c: Vector2i)
## A decor element was added, changed or removed (ADR-0015).
signal decor_changed(id: int)
## A trace was added, changed or removed (ADR-0020).
signal trace_changed(id: int)
## The lakes of a chunk changed (ADR-0020).
## area: the part of the chunk that changed (the whole chunk, or a brush stroke's reach).
signal chunk_water_changed(c: Vector2i, area: Rect2)

var id := -1
var name := ""
var visible := true
var locked := false
var opacity := 1.0
var folder_id := -1

var _world_ref: WeakRef # the world holds its layers: a strong reference back would leak both
var _chunks: Dictionary = {} # Vector2i -> ChunkData
var _details: Dictionary = {} # Vector2i -> DetailChunk (ADR-0014)
var _water: Dictionary = {} # Vector2i -> WaterChunk (ADR-0020)
## Decor elements of the layer (ADR-0015). Read freely; change through add_decor, remove_decor, replace_decor.
var decor := DecorSet.new()
## Rivers, roads and footpaths of the layer (ADR-0020). Change through add_trace, remove_trace, replace_trace.
var traces := TraceSet.new()


func _init(world: WorldData, p_id: int, p_name: String) -> void:
	_world_ref = weakref(world)
	id = p_id
	name = p_name


func world() -> WorldData:
	return _world_ref.get_ref()


func get_chunk(c: Vector2i) -> ChunkData:
	return _chunks.get(c)


func has_chunk(c: Vector2i) -> bool:
	return _chunks.has(c)


func is_unlocked(c: Vector2i) -> bool:
	return world().is_unlocked(c)


func in_bounds(c: Vector2i) -> bool:
	return world().in_bounds(c)


func neighbors4(c: Vector2i) -> Array[Vector2i]:
	return world().neighbors4(c)


## The chunk at c, created 100 % transparent when absent. Null when c is locked.
func ensure_chunk(c: Vector2i) -> ChunkData:
	if _chunks.has(c):
		return _chunks[c]
	if not world().is_unlocked(c):
		return null
	var chunk := ChunkData.create_blank(c, ChunkData.TRANSPARENT)
	_chunks[c] = chunk
	return chunk


func set_chunk(chunk: ChunkData) -> void:
	_chunks[chunk.coord] = chunk


## Removes the chunk and its details.
func remove_chunk(c: Vector2i) -> void:
	_chunks.erase(c)
	_details.erase(c)


## Sorted by y, then x.
func chunk_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_chunks.keys())
	out.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


func get_details(c: Vector2i) -> DetailChunk:
	return _details.get(c)


## null removes the chunk's details.
func set_details(c: Vector2i, d: DetailChunk) -> void:
	if d == null:
		_details.erase(c)
	else:
		_details[c] = d


## Adds (or replaces) the element, stored as given.
func add_decor(item: DecorItem) -> void:
	decor.add(item)
	decor_changed.emit(item.id)


## The removed element, null when absent.
func remove_decor(id: int) -> DecorItem:
	var item := decor.remove(id)
	if item != null:
		decor_changed.emit(id)
	return item


## Replaces the element with the same id (moved, turned, recoloured...).
func replace_decor(item: DecorItem) -> void:
	add_decor(item)


func get_water(c: Vector2i) -> WaterChunk:
	return _water.get(c)


## null removes the chunk's lakes. Emits chunk_water_changed, unless notify is false (the brush adds an empty chunk,
## then signals what it painted).
func set_water(c: Vector2i, w: WaterChunk, notify := true) -> void:
	if w == null:
		if not _water.has(c):
			return
		_water.erase(c)
	else:
		_water[c] = w
	if notify:
		chunk_water_changed.emit(c, Rect2(Vector2(c) * WorldData.CHUNK_SIZE, Vector2.ONE * WorldData.CHUNK_SIZE))


## Sorted by y, then x.
func water_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_water.keys())
	out.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


## Adds (or replaces) the trace, stored as given.
func add_trace(t: Trace) -> void:
	traces.add(t)
	trace_changed.emit(t.id)


## The removed trace, null when absent.
func remove_trace(id: int) -> Trace:
	var t := traces.remove(id)
	if t != null:
		trace_changed.emit(id)
	return t


func replace_trace(t: Trace) -> void:
	add_trace(t)


func props() -> Dictionary:
	return {"name": name, "visible": visible, "locked": locked, "opacity": opacity, "folder_id": folder_id}


func set_props(d: Dictionary) -> void:
	name = d["name"]
	visible = d["visible"]
	locked = d["locked"]
	opacity = d["opacity"]
	folder_id = d["folder_id"]


## Deep copy of the chunks and details under another id and name (same settings).
func duplicate_as(new_id: int, new_name: String) -> LayerData:
	var l := LayerData.new(world(), new_id, new_name)
	l.set_props(props())
	l.name = new_name
	for c in _chunks:
		var src: ChunkData = _chunks[c]
		var ch := ChunkData.from_images(c, src.palette.duplicate(), src.ground[0].duplicate(), src.ground[1].duplicate())
		ch.genere_intact = src.genere_intact
		l._chunks[c] = ch
	for c in _details:
		l._details[c] = (_details[c] as DetailChunk).duplicate_chunk()
	for it in decor.all():
		var copy := it.copy()
		copy.id = world().new_decor_id()
		l.decor.add(copy)
	for c in _water:
		l._water[c] = WaterChunk.from_bytes(c, (_water[c] as WaterChunk).bytes())
	for t in traces.all():
		var tc := t.copy()
		tc.id = world().new_trace_id()
		l.traces.add(tc)
	return l
