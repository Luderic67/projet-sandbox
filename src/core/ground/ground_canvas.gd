class_name GroundCanvas
extends RefCounted
## One ground operation in progress (stroke, fill, generation). Tools write into copies of the chunks'
## weight bytes; flush() pushes them to the chunks each frame; finish() turns everything into one
## already applied, compressed GroundEditCommand (ADR-0011).

signal palette_full
signal details_full

var refused: Dictionary = {} # Vector2i -> true: chunks skipped for this operation (palette full)
var touched: Array[Vector2i] = []

var _layer: LayerData
var _label: String
var _bytes: Dictionary = {} # Vector2i -> Array (2 PackedByteArray being edited)
var _before: Dictionary = {} # Vector2i -> {"bytes", "palette", "genere_intact"}
var _dirty_frame: Dictionary = {} # Vector2i -> true
var _dirty_rect: Dictionary = {} # Vector2i -> Rect2i (cumulated)
var _details: Dictionary = {} # Vector2i -> PackedByteArray (details image being edited)
var _details_before: Dictionary = {} # Vector2i -> DetailChunk or null (copy taken when first edited)
var _trace: Dictionary = {} # Vector2i -> PackedByteArray (stroke trace being edited)
var _trace_frame: Dictionary = {} # Vector2i -> true
var _det_frame: Dictionary = {} # Vector2i -> true
var _det_rect: Dictionary = {} # Vector2i -> Rect2i (cumulated)
const ALL_SIDES := 15
const SIDE_DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const NEIGHBOR_DIRS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
		Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

var _palette_full_sent := false
var _details_full_sent := false
## Ids of the detail kinds that follow the stroke: their trace is dropped with the last of them.
var directional := PackedStringArray()
var _generator: TerrainGenerator
var _generated: Dictionary = {} # Vector2i -> true: written by write_generated or a band refresh (stays intact)
var _state_changed: Dictionary = {} # Vector2i -> sides mask (see _edge_mask)


func _init(layer: LayerData, p_label: String) -> void:
	_layer = layer
	_label = p_label


func layer() -> LayerData:
	return _layer


## The 2 byte arrays of a chunk for this operation, or [] when it is locked. A chunk absent from the layer
## is created 100 % transparent (ADR-0013); finish() removes it again if it ends empty.
func bytes_for(c: Vector2i) -> Array:
	if _bytes.has(c):
		return _bytes[c]
	var existed := _layer.has_chunk(c)
	var chunk := _layer.ensure_chunk(c)
	if chunk == null:
		return []
	_before[c] = {"bytes": chunk.read_bytes(), "palette": chunk.palette.duplicate(), "genere_intact": chunk.genere_intact,
		"existed": existed}
	_bytes[c] = chunk.read_bytes()
	touched.append(c)
	return _bytes[c]


## Slot of id in the chunk, added if needed. -1 when the palette is full (the chunk is then refused
## for the whole operation and palette_full is emitted once per canvas) or when the chunk is locked.
func ensure_slot(c: Vector2i, id: String) -> int:
	if bytes_for(c).is_empty():
		return -1
	var s := _layer.get_chunk(c).ensure_slot(id)
	if s < 0:
		refused[c] = true
		if not _palette_full_sent:
			_palette_full_sent = true
			palette_full.emit()
	return s


## Current palette of a chunk of this operation (empty when locked; an absent chunk is fully transparent).
func palette_of(c: Vector2i) -> PackedStringArray:
	var chunk := _layer.get_chunk(c)
	if chunk != null:
		return chunk.palette
	return PackedStringArray([ChunkData.TRANSPARENT]) if _layer.is_unlocked(c) else PackedStringArray()


func palette_size(c: Vector2i) -> int:
	return palette_of(c).size()


func mark_dirty(c: Vector2i, texel_rect: Rect2i) -> void:
	_dirty_frame[c] = true
	_dirty_rect[c] = _dirty_rect[c].merge(texel_rect) if _dirty_rect.has(c) else texel_rect


