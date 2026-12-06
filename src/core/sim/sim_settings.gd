class_name SimSettings
extends RefCounted
## The player's simulation settings (spec « Réglages de la simulation »).

const PATIENCE_LABELS := ["Très patients", "Patients", "Normal", "Exigeants", "Très exigeants"]
const PATIENCE_FACTORS := [2.0, 1.4, 1.0, 0.7, 0.5]
const MIN_OPENING := 1
const MAX_OPENING := 12

## Players who sign up when the server opens (only used before it opens).
var opening_count := 8:
	set(v):
		opening_count = clampi(v, MIN_OPENING, MAX_OPENING)
## Debug gate of the measures (ADR-0017 §7): when above 0, the opening signs up this many players, beyond the
## bounds. Never saved.
var debug_override_count := 0
var patience_index := 2:
	set(v):
		patience_index = clampi(v, 0, PATIENCE_FACTORS.size() - 1)


func patience_factor() -> float:
	return PATIENCE_FACTORS[patience_index]


func to_dict() -> Dictionary:
	return {"opening_count": opening_count, "patience": patience_index}


static func from_dict(d: Dictionary) -> SimSettings:
	var s := SimSettings.new()
	s.opening_count = int(d.get("opening_count", 8))
	s.patience_index = int(d.get("patience", 2))
	return s
