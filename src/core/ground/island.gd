class_name Island
extends RefCounted
## The small island of a new ocean world (ADR-0022 §7): an irregular disc of firm ground around the arrival point.

const RADIUS := 220.0 ## where the ground stops being firm, on average
const BEACH_WIDTH := 130.0
const GROUND := "herbe"


static func centre() -> Vector2:
	return Vector2.ONE * (WorldData.MAX_CHUNKS / 2.0) * WorldData.CHUNK_SIZE


static func _noise(world: WorldData) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = hash(world.world_seed)
	n.frequency = 1.0 / 230.0
	n.fractal_octaves = 4
	return n


## Distance to the edge of the firm ground, negative inside.
static func _edge(noise: FastNoiseLite, p: Vector2) -> float:
	return p.distance_to(centre()) - RADIUS - noise.get_noise_2dv(p) * 110.0


static func raise_start(world: WorldData) -> void:
	var noise := _noise(world)
	_each_texel(world, func(c: Vector2i, i: int, p: Vector2, h: HeightChunk):
		var k := 1.0 - clampf(_edge(noise, p) / BEACH_WIDTH, 0.0, 1.0)
		h.data[i] = maxi(h.data[i], int(lerpf(HeightMath.OCEAN, HeightMath.LAND, k))))


## The world of the « Vierge » template: the island and its grass on the given layer.
static func build(world: WorldData, layer: LayerData) -> void:
	raise_start(world)
	var noise := _noise(world)
	var images := {}
	_each_texel(world, func(c: Vector2i, i: int, p: Vector2, _h: HeightChunk):
		if not images.has(c):
			var d := PackedByteArray()
			d.resize(WorldData.TEXELS_PER_CHUNK * WorldData.TEXELS_PER_CHUNK * 4)
			images[c] = d
		# The grass reaches a little over the beach, which the height hides.
		var w := int(round(clampf(1.0 - (_edge(noise, p) - 30.0) / 40.0, 0.0, 1.0) * 255.0))
		images[c][i * 4] = w
		images[c][i * 4 + 1] = 255 - w)
	var n := WorldData.TEXELS_PER_CHUNK
	for c in images:
		layer.set_chunk(ChunkData.from_images(c, PackedStringArray([GROUND, ChunkData.TRANSPARENT]),
				Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, images[c]),
				Image.create_empty(n, n, false, Image.FORMAT_RGBA8)))


## Calls visit(chunk, texel index, position, height) around the island, then refreshes the chunks.
static func _each_texel(world: WorldData, visit: Callable) -> void:
	var reach := RADIUS + BEACH_WIDTH + 120.0
	var box := Rect2(centre(), Vector2.ZERO).grow(reach)
	var n := WorldData.TEXELS_PER_CHUNK
	for c in world.unlocked_coords():
		if not WorldData.chunk_rect(c).intersects(box):
			continue
		var h := world.get_height(c)
		var origin := Vector2(c) * WorldData.CHUNK_SIZE
		for y in n:
			for x in n:
				var p := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * WorldData.TEXEL_SIZE
				if box.has_point(p):
					visit.call(c, y * n + x, p, h)
		h.touch()
