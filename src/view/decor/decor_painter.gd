class_name DecorPainter
extends RefCounted
## The 20 decor drawings of the validated catalogue (docs/maquettes/decors-catalogue.html, ADR-0015 §4), ported to
## CanvasItem draw calls in the sketches' 150 × 150 frame, foot at (75, 75). Each primitive belongs to one pass:
##   DESSOUS (0): dark outlines and what lies under the mass, drawn as is;
##   MASSE (1): the main mass, stored as grey = luminance ÷ luminance of the natural colour ÷ 2, tinted by the shader;
##   DESSUS (2): accents of their own colour (berries, snow, cut wood, moss...), drawn as is.
## The ground shadow is not drawn here: it is a separate ellipse that does not turn with the element.
## Shape 0 reproduces the sketch; shapes 1 and 2 change its random seeds (and mirror fixed layouts).

const DESSOUS := 0
const MASSE := 1
const DESSUS := 2

const OUT := Color("#161d11")
const DARK := Color("#15130f")
const ROCK_OUT := Color("#171513")
const SKETCH := 150.0
const CENTER := Vector2(75, 75)
## Radius of each drawing's mass around CENTER, in sketch units: what the type's rayon measures in the world, so
## that etendue = rayon × SKETCH ÷ this radius. For the log, a circle covering most of its length.
const MASS_RADIUS := {
	"chene": 36.0, "bouleau": 26.0, "saule": 36.0, "sapin": 30.0, "pin": 35.0, "epicea_neige": 30.0,
	"arbre_mort": 40.0, "buisson": 19.0, "buisson_baies": 19.0, "ronces": 30.0, "fougeres": 30.0, "roseaux": 25.0,
	"hautes_herbes": 30.0, "champignons": 17.0, "rocher": 22.0, "rocher_moussu": 32.0, "eboulis": 30.0,
	"menhir": 19.0, "souche": 16.0, "tronc": 30.0,
}

var _ci: CanvasItem
var _pass := 0
var _natural_lum := 1.0
var _base := Transform2D.IDENTITY
var _xf := Transform2D.IDENTITY
var _stack: Array[Transform2D] = []
var _forme := 0
var _s := 1 # xorshift state


## Draws pass pass_index of shape forme of drawing dessin. base maps the sketch frame to the target (cell position and
## scale); the caller owns the transform of ci, which is left at base.
func paint(ci: CanvasItem, dessin: String, forme: int, pass_index: int, natural: Color, base := Transform2D.IDENTITY) -> void:
	_ci = ci
	_pass = pass_index
	_natural_lum = maxf(_lum(natural), 0.02)
	_base = base
	_xf = Transform2D.IDENTITY
	_stack.clear()
	_forme = forme
	_apply_xf()
	if has_method("_d_" + dessin):
		call("_d_" + dessin)
	_xf = Transform2D.IDENTITY
	_apply_xf()


## Every drawing known to the painter.
static func has_drawing(dessin: String) -> bool:
	return DecorTypeDef.DESSINS.has(dessin)


# --- Random numbers: the sketches' xorshift32 --------------------------------------------------------------

func _seed(s: int) -> void:
	_s = (s + _forme * 1000) & 0xffffffff
	if _s == 0:
		_s = 1


func _r() -> float:
	_s ^= (_s << 13) & 0xffffffff
	_s ^= _s >> 17
	_s ^= (_s << 5) & 0xffffffff
	return float(_s % 100000) / 100000.0


## Fixed layouts are mirrored for shapes 1 (left-right) and 2 (top-bottom).
func _m(p: Vector2) -> Vector2:
	if _forme == 1:
		return Vector2(SKETCH - p.x, p.y)
	if _forme == 2:
		return Vector2(p.x, SKETCH - p.y)
	return p


# --- Primitives -----------------------------------------------------------------------------------------

static func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _col(c: Color, pass_index: int) -> Color:
	if pass_index != MASSE:
		return c
	var g := clampf(_lum(c) / _natural_lum * 0.5, 0.0, 1.0)
	return Color(g, g, g, c.a)


func _on(pass_index: int) -> bool:
	return pass_index == _pass


