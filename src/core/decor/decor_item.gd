class_name DecorItem
extends RefCounted
## One placed decor element (ADR-0015 §1): its foot position, shape, size, orientation and colour.

const MIN_TAILLE := 0.25
const MAX_TAILLE := 4.0

## Unique in the world (WorldData.new_decor_id), -1 for an element not placed yet.
var id := -1
var type_id := ""
## Foot position, in world units.
var pos := Vector2.ZERO
var forme := 0
## Size factor, clamped to [MIN_TAILLE, MAX_TAILLE].
var taille := 1.0:
	set(v):
		taille = clampf(v, MIN_TAILLE, MAX_TAILLE)
## Radians.
var angle := 0.0
## Chosen colour, used when naturelle is false.
var couleur := Color.WHITE
## True: the element follows the natural colour of its type.
var naturelle := true
## Hue, saturation and value shift drawn at placement, never changed afterwards.
var ecart := Vector3.ZERO
## 1 except after a merge (multiplied by the opacity of the merged layer).
var opacite := 1.0


func copy() -> DecorItem:
	var c := DecorItem.new()
	c.id = id
	c.type_id = type_id
	c.pos = pos
	c.forme = forme
	c.taille = taille
	c.angle = angle
	c.couleur = couleur
	c.naturelle = naturelle
	c.ecart = ecart
	c.opacite = opacite
	return c


func is_equal(o: DecorItem) -> bool:
	return o != null and id == o.id and type_id == o.type_id and pos.is_equal_approx(o.pos) and forme == o.forme \
		and is_equal_approx(taille, o.taille) and is_equal_approx(angle, o.angle) and naturelle == o.naturelle \
		and couleur.is_equal_approx(o.couleur) and ecart.is_equal_approx(o.ecart) and is_equal_approx(opacite, o.opacite)


## The displayed colour: the natural colour of the type (natural) or the chosen one, shifted by ecart in HSV.
func final_color(natural: Color) -> Color:
	var base := natural if naturelle else couleur
	if ecart == Vector3.ZERO:
		return base
	var h := fposmod(base.h + ecart.x, 1.0)
	var s := clampf(base.s * (1.0 + ecart.y), 0.0, 1.0)
	var v := clampf(base.v * (1.0 + ecart.z), 0.0, 1.0)
	return Color.from_hsv(h, s, v, base.a)
