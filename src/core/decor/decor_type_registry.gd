class_name DecorTypeRegistry
extends RefCounted
## Loads and validates the decor catalogue (ADR-0015 §1).

const DEFAULT_PATH := "res://data/decor_types.json"

var _defs: Array[DecorTypeDef] = [] # file order
var _by_id := {}
## Non-blocking problems found by the last load (unknown drawing: the type is skipped).
var warnings := PackedStringArray()


## Returns the errors found (empty when everything is fine). A file with errors registers no type.
func load_from_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		_set_defs([])
		warnings = PackedStringArray()
		return PackedStringArray(["Fichier des types de décor introuvable : %s" % path])
	return load_from_string(FileAccess.get_file_as_string(path))


func load_from_string(json_text: String) -> PackedStringArray:
	_set_defs([])
	warnings = PackedStringArray()
	var errors := PackedStringArray()
	var data = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("decor_types")) != TYPE_ARRAY:
		errors.append("Types de décor : JSON illisible ou clé « decor_types » absente.")
		return errors
	var parsed: Array[DecorTypeDef] = []
	var ids := {}
	var found_warnings := PackedStringArray()
	for entry in data["decor_types"]:
		var err := _validate(entry, ids)
		if not err.is_empty():
			errors.append(err)
			continue
		var id: String = entry["id"]
		ids[id] = true
		if not entry["dessin"] in DecorTypeDef.DESSINS:
			found_warnings.append("Type de décor « %s » : dessin inconnu « %s », ignoré." % [id, str(entry["dessin"])])
			continue
		var def := DecorTypeDef.new(id, str(entry["name"]), entry["famille"], entry["dessin"],
			Color.html(entry["couleur"]), float(entry["etendue"]), float(entry["rayon"]),
			Vector2(float(entry["ombre"][0]), float(entry["ombre"][1])), int(entry["formes"]))
		def.pied = float(entry.get("pied", 0.0))
		def.pluriel = str(entry.get("pluriel", def.name.to_lower()))
		parsed.append(def)
	if errors.is_empty():
		_set_defs(parsed)
		warnings = found_warnings
	return errors


## The types, in the order of the file.
func defs() -> Array[DecorTypeDef]:
	return _defs.duplicate()


func get_def(id: String) -> DecorTypeDef:
	return _by_id.get(id)


func has(id: String) -> bool:
	return _by_id.has(id)


## The types of one family ("arbres", "vegetation", "roches", "bois"), in file order.
func by_family(famille: String) -> Array[DecorTypeDef]:
	return _defs.filter(func(d: DecorTypeDef): return d.famille == famille)


func _set_defs(defs_: Array[DecorTypeDef]) -> void:
	_defs = defs_
	_by_id = {}
	for d in _defs:
		_by_id[d.id] = d


static func _validate(entry, ids: Dictionary) -> String:
	if typeof(entry) != TYPE_DICTIONARY:
		return "Type de décor : entrée invalide."
	var label := str(entry.get("id", "?"))
	for field in ["id", "name", "famille", "dessin", "couleur", "etendue", "rayon", "ombre", "formes"]:
		if not entry.has(field):
			return "Type de décor « %s » : champ « %s » manquant." % [label, field]
	var id = entry["id"]
	if typeof(id) != TYPE_STRING or id.is_empty():
		return "Type de décor : identifiant invalide."
	if ids.has(id):
		return "Type de décor « %s » : identifiant en double." % id
	if typeof(entry["name"]) != TYPE_STRING or typeof(entry["dessin"]) != TYPE_STRING:
		return "Type de décor « %s » : nom ou dessin invalide." % id
	if not entry["famille"] in DecorTypeDef.FAMILIES:
		return "Type de décor « %s » : famille invalide." % id
	if typeof(entry["couleur"]) != TYPE_STRING or not Color.html_is_valid(entry["couleur"]):
		return "Type de décor « %s » : couleur invalide." % id
	for f in ["etendue", "rayon"]:
		if not _is_number(entry[f]) or float(entry[f]) <= 0.0:
			return "Type de décor « %s » : « %s » invalide." % [id, f]
	var o = entry["ombre"]
	if typeof(o) != TYPE_ARRAY or o.size() != 2 or not _is_number(o[0]) or not _is_number(o[1]):
		return "Type de décor « %s » : « ombre » invalide." % id
	if entry.has("pied") and (not _is_number(entry["pied"]) or float(entry["pied"]) < 0.0):
		return "Type de décor « %s » : « pied » invalide." % id
	if entry.has("pluriel") and typeof(entry["pluriel"]) != TYPE_STRING:
		return "Type de décor « %s » : « pluriel » invalide." % id
	if not _is_number(entry["formes"]) or int(entry["formes"]) < DecorTypeDef.MIN_FORMES:
		return "Type de décor « %s » : au moins %d formes." % [id, DecorTypeDef.MIN_FORMES]
	return ""


static func _is_number(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
