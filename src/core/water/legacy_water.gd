class_name LegacyWater
extends RefCounted
## Gives a ground height to the worlds saved before format 8 (ADR-0022 §9): land where something is painted on any
## layer, hidden ones included, with a beach around it; ocean where the slate was bare; the painted lakes dug.

const CELLS := HeightChunk.CELLS
const COARSE := 4 ## the beach is read from an image this many times smaller than the cells
const DEEPEST := 47.0 ## bottom of a full lake


## lakes: Vector2i -> Image (L8, one pixel per texel), the highest coverage of all the layers.
static func migrate(world: WorldData, lakes: Dictionary, catalog: WaterCatalog) -> void:
	var coords := world.unlocked_coords()
	if coords.is_empty():
		return
	var lo: Vector2i = coords[0]
	var hi: Vector2i = coords[0]
	for c in coords:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	lo -= Vector2i.ONE
	hi += Vector2i.ONE
	var size := (hi - lo + Vector2i.ONE) * CELLS
	var fine := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	for c in coords:
		fine.blit_rect(_painted(world, c), Rect2i(0, 0, CELLS, CELLS), (c - lo) * CELLS)
	var coarse := fine.duplicate() as Image
	coarse.resize(size.x / COARSE, size.y / COARSE, Image.INTERPOLATE_TRILINEAR)
	var land := false
	for c in coords:
		var h := HeightChunk.from_bytes(c, _height(fine, coarse, (c - lo) * CELLS))
		if lakes.has(c):
			_dig(h, (lakes[c] as Image).get_data())
		world.set_height(c, h)
		land = land or h.data.count(HeightMath.LAND) > 0
	if not land: # nothing was painted: the arrival needs somewhere dry
		Island.raise_start(world)
	_choose_lakes(world, lakes, catalog)


## 64² weights of everything painted on a chunk, all layers together.
static func _painted(world: WorldData, c: Vector2i) -> Image:
	var sum := PackedInt32Array()
	sum.resize(CELLS * CELLS)
	for l in world.layers:
		var chunk := l.get_chunk(c)
		if chunk == null:
			continue
		for g in 2:
			var slots := PackedInt32Array()
			for k in 4:
				var i := g * 4 + k
				if i < chunk.palette.size() and chunk.palette[i] != ChunkData.TRANSPARENT:
					slots.append(k)
			if slots.is_empty():
				continue
			var img := chunk.ground[g].duplicate() as Image
			img.shrink_x2()
			img.shrink_x2()
			var d := img.get_data()
			for i in sum.size():
				for k in slots:
					sum[i] += d[i * 4 + k]
	var out := PackedByteArray()
	out.resize(sum.size())
	for i in sum.size():
		out[i] = mini(sum[i], 255)
	return Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_L8, out)


## Firm where painted, then a slope down to the ocean read in the coarse image.
static func _height(fine: Image, coarse: Image, at: Vector2i) -> PackedByteArray:
	var n := HeightChunk.N
	var f := _enlarged(fine, at, 8, CELLS)
	var b := _enlarged(coarse, at / COARSE, 2, CELLS / COARSE)
	var out := PackedByteArray()
	out.resize(n * n)
	if f.count(255) == f.size():
		out.fill(HeightMath.LAND)
		return out
	if b.count(0) == b.size() and f.count(0) == f.size():
		out.fill(HeightMath.OCEAN)
		return out
	for i in out.size():
		# Half painted is the shore of the old drawing: from there on the ground is firm.
		out[i] = int(lerpf(HeightMath.OCEAN, HeightMath.LAND, minf(maxf(f[i], b[i]) / 127.0, 1.0)))
	return out


## The part of img that one chunk covers, brought to 256² texels; the margin keeps the seams invisible.
static func _enlarged(img: Image, at: Vector2i, margin: int, per_chunk: int) -> PackedByteArray:
	var n := HeightChunk.N
	var scale := n / per_chunk
	var part := img.get_region(Rect2i(at - Vector2i.ONE * margin, Vector2i.ONE * (per_chunk + 2 * margin)))
	part.resize(n + 2 * margin * scale, n + 2 * margin * scale, Image.INTERPOLATE_BILINEAR)
	return part.get_region(Rect2i(margin * scale, margin * scale, n, n)).get_data()


## The shore of a painted lake stays where it was: at half coverage.
static func _dig(h: HeightChunk, cov: PackedByteArray) -> void:
	for i in cov.size():
		if cov[i] == 0:
			continue
		var k := cov[i] / 255.0
		var floor_h := lerpf(HeightMath.LAND, HeightMath.SEA, k * 2.0) if k < 0.5 \
				else lerpf(HeightMath.SEA - 1, DEEPEST, k * 2.0 - 1.0)
		h.data[i] = mini(h.data[i], int(floor_h))
	h.touch()


## The old lakes were calm: those that did not become part of the sea keep that look.
static func _choose_lakes(world: WorldData, lakes: Dictionary, catalog: WaterCatalog) -> void:
	var bodies := WaterBodies.new()
	bodies.bind(world, catalog)
	var choices: Array[WaterChoice] = []
	var done := {}
	for c in lakes:
		if not world.is_unlocked(c):
			continue
		var labels := bodies.labels_of(c)
		var ids := bodies.ids_of(c)
		for i in labels.size():
			if labels[i] < 0 or done.has(ids[labels[i]]):
				continue
			done[ids[labels[i]]] = true
			if not bodies.touches_edge(ids[labels[i]]):
				var cell: Vector2i = c * CELLS + Vector2i(i % CELLS, i / CELLS)
				choices.append(WaterChoice.make(WaterBodies.cell_center(cell), "lac", "eau_calme"))
	if not choices.is_empty():
		world.set_water_choices(choices)
