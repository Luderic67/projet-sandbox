class_name TerrainGenerator
extends RefCounted
## Deterministic terrain generation per chunk (ADR-0008): depends only on the world seed and the
## chunk coordinates. Noise is sampled in world texel coordinates, by whole images.

var _seed: int
var _rules: GenerationRules
var _noises: Array[FastNoiseLite] = []
var _cache: Dictionary = {} # Vector2i -> {"palette", "bytes"}


func _init(world_seed: int, rules: GenerationRules) -> void:
	_seed = world_seed
	_rules = rules
	for layer in rules.layers:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		n.seed = world_seed + int(layer["seed_offset"])
		n.frequency = WorldData.TEXEL_SIZE / float(layer["scale"])
		_noises.append(n)


func rules() -> GenerationRules:
	return _rules


## Raw values in [0, 1] of each layer over a rectangle of world texels (row-major).
func base_rect_values(texel_rect: Rect2i) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for n in _noises:
		n.offset = Vector3(texel_rect.position.x, texel_rect.position.y, 0)
		var img := n.get_image(texel_rect.size.x, texel_rect.size.y, false, false, false)
		if img.get_format() != Image.FORMAT_L8:
			img.convert(Image.FORMAT_L8)
		var data := img.get_data()
		var values := PackedFloat32Array()
		values.resize(data.size())
		for i in data.size():
			values[i] = data[i] / 255.0
		out.append(values)
	return out


## The generated chunk with no seam band, marked genere_intact. A new copy on each call.
func base_chunk(c: Vector2i) -> ChunkData:
	if not _cache.has(c):
		_cache[c] = _compute_base(c)
	var entry: Dictionary = _cache[c]
	var n := WorldData.TEXELS_PER_CHUNK
	var chunk := ChunkData.from_images(c, entry["palette"].duplicate(),
			Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, entry["bytes"][0]),
			Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, entry["bytes"][1]))
	chunk.genere_intact = true
	return chunk


func _compute_base(c: Vector2i) -> Dictionary:
	var n := WorldData.TEXELS_PER_CHUNK
	var values := base_rect_values(Rect2i(c * n, Vector2i(n, n)))
	var palette := PackedStringArray([_rules.base])
	for layer in _rules.layers:
		palette.append(layer["ground"])
	var k := palette.size()
	var bytes: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
	bytes[0].resize(n * n * 4)
	bytes[1].resize(n * n * 4)
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	for layer in _rules.layers:
		lo.append(layer["threshold"] - layer["fade"])
		hi.append(layer["threshold"] + layer["fade"])
	var w := PackedFloat32Array()
	w.resize(k)
	for t in n * n:
		w[0] = 1.0
		for i in range(1, k):
			var v: float = values[i - 1][t]
			var s := 0.0
			if hi[i - 1] <= lo[i - 1]:
				s = 1.0 if v >= hi[i - 1] else 0.0
			else:
				s = clampf((v - lo[i - 1]) / (hi[i - 1] - lo[i - 1]), 0.0, 1.0)
				s = s * s * (3.0 - 2.0 * s)
			for j in i:
				w[j] *= 1.0 - s
			w[i] = s
		var q := WeightMath.quantize(w)
		for i in k:
			bytes[i / 4][t * 4 + i % 4] = q[i]
	return {"palette": palette, "bytes": bytes}


const TRANSPARENT := ChunkData.TRANSPARENT
var _band_noise: FastNoiseLite