func _push(t: Transform2D) -> void:
	_stack.append(_xf)
	_xf = _xf * t
	_apply_xf()


func _pop() -> void:
	_xf = _stack.pop_back()
	_apply_xf()


func _apply_xf() -> void:
	_ci.draw_set_transform_matrix(_base * _xf)


func _circle(p: Vector2, r: float, c: Color, pass_index: int) -> void:
	if _on(pass_index) and r > 0.0:
		_ci.draw_circle(p, r, _col(c, pass_index))


func _ellipse_pts(p: Vector2, rx: float, ry: float, rot := 0.0, n := 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := float(i) / n * TAU
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


func _ellipse(p: Vector2, rx: float, ry: float, rot: float, c: Color, pass_index: int) -> void:
	if _on(pass_index) and rx > 0.0 and ry > 0.0:
		_ci.draw_colored_polygon(_ellipse_pts(p, rx, ry, rot), _col(c, pass_index))


func _poly(pts: PackedVector2Array, c: Color, pass_index: int) -> void:
	if _on(pass_index):
		_ci.draw_colored_polygon(pts, _col(c, pass_index))


func _outline(pts: PackedVector2Array, c: Color, width: float, pass_index: int) -> void:
	if not _on(pass_index):
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	_ci.draw_polyline(closed, _col(c, pass_index), width)
	for p in pts:
		_ci.draw_circle(p, width * 0.5, _col(c, pass_index))


## A stroke with round caps (lineCap round of the sketches).
func _line(a: Vector2, b: Vector2, c: Color, width: float, pass_index: int) -> void:
	if not _on(pass_index):
		return
	var col := _col(c, pass_index)
	_ci.draw_line(a, b, col, width)
	if width >= 1.5:
		_ci.draw_circle(a, width * 0.5, col)
		_ci.draw_circle(b, width * 0.5, col)


func _quad(p0: Vector2, ctrl: Vector2, p1: Vector2, c: Color, width: float, pass_index: int) -> void:
	if not _on(pass_index):
		return
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(p0.lerp(ctrl, t).lerp(ctrl.lerp(p1, t), t))
	var col := _col(c, pass_index)
	_ci.draw_polyline(pts, col, width)
	if width >= 1.5:
		_ci.draw_circle(p0, width * 0.5, col)
		_ci.draw_circle(p1, width * 0.5, col)


func _rect(r: Rect2, c: Color, pass_index: int) -> void:
	if _on(pass_index):
		_ci.draw_rect(r, _col(c, pass_index))


## An ellipse clipped to polygon clip (the sketches' ctx.clip()).
func _clipped_ellipse(clip: PackedVector2Array, p: Vector2, rx: float, ry: float, rot: float, c: Color,
		pass_index: int) -> void:
	if not _on(pass_index):
		return
	for part in Geometry2D.intersect_polygons(_ellipse_pts(p, rx, ry, rot), clip):
		_ci.draw_colored_polygon(part, _col(c, pass_index))


static func _shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


# --- Shared shapes ---------------------------------------------------------------------------------------

## Overlapping round blobs with an outline under them and a highlight on each (masse).
func _canopy(p: Vector2, s: float, cols: Array, seed_value: int, hl: Color, n := 6) -> Array:
	_seed(seed_value)
	var blobs := []
	for k in n:
		var a := float(k) / n * 6.283 + _r()
		var d := s * (0.35 + _r() * 0.35)
		blobs.append([p + Vector2(cos(a), sin(a)) * d, s * (0.5 + _r() * 0.25)])
	blobs.append([p, s * 0.7])
	for b in blobs:
		_circle(b[0], b[1] + 1.8, OUT, DESSOUS)
	for k in blobs.size():
		_circle(blobs[k][0], blobs[k][1], cols[k % cols.size()], MASSE)
	for b in blobs:
		_circle(b[0] + Vector2(-b[1] * 0.3, -b[1] * 0.35), b[1] * 0.45, hl, MASSE)
	return blobs


func _star_pts(p: Vector2, radius: float, spikes: int, jit: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in spikes * 2:
		var a := float(i) / (spikes * 2) * 6.283 + 0.2
		var rr := (radius * 0.62 if i % 2 else radius) * (1.0 - jit + _r() * jit * 2.0)
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	_r() # the sketch draws one more point (closing it), which uses one draw
	return pts


func _star(p: Vector2, radius: float, spikes: int, jit: float, c: Color, pass_index: int) -> void:
	_poly(_star_pts(p, radius, spikes, jit), c, pass_index)


func _conifer(p: Vector2, s: float, cols: Array, seed_value: int) -> void:
	_seed(seed_value)
	_star(p, s + 2, 11, 0.12, OUT, DESSOUS)
	for layer_index in cols.size():
		_star(p - Vector2.ONE * layer_index * 0.8, s * (1.0 - layer_index * 0.23), 11 - layer_index, 0.12,
			cols[layer_index], MASSE)
	_circle(p - Vector2(3, 3), s * 0.12, Color(150 / 255.0, 170 / 255.0, 110 / 255.0, 0.35), MASSE)


func _rock(p: Vector2, s: float, seed_value: int, base: Color, sx := 1.0, sy := 1.0) -> PackedVector2Array:
	_seed(seed_value)
	var pts := PackedVector2Array()
	for i in 8:
		var a := float(i) / 8 * 6.283 + _r() * 0.4
		var rr := s * (0.75 + _r() * 0.3)
		pts.append(p + Vector2(cos(a) * rr * sx, sin(a) * rr * sy))
	_outline(pts, ROCK_OUT, 2.6, DESSOUS)
	_poly(pts, base, MASSE)
	_clipped_ellipse(pts, p + Vector2(-s * 0.3, -s * 0.35), s * 0.7, s * 0.45, -0.5, Color(1.0, 0.98, 0.92, 0.16), MASSE)
	_clipped_ellipse(pts, p + Vector2(s * 0.45, s * 0.5), s * 0.8, s * 0.5, -0.5, Color(0, 0, 0, 0.18), MASSE)
	if _on(MASSE):
		_ci.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.2, -s * 0.1), p + Vector2(s * 0.15, s * 0.2),
			p + Vector2(s * 0.1, s * 0.45)]), _col(Color(30 / 255.0, 28 / 255.0, 24 / 255.0, 0.45), MASSE), 1.0)
	return pts


