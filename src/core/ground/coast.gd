class_name Coast
extends RefCounted
## The ground height of a generated chunk (ADR-0022 §6): firm ground, with a beach towards each of its 8 neighbours
## that is still locked or plain ocean. The slope only depends on the place in the world, so that two generated
## chunks side by side share one shore without a seam.

const WIDTH := 160.0 ## of the beach, on average
const REACH := 260.0 ## farther than this from the ocean, always firm


## Gives chunk c its height, and takes back the beaches its generated neighbours had on its side. Applied to the
## world without a signal. Returns {Vector2i: [before, after]}.
static func generate(world: WorldData, c: Vector2i) -> Dictionary:
	var noise := _noise(world.world_seed)
	var out := {}
	var around: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if n != c and not _is_ocean(world, n, c):
				around.append(n)
	var before := world.get_height(c).bytes()
	world.set_height(c, HeightChunk.from_bytes(c, _shore(world, c, c, noise)))
	out[c] = [before, world.get_height(c).bytes()]
	for n in around:
		var old := world.get_height(n).bytes()
		var facing := _slope(n, c, noise)
		var now := old.duplicate()
		var rest := PackedByteArray()
		for i in old.size():
			if facing[i] < HeightMath.LAND and old[i] == facing[i]: # this slope was there because of c
				if rest.is_empty():
					rest = _shore(world, n, c, noise)
				now[i] = rest[i]
		if now != old:
			world.set_height(n, HeightChunk.from_bytes(n, now))
			out[n] = [old, now]
	return out


## Height of chunk n with a beach towards its ocean neighbours; `land` counts as firm ground whatever it holds.
static func _shore(world: WorldData, n: Vector2i, land: Vector2i, noise: FastNoiseLite) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(HeightChunk.N * HeightChunk.N)
	out.fill(HeightMath.LAND)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var o := n + Vector2i(dx, dy)
			if o == n or o == land or not _is_ocean(world, o, land):
				continue
			var s := _slope(n, o, noise)
			for i in out.size():
				if s[i] < out[i]:
					out[i] = s[i]
	return out


## Never painted, or locked.
static func _is_ocean(world: WorldData, c: Vector2i, land: Vector2i) -> bool:
	if c == land:
		return false
	var h := world.get_height(c)
	return h == null or h.data.count(HeightMath.OCEAN) == h.data.size()


## The beach of chunk n that goes down to the ocean of chunk o.
static func _slope(n: Vector2i, o: Vector2i, noise: FastNoiseLite) -> PackedByteArray:
	var size := HeightChunk.N
	var t := float(WorldData.TEXEL_SIZE)
	var origin := Vector2(n) * WorldData.CHUNK_SIZE
	var sea := WorldData.chunk_rect(o)
	var out := PackedByteArray()
	out.resize(size * size)
	out.fill(HeightMath.LAND)
	for y in size:
		var py := origin.y + (y + 0.5) * t
		var dy := maxf(maxf(sea.position.y - py, py - sea.end.y), 0.0)
		if dy >= REACH:
			continue
		for x in size:
			var px := origin.x + (x + 0.5) * t
			var dx := maxf(maxf(sea.position.x - px, px - sea.end.x), 0.0)
			if dx >= REACH:
				continue
			var d := sqrt(dx * dx + dy * dy)
			if d >= REACH:
				continue
			var k := clampf(d / (WIDTH * (1.0 + 0.6 * noise.get_noise_2d(px, py))), 0.0, 1.0)
			out[y * size + x] = int(lerpf(HeightMath.OCEAN, HeightMath.LAND, k * k * (3.0 - 2.0 * k)))
	return out


static func _noise(world_seed: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = hash(world_seed) + 22
	n.frequency = 1.0 / 280.0
	n.fractal_octaves = 4
	return n
