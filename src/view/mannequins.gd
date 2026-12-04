class_name Mannequins
extends Node2D
## Editing aid: mannequins the size of an average adventurer (about 20 units, ADR-0003), placed on the map to
## judge the scale of the world. Drawn like the characters of the validated art direction
## (direction-artistique-v2): seen from above at three quarters, body and head, muted clothes, cast shadow.
## Not part of the world: never saved, cleared with the world.

const CLOTH := Color("#56687a")
const HAIR := Color("#3a2a1c")
const SKIN := Color("#d2a986")
const OUTLINE := Color("#15130f")

var points: Array[Vector2] = []
var ghost := Vector2.ZERO
var ghost_visible := false


func _draw() -> void:
	for p in points:
		_pawn(p, 1.0)
	if ghost_visible:
		_pawn(ghost, 0.55)


## One figure centred on its body at p (head above): 22 units from the top of the head to the feet.
func _pawn(p: Vector2, alpha: float) -> void:
	var a := func(c: Color) -> Color: return Color(c, c.a * alpha)
	_ellipse(p + Vector2(2, 7), Vector2(8, 4), a.call(Color(0, 0, 0, 0.35)))
	_round_rect(Rect2(p + Vector2(-8, -5), Vector2(16, 13)), 5, a.call(OUTLINE))
	_round_rect(Rect2(p + Vector2(-6.5, -3.5), Vector2(13, 10)), 4, a.call(CLOTH))
	draw_rect(Rect2(p + Vector2(-6, 2), Vector2(12, 4)), a.call(Color(0, 0, 0, 0.25)))
	draw_circle(p + Vector2(0, -8), 6.5, a.call(OUTLINE), true, -1.0, true)
	draw_circle(p + Vector2(0, -8), 5.0, a.call(SKIN), true, -1.0, true)
	# Hair: the top half of the head, and a fringe.
	var hair := PackedVector2Array()
	for i in 13:
		var t := PI + PI * i / 12.0
		hair.append(p + Vector2(0, -9) + Vector2(cos(t), sin(t)) * 5.0)
	draw_colored_polygon(hair, a.call(HAIR))
	draw_rect(Rect2(p + Vector2(-5, -10), Vector2(10, 2)), a.call(HAIR))


func _ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		pts.append(center + Vector2(cos(t) * radii.x, sin(t) * radii.y))
	draw_colored_polygon(pts, color)


func _round_rect(r: Rect2, radius: float, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, r)
