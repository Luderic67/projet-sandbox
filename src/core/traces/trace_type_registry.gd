class_name TraceTypeRegistry
extends RefCounted
## Loads and validates the catalogue of trace sorts (ADR-0020 §1).

const DEFAULT_PATH := "res://data/trace_types.json"

var _defs: Array[TraceTypeDef] = [] # file order
var _by_id := {}


## Returns the errors found (empty when everything is fine). A file with errors registers no sort.
func load_from_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		_set_defs([])
		return PackedStringArray(["Fichier des tracés introuvable : %s" % path])
	return load_from_string(FileAccess.get_file_as_string(path))


func load_from_string(json_text: String) -> PackedStringArray:
	_set_defs([])
	var errors := PackedStringArray()
	var data = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("trace_types")) != TYPE_ARRAY:
		errors.append("Tracés : JSON illisible ou clé « trace_types » absente.")
		return errors
	var parsed: Array[TraceTypeDef] = []
	var ids := {}
	for entry in data["trace_types"]:
		var err := _validate(entry, ids)
		if not err.is_empty():
			errors.append(err)
			continue
		var d := TraceTypeDef.new()
		d.id = entry["id"]
		d.name = str(entry["name"])
		d.famille = entry["famille"]
		d.largeur_min = float(entry["largeur"][0])
		d.largeur_defaut = float(entry["largeur"][1])
		d.largeur_max = float(entry["largeur"][2])
		d.pont = "" if entry["pont"] == null else str(entry["pont"])
		d.cout = float(entry["cout"])
		d.ornieres = bool(entry["ornieres"])
		for k in entry["couleurs"]:
			d.couleurs[k] = Color.html(entry["couleurs"][k])
		ids[d.id] = true
		parsed.append(d)
	if errors.is_empty():
		_set_defs(parsed)
	return errors


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for d in _defs:
		out.append(d.id)
	return out


func defs() -> Array[TraceTypeDef]:
	return _defs.duplicate()


func get_def(id: String) -> TraceTypeDef:
	return _by_id.get(id)


func has(id: String) -> bool:
	return _by_id.has(id)


func _set_defs(defs: Array[TraceTypeDef]) -> void:
	_defs = defs
	_by_id.clear()
	for d in defs:
		_by_id[d.id] = d


static func _validate(e: Variant, ids: Dictionary) -> String:
	if typeof(e) != TYPE_DICTIONARY:
		return "Tracés : une entrée n'est pas un objet."
	for k in ["id", "name", "famille", "largeur", "pont", "cout", "ornieres", "couleurs"]:
		if not e.has(k):
			return "Tracés : champ « %s » absent." % k
	var id = e["id"]
	if typeof(id) != TYPE_STRING or id.is_empty() or ids.has(id):
		return "Tracés : identifiant manquant ou en double."
	if not e["famille"] in TraceTypeDef.FAMILLES:
		return "Tracé « %s » : famille inconnue." % id
	var l = e["largeur"]
	if typeof(l) != TYPE_ARRAY or l.size() != 3 or not (l[0] is float or l[0] is int):
		return "Tracé « %s » : largeur attendue [min, défaut, max]." % id
	if not (float(l[0]) > 0.0 and float(l[0]) <= float(l[1]) and float(l[1]) <= float(l[2])):
		return "Tracé « %s » : largeurs dans le désordre." % id
	var p = e["pont"]
	if not (p == null or (typeof(p) == TYPE_STRING and p in TraceTypeDef.PONTS)):
		return "Tracé « %s » : pont inconnu." % id
	if not (e["cout"] is float or e["cout"] is int) or float(e["cout"]) <= 0.0:
		return "Tracé « %s » : coût invalide." % id
	if typeof(e["couleurs"]) != TYPE_DICTIONARY:
		return "Tracé « %s » : couleurs invalides." % id
	for k in e["couleurs"]:
		if typeof(e["couleurs"][k]) != TYPE_STRING or not Color.html_is_valid(e["couleurs"][k]):
			return "Tracé « %s » : couleur « %s » invalide." % [id, k]
	return ""
