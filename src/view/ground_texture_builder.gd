class_name GroundTextureBuilder
extends RefCounted
## Builds the 258 × 258 weight images sent to the GPU for a layer chunk (ADR-0012, ADR-0013): its 256 × 256
## texels plus a 1-texel border copied from the unlocked neighbours (diagonals included), remapped to
## the chunk's palette. A border texel holding a type absent from the palette, or facing a locked
## chunk, repeats the chunk's own edge texel.

const N := WorldData.TEXELS_PER_CHUNK
const SIZE := N + 2


static func build(layer: LayerData, c: Vector2i) -> Array[Image]:
	var chunk := _chunk_or_blank(layer, c)
	var imgs: Array[Image] = []
	for i in 2:
		var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		img.blit_rect(chunk.ground[i], Rect2i(0, 0, N, N), Vector2i(1, 1))
		imgs.append(img)
	var g0 := imgs[0].get_data()
	var g1 := imgs[1].get_data()
	var neighbors := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nc := c + Vector2i(dx, dy)
			var nchunk := _chunk_or_blank(layer, nc) if layer.in_bounds(nc) and layer.is_unlocked(nc) else null
			if nchunk == null:
				continue
			var remap := PackedInt32Array()
			for id in nchunk.palette:
				remap.append(chunk.palette.find(id))
			neighbors[Vector2i(dx, dy)] = {"b0": nchunk.ground[0].get_data(), "b1": nchunk.ground[1].get_data(), "remap": remap}
	var acc := PackedInt32Array()
	acc.resize(ChunkData.MAX_PALETTE)
	for i in SIZE * 4 - 4:
		# Walk the border: top row, bottom row, then the side columns.
		var bx: int
		var by: int
		if i < SIZE:
			bx = i
			by = 0
		elif i < 2 * SIZE:
			bx = i - SIZE
			by = SIZE - 1
		elif i < 3 * SIZE - 2:
			bx = 0
			by = i - 2 * SIZE + 1
		else:
			bx = SIZE - 1
			by = i - (3 * SIZE - 2) + 1
		var lx := bx - 1
		var ly := by - 1
		var dst := (by * SIZE + bx) * 4
		var d := Vector2i(-1 if lx < 0 else (1 if lx >= N else 0), -1 if ly < 0 else (1 if ly >= N else 0))
		var copied := false
		if neighbors.has(d):
			var info: Dictionary = neighbors[d]
			var nb0: PackedByteArray = info["b0"]
			var nb1: PackedByteArray = info["b1"]
			var remap: PackedInt32Array = info["remap"]
			var nt := (posmod(ly, N) * N + posmod(lx, N)) * 4
			acc.fill(0)
			var ok := true
			for k in remap.size():
				var v: int = nb0[nt + k] if k < 4 else nb1[nt + k - 4]
				if v == 0:
					continue
				if remap[k] < 0:
					ok = false
					break
				acc[remap[k]] += v
			if ok:
				for k in 4:
					g0[dst + k] = acc[k]
					g1[dst + k] = acc[k + 4]
				copied = true
		if not copied:
			var own := ((clampi(ly, 0, N - 1) + 1) * SIZE + clampi(lx, 0, N - 1) + 1) * 4
			for k in 4:
				g0[dst + k] = g0[own + k]
				g1[dst + k] = g1[own + k]
	imgs[0].set_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, g0)
	imgs[1].set_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, g1)
	return imgs


## The 258 × 516 details slice of a layer chunk (ADR-0014): its two density bands (slots 0-3, then 4-7), each
## 258 × 258 with an empty 1-texel border (the display reads densities at the chunk's own texels only).
static func build_details(layer: LayerData, c: Vector2i) -> Image:
	var img := Image.create_empty(SIZE, SIZE * 2, false, Image.FORMAT_RGBA8)
	var own := layer.get_details(c)
	if own != null:
		img.blit_rect(own.image, Rect2i(0, 0, N, N), Vector2i(1, 1))
		img.blit_rect(own.image, Rect2i(0, N, N, N), Vector2i(1, SIZE + 1))
	return img


## The 258 × 258 stroke trace of a layer chunk (ADR-0014 §5) plus a 1-texel border from the same layer's
## unlocked neighbours (their values are in world units: no remapping). No trace counts as empty; a locked or
## out-of-bounds neighbour repeats the chunk's own edge.
static func build_trace(layer: LayerData, c: Vector2i) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var own := _trace_of(layer, c)
	if own != null:
		img.blit_rect(own, Rect2i(0, 0, N, N), Vector2i(1, 1))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nc := c + Vector2i(dx, dy)
			# the strip of the border facing this neighbour, in border coordinates, and its source in the neighbour
			var dst := Rect2i(1 if dx == 0 else (0 if dx < 0 else SIZE - 1), 1 if dy == 0 else (0 if dy < 0 else SIZE - 1),
				N if dx == 0 else 1, N if dy == 0 else 1)
			if layer.in_bounds(nc) and layer.is_unlocked(nc):
				var nd := _trace_of(layer, nc)
				if nd != null:
					var src := Rect2i(0 if dx == 0 else (N - 1 if dx < 0 else 0), 0 if dy == 0 else (N - 1 if dy < 0 else 0),
						dst.size.x, dst.size.y)
					img.blit_rect(nd, src, dst.position)
			else:
				var src := Rect2i(clampi(dst.position.x, 1, N), clampi(dst.position.y, 1, N), dst.size.x, dst.size.y)
				img.blit_rect(img.get_region(src), Rect2i(Vector2i.ZERO, src.size), dst.position)
	return img


static func _trace_of(layer: LayerData, c: Vector2i) -> Image:
	var d := layer.get_details(c)
	return d.trace if d != null else null


## A chunk absent from the layer counts as 100 % transparent (ADR-0013).
static func _chunk_or_blank(layer: LayerData, c: Vector2i) -> ChunkData:
	var chunk := layer.get_chunk(c)
	return chunk if chunk != null else ChunkData.create_blank(c, ChunkData.TRANSPARENT)
