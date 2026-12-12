class_name RiverRaster
extends RefCounted
## The rivers of one chunk for the water shader (ADR-0022 §5): an RGBAF image of 256² texels plus a border.
## R: distance to the bank, positive in the water (world units), OUT far from any river. G: distance along the river,
## B: across it, both in world units: the current runs along G whatever the bends. A: index of the water colour.

const BORDER := HeightTextures.BORDER
const N := WorldData.TEXELS_PER_CHUNK
const SIZE := N + 2 * BORDER
const OUT := -64.0
const BANK := 16.0 ## world units drawn outside the water
const STRIDE := 4 ## one sample out of 4: the chords stay within a fraction of a texel of the curve


## World rectangle covered by the image of chunk c.
static func rect_of(c: Vector2i) -> Rect2:
	return WorldData.chunk_rect(c).grow(BORDER * WorldData.TEXEL_SIZE)


## The visible rivers near the chunk, as [Trace, TraceSamples] pairs.
static func rivers_of(world: WorldData, space: TraceSpace, c: Vector2i) -> Array:
	var out := []
	if not world.is_unlocked(c) or space.registry() == null:
		return out
	var rect := rect_of(c).grow(BANK)
	for l in world.layers:
		if not world.layer_visible(l):
			continue
		for t in l.traces.in_rect(rect.grow(200.0)):
			var def := space.registry().get_def(t.type_id)
			var s := space.samples_of(l.id, t.id)
			if def != null and def.is_water() and s != null and s.pos.size() > 1 \
					and TraceGeometry.samples_bounds(s).intersects(rect):
				out.append([t, s])
	return out


## Null when no river shows on the chunk.
static func image(world: WorldData, space: TraceSpace, catalog: WaterCatalog, c: Vector2i) -> Image:
	var rivers := rivers_of(world, space, c)
	if rivers.is_empty():
		return null
	var data := PackedFloat32Array()
	data.resize(SIZE * SIZE * 4)
	for i in range(0, data.size(), 4):
		data[i] = OUT
	for r in rivers:
		var t: Trace = r[0]
		var colour := t.colour_id if catalog.has_colour(t.colour_id) else catalog.default_colour("riviere")
		_stamp(data, rect_of(c).position, r[1], catalog.colour_index(colour))
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBAF, data.to_byte_array())


static func _stamp(data: PackedFloat32Array, origin: Vector2, s: TraceSamples, colour: int) -> void:
	var t := float(WorldData.TEXEL_SIZE)
	var last := s.pos.size() - 1
	var i := 0
	while i < last:
		var j := mini(i + STRIDE, last)
		var a := s.pos[i]
		var b := s.pos[j]
		var wa := s.width[i] * 0.5
		var wb := s.width[j] * 0.5
		var la := s.length_at[i]
		var lb := s.length_at[j]
		i = j
		var reach := maxf(wa, wb) + BANK
		var x0 := maxi(0, floori((minf(a.x, b.x) - reach - origin.x) / t))
		var y0 := maxi(0, floori((minf(a.y, b.y) - reach - origin.y) / t))
		var x1 := mini(SIZE - 1, floori((maxf(a.x, b.x) + reach - origin.x) / t))
		var y1 := mini(SIZE - 1, floori((maxf(a.y, b.y) + reach - origin.y) / t))
		var ab := b - a
		var len2 := ab.length_squared()
		if len2 == 0.0:
			continue
		var side := Vector2(-ab.y, ab.x) / sqrt(len2)
		for y in range(y0, y1 + 1):
			var k := (y * SIZE + x0) * 4
			for x in range(x0, x1 + 1):
				var q := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * t - a
				var u := clampf(q.dot(ab) / len2, 0.0, 1.0)
				var inside := lerpf(wa, wb, u) - q.distance_to(ab * u)
				if inside > data[k] and inside > -BANK:
					data[k] = inside
					data[k + 1] = lerpf(la, lb, u)
					data[k + 2] = q.dot(side)
					data[k + 3] = colour
				k += 4