## The details bytes (DetailChunk.BYTES: 2 bands, ADR-0014) of a chunk for this operation: a copy of its details
## image, or zeros. Empty when the chunk is locked. Edits are handed back with mark_details_dirty().
func details_for(c: Vector2i) -> PackedByteArray:
	if _details.has(c):
		return _details[c]
	if bytes_for(c).is_empty():
		return PackedByteArray()
	_keep_details_before(c)
	var d := _layer.get_details(c)
	var bytes := PackedByteArray()
	if d != null:
		bytes = d.image.get_data()
	else:
		bytes.resize(DetailChunk.BYTES)
	_details[c] = bytes
	return bytes


## Slots of the given detail ids in c's details palette, added if needed. Empty when the chunk is locked or
## when it would need more than 8 kinds: the chunk is then refused for the whole operation, unchanged, and
## details_full is emitted once per canvas.
func detail_slots(c: Vector2i, ids: PackedStringArray) -> PackedInt32Array:
	if details_for(c).is_empty():
		return PackedInt32Array()
	var d := _layer.get_details(c)
	if d == null:
		d = DetailChunk.create()
		_layer.set_details(c, d)
	var old := d.palette.duplicate()
	var out := PackedInt32Array()
	for id in ids:
		var s := d.ensure_slot(id)
		if s < 0:
			d.palette = old
			refused[c] = true
			if not _details_full_sent:
				_details_full_sent = true
				details_full.emit()
			return PackedInt32Array()
		out.append(s)
	return out


## Slot of a detail id in c's details palette (-1: absent).
func detail_slot_of(c: Vector2i, id: String) -> int:
	var d := _layer.get_details(c)
	return d.slot_of(id) if d != null else -1


## Stores the edited details bytes of c (from details_for) and the texel rect that changed.
func mark_details_dirty(c: Vector2i, texel_rect: Rect2i, bytes: PackedByteArray) -> void:
	_details[c] = bytes
	_det_frame[c] = true
	_det_rect[c] = _det_rect[c].merge(texel_rect) if _det_rect.has(c) else texel_rect


## The stroke trace bytes (256² RGBA8, ADR-0014 §5) of a chunk for this operation: a copy, or zeros. Empty when
## the chunk is locked. Edits are handed back with mark_trace_dirty().
func trace_for(c: Vector2i) -> PackedByteArray:
	if _trace.has(c):
		return _trace[c]
	if details_for(c).is_empty():
		return PackedByteArray()
	var d := _layer.get_details(c)
	var bytes := PackedByteArray()
	if d != null and d.trace != null:
		bytes = d.trace.get_data()
	else:
		bytes.resize(DetailChunk.BAND_BYTES)
	_trace[c] = bytes
	return bytes


## The chunk has a stroke trace (being edited, or stored).
func has_trace(c: Vector2i) -> bool:
	if _trace.has(c):
		return true
	var d := _layer.get_details(c)
	return d != null and d.trace != null


func mark_trace_dirty(c: Vector2i, texel_rect: Rect2i, bytes: PackedByteArray) -> void:
	_trace[c] = bytes
	_trace_frame[c] = true
	_det_rect[c] = _det_rect[c].merge(texel_rect) if _det_rect.has(c) else texel_rect


func _keep_details_before(c: Vector2i) -> void:
	if _details_before.has(c):
		return
	var d := _layer.get_details(c)
	_details_before[c] = d.duplicate_chunk() if d != null else null


## Lets finish() refresh the seam bands of intact generated neighbours (ADR-0008).
func set_generator(g: TerrainGenerator) -> void:
	_generator = g


## The state of c changed (unlocked, locked, generated): its intact neighbours refresh their bands at finish().
func note_state_changed(c: Vector2i) -> void:
	_state_changed[c] = ALL_SIDES


## Replaces the chunk's ground with the generated terrain and its seam bands; the chunk becomes intact.
func write_generated(c: Vector2i) -> void:
	if _generator == null:
		push_error("GroundCanvas.write_generated sans générateur")
		return
	_write_banded(c)
	note_state_changed(c)
	if _details.has(c) or _layer.get_details(c) != null: # generation clears the chunk's details
		var det := details_for(c)
		if not det.is_empty():
			det.fill(0)
			mark_details_dirty(c, _full_rect(), det)
			flush()


