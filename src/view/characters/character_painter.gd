class_name CharacterPainter
extends RefCounted
## The character drawings of the validated mockup (docs/maquettes/races-editeur.html, const P and figure()), ported to
## CanvasItem draw calls (ADR-0016 §2). Drawings keep the mockup's frame (units, foot at (0, 0), head centre at
## (0, HEAD_Y)); each is centred in its atlas cell on its anchor (anchor()). Each primitive belongs to one pass:
##   DESSOUS (0): the dark outlines;
##   MASSE (1): what takes a race colour (skin, hair or outfit), as grey = shade factor ÷ 2, tinted by the shader;
##   DESSUS (2): fixed colours (blush, eyes, horns, beaks...), drawn as is.

const DESSOUS := 0
const MASSE := 1
const DESSUS := 2

const OUT := Color("#2b2220")
const BLUSH := Color("#d9a0a0")
const HR := CharacterModel.HEAD_R
const HY := CharacterModel.HEAD_Y
## Outline width in the DESSOUS pass: the fill covers its inner half, about the mockup's 1-unit stroke remains.
const OUTLINE := 1.3
const HEAD_ANCHOR := Vector2(0, CharacterModel.HEAD_Y)
const BODY_ANCHOR := Vector2(0, -12)
## Radius of the ring drawing (sol_anneau), in units: the view scales it to the group's ellipse.
const RING_R := 14.0

## Drawings of the body, shared by every character.
const BODY := ["corps_jambe", "corps_torse", "corps_torse_dos", "corps_tete", "corps_tete_dos", "corps_joues",
	"corps_yeux_fermes", "sol_ombre", "sol_anneau"]
## Back views of the hairstyles (figure(), back): the back of the skull, plus the long hair, bun, pigtails or crest.
## Hairstyle variant -> its back drawing.
const BACK := {"courte": "coiffure_courte_dos", "meche": "coiffure_meche_dos", "chignon": "coiffure_chignon_dos",
	"longue": "coiffure_longue_dos", "couettes": "coiffure_couettes_dos", "herissee": "coiffure_herissee_dos",
	"crete": "coiffure_crete_dos"}
const HEAD_PREFIXES := ["yeux_", "oreilles_", "coiffure_", "cornes_", "bouche_", "nez_", "pilosite_", "motifs_",
	"corps_tete", "corps_joues", "corps_yeux_fermes"]

var _ci: CanvasItem
var _pass := 0
var _base := Transform2D.IDENTITY
var _subpaths: Array[PackedVector2Array] = []
var _closed: Array[bool] = []


## Where drawing dessin sits in its cell: the cell's centre is this point of the mockup frame.
static func anchor(dessin: String) -> Vector2:
	if dessin.begins_with("sol_"):
		return Vector2.ZERO
	for p in HEAD_PREFIXES:
		if dessin.begins_with(p):
			return HEAD_ANCHOR
	return BODY_ANCHOR


func known(dessin: String) -> bool:
	return has_method("_d_" + dessin)


## Draws pass pass_index of dessin. base maps the cell's unit frame (anchor at (0, 0)) to the target.
func paint(ci: CanvasItem, dessin: String, pass_index: int, base := Transform2D.IDENTITY) -> void:
	_ci = ci
	_pass = pass_index
	_base = base * Transform2D(0.0, -anchor(dessin))
	_ci.draw_set_transform_matrix(_base)
	if known(dessin):
		call("_d_" + dessin)
	_ci.draw_set_transform_matrix(base)


# --- Path building (the mockup's canvas calls) --------------------------------------------------------------

func _begin() -> void:
	_subpaths.clear()
	_closed.clear()


func _mv(x: float, y: float) -> void:
	_subpaths.append(PackedVector2Array([Vector2(x, y)]))
	_closed.append(false)


func _cur() -> PackedVector2Array:
	if _subpaths.is_empty():
		_subpaths.append(PackedVector2Array())
		_closed.append(false)
	return _subpaths[-1]


func _add(p: Vector2) -> void:
	var sp := _cur()
	sp.append(p)
	_subpaths[-1] = sp


