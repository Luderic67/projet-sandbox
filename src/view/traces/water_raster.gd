class_name WaterRaster
extends RefCounted
## The water coverage of one chunk (ADR-0020 §4.4): an L8 image of 256² texels plus a BORDER taken from the
## neighbouring chunks, holding the lakes of the visible layers and the rivers rasterised on the fly. Nothing is
## drawn on locked chunks. The water shader reads the depth and the bank from it.

const BORDER := 12
const N := WorldData.TEXELS_PER_CHUNK
const SIZE := N + 2 * BORDER


## World rectangle covered by the coverage image of chunk c.
const RASTER_STRIDE := 4


static func rect_of(c: Vector2i) -> Rect2:
	var t := float(WorldData.TEXEL_SIZE)
	return Rect2(Vector2(c) * WorldData.CHUNK_SIZE - Vector2.ONE * BORDER * t, Vector2.ONE * SIZE * t)


static func coverage(world: WorldData, space: TraceSpace, c: Vector2i) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_L8)
	if not world.is_unlocked(c):
		return img
	# The neighbours fill disjoint parts of the image: only a part already filled by another layer needs the
	# per-texel maximum, the rest is a plain copy.
	var filled := {}
	for l in world.layers:
		if not l.visible:
			continue
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nc := c + Vector2i(dx, dy)
				var w := l.get_water(nc)
				if w == null or not world.is_unlocked(nc):
					continue
				var d := Vector2i(dx, dy)
				_lake_into(img, w.image, d, filled.has(d))
				filled[d] = true
	var data := img.get_data()
	var rect := rect_of(c)
	var registry := space.registry()
	for l in world.layers:
		if not l.visible:
			continue
		for t in l.traces.in_rect(rect.grow(200.0)):
			var def := registry.get_def(t.type_id) if registry != null else null
			var s := space.samples_of(l.id, t.id)
			if def == null or not def.is_water() or s == null:
				continue
			_river_into(data, rect.position, s)
	img = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, data)
	# Nothing on the locked neighbours.
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nc := c + Vector2i(dx, dy)
			if (dx != 0 or dy != 0) and not world.is_unlocked(nc):
				img.fill_rect(_overlap(Vector2i(dx, dy)), Color.BLACK)
	return img


## Part of the image that falls in the neighbour d (Rect2i in image texels).
static func _overlap(d: Vector2i) -> Rect2i:
	var lo := Vector2i(BORDER, BORDER) + d * N
	var r := Rect2i(lo, Vector2i(N, N))
	return r.intersection(Rect2i(0, 0, SIZE, SIZE))


static func _lake_into(img: Image, src: Image, d: Vector2i, keep_max: bool) -> void:
	var dst := _overlap(d)
	if dst.size.x <= 0 or dst.size.y <= 0:
		return
	var src_pos := dst.position - (Vector2i(BORDER, BORDER) + d * N)
	if not keep_max:
		img.blit_rect(src, Rect2i(src_pos, dst.size), dst.position)
		return
	for y in dst.size.y:
		for x in dst.size.x:
			var v := src.get_pixel(src_pos.x + x, src_pos.y + y).r
			var p := dst.position + Vector2i(x, y)
			if v > img.get_pixelv(p).r:
				img.set_pixelv(p, Color(v, v, v))


## Each texel near a segment of the river gets the coverage of the swept disc, with one texel of antialiasing.
static func _river_into(data: PackedByteArray, origin: Vector2, s: TraceSamples) -> void:
	var t := float(WorldData.TEXEL_SIZE)
	# Every RASTER_STRIDE-th sample: the chords stay within a fraction of a texel of the curve, and each texel is
	# visited by far fewer overlapping segments (ADR-0020 §7).
	var keep := PackedInt32Array()
	for i in range(0, s.pos.size(), RASTER_STRIDE):
		keep.append(i)
	if keep[keep.size() - 1] != s.pos.size() - 1:
		keep.append(s.pos.size() - 1)
	for n in keep.size() - 1:
		var i := keep[n]
		var j := keep[n + 1]
		var a := s.pos[i]
		var b := s.pos[j]
		var hw := maxf(s.width[i], s.width[j]) * 0.5
		var lo := ((Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (hw + t)) - origin) / t
		var hi := ((Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (hw + t)) - origin) / t
		var x0 := maxi(0, floori(lo.x))
		var y0 := maxi(0, floori(lo.y))
		var x1 := mini(SIZE - 1, floori(hi.x))
		var y1 := mini(SIZE - 1, floori(hi.y))
		if x0 > x1 or y0 > y1:
			continue
		var ab := b - a
		var len2 := ab.length_squared()
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var p := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * t
				var u := 0.0 if len2 == 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var w := lerpf(s.width[i], s.width[j], u) * 0.5
				var cov := clampf((w - p.distance_to(a + ab * u)) / t + 0.5, 0.0, 1.0)
				if cov <= 0.0:
					continue
				var k := y * SIZE + x
				var v := int(round(cov * 255.0))
				if v > data[k]:
					data[k] = v
