class_name WorldData
extends RefCounted
## The world (ADR-0003, ADR-0013): its unlocked chunks, and its landscape layers from bottom to top,
## grouped in optional folders. Locked chunks hold no data (ADR-0008).

signal chunk_unlocked(coord: Vector2i)
signal chunk_locked(coord: Vector2i)
## The stack changed: layers or folders added, removed, moved, or their settings changed.
signal layers_changed
## A layer chunk's weights, palette or details changed (relay of LayerData.chunk_ground_changed).
signal layer_chunk_changed(layer_id: int, coord: Vector2i)
## A decor element of a layer was added, changed or removed (relay of LayerData.decor_changed).
signal layer_decor_changed(layer_id: int, id: int)
## A trace of a layer was added, changed or removed (relay of LayerData.trace_changed).
signal layer_trace_changed(layer_id: int, id: int)
## The lakes of a layer chunk changed (relay of LayerData.chunk_water_changed).
signal layer_water_changed(layer_id: int, c: Vector2i, area: Rect2)
## The races of the world changed: added, removed, renamed or edited (ADR-0016).
signal races_changed
## The height of the ground changed inside the rectangle (ADR-0022), also while a stroke is in progress (the view).
signal height_changed(area: Rect2)
## Same, once the stroke is over, or after an undo: what follows the ground (navigation, arrival) updates here.
signal height_settled(area: Rect2)

const CHUNK_SIZE := 1024
const TEXELS_PER_CHUNK := 256
const TEXEL_SIZE := 4
const MAX_CHUNKS := 16
const START_UNLOCKED := 4

var world_name := ""
var world_seed := 0
## Bottom to top.
var layers: Array[LayerData] = []
var folders: Array[LayerFolder] = []
## The peoples of the world, in list order (ADR-0016).
var races: Array[RaceDef] = []
## The adventurers and the game clock (ADR-0017).
var sim := SimState.new()

var _unlocked: Dictionary = {} # Vector2i -> true
var _heights := {} # Vector2i -> HeightChunk, one per unlocked chunk
var _next_layer_id := 1
var _next_folder_id := 1
var _next_decor_id := 1
var _next_trace_id := 1
var _trace_relays := {} # LayerData -> Callable
var _water_relays := {} # LayerData -> Callable
var _next_race_id := 1
var _relays: Dictionary = {} # LayerData -> Callable
var _decor_relays: Dictionary = {} # LayerData -> Callable


## Unlocks the 4 × 4 chunks at the centre, at the given ground height (firm ground by default); no layer.
static func create_new(p_name: String, p_seed: int, height := HeightMath.LAND) -> WorldData:
	var w := WorldData.new()
	w.world_name = p_name
	w.world_seed = p_seed
	var start := (MAX_CHUNKS - START_UNLOCKED) / 2
	for y in range(start, start + START_UNLOCKED):
		for x in range(start, start + START_UNLOCKED):
			w._unlocked[Vector2i(x, y)] = true
			w._heights[Vector2i(x, y)] = HeightChunk.create(Vector2i(x, y), height)
	return w


## An integer is kept as is; empty text gives a random seed; any other text gives its hash.
static func parse_seed(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		randomize()
		return randi()
	if t.is_valid_int():
		return t.to_int()
	return t.hash()


static func chunk_coord_at(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / CHUNK_SIZE), floori(world_pos.y / CHUNK_SIZE))


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < MAX_CHUNKS and c.y < MAX_CHUNKS


## The 4 neighbours inside the world, in order left, right, up, down.
func neighbors4(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if in_bounds(c + d):
			out.append(c + d)
	return out


func is_unlocked(c: Vector2i) -> bool:
	return _unlocked.has(c)


func can_unlock(c: Vector2i) -> bool:
	return in_bounds(c) and not is_unlocked(c)


## Returns false and does nothing when the chunk cannot be unlocked.
func unlock_chunk(c: Vector2i) -> bool:
	if not can_unlock(c):
		return false
	_unlocked[c] = true
	_heights[c] = HeightChunk.create(c, HeightMath.OCEAN)
	chunk_unlocked.emit(c)
	return true


func lock_chunk(c: Vector2i) -> void:
	if _unlocked.erase(c):
		_heights.erase(c)
		chunk_locked.emit(c)


## Used by the loader: no signal.
func add_unlocked(c: Vector2i) -> void:
	_unlocked[c] = true
	_heights[c] = HeightChunk.create(c, HeightMath.OCEAN)


# --- Height of the ground (ADR-0022) ----------------------------------------------------------------------

## Null on a locked chunk.
func get_height(c: Vector2i) -> HeightChunk:
	return _heights.get(c)


## Replaces the height of an unlocked chunk. No signal: call notify_height() once everything is in place.
func set_height(c: Vector2i, h: HeightChunk) -> void:
	if _unlocked.has(c):
		_heights[c] = h


func notify_height(area: Rect2) -> void:
	height_changed.emit(area)
	height_settled.emit(area)


static func chunk_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)


## Sorted by y, then x.
func unlocked_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_unlocked.keys())
	out.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


func world_rect() -> Rect2:
	var size := float(MAX_CHUNKS * CHUNK_SIZE)
	return Rect2(0, 0, size, size)


