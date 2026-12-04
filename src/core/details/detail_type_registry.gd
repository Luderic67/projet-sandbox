class_name DetailTypeRegistry
extends RefCounted
## Loads and validates the detail catalogue (ADR-0014 §3).

const DEFAULT_PATH := "res://data/detail_types.json"

var _defs: Array[DetailTypeDef] = [] # file order
var _by_id := {}
## Non-blocking problems found by the last load (unknown motif: the kind is skipped).
var warnings := PackedStringArray()


## Returns the errors found (empty when everything is fine). A file with errors registers no kind.
func load_from_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		_set_defs([])
		warnings = PackedStringArray()
		return PackedStringArray(["Fichier de sortes de détails introuvable : %s" % path])
	return load_from_string(FileAccess.get_file_as_string(path))


func load_from_string(json_text: String) -> PackedStringArray:
	_set_defs([])
	warnings = PackedStringArray()
	var errors := PackedStringArray()
	var data = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("detail_types")) != TYPE_ARRAY:
		errors.append("Sortes de détails : JSON illisible ou clé « detail_types » absente.")
		return errors
	var parsed: Array[DetailTypeDef] = []
	var ids := {}
	var found_warnings := PackedStringArray()
	for entry in data["detail_types"]:
		var err := _validate(entry, ids)
		if not err.is_empty():
			errors.append(err)
			continue
		var id: String = entry["id"]
		ids[id] = true
		var motif := DetailTypeDef.MOTIF_NAMES.find(entry["motif"])
		if motif < 0:
			found_warnings.append("Sorte de détail « %s » : motif inconnu « %s », ignorée." % [id, str(entry["motif"])])
			continue
		parsed.append(DetailTypeDef.new(id, str(entry["name"]), entry["famille"], motif,
			entry.get("suit_le_trait", false) == true, _number(entry, "quantite"), _number(entry, "taille")))
	if errors.is_empty():
		_set_defs(parsed)
		warnings = found_warnings
	return errors


## The kinds, in the order of the file.
func defs() -> Array[DetailTypeDef]:
	return _defs.duplicate()


func get_def(id: String) -> DetailTypeDef:
	return _by_id.get(id)


func has(id: String) -> bool:
	return _by_id.has(id)


## The kinds of one family ("plantes", "objets", "traces", "eau"), in file order.
func by_family(famille: String) -> Array[DetailTypeDef]:
	return _defs.filter(func(d: DetailTypeDef): return d.famille == famille)


## Ids of the kinds that follow the stroke.
func directional_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for d in _defs:
		if d.suit_le_trait:
			out.append(d.id)
	return out


func _set_defs(defs_: Array[DetailTypeDef]) -> void:
	_defs = defs_
	_by_id = {}
	for d in _defs:
		_by_id[d.id] = d


static func _number(entry: Dictionary, field: String) -> float:
	var v = entry.get(field, 1.0)
	return float(v) if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT else 1.0


static func _validate(entry, ids: Dictionary) -> String:
	if typeof(entry) != TYPE_DICTIONARY:
		return "Sorte de détail : entrée invalide."
	for field in ["id", "name", "famille", "motif"]:
		if not entry.has(field):
			return "Sorte de détail « %s » : champ « %s » manquant." % [str(entry.get("id", "?")), field]
	var id = entry["id"]
	if typeof(id) != TYPE_STRING or id.is_empty():
		return "Sorte de détail : identifiant invalide."
	if ids.has(id):
		return "Sorte de détail « %s » : identifiant en double." % id
	if not entry["famille"] in DetailTypeDef.FAMILIES:
		return "Sorte de détail « %s » : famille invalide." % id
	return ""