func _ln(x: float, y: float) -> void:
	_add(Vector2(x, y))


func _qd(cx: float, cy: float, x: float, y: float) -> void:
	var sp := _cur()
	var p0 := sp[-1] if not sp.is_empty() else Vector2(cx, cy)
	var c := Vector2(cx, cy)
	var p1 := Vector2(x, y)
	for i in range(1, 11):
		var t := i / 10.0
		_add(p0.lerp(c, t).lerp(c.lerp(p1, t), t))


## Canvas arc: from a0 to a1, clockwise on screen unless ccw; a sweep of 2π or more is a full circle.
func _arc(cx: float, cy: float, r: float, a0: float, a1: float, ccw := false) -> void:
	var sweep := a1 - a0
	if not ccw:
		if sweep >= TAU:
			sweep = TAU
		elif sweep < 0.0:
			sweep = fposmod(sweep, TAU)
	else:
		if -sweep >= TAU:
			sweep = -TAU
		elif sweep > 0.0:
			sweep = fposmod(sweep, TAU) - TAU
	var n := maxi(4, int(ceil(absf(sweep) / TAU * 32.0)))
	for i in n + 1:
		var a := a0 + sweep * i / n
		_add(Vector2(cx + cos(a) * r, cy + sin(a) * r))


func _circle(cx: float, cy: float, r: float) -> void:
	_subpaths.append(PackedVector2Array())
	_closed.append(true)
	_arc(cx, cy, r, 0.0, TAU)
	var sp := _subpaths[-1]
	sp.remove_at(sp.size() - 1)
	_subpaths[-1] = sp


