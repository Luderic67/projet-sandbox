class_name RaceDef
extends RefCounted
## One race of the world (ADR-0016 §1): body settings, three colour palettes and, for each part, the variants its
## individuals may draw. permis keeps unknown variant ids (a hand-edited save) so they are written back unchanged.

const RANGES := {"taille": [0.7, 1.4], "carrure": [0.7, 1.4], "tete": [0.8, 1.25], "ecart": [0.0, 0.2]}
const PALETTES := ["peaux", "cheveux", "tenues"]
const MAX_COLORS := 8
const EXAMPLES_PATH := "res://data/example_races.json"

var id := 0
var name := ""
var taille := 1.0
var carrure := 1.0
var tete := 1.0
var ecart := 0.08
var peaux := PackedColorArray()
var cheveux := PackedColorArray()
var tenues := PackedColorArray()
var permis := {} # part id -> PackedStringArray
## Bumped by every accepted change: views re-roll their cached looks when it moves.
var revision := 0


func copy() -> RaceDef:
	var r := RaceDef.new()
	r.id = id
	r.name = name
	r.taille = taille
	r.carrure = carrure
	r.tete = tete
	r.ecart = ecart
	r.peaux = peaux.duplicate()
	r.cheveux = cheveux.duplicate()
	r.tenues = tenues.duplicate()
	for k in permis:
		r.permis[k] = (permis[k] as PackedStringArray).duplicate()
	r.revision = revision
	return r


## v clamped to the range of setting key (taille, carrure, tete, ecart).
static func clamp_value(key: String, v: float) -> float:
	var r: Array = RANGES[key]
	return clampf(v, r[0], r[1])


## A copy of palette key (editing it does not change the race).
func palette(key: String) -> PackedColorArray:
	match key:
		"peaux": return peaux.duplicate()
		"cheveux": return cheveux.duplicate()
		_: return tenues.duplicate()


## The race as written in world.json and example_races.json (ADR-0016 §5). Colours as #rrggbb.
func to_dict() -> Dictionary:
	var pieces := {}
	for k in permis:
		pieces[k] = Array(permis[k])
	return {"id": id, "nom": name, "taille": taille, "carrure": carrure, "tete": tete, "ecart": ecart,
		"peaux": _hex(peaux), "cheveux": _hex(cheveux), "tenues": _hex(tenues), "pieces": pieces}


## A race from its dictionary. The caller checks id and nom; other fields fall back to defaults and are clamped,
## invalid colours are skipped (an empty palette gets one default colour), unknown variants are kept.
static func from_dict(d: Dictionary) -> RaceDef:
	var r := RaceDef.new()
	r.id = int(d.get("id", 0))
	r.name = str(d.get("nom", ""))
	for key in RANGES:
		var v = d.get(key, null)
		var fallback := 0.08 if key == "ecart" else 1.0
		r.set(key, clamp_value(key, float(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else fallback))
	r.peaux = _colors(d.get("peaux"), Color("#f3dcc4"))
	r.cheveux = _colors(d.get("cheveux"), Color("#4a3426"))
	r.tenues = _colors(d.get("tenues"), Color("#7a8a6a"))
	var pieces = d.get("pieces", {})
	if typeof(pieces) == TYPE_DICTIONARY:
		for k in pieces:
			if typeof(pieces[k]) == TYPE_ARRAY:
				var ids := PackedStringArray()
				for v in pieces[k]:
					if typeof(v) == TYPE_STRING and not v in ids:
						ids.append(v)
				if not ids.is_empty():
					r.permis[str(k)] = ids
	return r


static func _hex(colors: PackedColorArray) -> Array:
	var out := []
	for c in colors:
		out.append("#" + c.to_html(false))
	return out


static func _colors(v, fallback: Color) -> PackedColorArray:
	var out := PackedColorArray()
	if typeof(v) == TYPE_ARRAY:
		for c in v:
			if typeof(c) == TYPE_STRING and Color.html_is_valid(c) and out.size() < MAX_COLORS:
				out.append(Color.html(c))
	if out.is_empty():
		out.append(fallback)
	return out


## Fresh copies of the four example races (data/example_races.json), ids 1 to 4.
static func examples() -> Array[RaceDef]:
	var out: Array[RaceDef] = []
	var data = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLES_PATH))
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("races")) == TYPE_ARRAY:
		for d in data["races"]:
			if typeof(d) == TYPE_DICTIONARY:
				out.append(from_dict(d))
	return out

