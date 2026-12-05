class_name GroupFormation
extends RefCounted
## Where the members of a group of 1 to 3 stand around its foot (ADR-0016 §1, maquette races-editeur.html, FORM):
## side by side for two, a triangle with the leader in front for three. Facing back mirrors y; a profile becomes
## (y × 1.3, x × 0.55), the left profile mirrors x. spread scales everything (the group's largest taille × carrure).

const FORM := {
	1: [Vector2(0, 0)],
	2: [Vector2(-6, -1.5), Vector2(6, 1.5)],
	3: [Vector2(0, 5), Vector2(-8, -3), Vector2(8, -3)],
}
## Margin of the shared ring around the feet, in units.
const RING_MARGIN := Vector2(9, 4)


static func offsets(n: int, dir: int, spread := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for o: Vector2 in FORM[clampi(n, 1, 3)]:
		var p := o
		match dir:
			CharacterModel.Dir.DOS: p = Vector2(o.x, -o.y)
			CharacterModel.Dir.PROFIL: p = Vector2(o.y * 1.3, o.x * 0.55)
			CharacterModel.Dir.PROFIL_G: p = Vector2(-o.y * 1.3, o.x * 0.55)
		out.append(p * spread)
	return out


## The box of the ring's ellipse around the feet; empty for one member (no ring).
static func ring(n: int, dir: int, spread := 1.0) -> Rect2:
	if n <= 1:
		return Rect2()
	var pts := offsets(n, dir, spread)
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r.grow_individual(RING_MARGIN.x * spread, RING_MARGIN.y * spread, RING_MARGIN.x * spread, RING_MARGIN.y * spread)


## Member indices from the top of the screen to the bottom (drawing order).
static func draw_order(n: int, dir: int) -> PackedInt32Array:
	var pts := offsets(n, dir)
	var idx := []
	for i in pts.size():
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return pts[a].y < pts[b].y or (pts[a].y == pts[b].y and a < b))
	return PackedInt32Array(idx)
