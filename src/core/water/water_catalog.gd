class_name WaterCatalog
extends RefCounted
## The catalogue of water types and colours (ADR-0022 §5), read from data/. An unknown id falls back on the first
## entry of its list, with a warning.

const TYPES_PATH := "res://data/water_types.json"
const COLOURS_PATH := "res://data/water_colours.json"

## Problems found while reading, and unknown ids asked for.
var errors := PackedStringArray()
var warnings := PackedStringArray()

var _types := [] # file order: {id, name, couleur, anim: Vector4}
var _colours := [] # file order: {id, name, profond, peu_profond}


static func load_default() -> WaterCatalog:
	var c := WaterCatalog.new()
	c.load_strings(FileAccess.get_file_as_string(TYPES_PATH), FileAccess.get_file_as_string(COLOURS_PATH))
	return c


func load_strings(types_json: String, colours_json: String) -> PackedStringArray:
	errors = PackedStringArray()
	_types.clear()
	_colours.clear()
	for e in _entries(colours_json, "water_colours"):
		if not _has_all(e, ["id", "name", "profond", "peu_profond"]) or not Color.html_is_valid(str(e["profond"])) \
				or not Color.html_is_valid(str(e["peu_profond"])) or has_colour(str(e["id"])):
			errors.append("Couleurs d'eau : entrée invalide ou en double.")
			continue
		_colours.append({"id": str(e["id"]), "name": str(e["name"]),
				"profond": Color.html(e["profond"]), "peu_profond": Color.html(e["peu_profond"])})
	for e in _entries(types_json, "water_types"):
		if not _has_all(e, ["id", "name", "couleur", "houle", "rides", "courant", "roseaux"]) or has_type(str(e["id"])):
			errors.append("Types d'eau : entrée invalide ou en double.")
			continue
		if not has_colour(str(e["couleur"])):
			errors.append("Type d'eau « %s » : couleur inconnue." % e["id"])
			continue
		_types.append({"id": str(e["id"]), "name": str(e["name"]), "couleur": str(e["couleur"]),
				"anim": Vector4(float(e["houle"]), float(e["rides"]), float(e["courant"]), float(e["roseaux"]))})
	return errors


func type_ids() -> PackedStringArray:
	return _ids(_types)


func colour_ids() -> PackedStringArray:
	return _ids(_colours)


func has_type(id: String) -> bool:
	return _ids(_types).has(id)


func has_colour(id: String) -> bool:
	return _ids(_colours).has(id)


func type_name(id: String) -> String:
	return _types[type_index(id)]["name"]


func colour_name(id: String) -> String:
	return _colours[colour_index(id)]["name"]


func default_colour(type_id: String) -> String:
	return _types[type_index(type_id)]["couleur"]


## Animation strengths: swell, ripples, current, reeds.
func anim(type_id: String) -> Vector4:
	return _types[type_index(type_id)]["anim"]


## {profond: Color, peu_profond: Color}
func colour(id: String) -> Dictionary:
	var c: Dictionary = _colours[colour_index(id)]
	return {"profond": c["profond"], "peu_profond": c["peu_profond"]}


func type_index(id: String) -> int:
	return _index(_types, id, "Type d'eau inconnu : %s")


func colour_index(id: String) -> int:
	return _index(_colours, id, "Couleur d'eau inconnue : %s")


func _index(list: Array, id: String, message: String) -> int:
	var i := _ids(list).find(id)
	if i >= 0:
		return i
	if not warnings.has(message % id):
		warnings.append(message % id)
	return 0


static func _ids(list: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for e in list:
		out.append(e["id"])
	return out


func _entries(text: String, key: String) -> Array:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get(key)) != TYPE_ARRAY:
		errors.append("Eau : JSON illisible ou clé « %s » absente." % key)
		return []
	return data[key]


static func _has_all(e: Variant, keys: Array) -> bool:
	if typeof(e) != TYPE_DICTIONARY:
		return false
	for k in keys:
		if not e.has(k):
			return false
	return true
