class_name Bridge
extends RefCounted
## A bridge where a path crosses a river (ADR-0020 §2). Computed from the traces, never saved.

var pos := Vector2.ZERO
## Direction of the path, in radians.
var angle := 0.0
## Along the path.
var length := 0.0
## Across the path.
var width := 0.0
## "pierre" or "planches".
var style := ""
## Navigation weight, the one of its path.
var cout := 1.0
## The path trace (layer id, trace id), for the view.
var path_key := Vector2i(-1, -1)


func contains(p: Vector2, margin := 0.0) -> bool:
	var d := (p - pos).rotated(-angle)
	return absf(d.x) <= length * 0.5 + margin and absf(d.y) <= width * 0.5 + margin


func rect() -> Rect2:
	var hx := Vector2(cos(angle), sin(angle)) * length * 0.5
	var hy := Vector2(-sin(angle), cos(angle)) * width * 0.5
	var r := Rect2(pos + hx + hy, Vector2.ZERO)
	for c in [pos + hx - hy, pos - hx + hy, pos - hx - hy]:
		r = r.expand(c)
	return r
