class_name RaceDef
extends RefCounted
## One race of the world (ADR-0016 §1): body settings, three colour palettes and, for each part, the variants its
## individuals may draw. permis keeps unknown variant ids (a hand-edited save) so they are written back unchanged.

const RANGES := {"taille": [0.7, 1.4], "carrure": [0.7, 1.4], "tete": [0.8, 1.25], "ecart": [0.0, 0.2]}
const PALETTES := ["peaux", "cheveux", "tenues"]
const MAX_COLORS := 8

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


func palette(key: String) -> PackedColorArray:
	match key:
		"peaux": return peaux
		"cheveux": return cheveux
		_: return tenues