func _ell(cx: float, cy: float, rx: float, ry: float, rot := 0.0) -> void:
	var sp := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		sp.append(Vector2(cx, cy) + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	_subpaths.append(sp)
	_closed.append(true)


func _rrect(x: float, y: float, w: float, h: float, r: float) -> void:
	r = minf(r, minf(w, h) / 2.0)
	_subpaths.append(PackedVector2Array())
	_closed.append(true)
	_arc(x + w - r, y + r, r, -PI / 2, 0.0)
	_arc(x + w - r, y + h - r, r, 0.0, PI / 2)
	_arc(x + r, y + h - r, r, PI / 2, PI)
	_arc(x + r, y + r, r, PI, PI * 1.5)


func _close() -> void:
	if not _closed.is_empty():
		_closed[-1] = true


# --- Painting ---------------------------------------------------------------------------------------------

## Fill with a race colour (shade factor k of the base) and the dark outline.
func _fst(k := 1.0, width := 1.0) -> void:
	_outline(width)
	_fill_pass(Color(k * 0.5, k * 0.5, k * 0.5), MASSE)


## Fill with a fixed colour and the dark outline.
func _fsf(c: Color, width := 1.0) -> void:
	_outline(width)
	_fill_pass(c, DESSUS)


## Fill only, with a race colour (shade k) or a fixed colour.
func _ft(k: float) -> void:
	_fill_pass(Color(k * 0.5, k * 0.5, k * 0.5), MASSE)


func _ff(c: Color) -> void:
	_fill_pass(c, DESSUS)


## Stroke of the current path (open unless closed) in pass p; a race colour when tint_k >= 0.
func _stroke(c: Color, width: float, p := DESSUS, tint_k := -1.0) -> void:
	if _pass != p:
		return
	var col := Color(tint_k * 0.5, tint_k * 0.5, tint_k * 0.5) if tint_k >= 0.0 else c
	for i in _subpaths.size():
		var pts := _subpaths[i]
		if pts.size() < 2:
			continue
		if _closed[i]:
			pts = pts.duplicate()
			pts.append(pts[0])
		_ci.draw_polyline(pts, col, width, true)
		if col.a >= 1.0: # round joints; a translucent stroke would show them as dots
			for q in pts:
				_ci.draw_circle(q, width * 0.5, col, true, -1.0, true)


func _outline(width: float) -> void:
	if _pass != DESSOUS:
		return
	var saved := _closed.duplicate()
	for i in _closed.size():
		_closed[i] = true
	_stroke(OUT, width * OUTLINE, DESSOUS)
	_closed = saved


func _fill_pass(c: Color, p: int) -> void:
	if _pass != p:
		return
	for pts in _subpaths:
		if pts.size() >= 3:
			var clean := _dedup(pts)
			if clean.size() >= 3 and not Geometry2D.triangulate_polygon(clean).is_empty():
				_ci.draw_colored_polygon(clean, c)
			else:
				for part in Geometry2D.decompose_polygon_in_convex(clean):
					_ci.draw_colored_polygon(part, c)


static func _dedup(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		if out.is_empty() or out[-1].distance_to(p) > 0.001:
			out.append(p)
	if out.size() > 1 and out[0].distance_to(out[-1]) < 0.001:
		out.remove_at(out.size() - 1)
	return out


# --- Body -------------------------------------------------------------------------------------------------

func _d_corps_jambe() -> void:
	_begin(); _rrect(-1.5, -CharacterModel.LEG_H, 3.0, CharacterModel.LEG_H, 1.0); _fst(0.6)


func _torso(front: bool) -> void:
	var bw := CharacterModel.BODY_W
	_begin(); _rrect(-bw / 2, CharacterModel.BODY_TOP, bw, CharacterModel.BODY_H, 2.6); _fst(1.0)
	if front:
		_begin(); _rrect(bw / 2 - 2.8, -9.8, 2.2, 5.8, 1.4); _ft(0.82)


func _d_corps_torse() -> void:
	_torso(true)


func _d_corps_torse_dos() -> void:
	_torso(false)


func _d_corps_tete() -> void:
	_begin(); _circle(0, HY, HR); _fst(1.0)
	_begin(); _mv(cos(-0.2) * (HR - 0.6), HY + sin(-0.2) * (HR - 0.6))
	_arc(0, HY, HR - 0.6, -0.2, 1.5); _arc(0.6, HY + 0.3, HR - 1.9, 1.5, -0.2, true); _close(); _ft(0.85)


## The head seen from the back: the same skull, without the cheek shading.
func _d_corps_tete_dos() -> void:
	_begin(); _circle(0, HY, HR); _fst(1.0)


func _d_corps_joues() -> void:
	var c := Color(BLUSH, 0.7)
	_begin(); _ell(-3.6, HY + 3.4, 1.1, 0.55); _ell(3.6, HY + 3.4, 1.1, 0.55); _ff(c)


func _d_corps_yeux_fermes() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 2.5 - 1.1, HY + 1.7); _qd(s * 2.5, HY + 2.3, s * 2.5 + 1.1, HY + 1.7); _stroke(OUT, 0.8)


func _d_sol_ombre() -> void:
	_begin(); _ell(0, 0, 7.0, 2.4); _ff(Color(10 / 255.0, 14 / 255.0, 8 / 255.0, 0.35))


func _d_sol_anneau() -> void:
	_begin(); _ell(0, 0, RING_R, RING_R)
	_ff(Color(240 / 255.0, 228 / 255.0, 190 / 255.0, 0.10))
	_stroke(Color(240 / 255.0, 228 / 255.0, 190 / 255.0, 0.55), 1.2, DESSUS)


# --- Wings (drawn at the foot frame) ---------------------------------------------------------------------

func _d_ailes_plumes() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 3, -9); _qd(s * 13, -16, s * 12, -6); _qd(s * 9, -7, s * 8, -4); _qd(s * 6, -6, s * 3, -5); _close()
		_fsf(Color("#efe8dc"))


func _d_ailes_chauve_souris() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 3, -10); _ln(s * 12, -15); _ln(s * 11, -7); _ln(s * 8.5, -8.5); _ln(s * 7, -5); _ln(s * 3, -6); _close()
		_fsf(Color("#5a4a5a"))


