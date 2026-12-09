class_name TraceTypeDef
extends RefCounted
## A sort of trace (ADR-0020 §1): a river, a road, a footpath.

const FAMILLES := ["eau", "chemin"]
const PONTS := ["", "pierre", "planches"]

var id := ""
var name := ""
## "eau" or "chemin".
var famille := ""
var largeur_min := 0.0
var largeur_defaut := 0.0
var largeur_max := 0.0
## "" (no bridge), "pierre" or "planches": the bridge a path of this sort gets over a river.
var pont := ""
## Navigation weight scale on this trace (grass is 1).
var cout := 1.0
var ornieres := false
## Name -> Color, used by the view.
var couleurs := {}


func is_water() -> bool:
	return famille == "eau"


func clamp_width(w: float) -> float:
	return clampf(w, largeur_min, largeur_max)
