class_name HeightTextures
extends Node
## The height of the ground on the GPU (ADR-0022 §3 and §5): one L8 texture per unlocked chunk, with a border taken
## from its neighbours (or its own edge repeated on a locked side). The ground shader reads it to show the sand under
## the shores, the water shader to draw the water. A change re-sends the chunks of the changed area, once per frame.

const BORDER := 12
const N := HeightChunk.N
const SIZE := N + 2 * BORDER

## Textures sent (tests, debugging).
var sent := 0

var _world: WorldData
var _tex := {} # Vector2i -> ImageTexture
var _dirty := {} # Vector2i -> true


func bind(world: WorldData) -> void:
	if _world != null:
		_world.height_changed.disconnect(_on_height)
		_world.chunk_unlocked.disconnect(_on_lock)
		_world.chunk_locked.disconnect(_on_lock)
	_world = world
	_tex.clear()
	_dirty.clear()
	_world.height_changed.connect(_on_height)
	_world.chunk_unlocked.connect(_on_lock)
	_world.chunk_locked.connect(_on_lock)


## The texture of an unlocked chunk: the same object as long as the chunk stays unlocked.
func texture_of(c: Vector2i) -> ImageTexture:
	if not _tex.has(c):
		_tex[c] = ImageTexture.create_from_image(image(_world, c))
		sent += 1
	return _tex[c]


func _process(_delta: float) -> void:
	flush()


func flush() -> void:
	if _dirty.is_empty():
		return
	for c in _dirty:
		if _tex.has(c) and _world.is_unlocked(c):
			(_tex[c] as ImageTexture).update(image(_world, c))
			sent += 1
	_dirty.clear()


static func image(world: WorldData, c: Vector2i) -> Image:
	var own := world.get_height(c).image()
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_L8)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var d := Vector2i(dx, dy)
			var at := Vector2i(_start(dx), _start(dy))
			var size := Vector2i(_span(dx), _span(dy))
			var other := world.get_height(c + d)
			if other != null:
				var src := own if d == Vector2i.ZERO else other.image()
				out.blit_rect(src, Rect2i(Vector2i(_from(dx), _from(dy)), size), at)
				continue
			# Locked: the edge of the chunk, repeated outwards.
			var edge := Rect2i(Vector2i(_edge(dx), _edge(dy)), Vector2i(N if dx == 0 else 1, N if dy == 0 else 1))
			var strip := own.get_region(edge)
			strip.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
			out.blit_rect(strip, Rect2i(Vector2i.ZERO, size), at)
	return out


static func _start(d: int) -> int:
	return 0 if d < 0 else (BORDER if d == 0 else BORDER + N)


static func _span(d: int) -> int:
	return N if d == 0 else BORDER


static func _from(d: int) -> int:
	return N - BORDER if d < 0 else 0


static func _edge(d: int) -> int:
	return N - 1 if d > 0 else 0


func _on_height(area: Rect2) -> void:
	var r := area.grow(BORDER * WorldData.TEXEL_SIZE)
	var lo := WorldData.chunk_coord_at(r.position)
	var hi := WorldData.chunk_coord_at(r.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			_dirty[Vector2i(x, y)] = true


func _on_lock(c: Vector2i) -> void:
	if not _world.is_unlocked(c):
		_tex.erase(c)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_dirty[c + Vector2i(dx, dy)] = true