# --- The 20 drawings -----------------------------------------------------------------------------------------

func _d_chene() -> void:
	_canopy(CENTER, 34, [Color("#34472a"), Color("#3d5230"), Color("#2f4026")], 11, Color(120 / 255.0, 140 / 255.0, 80 / 255.0, 0.22), 7)


func _d_bouleau() -> void:
	_canopy(CENTER, 24, [Color("#56683a"), Color("#617340"), Color("#4b5c33")], 5, Color(190 / 255.0, 200 / 255.0, 130 / 255.0, 0.22), 7)
	var white := Color(225 / 255.0, 220 / 255.0, 205 / 255.0, 0.7)
	for seg in [[Vector2(60, 92), Vector2(66, 86)], [Vector2(92, 64), Vector2(98, 60)]]:
		_line(_m(seg[0]), _m(seg[1]), white, 2.0, DESSUS)


func _d_saule() -> void:
	_seed(9)
	var strands := []
	for i in 70:
		var a := float(i) / 70 * 6.283 + _r() * 0.2
		var d0 := 8 + _r() * 8
		var d1 := 26 + _r() * 10
		strands.append([CENTER + Vector2(cos(a), sin(a)) * d0, CENTER + Vector2(cos(a + 0.2) * d1, sin(a + 0.2) * d1 + 3)])
	for st in strands:
		_quad(st[0], (st[0] + st[1]) * 0.5 + Vector2(2, -2), st[1], OUT, 5.5, DESSOUS)
	var cols := [Color("#56693a"), Color("#4b5e34"), Color("#62763f")]
	for i in strands.size():
		var st: Array = strands[i]
		_quad(st[0], (st[0] + st[1]) * 0.5 + Vector2(2, -2), st[1], cols[i % 3], 3.0, MASSE)
	_canopy(Vector2(75, 73), 16, [Color("#4f6336"), Color("#5a6e3c")], 3, Color(180 / 255.0, 190 / 255.0, 120 / 255.0, 0.2), 5)


