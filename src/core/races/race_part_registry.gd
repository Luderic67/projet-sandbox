class_name RacePartRegistry
extends RefCounted
## Loads and validates the catalogue of race parts (ADR-0016 §1): 10 parts, each with at least 5 variants. A variant
## has an id, a displayed name, a drawing known to CharacterPainter ("" for « aucun ») and the colour it takes:
## the race's skin, hair or outfit palette, or its own fixed colours.

const DEFAULT_PATH := "res://data/race_parts.json"
const COULEURS := ["peau", "cheveux", "tenue", "fixe"]
const MIN_VARIANTS := 5

var _parts: Array[Dictionary] = [] # {id, name, variantes: Array[Dictionary]}, file order
var _by_id := {} # part id -> {id, name, variantes, by_id: {variant id -> Dictionary}}
## Non-blocking problems found by the last load.
var warnings := PackedStringArray()


## Returns the errors found (empty when everything is fine). A file with errors registers nothing.
func load_from_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		_set_parts([])
		warnings = PackedStringArray()
		return PackedStringArray(["Fichier des pièces de race introuvable : %s" % path])
	return load_from_string(FileAccess.get_file_as_string(path))


func load_from_string(json_text: String) -> PackedStringArray:
	_set_parts([])
	warnings = PackedStringArray()
	var errors := PackedStringArray()
	var data = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("pieces")) != TYPE_ARRAY:
		errors.append("Pièces de race : JSON illisible ou clé « pieces » absente.")
		return errors
	var parsed: Array[Dictionary] = []
	var ids := {}
	for entry in data["pieces"]:
		var err := _validate(entry, ids)
		if not err.is_empty():
			errors.append(err)
			continue
		ids[entry["id"]] = true
		var variants: Array[Dictionary] = []
		for v in entry["variantes"]:
			variants.append({"id": v["id"], "name": v["name"], "dessin": v["dessin"], "couleur": v["couleur"]})
		parsed.append({"id": entry["id"], "name": entry["name"], "variantes": variants})
	if errors.is_empty():
		_set_parts(parsed)
	return errors


## The part ids, in file order.
func part_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for p in _parts:
		out.append(p["id"])
	return out


func part_name(part: String) -> String:
	return _by_id[part]["name"] if _by_id.has(part) else ""


## The variant ids of one part, in file order (empty for an unknown part).
func variant_ids(part: String) -> PackedStringArray:
	var out := PackedStringArray()
	if _by_id.has(part):
		for v in _by_id[part]["variantes"]:
			out.append(v["id"])
	return out


## {id, name, dessin, couleur}, or {} when unknown.
func variant(part: String, id: String) -> Dictionary:
	if not _by_id.has(part):
		return {}
	return _by_id[part]["by_id"].get(id, {})


func has_variant(part: String, id: String) -> bool:
	return not variant(part, id).is_empty()


## Every non-empty drawing of the catalogue, in file order.
func dessins() -> PackedStringArray:
	var out := PackedStringArray()
	for p in _parts:
		for v in p["variantes"]:
			if not v["dessin"].is_empty():
				out.append(v["dessin"])
	return out


func _set_parts(parts: Array[Dictionary]) -> void:
	_parts = parts
	_by_id = {}
	for p in _parts:
		var by_v := {}
		for v in p["variantes"]:
			by_v[v["id"]] = v
		_by_id[p["id"]] = {"id": p["id"], "name": p["name"], "variantes": p["variantes"], "by_id": by_v}


static func _validate(entry, ids: Dictionary) -> String:
	if typeof(entry) != TYPE_DICTIONARY:
		return "Pièce de race : entrée invalide."
	for field in ["id", "name", "variantes"]:
		if not entry.has(field):
			return "Pièce de race « %s » : champ « %s » manquant." % [str(entry.get("id", "?")), field]
	var id = entry["id"]
	if typeof(id) != TYPE_STRING or id.is_empty() or typeof(entry["name"]) != TYPE_STRING:
		return "Pièce de race : identifiant ou nom invalide."
	if ids.has(id):
		return "Pièce de race « %s » : identifiant en double." % id
	var vs = entry["variantes"]
	if typeof(vs) != TYPE_ARRAY or vs.size() < MIN_VARIANTS:
		return "Pièce de race « %s » : au moins %d variantes." % [id, MIN_VARIANTS]
	var seen := {}
	for v in vs:
		if typeof(v) != TYPE_DICTIONARY:
			return "Pièce de race « %s » : variante invalide." % id
		for field in ["id", "name", "dessin", "couleur"]:
			if typeof(v.get(field)) != TYPE_STRING:
				return "Pièce de race « %s » : variante sans « %s »." % [id, field]
		if v["id"].is_empty() or seen.has(v["id"]):
			return "Pièce de race « %s » : variante « %s » invalide ou en double." % [id, v["id"]]
		if not v["couleur"] in COULEURS:
			return "Pièce de race « %s » : couleur « %s » inconnue." % [id, v["couleur"]]
		seen[v["id"]] = true
	return ""
