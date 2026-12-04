class_name GenerationRules
extends RefCounted
## Generation rules read from data/generation.json (ADR-0008, ADR-0005): layers applied in order on a base ground.

const DEFAULT_PATH := "res://data/generation.json"
const DEFAULT_BASE := "herbe"
const DEFAULT_BAND := 16

var base := DEFAULT_BASE
var band_texels := DEFAULT_BAND
## Each layer: {"ground": String, "scale": float, "threshold": float, "fade": float, "seed_offset": int}
var layers: Array = []
var errors := PackedStringArray()


static func load_from_file(path := DEFAULT_PATH) -> GenerationRules:
	var r := GenerationRules.new()
	if not FileAccess.file_exists(path):
		r.errors.append("Règles de génération introuvables : %s" % path)
		return r
	r.load_from_string(FileAccess.get_file_as_string(path))
	return r


## Invalid rules leave a plain base ground with no layer, and fill errors.
func load_from_string(text: String) -> void:
	base = DEFAULT_BASE
	band_texels = DEFAULT_BAND
	layers = []
	errors = PackedStringArray()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		errors.append("Règles de génération : JSON illisible.")
		return
	var p_base = data.get("base", DEFAULT_BASE)
	var p_band = data.get("band_texels", DEFAULT_BAND)
	var p_layers = data.get("layers", [])
	if typeof(p_base) != TYPE_STRING or p_base.is_empty():
		errors.append("Règles de génération : « base » invalide.")
	if not _is_number(p_band) or int(p_band) < 1 or int(p_band) > 128:
		errors.append("Règles de génération : « band_texels » invalide.")
	if typeof(p_layers) != TYPE_ARRAY or p_layers.size() > ChunkData.MAX_PALETTE - 1:
		errors.append("Règles de génération : « layers » invalide.")
		return
	var seen := {p_base: true}
	var parsed := []
	for l in p_layers:
		if typeof(l) != TYPE_DICTIONARY or typeof(l.get("ground")) != TYPE_STRING or seen.has(l.get("ground")):
			errors.append("Règles de génération : couche invalide.")
			continue
		var ok := true
		for f in ["scale", "threshold", "fade", "seed_offset"]:
			if not _is_number(l.get(f)):
				errors.append("Règles de génération : couche « %s », champ « %s » invalide." % [l["ground"], f])
				ok = false
		if not ok or float(l["scale"]) <= 0.0 or float(l["fade"]) < 0.0:
			if ok:
				errors.append("Règles de génération : couche « %s » invalide." % l["ground"])
			continue
		seen[l["ground"]] = true
		parsed.append({"ground": l["ground"], "scale": float(l["scale"]), "threshold": float(l["threshold"]),
				"fade": float(l["fade"]), "seed_offset": int(l["seed_offset"])})
	if errors.is_empty():
		base = p_base
		band_texels = int(p_band)
		layers = parsed


static func _is_number(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