func _d_sapin() -> void:
	_conifer(CENTER, 30, [Color("#1f3020"), Color("#263a26"), Color("#2e442c"), Color("#37502f")], 7)


func _d_pin() -> void:
	_seed(13)
	var turn := _forme * 0.7
	for a in [0.0, 1.6, 3.1, 4.5]:
		_line(CENTER, CENTER + Vector2(cos(a + turn), sin(a + turn)) * 20, Color("#3a2c20"), 3.0, DESSOUS)
	var clusters := [[0.0, 22, 13], [1.6, 22, 12], [3.1, 21, 13], [4.5, 22, 12], [0.0, 0, 12]]
	var cols := [Color("#3a4b36"), Color("#425540"), Color("#36463a")]
	for k in clusters.size():
		var cl: Array = clusters[k]
		var p: Vector2 = CENTER + Vector2(cos(cl[0] + turn), sin(cl[0] + turn)) * cl[1]
		_star(p, cl[2] + 2, 9, 0.2, OUT, DESSOUS)
		_star(p, cl[2], 9, 0.2, cols[k % 3], MASSE)
		_star(p - Vector2(1.5, 1.5), cl[2] * 0.55, 7, 0.2, Color("#506446"), MASSE)


func _d_epicea_neige() -> void:
	_conifer(CENTER, 30, [Color("#203024"), Color("#27392a"), Color("#2f4430"), Color("#384f35")], 17)
	_seed(5)
	for i in 18:
		var a := _r() * 6.283
		var d := 6 + _r() * 20
		var rx := 2 + _r() * 2.5
		var ry := 1.5 + _r() * 1.5
		_ellipse(CENTER + Vector2(cos(a), sin(a)) * d - Vector2(2, 2), rx, ry, a, Color(205 / 255.0, 214 / 255.0, 220 / 255.0, 0.62), DESSUS)
	_circle(Vector2(73, 73), 4, Color(210 / 255.0, 218 / 255.0, 224 / 255.0, 0.7), DESSUS)


func _d_arbre_mort() -> void:
	var roots := [0.3, 1.7, 2.9, 4.2, 5.4]
	var turn := _forme * 0.6
	for spec in [[8.0, DARK, DESSOUS], [5.0, Color("#5a4b3c"), MASSE]]:
		_seed(3)
		for a in roots:
			_branch(CENTER, a + turn, 20.0, spec[0], 4, spec[1], spec[2])
	_circle(CENTER, 8, DARK, DESSOUS)
	_circle(CENTER, 6, Color("#6a5a48"), MASSE)


func _branch(p: Vector2, a: float, length: float, w: float, depth: int, c: Color, pass_index: int) -> void:
	if depth == 0:
		return
	var p2 := p + Vector2(cos(a), sin(a)) * length
	_line(p, p2, c, w, pass_index)
	_branch(p2, a - 0.45 - _r() * 0.3, length * 0.68, w * 0.62, depth - 1, c, pass_index)
	_branch(p2, a + 0.4 + _r() * 0.3, length * 0.62, w * 0.62, depth - 1, c, pass_index)


func _d_buisson() -> void:
	_canopy(CENTER, 17, [Color("#3a4d2c"), Color("#425632"), Color("#34462a")], 31, Color(120 / 255.0, 140 / 255.0, 80 / 255.0, 0.22), 6)


func _d_buisson_baies() -> void:
	_canopy(CENTER, 17, [Color("#36492b"), Color("#3e5230")], 41, Color(120 / 255.0, 140 / 255.0, 80 / 255.0, 0.22), 6)
	_seed(8)
	for i in 16:
		var a := _r() * 6.283
		var d := 3 + _r() * 14
		var p := CENTER + Vector2(cos(a), sin(a)) * d
		_circle(p, 2.6, DARK, DESSUS)
		_circle(p, 1.8, Color("#7e2f34") if i % 4 else Color("#4b3a6a"), DESSUS)


