class_name DecorGenerator
extends RefCounted
## Generated decor (ADR-0015 §3): a grid of 40-unit cells over the whole world, one jittered point per cell. For each
## point in the chunk, the dominant ground under it (as the layer holds it) gives the rule; the point gets an element
## with probability densite × forest noise (groups) or densite (sparse). Every draw comes from a hash of
## (seed, cell): the same seed and ground give the same decor.

const CELL := 40.0
## Width of the forest edge, around foret_seuil, in noise value.
const FOREST_EDGE := 0.05
const FOREST_SEED_OFFSET := 101

var _seed: int
var _registry: DecorTypeRegistry
var _seuil: float
var _sols: Dictionary
var _settings := {} # ground id -> DecorSettings
var _forest := FastNoiseLite.new()


func _init(world_seed: int, rules: GenerationRules, registry: DecorTypeRegistry) -> void:
	_seed = world_seed
	_registry = registry
	_seuil = float(rules.decor["foret_seuil"])
	_sols = rules.decor["sols"]
	for gid in _sols:
		var s := DecorSettings.new()
		for tid in _sols[gid]["types"]:
			s.choices.append({"type": tid, "proportion": float(_sols[gid]["types"][tid]), "couleur": Color.WHITE,
				"naturelle": true})
		_settings[gid] = s
	_forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest.fractal_type = FastNoiseLite.FRACTAL_FBM
	_forest.fractal_octaves = 3
	_forest.seed = world_seed + FOREST_SEED_OFFSET
	_forest.frequency = 1.0 / float(rules.decor["foret_echelle"])


## The elements for chunk c of layer (without id), from the ground the layer holds there. Empty without a chunk.
func items_for(layer: LayerData, c: Vector2i) -> Array[DecorItem]:
	var out: Array[DecorItem] = []
	var chunk := layer.get_chunk(c)
	if chunk == null or _sols.is_empty():
		return out
	var origin := Vector2(c) * WorldData.CHUNK_SIZE
	var g0 := Vector2i((origin / CELL).floor())
	var g1 := Vector2i(((origin + Vector2.ONE * WorldData.CHUNK_SIZE) / CELL).floor())
	for gy in range(g0.y, g1.y + 1):
		for gx in range(g0.x, g1.x + 1):
			var picker := DecorPicker.new(hash([_seed, gx, gy]))
			var p := (Vector2(gx, gy) + Vector2(picker.rand(), picker.rand())) * CELL
			if WorldData.chunk_coord_at(p) != c:
				continue
			var gid := _dominant(chunk, p - origin)
			if not _sols.has(gid):
				continue
			var rule: Dictionary = _sols[gid]
			var chance := float(rule["densite"])
			if rule["groupes"]:
				var f := (_forest.get_noise_2dv(p) + 1.0) * 0.5
				chance *= smoothstep(_seuil - FOREST_EDGE, _seuil + FOREST_EDGE, f)
			if picker.rand() >= chance:
				continue
			var it := picker.next(_settings[gid], _registry)
			if it == null:
				continue
			it.pos = p
			out.append(it)
	return out


## The ground with the most weight at local position p of the chunk, "" when nothing is painted there.
static func _dominant(chunk: ChunkData, p: Vector2) -> String:
	var t := Vector2i((p / WorldData.TEXEL_SIZE).floor()).clampi(0, WorldData.TEXELS_PER_CHUNK - 1)
	var w := chunk.weights_at(t.x, t.y)
	var best := -1
	for i in mini(chunk.palette.size(), w.size()):
		if w[i] > 0.0 and (best < 0 or w[i] > w[best]):
			best = i
	if best < 0 or chunk.palette[best] == ChunkData.TRANSPARENT:
		return ""
	return chunk.palette[best]
