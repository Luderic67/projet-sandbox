class_name HeightMath
extends RefCounted
## The height scale of the ground (ADR-0022 §1) and its reading. 0 is the deepest, SEA the fixed level of the water.

enum Stage { OCEAN, HAUT_FOND, SABLE, PLAGE_MOUILLEE, PLAGE, SOL }

const OCEAN := 24
const SHOAL := 100 # haut-fond
const SAND := 116 # sand seen under the water
const SEA := 128
const BEACH := 134 # dry beach
const FULL := 148 # the painted ground covers the beach
const LAND := 160 # never higher


## Height under p, interpolated between the texels; OCEAN outside the unlocked chunks.
static func at(world: WorldData, p: Vector2) -> float:
	var c := WorldData.chunk_coord_at(p)
	var h := world.get_height(c)
	if h == null:
		return OCEAN
	var n := WorldData.TEXELS_PER_CHUNK
	var q := (p - Vector2(c) * WorldData.CHUNK_SIZE) / WorldData.TEXEL_SIZE - Vector2(0.5, 0.5)
	var x := floori(q.x)
	var y := floori(q.y)
	var fx := q.x - x
	var fy := q.y - y
	if x >= 0 and y >= 0 and x < n - 1 and y < n - 1:
		var i := y * n + x
		var d := h.data
		return lerpf(lerpf(d[i], d[i + 1], fx), lerpf(d[i + n], d[i + n + 1], fx), fy)
	return lerpf(lerpf(_texel(world, c, h, x, y), _texel(world, c, h, x + 1, y), fx),
			lerpf(_texel(world, c, h, x, y + 1), _texel(world, c, h, x + 1, y + 1), fx), fy)


static func is_water(world: WorldData, p: Vector2) -> bool:
	return at(world, p) < SEA


static func stage(h: float) -> Stage:
	if h >= FULL:
		return Stage.SOL
	if h >= BEACH:
		return Stage.PLAGE
	if h >= SEA:
		return Stage.PLAGE_MOUILLEE
	if h >= SAND:
		return Stage.SABLE
	if h >= SHOAL:
		return Stage.HAUT_FOND
	return Stage.OCEAN


## A texel of chunk c, or of its neighbour when (x, y) falls outside; a locked neighbour repeats the edge of c.
static func _texel(world: WorldData, c: Vector2i, h: HeightChunk, x: int, y: int) -> int:
	var n := WorldData.TEXELS_PER_CHUNK
	if x >= 0 and y >= 0 and x < n and y < n:
		return h.data[y * n + x]
	var d := Vector2i(floori(float(x) / n), floori(float(y) / n))
	var other := world.get_height(c + d)
	if other == null:
		return h.data[clampi(y, 0, n - 1) * n + clampi(x, 0, n - 1)]
	return other.data[posmod(y, n) * n + posmod(x, n)]