func _d_ailes_fee() -> void:
	var c := Color(Color("#cfe6f0"), 0.7)
	for s in [-1.0, 1.0]:
		_begin(); _ell(s * 7, -12, 4.2, 2.4, s * -0.6); _fsf(c)
		_begin(); _ell(s * 6, -6.5, 2.8, 1.7, s * 0.5); _fsf(c)


func _d_ailes_dragonnet() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 3, -9); _ln(s * 8, -13); _ln(s * 7.5, -9); _ln(s * 9, -7.5); _ln(s * 3.5, -6); _close()
		_fsf(Color("#8a5a3a"))


# --- Tails (foot frame, on the right; the view mirrors them in profile) --------------------------------------

func _d_queue_pompon() -> void:
	_begin(); _circle(5.6, -5.5, 2.2); _fst(1.0)


func _d_queue_chat() -> void:
	_begin(); _mv(4, -5); _qd(10, -5, 8.5, -11)
	_stroke(OUT, 2.6, DESSOUS)
	_stroke(OUT, 1.4, MASSE, 1.0)


func _d_queue_renard() -> void:
	_begin(); _mv(4, -6); _qd(12, -4, 11, -12); _qd(8, -9, 4, -8.5); _close(); _fsf(Color("#c8743a"))
	_begin(); _circle(10.6, -11, 1.4); _ff(Color("#f2eee6"))


func _d_queue_lezard() -> void:
	_begin(); _mv(4, -7); _qd(9, -3, 12, -1.5); _qd(8, -2.5, 4, -4); _close(); _fst(1.0)


func _d_queue_diable() -> void:
	_begin(); _mv(4, -5); _qd(10, -3, 9, -9); _stroke(OUT, 1.0, DESSOUS)
	_begin(); _mv(9, -9); _ln(7.6, -10.4); _ln(10.4, -11); _close(); _fsf(Color("#8a2a2a"))


# --- Ears -------------------------------------------------------------------------------------------------

func _d_oreilles_rondes() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _circle(s * (HR - 0.3), HY + 0.6, 1.7); _fst()


func _pointed_ear(length: float, lift: float) -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * (HR - 1.2), HY - 0.5); _ln(s * (HR + length), HY - lift); _ln(s * (HR - 0.6), HY + 2); _close(); _fst()


func _d_oreilles_elfe() -> void:
	_pointed_ear(6.0, 4.6)


func _d_oreilles_pointues_courtes() -> void:
	_pointed_ear(3.0, 3.0)


func _d_oreilles_lapin() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _ell(s * 2.6, HY - HR - 3.6, 1.8, 5, s * 0.15); _fst()
		_begin(); _ell(s * 2.6, HY - HR - 3.2, 0.8, 3.4, s * 0.15); _ff(BLUSH)


func _d_oreilles_chat() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 1.5, HY - HR + 0.6); _ln(s * 4.6, HY - HR - 3.2); _ln(s * 5.6, HY - HR + 2.6); _close(); _fst()


func _d_oreilles_ours() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _circle(s * 4.3, HY - HR + 1.4, 2.2); _fst()
		_begin(); _circle(s * 4.3, HY - HR + 1.4, 1.0); _ff(BLUSH)


func _d_oreilles_nageoires() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * (HR - 0.8), HY - 2); _qd(s * (HR + 4), HY - 3, s * (HR + 3.6), HY + 2.4)
		_qd(s * (HR + 1.5), HY + 1, s * (HR - 0.8), HY + 2); _close(); _fsf(Color("#8ab0b8"))


# --- Skin patterns ----------------------------------------------------------------------------------------

func _d_motifs_rousseur() -> void:
	_begin()
	for p in [Vector2(-3.4, 2.6), Vector2(-2.6, 3.4), Vector2(-4, 3.6), Vector2(3.4, 2.6), Vector2(2.6, 3.4), Vector2(4, 3.6)]:
		_circle(p.x, HY + p.y, 0.35)
	_ff(Color("#b8805a"))


func _d_motifs_taches() -> void:
	_begin(); _ell(-2.6, HY - 2.6, 1.8, 1.3, 0.4); _ell(3, HY - 3.4, 1.2, 0.9); _ell(4.2, HY + 0.4, 0.9, 0.7); _ft(0.72)


