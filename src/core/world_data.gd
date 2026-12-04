class_name WorldData
extends RefCounted
## The world: its chunks and constants (ADR-0003). Locked chunks hold no data (ADR-0008).

signal chunk_unlocked(coord: Vector2i)
signal chunk_locked(coord: Vector2i)
## Emitted when the ground weights or palette of an unlocked chunk changed (paint, undo, generation).
signal chunk_ground_changed(coord: Vector2i)

const CHUNK_SIZE := 1024
const TEXELS_PER_CHUNK := 256
const TEXEL_SIZE := 4
const MAX_CHUNKS := 16
const START_UNLOCKED := 4

var world_name := ""
var world_seed := 0
var _chunks: Dictionary = {} # Vector2i -> ChunkData


static func create_new(p_name: String, p_seed: int, ground_id: String) -> WorldData:
	var w := WorldData.new()
	w.world_name = p_name
	w.world_seed = p_seed
	var start := (MAX_CHUNKS - START_UNLOCKED) / 2
	for y in range(start, start + START_UNLOCKED):
		for x in range(start, start + START_UNLOCKED):
			w.add_chunk(ChunkData.create_blank(Vector2i(x, y), ground_id))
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
	return _chunks.has(c)


func can_unlock(c: Vector2i) -> bool:
	return in_bounds(c) and not is_unlocked(c)


## Unlocks a blank chunk. Returns null and does nothing when the chunk cannot be unlocked.
func unlock_chunk(c: Vector2i, ground_id: String) -> ChunkData:
	if not can_unlock(c):
		return null
	var chunk := ChunkData.create_blank(c, ground_id)
	_chunks[c] = chunk
	chunk_unlocked.emit(c)
	return chunk


func lock_chunk(c: Vector2i) -> void:
	if _chunks.erase(c):
		chunk_locked.emit(c)


## Used by the loader: adds a chunk without emitting signals.
func add_chunk(chunk: ChunkData) -> void:
	_chunks[chunk.coord] = chunk


func get_chunk(c: Vector2i) -> ChunkData:
	return _chunks.get(c)


## Sorted by y, then x.
func unlocked_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_chunks.keys())
	out.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


func world_rect() -> Rect2:
	var size := float(MAX_CHUNKS * CHUNK_SIZE)
	return Rect2(0, 0, size, size)
