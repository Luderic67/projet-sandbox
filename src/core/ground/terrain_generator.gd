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
