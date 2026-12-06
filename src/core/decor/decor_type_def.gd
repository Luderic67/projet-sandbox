class_name DecorTypeDef
extends RefCounted
## A decor type of the catalogue (ADR-0015 §1): drawn by a drawing function known by the game (`dessin`), with a
## natural colour for its tintable mass, the world size of its drawing cell, a pick radius and a shadow.

## Drawing functions known by the display (DecorPainter).
const DESSINS := ["chene", "bouleau", "saule", "sapin", "pin", "epicea_neige", "arbre_mort",
	"buisson", "buisson_baies", "ronces", "fougeres", "roseaux", "hautes_herbes", "champignons",
	"rocher", "rocher_moussu", "eboulis", "menhir", "souche", "tronc"]
## Families, in the order of the editor, with their titles.
const FAMILIES := ["arbres", "vegetation", "roches", "bois"]
const FAMILY_TITLES := ["Arbres", "Végétation basse", "Roches", "Bois"]
const MIN_FORMES := 3

var id: String
var name: String
var famille: String
var dessin: String
## Natural colour of the tintable mass.
var couleur: Color
## World size (units) of the drawing cell at size 1.
var etendue: float
## Radius (units) of the mass, for picking at size 1.
var rayon: float
## Radii (units) of the cast shadow at size 1.
var ombre: Vector2
## Number of shapes.
var formes: int
## Obstacle radius (units) for the adventurers at size 1 (ADR-0017 §3); 0: walked through.
var pied := 0.0
## Plural name, lower case, for the adventurers' sentences (« chênes »).
var pluriel := ""


func _init(p_id: String, p_name: String, p_famille: String, p_dessin: String, p_couleur: Color, p_etendue: float,
		p_rayon: float, p_ombre: Vector2, p_formes: int) -> void:
	id = p_id
	name = p_name
	famille = p_famille
	dessin = p_dessin
	couleur = p_couleur
	etendue = p_etendue
	rayon = p_rayon
	ombre = p_ombre
	formes = p_formes