# --- Layers -----------------------------------------------------------------------------------------

## Growing counter, never reused (also past the ids of a loaded world).
func new_layer_id() -> int:
	_next_layer_id += 1
	return _next_layer_id - 1


func new_folder_id() -> int:
	_next_folder_id += 1
	return _next_folder_id - 1


## Growing counter of decor element ids, never reused (ADR-0015).
func new_decor_id() -> int:
	_next_decor_id += 1
	return _next_decor_id - 1


func new_trace_id() -> int:
	_next_trace_id += 1
	return _next_trace_id - 1


func next_trace_id() -> int:
	return _next_trace_id


func reserve_trace_ids(max_id: int) -> void:
	_next_trace_id = maxi(_next_trace_id, max_id + 1)


func reserve_decor_ids(max_id: int) -> void:
	_next_decor_id = maxi(_next_decor_id, max_id + 1)


## The loader keeps the counters above the ids it read.
func reserve_ids(max_layer_id: int, max_folder_id: int) -> void:
	_next_layer_id = maxi(_next_layer_id, max_layer_id + 1)
	_next_folder_id = maxi(_next_folder_id, max_folder_id + 1)


func layer_by_id(id: int) -> LayerData:
	for l in layers:
		if l.id == id:
			return l
	return null


## -1 when absent.
func layer_index(id: int) -> int:
	for i in layers.size():
		if layers[i].id == id:
			return i
	return -1


func folder_by_id(id: int) -> LayerFolder:
	for f in folders:
		if f.id == id:
			return f
	return null


## The layer and its folder are visible.
func layer_visible(l: LayerData) -> bool:
	if not l.visible:
		return false
	var f := folder_by_id(l.folder_id)
	return f == null or f.visible


## The layer or its folder is locked.
func layer_locked(l: LayerData) -> bool:
	if l.locked:
		return true
	var f := folder_by_id(l.folder_id)
	return f != null and f.locked


## Replaces the stack (layers bottom to top, folders), reconnects the chunk relays and emits layers_changed.
func set_stack(p_layers: Array[LayerData], p_folders: Array[LayerFolder]) -> void:
	for l in _relays:
		if is_instance_valid(l) and l.chunk_ground_changed.is_connected(_relays[l]):
			l.chunk_ground_changed.disconnect(_relays[l])
	for l in _decor_relays:
		if is_instance_valid(l) and l.decor_changed.is_connected(_decor_relays[l]):
			l.decor_changed.disconnect(_decor_relays[l])
	for l in _trace_relays:
		if is_instance_valid(l) and l.trace_changed.is_connected(_trace_relays[l]):
			l.trace_changed.disconnect(_trace_relays[l])
	_relays.clear()
	_decor_relays.clear()
	_trace_relays.clear()
	for l in _water_relays:
		if is_instance_valid(l) and l.chunk_water_changed.is_connected(_water_relays[l]):
			l.chunk_water_changed.disconnect(_water_relays[l])
	_water_relays.clear()
	layers = p_layers.duplicate()
	folders = p_folders.duplicate()
	for l in layers:
		var relay := _relay.bind(l.id)
		l.chunk_ground_changed.connect(relay)
		_relays[l] = relay
		var decor_relay := _relay_decor.bind(l.id)
		l.decor_changed.connect(decor_relay)
		_decor_relays[l] = decor_relay
		var trace_relay := _relay_trace.bind(l.id)
		l.trace_changed.connect(trace_relay)
		_trace_relays[l] = trace_relay
		var water_relay := _relay_water.bind(l.id)
		l.chunk_water_changed.connect(water_relay)
		_water_relays[l] = water_relay
	layers_changed.emit()


## "Calque N" with the smallest free N >= 1.
func default_layer_name() -> String:
	var names := {}
	for l in layers:
		names[l.name] = true
	return _first_free("Calque %d", names)


func default_folder_name() -> String:
	var names := {}
	for f in folders:
		names[f.name] = true
	return _first_free("Dossier %d", names)


static func _first_free(pattern: String, taken: Dictionary) -> String:
	var n := 1
	while taken.has(pattern % n):
		n += 1
	return pattern % n


func _relay(c: Vector2i, layer_id: int) -> void:
	layer_chunk_changed.emit(layer_id, c)


func _relay_decor(id: int, layer_id: int) -> void:
	layer_decor_changed.emit(layer_id, id)


func _relay_trace(id: int, layer_id: int) -> void:
	layer_trace_changed.emit(layer_id, id)


func _relay_water(c: Vector2i, area: Rect2, layer_id: int) -> void:
	layer_water_changed.emit(layer_id, c, area)


# --- Races (ADR-0016) -----------------------------------------------------------------------------------

func new_race_id() -> int:
	var id := _next_race_id
	_next_race_id += 1
	return id


## Ids handed out afterwards are above max_id (after loading).
func reserve_race_ids(max_id: int) -> void:
	_next_race_id = maxi(_next_race_id, max_id + 1)


func race_by_id(id: int) -> RaceDef:
	for r in races:
		if r.id == id:
			return r
	return null


func race_name_taken(race_name: String, except_id := -1) -> bool:
	for r in races:
		if r.name == race_name and r.id != except_id:
			return true
	return false