## Base of the chunk with its seam bands, according to its 4 neighbours as they are now (ADR-0008):
## locked, absent or fully transparent neighbour on this layer → fade to transparent (ADR-0013);
## intact generated neighbour → nothing;
## other neighbour → fade to its real edge row. Returns {"palette": PackedStringArray, "bytes": Array[PackedByteArray]}.
func banded_bytes(layer: LayerData, c: Vector2i) -> Dictionary:
	var n := WorldData.TEXELS_PER_CHUNK
	var base := base_chunk(c)
	var palette := base.palette.duplicate()
	var bytes := base.read_bytes()
	var sides := [] # {"side": int, "targets": Array of PackedFloat32Array(n * 8) per along index, flattened}
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	# 1. Collect the targets' ground ids so the final palette is known.
	var side_info := []
	for s in 4:
		var nc: Vector2i = c + dirs[s]
		var nchunk := layer.get_chunk(nc) if layer.in_bounds(nc) else null
		if nchunk == null or nchunk.is_blank():
			_add_id(palette, TRANSPARENT)
			side_info.append({"side": s, "chunk": null})
		elif nchunk.genere_intact:
			continue
		else:
			var row := _edge_row(nchunk, s)
			for k in nchunk.palette.size():
				if row[k]:
					_add_id(palette, nchunk.palette[k])
			side_info.append({"side": s, "chunk": nchunk})
	if side_info.is_empty():
		return {"palette": palette, "bytes": bytes}
	var fallback := palette.find(TRANSPARENT)
	if fallback < 0:
		fallback = 0
	# 2. Targets per side and along index, in final palette slots.
	for info in side_info:
		var targets := PackedFloat32Array()
		targets.resize(n * ChunkData.MAX_PALETTE)
		var nchunk: ChunkData = info["chunk"]
		var remap := PackedInt32Array()
		if nchunk != null:
			for id in nchunk.palette:
				var k := palette.find(id)
				remap.append(k if k >= 0 else fallback)
		for i in n:
			if nchunk == null:
				targets[i * 8 + fallback] = 1.0
				continue
			var p := _edge_texel(info["side"], i)
			var w := nchunk.weights_at(p.x, p.y)
			for k in nchunk.palette.size():
				targets[i * 8 + remap[k]] += w[k]
		info["targets"] = targets
		info["band"] = _band_widths(c, info["side"])
		sides.append(info)
	# 3. Fade the base toward the targets inside the bands.
	var k_count := palette.size()
	var w := PackedFloat32Array()
	w.resize(k_count)
	var max_band := _rules.band_texels
	for y in n:
		for x in n:
			if x >= max_band and y >= max_band and x < n - max_band and y < n - max_band:
				continue
			var f_min := 1.0
			var tw := PackedFloat32Array()
			tw.resize(k_count)
			var tw_total := 0.0
			for info in sides:
				var s: int = info["side"]
				var d := x if s == 0 else (n - 1 - x if s == 1 else (y if s == 2 else n - 1 - y))
				var along := y if s < 2 else x
				var band: float = info["band"][along]
				if d >= band:
					continue
				var t := d / band
				var f := t * t * (3.0 - 2.0 * t)
				f_min = minf(f_min, f)
				var a := 1.0 - f
				tw_total += a
				var targets: PackedFloat32Array = info["targets"]
				for k in k_count:
					tw[k] += a * targets[along * 8 + k]
			if f_min >= 1.0 or tw_total <= 0.0:
				continue
			var t_index := (y * n + x) * 4
			for k in k_count:
				var b: float = bytes[k / 4][t_index + k % 4] / 255.0
				w[k] = lerpf(tw[k] / tw_total, b, f_min)
			var q := WeightMath.quantize(w)
			for k in k_count:
				bytes[k / 4][t_index + k % 4] = q[k]
	return {"palette": palette, "bytes": bytes}


static func _add_id(palette: PackedStringArray, id: String) -> void:
	if palette.find(id) < 0 and palette.size() < ChunkData.MAX_PALETTE:
		palette.append(id)


## Texel of the neighbour on the shared edge, for along index i.
static func _edge_texel(side: int, i: int) -> Vector2i:
	var last := WorldData.TEXELS_PER_CHUNK - 1
	match side:
		0: return Vector2i(last, i) # left neighbour: its right column
		1: return Vector2i(0, i)
		2: return Vector2i(i, last)
		_: return Vector2i(i, 0)


## For each slot of the neighbour, whether its shared edge row holds any weight.
static func _edge_row(nchunk: ChunkData, side: int) -> Array[bool]:
	var used: Array[bool] = []
	used.resize(nchunk.palette.size())
	used.fill(false)
	for i in WorldData.TEXELS_PER_CHUNK:
		var p := _edge_texel(side, i)
		var w := nchunk.weights_at(p.x, p.y)
		for k in nchunk.palette.size():
			if w[k] > 0.0:
				used[k] = true
	return used


## Band width (texels) along an edge, modulated by a 1D world noise so the border is not straight.
func _band_widths(c: Vector2i, side: int) -> PackedFloat32Array:
	if _band_noise == null:
		_band_noise = FastNoiseLite.new()
		_band_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_band_noise.seed = _seed + 101
		_band_noise.frequency = 1.0 / 40.0
	var n := WorldData.TEXELS_PER_CHUNK
	var out := PackedFloat32Array()
	out.resize(n)
	var line := (c.x + (1 if side == 1 else 0)) * n if side < 2 else (c.y + (1 if side == 3 else 0)) * n
	var start := c.y * n if side < 2 else c.x * n
	for i in n:
		var v := _band_noise.get_noise_2d(start + i, line + (0 if side < 2 else 100000))
		out[i] = _rules.band_texels * (0.6 + 0.4 * (v * 0.5 + 0.5))
	return out