func _d_ronces() -> void:
	_seed(19)
	for pass_number in 2:
		for i in 26:
			var p0 := Vector2(50 + _r() * 50, 58 + _r() * 34)
			var a := _r() * 6.283
			var l := 12 + _r() * 16
			var ctrl := p0 + Vector2(cos(a + 1), sin(a + 1)) * l * 0.5
			var p1 := p0 + Vector2(cos(a), sin(a)) * l
			if pass_number == 0:
				_quad(p0, ctrl, p1, OUT, 3.4, DESSOUS)
			else:
				_quad(p0, ctrl, p1, Color("#5a3c32"), 1.6, DESSOUS)
	_seed(6)
	for i in 30:
		var p := Vector2(50 + _r() * 50, 58 + _r() * 34)
		_ellipse(p, 3.2, 2, _r() * 3, [Color("#2f4026"), Color("#3a4d2c")][i % 2], MASSE)


func _d_fougeres() -> void:
	_seed(23)
	for i in 8:
		var a := float(i) / 8 * 6.283 + _r() * 0.3
		var l := 24 + _r() * 8
		_push(Transform2D(a, CENTER))
		_quad(Vector2(2, 0), Vector2(l * 0.5, -3), Vector2(l, 1), OUT, 2.6, DESSOUS)
		var t := 4.0
		while t < l:
			var w := (1.0 - t / l) * 7 + 1.5
			var c := Color("#4f6a34") if i % 2 else Color("#5a763a")
			_line(Vector2(t, 0), Vector2(t + 2, -w), c, 1.6, MASSE)
			_line(Vector2(t, 0), Vector2(t + 2, w), c, 1.6, MASSE)
			t += 3.0
		_pop()


func _d_roseaux() -> void:
	_seed(29)
	var stalks := []
	for i in 34:
		stalks.append([Vector2(52 + _r() * 46, 62 + _r() * 28), -1.2 - _r() * 0.7, 9 + _r() * 10])
	for st in stalks:
		_line(st[0], st[0] + Vector2(cos(st[1]), sin(st[1])) * st[2], OUT, 3.0, DESSOUS)
	var cols := [Color("#6d7440"), Color("#5c6838"), Color("#7a7c4a")]
	for i in stalks.size():
		var st: Array = stalks[i]
		var tip: Vector2 = st[0] + Vector2(cos(st[1]), sin(st[1])) * st[2]
		_line(st[0], tip, cols[i % 3], 1.6, MASSE)
		if i % 4 == 0:
			_ellipse(tip, 2.6, 4.4, st[1] + 1.57, DARK, DESSUS)
			_ellipse(tip, 1.6, 3.4, st[1] + 1.57, Color("#5c3c24"), DESSUS)


func _d_hautes_herbes() -> void:
	_seed(37)
	var cols := [Color("#7d8248"), Color("#6e7640"), Color("#8c8a52")]
	for clump in [Vector2(60, 68), Vector2(84, 62), Vector2(72, 84), Vector2(94, 86), Vector2(52, 90), Vector2(100, 70)]:
		var cp := _m(clump)
		for i in 18:
			var a := -1.57 + (_r() - 0.5) * 2.6
			var l := 10 + _r() * 12
			_quad(cp, cp + Vector2(cos(a) * l * 0.5 + 2, sin(a) * l * 0.5), cp + Vector2(cos(a), sin(a)) * l, cols[i % 3], 1.5, MASSE)


func _d_champignons() -> void:
	_seed(43)
	for m in [[Vector2(64, 70), 7.0], [Vector2(80, 66), 9.0], [Vector2(88, 82), 6.0], [Vector2(70, 86), 5.0], [Vector2(58, 80), 4.0]]:
		var p := _m(m[0])
		var s: float = m[1]
		_circle(p, s + 1.4, DARK, DESSOUS)
		_circle(p, s, Color("#8a5a3a"), MASSE)
		_circle(p - Vector2(s, s) * 0.3, s * 0.45, Color(240 / 255.0, 220 / 255.0, 190 / 255.0, 0.35), MASSE)
		for i in 3:
			_circle(p + Vector2((_r() - 0.5) * s, (_r() - 0.5) * s), 0.9, Color(232 / 255.0, 220 / 255.0, 200 / 255.0, 0.8), DESSUS)