func _d_motifs_rayures() -> void:
	var c := Color("#6a4a32")
	for x in [-1.6, 0.0, 1.6]:
		_begin(); _mv(x, HY - HR + 0.6); _ln(x * 0.8, HY - 2.6); _stroke(c, 0.8)
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 5.6, HY); _ln(s * 4, HY + 0.6); _stroke(c, 0.8)


func _d_motifs_ecailles() -> void:
	var base := Color("#8aa070")
	var c := Color(base.r * 0.7, base.g * 0.7, base.b * 0.7)
	for i in 7:
		var x := -3.0 + (i % 4) * 2.0 + (1.0 if i > 3 else 0.0)
		var y := HY - 3.6 + (1.4 if i > 3 else 0.0)
		_begin(); _arc(x, y, 0.9, 0.2, PI - 0.2); _stroke(c, 0.5)


func _d_motifs_peinture() -> void:
	_begin()
	for s in [-1.0, 1.0]:
		_rrect(s * 3.2 - 0.9, HY + 2.4, 1.8, 0.6, 0.0)
		_rrect(s * 3.2 - 0.9, HY + 3.4, 1.8, 0.6, 0.0)
	_ff(Color("#5a7ab0"))


func _d_motifs_cicatrice() -> void:
	var c := Color("#8a4a3a")
	_begin(); _mv(1.2, HY - 2.4); _ln(3.8, HY + 0.6); _mv(1.8, HY - 0.6); _ln(3, HY - 1.2); _stroke(c, 0.6)


# --- Eyes -------------------------------------------------------------------------------------------------

func _d_yeux_points() -> void:
	_begin(); _ell(-2.5, HY + 1.7, 0.7, 1.1); _ell(2.5, HY + 1.7, 0.7, 1.1); _ff(OUT)


func _d_yeux_reflet() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _circle(s * 2.5, HY + 1.6, 1.3); _ff(OUT)
		_begin(); _circle(s * 2.5 - 0.45, HY + 1.15, 0.45); _ff(Color.WHITE)


func _d_yeux_mi_clos() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 2.5 - 1.2, HY + 1.6); _qd(s * 2.5, HY + 2.5, s * 2.5 + 1.2, HY + 1.6); _stroke(OUT, 0.8)


func _d_yeux_heureux() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 2.5 - 1.1, HY + 2.2); _qd(s * 2.5, HY + 0.6, s * 2.5 + 1.1, HY + 2.2); _stroke(OUT, 0.8)


func _d_yeux_grands() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _circle(s * 2.5, HY + 1.6, 1.6); _fsf(Color("#5a8ab0"), 0.6)
		_begin(); _circle(s * 2.5, HY + 1.8, 0.8); _ff(OUT)
		_begin(); _circle(s * 2.5 - 0.6, HY + 1.0, 0.45); _ff(Color.WHITE)


func _d_yeux_fentes() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _ell(s * 2.5, HY + 1.6, 1.3, 1.0); _fsf(Color("#d8b040"), 0.6)
		_begin(); _ell(s * 2.5, HY + 1.6, 0.3, 0.9); _ff(OUT)


func _d_yeux_lueur() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _circle(s * 2.5, HY + 1.6, 1.8); _ff(Color(160 / 255.0, 230 / 255.0, 1.0, 0.35))
		_begin(); _ell(s * 2.5, HY + 1.6, 0.9, 0.7); _ff(Color("#c8f4ff"))


# --- Noses ------------------------------------------------------------------------------------------------

func _d_nez_point() -> void:
	_begin(); _circle(0, HY + 3, 0.5); _ft(0.7)


func _d_nez_truffe() -> void:
	_begin(); _mv(-1, HY + 2.6); _ln(1, HY + 2.6); _ln(0, HY + 3.6); _close(); _ff(OUT)


func _d_nez_museau() -> void:
	_begin(); _ell(0, HY + 3.6, 2.4, 1.6); _fsf(Color("#f6ece0"), 0.6)
	_begin(); _ell(0, HY + 2.9, 0.8, 0.5); _ff(OUT)


