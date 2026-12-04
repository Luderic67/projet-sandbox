class_name GroundTypeRegistry
extends RefCounted
## Loads and validates ground type definitions (ADR-0005).

const DEFAULT_PATH := "res://data/ground_types.json"
const DEFAULT_GROUND_ID := "vierge" # blank play space (slate), painted over from palier 1
const FALLBACK_COLOR := Color("#c040c0")

var _defs: Dictionary = {} # id -> GroundTypeDef
## Non-blocking problems found by the last load (unknown motif...), unlike errors.
var warnings := PackedStringArray()


## Returns the errors found (empty when everything is fine). A file with errors registers no type.
func load_from_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		return PackedStringArray(["Fichier de types de sol introuvable : %s" % path])
	return load_from_string(FileAccess.get_file_as_string(path))


func load_from_string(json_text: String) -> PackedStringArray:
	_defs.clear()
	warnings = PackedStringArray()
	var errors := PackedStringArray()
	var data = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("ground_types")) != TYPE_ARRAY:
		errors.append("Types de sol : JSON illisible ou clé « ground_types » absente.")
		return errors
	var parsed := {}
	var found_warnings := PackedStringArray()
	for entry in data["ground_types"]:
		var err := _validate(entry, parsed)
		if not err.is_empty():
			errors.append(err)
			continue
		var tex_data = entry.get("texture", {})
		if typeof(tex_data) != TYPE_DICTIONARY:
			tex_data = {}
		var tex := GroundTexture.from_dict(entry["id"], tex_data, found_warnings)
		var def := GroundTypeDef.new(entry["id"], entry["name"], Color(entry["base_color"]), int(entry["priority"]), tex)
		var marks_data = entry.get("marques", {})
		if typeof(marks_data) == TYPE_DICTIONARY:
			def.marks = GroundMarks.from_dict(marks_data)
		parsed[entry["id"]] = def
	if errors.is_empty():
		_defs = parsed
		warnings = found_warnings
	return errors


## Ground ids of paliers 1 and 1b renamed in palier 1c (ADR-0014 §1); any other id is returned as is.
const RENAMED := {"terre": "terre_battue", "sable": "sable_fin", "boue": "boue_retournee", "neige": "neige_poudreuse"}


static func migrate_id(id: String) -> String:
	return RENAMED.get(id, id)


func has(id: String) -> bool:
	return _defs.has(id)


func get_def(id: String) -> GroundTypeDef:
	return _defs.get(id)


func color_of(id: String) -> Color:
	var def: GroundTypeDef = _defs.get(id)
	return def.base_color if def != null else FALLBACK_COLOR


## Ids sorted by priority.
func ids() -> PackedStringArray:
	var defs := _defs.values()
	defs.sort_custom(func(a, b): return a.priority < b.priority)
	var out := PackedStringArray()
	for d in defs:
		out.append(d.id)
	return out


static func _validate(entry, already: Dictionary) -> String:
	if typeof(entry) != TYPE_DICTIONARY:
		return "Type de sol : entrée invalide."
	for field in ["id", "name", "base_color", "priority"]:
		if not entry.has(field):
			return "Type de sol « %s » : champ « %s » manquant." % [str(entry.get("id", "?")), field]
	var id = entry["id"]
	if typeof(id) != TYPE_STRING or id.is_empty():
		return "Type de sol : identifiant invalide."
	if id == ChunkData.TRANSPARENT:
		return "Type de sol « %s » : identifiant réservé." % id
	if already.has(id):
		return "Type de sol « %s » : identifiant en double." % id
	if typeof(entry["base_color"]) != TYPE_STRING or not Color.html_is_valid(entry["base_color"]):
		return "Type de sol « %s » : couleur invalide." % id
	if typeof(entry["priority"]) != TYPE_FLOAT and typeof(entry["priority"]) != TYPE_INT:
		return "Type de sol « %s » : priorité invalide." % id
	return ""