func _write_banded(c: Vector2i) -> void:
	var b := bytes_for(c)
	if b.is_empty():
		return
	var res := _generator.banded_bytes(_layer, c)
	b[0] = res["bytes"][0]
	b[1] = res["bytes"][1]
	var chunk := _layer.get_chunk(c)
	chunk.palette = res["palette"]
	chunk.genere_intact = true
	_generated[c] = true
	mark_dirty(c, _full_rect())
	flush()


## Pushes this frame's changes to the chunks.
func flush() -> void:
	for c in _dirty_frame:
		_layer.get_chunk(c).write_bytes(_bytes[c])
		if not _det_frame.has(c):
			_layer.chunk_ground_changed.emit(c)
	_dirty_frame.clear()
	for c in _det_frame:
		var d := _layer.get_details(c)
		if d == null:
			d = DetailChunk.create()
			_layer.set_details(c, d)
		d.image.set_data(DetailChunk.N, DetailChunk.N * 2, false, Image.FORMAT_RGBA8, _details[c])
	for c in _trace_frame:
		var d := _layer.get_details(c)
		if d == null:
			d = DetailChunk.create()
			_layer.set_details(c, d)
		if d.trace == null:
			d.trace = Image.create_from_data(DetailChunk.N, DetailChunk.N, false, Image.FORMAT_RGBA8, _trace[c])
		else:
			d.trace.set_data(DetailChunk.N, DetailChunk.N, false, Image.FORMAT_RGBA8, _trace[c])
	for c in _det_frame:
		_layer.chunk_ground_changed.emit(c)
	for c in _trace_frame:
		if not _det_frame.has(c):
			_layer.chunk_ground_changed.emit(c)
	_det_frame.clear()
	_trace_frame.clear()


## Ends the operation: returns an already applied command, or null when nothing changed.
func finish() -> GroundEditCommand:
	flush()
	# Tool writes end the "intact" status; generation and band refreshes do not. Intact neighbours refresh
	# their bands only when this chunk stops being intact or its edge rows changed (ADR-0008).
	for c in touched:
		if _dirty_rect.has(c) and not _generated.has(c):
			var chunk := _layer.get_chunk(c)
			var mask := _edge_mask(_dirty_rect[c])
			if chunk.genere_intact:
				mask = ALL_SIDES
			chunk.genere_intact = false
			if mask != 0:
				_state_changed[c] = _state_changed.get(c, 0) | mask
	_refresh_intact_neighbors()
	_share_edge_types()
	var before: Array[ChunkSnapshot] = []
	var after: Array[ChunkSnapshot] = []
	for c in touched:
		var chunk := _layer.get_chunk(c)
		var b: Dictionary = _before[c]
		var details_before: DetailChunk = _details_before[c] if _details_before.has(c) else _layer.get_details(c)
		var det_packed := false
		var dnow := _layer.get_details(c)
		if _details_before.has(c) and dnow != null:
			var det_palette := dnow.palette.duplicate()
			dnow.free_unused(directional)
			det_packed = not _is_prefix(dnow.palette, det_palette)
			if dnow.palette.is_empty():
				_layer.set_details(c, null) # details without any density are not stored
		var palette_before_cleanup := chunk.palette.duplicate()
		chunk.free_unused_slots(_neighbor_edge_types(c))
		var existed: bool = b["existed"]
		var remains := not _is_empty(c)
		if not remains:
			_layer.remove_chunk(c) # an empty layer chunk is not stored (ADR-0013)
		if not existed and not remains:
			continue
		var rect: Rect2i = _dirty_rect.get(c, Rect2i())
		if _det_rect.has(c):
			rect = rect.merge(_det_rect[c]) if rect.has_area() else _det_rect[c]
		if not _is_prefix(chunk.palette, palette_before_cleanup) or det_packed or not existed or not remains:
			rect = _full_rect() # channels were packed, or the chunk appears or disappears: the whole chunk changed
		if existed and remains and not rect.has_area() and chunk.palette == b["palette"] \
				and chunk.genere_intact == b["genere_intact"]:
			continue
		if existed:
			var old := ChunkData.from_images(c, b["palette"], _image_from(b["bytes"][0]), _image_from(b["bytes"][1]))
			old.genere_intact = b["genere_intact"]
			before.append(ChunkSnapshot.capture(old, rect, details_before))
		else:
			before.append(ChunkSnapshot.capture_absent(c))
		after.append(ChunkSnapshot.capture(chunk, rect, _layer.get_details(c)) if remains else ChunkSnapshot.capture_absent(c))
		if not remains or chunk.palette != palette_before_cleanup or chunk.palette != b["palette"]:
			_layer.chunk_ground_changed.emit(c)
	if after.is_empty():
		return null
	return GroundEditCommand.new(_layer, _label, before, after)


