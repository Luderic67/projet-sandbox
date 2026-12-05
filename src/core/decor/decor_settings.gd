class_name DecorSettings
extends RefCounted
## What the decor tools place (ADR-0015 §2): the checked types with their proportion and colour, the common size and
## colour variation, and the decor brush settings.

const MIN_TAILLE := 0.5
const MAX_TAILLE := 2.0
const MIN_DENSITE := 0.05
const MIN_ESPACEMENT := 8.0
const MAX_ESPACEMENT := 200.0

## Each: {"type": String, "proportion": float, "couleur": Color, "naturelle": bool}.
var choices: Array[Dictionary] = []
var taille := 1.0:
	set(v):
		taille = clampf(v, MIN_TAILLE, MAX_TAILLE)
var variation := 0.25:
	set(v):
		variation = clampf(v, 0.0, 1.0)
var diametre := 192.0
var densite := 0.5:
	set(v):
		densite = clampf(v, MIN_DENSITE, 1.0)
var espacement := 40.0:
	set(v):
		espacement = clampf(v, MIN_ESPACEMENT, MAX_ESPACEMENT)


## The given types, with equal proportions and their natural colour.
static func of(type_ids: PackedStringArray) -> DecorSettings:
	var s := DecorSettings.new()
	for id in type_ids:
		s.choices.append({"type": id, "proportion": 1.0, "couleur": Color.WHITE, "naturelle": true})
	return s
