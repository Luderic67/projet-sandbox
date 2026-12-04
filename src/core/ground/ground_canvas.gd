class_name GroundCanvas
extends RefCounted
## One ground operation in progress (stroke, fill, generation). Tools write into copies of the chunks'
## weight bytes; flush() pushes them to the chunks each frame; finish() turns everything into one
## already applied, compressed GroundEditCommand (ADR-0011).

signal palette_full

var refused: Dictionary = {} # Vector2i -> true: chunks skipped for this operation (palette full)
var touched: Array[Vector2i] = []

var _world: WorldData
var _label: String
var _bytes: Dictionary = {} # Vector2i -> Array (2 PackedByteArray being edited)
var _before: Dictionary = {} # Vector2i -> {"bytes", "palette", "genere_intact"}
var _dirty_frame: Dictionary = {} # Vector2i -> true
var _dirty_rect: Dictionary = {} # Vector2i -> Rect2i (cumulated)
var _palette_full_sent := false
var _generator: TerrainGenerator
var _generated: Dictionary = {} # Vector2i -> true: written by write_generated or a band refresh (stays intact)
var _state_changed: Dictionary = {} # Vector2i -> true


func _init(world: WorldData, p_label: String) -> void:
	_world = world
	_label = p_label


func world() -> WorldData:
	return _world


## The 2 byte arrays of a chunk for this operation, or [] when it is locked.
func bytes_for(c: Vector2i) -> Array:
	if _bytes.has(c):
		return _bytes[c]
	var chunk := _world.get_chunk(c)
	if chunk == null:
		return []
	_before[c] = {"bytes": chunk.read_bytes(), "palette": chunk.palette.duplicate(), "genere_intact": chunk.genere_intact}
	_bytes[c] = chunk.read_bytes()
	touched.append(c)
	return _bytes[c]


## Slot of id in the chunk, added if needed. -1 when the palette is full (the chunk is then refused
## for the whole operation and palette_full is emitted once per canvas) or when the chunk is locked.
func ensure_slot(c: Vector2i, id: String) -> int:
	if bytes_for(c).is_empty():
		return -1
	var s := _world.get_chunk(c).ensure_slot(id)
	if s < 0:
		refused[c] = true
		if not _palette_full_sent:
			_palette_full_sent = true
			palette_full.emit()
	return s


## Current palette of a chunk of this operation (empty when locked).
func palette_of(c: Vector2i) -> PackedStringArray:
	var chunk := _world.get_chunk(c)
	return chunk.palette if chunk != null else PackedStringArray()


func palette_size(c: Vector2i) -> int:
	return palette_of(c).size()


func mark_dirty(c: Vector2i, texel_rect: Rect2i) -> void:
	_dirty_frame[c] = true
	_dirty_rect[c] = _dirty_rect[c].merge(texel_rect) if _dirty_rect.has(c) else texel_rect


## Lets finish() refresh the seam bands of intact generated neighbours (ADR-0008).
func set_generator(g: TerrainGenerator) -> void:
	_generator = g


## The state of c changed (unlocked, locked, generated): its intact neighbours refresh their bands at finish().
func note_state_changed(c: Vector2i) -> void:
	_state_changed[c] = true


## Replaces the chunk's ground with the generated terrain and its seam bands; the chunk becomes intact.
func write_generated(c: Vector2i) -> void:
	if _generator == null:
		push_error("GroundCanvas.write_generated sans générateur")
		return
	_write_banded(c)
	note_state_changed(c)


func _write_banded(c: Vector2i) -> void:
	var b := bytes_for(c)
	if b.is_empty():
		return
	var res := _generator.banded_bytes(_world, c)
	b[0] = res["bytes"][0]
	b[1] = res["bytes"][1]
	var chunk := _world.get_chunk(c)
	chunk.palette = res["palette"]
	chunk.genere_intact = true
	_generated[c] = true
	mark_dirty(c, _full_rect())
	flush()


## Pushes this frame's changes to the chunks.
func flush() -> void:
	for c in _dirty_frame:
		_world.get_chunk(c).write_bytes(_bytes[c])
		_world.chunk_ground_changed.emit(c)
	_dirty_frame.clear()


## Ends the operation: returns an already applied command, or null when nothing changed.
func finish() -> GroundEditCommand:
	flush()
	# Tool writes end the "intact" status; generation and band refreshes do not.
	for c in touched:
		if _dirty_rect.has(c) and not _generated.has(c):
			_world.get_chunk(c).genere_intact = false
			_state_changed[c] = true
	_refresh_intact_neighbors()
	var before: Array[ChunkSnapshot] = []
	var after: Array[ChunkSnapshot] = []
	for c in touched:
		var chunk := _world.get_chunk(c)
		var b: Dictionary = _before[c]
		var palette_before_cleanup := chunk.palette.duplicate()
		chunk.free_unused_slots()
		var rect: Rect2i = _dirty_rect.get(c, Rect2i())
		if not _is_prefix(chunk.palette, palette_before_cleanup):
			rect = _full_rect() # channels were packed: the whole chunk changed
		if not rect.has_area() and chunk.palette == b["palette"] and chunk.genere_intact == b["genere_intact"]:
			continue
		var old := ChunkData.from_images(c, b["palette"], _image_from(b["bytes"][0]), _image_from(b["bytes"][1]))
		old.genere_intact = b["genere_intact"]
		before.append(ChunkSnapshot.capture(old, rect))
		after.append(ChunkSnapshot.capture(chunk, rect))
		if palette_before_cleanup != chunk.palette:
			_world.chunk_ground_changed.emit(c)
	if after.is_empty():
		return null
	return GroundEditCommand.new(_world, _label, before, after)


func _refresh_intact_neighbors() -> void:
	if _generator == null:
		return
	var todo: Array[Vector2i] = []
	for c in _state_changed:
		for nc in _world.neighbors4(c):
			var chunk := _world.get_chunk(nc)
			if chunk == null or not chunk.genere_intact or _generated.has(nc) or todo.has(nc):
				continue
			if _dirty_rect.has(nc):
				continue # written by a tool in this operation
			todo.append(nc)
	for nc in todo:
		_write_banded(nc)


## Cancels the operation: every touched chunk gets back its exact previous state.
func abort() -> void:
	for c in touched:
		var chunk := _world.get_chunk(c)
		if chunk == null:
			continue
		var b: Dictionary = _before[c]
		chunk.write_bytes(b["bytes"])
		chunk.palette = b["palette"].duplicate()
		chunk.genere_intact = b["genere_intact"]
		_world.chunk_ground_changed.emit(c)
	_dirty_frame.clear()


static func _is_prefix(short: PackedStringArray, long: PackedStringArray) -> bool:
	if short.size() > long.size():
		return false
	for i in short.size():
		if short[i] != long[i]:
			return false
	return true


static func _full_rect() -> Rect2i:
	return Rect2i(0, 0, WorldData.TEXELS_PER_CHUNK, WorldData.TEXELS_PER_CHUNK)


static func _image_from(bytes: PackedByteArray) -> Image:
	var n := WorldData.TEXELS_PER_CHUNK
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)