func _refresh_intact_neighbors() -> void:
	if _generator == null:
		return
	var todo: Array[Vector2i] = []
	for c in _state_changed:
		var mask: int = _state_changed[c]
		for side in 4:
			if not (mask & (1 << side)):
				continue
			var nc: Vector2i = c + SIDE_DIRS[side]
			var chunk := _layer.get_chunk(nc)
			if chunk == null or not chunk.genere_intact or _generated.has(nc) or todo.has(nc):
				continue
			if _dirty_rect.has(nc):
				continue # written by a tool in this operation
			todo.append(nc)
	for nc in todo:
		_write_banded(nc)


## A type written on a chunk's edge must be in the neighbour's palette, or the neighbour's display border
## cannot carry it and a seam appears (ADR-0012). The neighbour gets a slot (zero weight); if its palette
## is full, the 1-texel seam is the accepted fallback (ADR-0011).
func _share_edge_types() -> void:
	for c in touched.duplicate():
		if not _dirty_rect.has(c) or _edge_mask(_dirty_rect[c]) == 0:
			continue
		var chunk := _layer.get_chunk(c)
		for d in NEIGHBOR_DIRS:
			var nchunk := _layer.get_chunk(c + d)
			if nchunk == null:
				if not _layer.in_bounds(c + d) or not _layer.is_unlocked(c + d) or chunk.edge_types(d).is_empty():
					continue
				bytes_for(c + d) # absent on this layer: created transparent to carry the slot
				nchunk = _layer.get_chunk(c + d)
			for id in chunk.edge_types(d):
				if nchunk.slot_of(id) < 0 and nchunk.palette.size() < ChunkData.MAX_PALETTE:
					bytes_for(c + d) # keeps its previous state for undo
					nchunk.ensure_slot(id)


## Types on the edges of c's 8 neighbours that face c: their slots must stay in c's palette.
func _neighbor_edge_types(c: Vector2i) -> PackedStringArray:
	var out := PackedStringArray()
	for d in NEIGHBOR_DIRS:
		var nchunk := _layer.get_chunk(c + d)
		if nchunk == null:
			continue
		for id in nchunk.edge_types(-d):
			if not out.has(id):
				out.append(id)
	return out


## Sides (bit 0 left, 1 right, 2 up, 3 down) whose edge row the texel rect touches.
static func _edge_mask(r: Rect2i) -> int:
	var n := WorldData.TEXELS_PER_CHUNK
	var m := 0
	if r.position.x <= 0: m |= 1
	if r.end.x >= n: m |= 2
	if r.position.y <= 0: m |= 4
	if r.end.y >= n: m |= 8
	return m


## Cancels the operation: every touched chunk gets back its exact previous state.
func abort() -> void:
	for c in touched:
		var chunk := _layer.get_chunk(c)
		if chunk == null:
			continue
		var b: Dictionary = _before[c]
		if not b["existed"]:
			_layer.remove_chunk(c)
			_layer.chunk_ground_changed.emit(c)
			continue
		chunk.write_bytes(b["bytes"])
		chunk.palette = b["palette"].duplicate()
		chunk.genere_intact = b["genere_intact"]
		if _details_before.has(c):
			_layer.set_details(c, _details_before[c])
		_layer.chunk_ground_changed.emit(c)
	_dirty_frame.clear()
	_det_frame.clear()


## The layer chunk holds nothing: only the transparent slot (after cleanup; a zero-weight slot kept for a
## neighbour's edge counts, ADR-0012) and no details.
func _is_empty(c: Vector2i) -> bool:
	var chunk := _layer.get_chunk(c)
	return chunk.palette == PackedStringArray([ChunkData.TRANSPARENT]) and _layer.get_details(c) == null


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