func _d_nez_groin() -> void:
	var c := Color("#e0a8a0")
	_begin(); _ell(0, HY + 3.4, 1.7, 1.1); _fsf(c, 0.6)
	_begin(); _circle(-0.6, HY + 3.4, 0.3); _circle(0.6, HY + 3.4, 0.3); _ff(Color(c.r * 0.6, c.g * 0.6, c.b * 0.6))


func _d_nez_long_nez() -> void:
	_begin(); _ell(0.4, HY + 3.2, 0.9, 1.8, -0.3); _fst(0.9, 0.6)


# --- Mouths -----------------------------------------------------------------------------------------------

func _d_bouche_sourire() -> void:
	_begin(); _mv(-1, HY + 4); _qd(0, HY + 4.8, 1, HY + 4); _stroke(OUT, 0.6)


func _d_bouche_defenses() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 1.6, HY + 4.4); _ln(s * 2.2, HY + 2.4); _ln(s * 0.9, HY + 4.6); _close(); _fsf(Color("#f0ead0"), 0.5)


func _d_bouche_crocs() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 0.4, HY + 4); _ln(s * 1.4, HY + 4); _ln(s * 0.9, HY + 5.2); _close(); _fsf(Color.WHITE, 0.5)


func _d_bouche_bec() -> void:
	_begin(); _mv(-1.8, HY + 2.8); _ln(1.8, HY + 2.8); _ln(0, HY + 5); _close(); _fsf(Color("#e0a040"), 0.6)


func _d_bouche_moustaches_chat() -> void:
	for s in [-1.0, 1.0]:
		for d in [-0.5, 0.5]:
			_begin(); _mv(s * 1.6, HY + 3.4); _ln(s * 5.6, HY + 3.4 + d * 2); _stroke(OUT, 0.4)


# --- Facial hair ------------------------------------------------------------------------------------------

func _d_pilosite_courte() -> void:
	_begin(); _mv(cos(0.35) * HR, HY + sin(0.35) * HR); _arc(0, HY, HR, 0.35, PI - 0.35)
	_qd(0, HY + 2.6, HR * cos(0.35), HY + HR * sin(0.35)); _close(); _fst()


func _d_pilosite_longue() -> void:
	_begin(); _mv(-4.4, HY + 3.2); _qd(-3, HY + 9.5, 0, HY + 10.5); _qd(3, HY + 9.5, 4.4, HY + 3.2); _qd(0, HY + 5, -4.4, HY + 3.2)
	_close(); _fst()


func _d_pilosite_moustache() -> void:
	_begin(); _mv(0, HY + 3.4); _qd(-2.6, HY + 2.6, -3.2, HY + 4.4); _qd(-1.4, HY + 4, 0, HY + 4.2); _qd(1.4, HY + 4, 3.2, HY + 4.4)
	_qd(2.6, HY + 2.6, 0, HY + 3.4); _fst(1.0, 0.6)


func _d_pilosite_favoris() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * (HR - 0.4), HY - 1); _ln(s * (HR - 0.2), HY + 2.6); _ln(s * (HR - 2.4), HY + 3.6); _ln(s * (HR - 1.8), HY - 0.6)
		_close(); _fst(1.0, 0.6)


# --- Hairstyles -------------------------------------------------------------------------------------------

func _cap(a0: float, a1: float) -> void:
	_begin(); _mv(cos(a0) * HR, HY + sin(a0) * HR); _arc(0, HY, HR, a0, a1); _close(); _fst()


func _d_coiffure_courte() -> void:
	_cap(PI * 1.02, PI * 1.98)


func _d_coiffure_meche() -> void:
	_begin(); _mv(-HR, HY); _arc(0, HY, HR, PI, PI * 1.95); _qd(-1, HY - 1, -HR + 0.4, HY + 1.5); _close(); _fst()


func _bun() -> void:
	_begin(); _circle(0, HY - HR - 0.8, 2.4); _fst()


