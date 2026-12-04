class_name DetailTypeRegistry
extends RefCounted
## Loads and validates the detail kinds (ADR-0013): at most one per channel of the details image.

const DEFAULT_PATH := "res://data/detail_types.json"
const CHANNELS := 4

var _defs: Array[DetailTypeDef] = [] # sorted by channel
## Non-blocking problems found by the last load (unknown motif: the kind is skipped).
var warnings := PackedStringArray()


## Returns the errors found (empty when everything is fine). A file with errors registers no kind.
func load_from_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		_defs = []
		warnings = PackedStringArray()
		return PackedStringArray(["Fichier de sortes de détails introuvable : %s" % path])
	return load_from_string(FileAccess.get_file_as_string(path))


func load_from_string(json_text: String) -> PackedStringArray:
	_defs = []
	warnings = PackedStringArray()
	var errors := PackedStringArray()
	var data = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("detail_types")) != TYPE_ARRAY:
		errors.append("Sortes de détails : JSON illisible ou clé « detail_types » absente.")
		return errors
	var parsed: Array[DetailTypeDef] = []
	var ids := {}
	var channels := {}
	var found_warnings := PackedStringArray()
	for entry in data["detail_types"]:
		var err := _validate(entry, ids, channels)
		if not err.is_empty():
			errors.append(err)
			continue
		var id: String = entry["id"]
		var motif := DetailTypeDef.MOTIF_NAMES.find(entry["motif"])
		if motif < 0:
			found_warnings.append("Sorte de détail « %s » : motif inconnu « %s », ignorée." % [id, str(entry["motif"])])
			continue
		ids[id] = true
		channels[int(entry["channel"])] = true
		parsed.append(DetailTypeDef.new(id, str(entry["name"]), int(entry["channel"]), motif,
			_number(entry, "quantite"), _number(entry, "taille")))
	if errors.is_empty():
		parsed.sort_custom(func(a, b): return a.channel < b.channel)
		_defs = parsed
		warnings = found_warnings
	return errors


## The kinds, sorted by channel.
func defs() -> Array[DetailTypeDef]:
	return _defs.duplicate()


## The kind drawn by a channel, or null.
func by_channel(ch: int) -> DetailTypeDef:
	for d in _defs:
		if d.channel == ch:
			return d
	return null


static func _number(entry: Dictionary, field: String) -> float:
	var v = entry.get(field, 1.0)
	return float(v) if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT else 1.0


static func _validate(entry, ids: Dictionary, channels: Dictionary) -> String:
	if typeof(entry) != TYPE_DICTIONARY:
		return "Sorte de détail : entrée invalide."
	for field in ["id", "name", "channel", "motif"]:
		if not entry.has(field):
			return "Sorte de détail « %s » : champ « %s » manquant." % [str(entry.get("id", "?")), field]
	var id = entry["id"]
	if typeof(id) != TYPE_STRING or id.is_empty():
		return "Sorte de détail : identifiant invalide."
	if ids.has(id):
		return "Sorte de détail « %s » : identifiant en double." % id
	var ch = entry["channel"]
	if (typeof(ch) != TYPE_FLOAT and typeof(ch) != TYPE_INT) or float(ch) != floorf(float(ch)) \
			or int(ch) < 0 or int(ch) >= CHANNELS:
		return "Sorte de détail « %s » : canal invalide (0 à 3)." % id
	if channels.has(int(ch)):
		return "Sorte de détail « %s » : canal %d déjà utilisé." % [id, int(ch)]
	return ""