func _d_rocher() -> void:
	_rock(CENTER, 22, 51, Color("#7a766e"))


func _d_rocher_moussu() -> void:
	var pts := _rock(CENTER, 32, 61, Color("#6e6c66"), 1.0, 0.85)
	_seed(9)
	for i in 9:
		var p := Vector2(60 + _r() * 26, 58 + _r() * 20)
		var rx := 6 + _r() * 7
		var ry := 4 + _r() * 5
		var c := Color(78 / 255.0, 98 / 255.0, 52 / 255.0, 0.85) if i % 2 == 0 else Color(92 / 255.0, 112 / 255.0, 58 / 255.0, 0.8)
		_clipped_ellipse(pts, p, rx, ry, _r() * 3, c, DESSUS)


func _d_eboulis() -> void:
	_seed(71)
	var stones := []
	for i in 11:
		stones.append([Vector2(50 + _r() * 50, 52 + _r() * 46), 4 + _r() * 7, 0.85 + _r() * 0.25])
	for i in stones.size():
		var st: Array = stones[i]
		_rock(st[0], st[1], 100 + i, _shade(Color("#7a766e"), st[2]))


func _d_menhir() -> void:
	var stretch: Vector2 = [Vector2(0.75, 1.25), Vector2(0.85, 1.15), Vector2(0.7, 1.35)][_forme % 3]
	var pts := _rock(Vector2(72, 72), 15, 81, Color("#75726a"), stretch.x, stretch.y)
	_seed(3)
	for i in 6:
		var p := Vector2(64 + _r() * 16, 58 + _r() * 28)
		var r := 1.5 + _r() * 2.5
		_clipped_ellipse(pts, p, r, r, 0.0, Color(170 / 255.0, 168 / 255.0, 120 / 255.0, 0.55), DESSUS)


func _d_souche() -> void:
	var face := Vector2(74, 74) + Vector2(-1, 1) * _forme
	_circle(CENTER, 16, DARK, DESSOUS)
	_circle(CENTER, 14.5, Color("#4e3826"), MASSE)
	_circle(face, 11, Color("#a2875e"), DESSUS)
	if _on(DESSUS):
		for rr in [8.0, 5.0, 2.5]:
			_ci.draw_arc(face, rr, 0, TAU, 24, Color(110 / 255.0, 84 / 255.0, 56 / 255.0, 0.7), 1.0)
	var crack := -0.6 + _forme * 2.1
	_line(face, face + Vector2(cos(crack), sin(crack)) * 10.5, Color(60 / 255.0, 40 / 255.0, 25 / 255.0, 0.8), 1.0, DESSUS)


func _d_tronc() -> void:
	var half: float = [46.0, 38.0, 42.0][_forme % 3]
	_push(Transform2D(-0.5, CENTER))
	_rect(Rect2(-half, -10, half * 2, 20), DARK, DESSOUS)
	_rect(Rect2(-half + 2, -8.5, half * 2 - 4, 17), Color("#5a4230"), MASSE)
	_rect(Rect2(-half + 2, -8.5, half * 2 - 4, 5), Color(1.0, 230 / 255.0, 200 / 255.0, 0.12), MASSE)
	var x := -half + 6
	while x < half - 6:
		_line(Vector2(x, -7), Vector2(x + 5, 7), Color(30 / 255.0, 20 / 255.0, 12 / 255.0, 0.6), 1.0, MASSE)
		x += 7
	_ellipse(Vector2(half - 2, 0), 5, 10, 0, DARK, DESSOUS)
	_ellipse(Vector2(half - 2, 0), 3.6, 8.4, 0, Color("#a2875e"), DESSUS)
	_ellipse(Vector2(-20 + _forme * 14, -3), 9, 4, 0, Color(78 / 255.0, 98 / 255.0, 52 / 255.0, 0.8), DESSUS)
	_pop()