func _d_coiffure_chignon() -> void:
	_bun()
	_cap(PI * 1.05, PI * 1.95)


func _d_coiffure_longue() -> void:
	_begin(); _mv(-HR - 0.3, HY + 4.5); _arc(0, HY, HR + 0.3, PI * 0.95, PI * 2.05); _ln(HR + 0.3, HY + 4.5)
	_ln(HR - 1.4, HY - 1.4); _qd(0, HY - 4, -HR + 1.4, HY - 1.4); _close(); _fst()


func _pigtails() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _ell(s * (HR + 1.4), HY + 1, 1.8, 2.8, s * -0.3); _fst()


func _d_coiffure_couettes() -> void:
	_pigtails()
	_cap(PI * 1.02, PI * 1.98)


func _d_coiffure_herissee() -> void:
	_begin(); _mv(-HR, HY - 0.5)
	for i in 7:
		var a := PI * (1.0 + i / 6.0)
		var r := HR + (2.6 if i % 2 == 1 else 0.2)
		_ln(cos(a) * r, HY + sin(a) * r)
	_close(); _fst()


func _crest() -> void:
	_begin(); _mv(-1.6, HY - HR + 0.8); _ln(0, HY - HR - 3.6); _ln(1.6, HY - HR + 0.8); _close(); _fst()


func _d_coiffure_crete() -> void:
	_crest()


## Back of the skull in hair colour (figure(), back view).
func _back_cap() -> void:
	_begin(); _mv(cos(PI * 0.85) * HR, HY + sin(PI * 0.85) * HR); _arc(0, HY, HR, PI * 0.85, PI * 2.15); _close(); _fst()


func _d_coiffure_courte_dos() -> void:
	_back_cap()


func _d_coiffure_meche_dos() -> void:
	_back_cap()


func _d_coiffure_herissee_dos() -> void:
	_back_cap()


func _d_coiffure_longue_dos() -> void:
	_back_cap()
	_begin(); _rrect(-HR, HY, HR * 2, 5, 2); _fst()


func _d_coiffure_chignon_dos() -> void:
	_back_cap()
	_d_coiffure_chignon()


func _d_coiffure_couettes_dos() -> void:
	_back_cap()
	_d_coiffure_couettes()


func _d_coiffure_crete_dos() -> void:
	_back_cap()
	_crest()


# --- Horns ------------------------------------------------------------------------------------------------

const HORN := Color("#e8dcc0")


func _d_cornes_bosses() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 2.6 - 1.2, HY - HR + 0.6); _arc(s * 2.6, HY - HR + 0.6, 1.2, PI, 0.0); _close(); _fsf(HORN)


func _d_cornes_droites() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _mv(s * 1.6, HY - HR + 1.2); _ln(s * 3.2, HY - HR - 4); _ln(s * 3.8, HY - HR + 1.6); _close(); _fsf(HORN)


func _d_cornes_belier() -> void:
	for s in [-1.0, 1.0]:
		_begin(); _circle(s * (HR - 0.2), HY - 1.6, 2.4); _fsf(Color("#b8a890"))
		_begin(); _circle(s * (HR - 0.2), HY - 1.6, 1.1); _stroke(OUT, 1.0, DESSUS)


func _d_cornes_licorne() -> void:
	_begin(); _mv(-1, HY - HR + 1); _ln(0, HY - HR - 5); _ln(1, HY - HR + 1); _close(); _fsf(Color("#f0e0a0"))


func _d_cornes_bois_de_cerf() -> void:
	var c := Color("#6a4a32")
	for s in [-1.0, 1.0]:
		_begin()
		_mv(s * 2.4, HY - HR + 1); _ln(s * 4.4, HY - HR - 4)
		_mv(s * 3.4, HY - HR - 1.6); _ln(s * 6, HY - HR - 2.4)
		_mv(s * 4.4, HY - HR - 4); _ln(s * 3.2, HY - HR - 6)
		_mv(s * 4.4, HY - HR - 4); _ln(s * 6.4, HY - HR - 5.4)
		_stroke(c, 1.0)
