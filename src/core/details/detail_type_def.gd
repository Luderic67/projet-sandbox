class_name DetailTypeDef
extends RefCounted
## A detail kind of the catalogue (ADR-0014 §3): drawn with a motif known by the display shader, paintable on
## any ground. Kinds that follow the stroke (steps, hooves, ruts) read the stroke trace of their layer.

enum Motif { BRINS, FLEURS, HERBES_SECHES, HERBES_DUNES, MOUSSE, RACINES, ALGUES,
	CAILLOUX, GRAVILLONS, GALETS, BLOCS, COQUILLAGES, BOIS_FLOTTE, FEUILLES,
	PAS, SABOTS, ORNIERES, TRACES_ANIMAUX, FRACTURES, FISSURES, FLAQUES, GLACE }
const MOTIF_NAMES := ["brins", "fleurs", "herbes_seches", "herbes_dunes", "mousse", "racines", "algues",
	"cailloux", "gravillons", "galets", "blocs", "coquillages", "bois_flotte", "feuilles",
	"pas", "sabots", "ornieres", "traces_animaux", "fractures", "fissures", "flaques", "glace"]
## Families, in the order of the editor, with their titles.
const FAMILIES := ["plantes", "objets", "traces", "eau"]
const FAMILY_TITLES := ["Plantes", "Objets posés", "Traces au sol", "Eau et glace"]
## Drawing order: what changes the ground first, then plants and objects (ADR-0014 §3).
const DRAW_ORDER := [Motif.FLAQUES, Motif.GLACE, Motif.FISSURES, Motif.FRACTURES, Motif.ORNIERES, Motif.SABOTS,
	Motif.PAS, Motif.TRACES_ANIMAUX, Motif.MOUSSE, Motif.RACINES, Motif.ALGUES, Motif.FEUILLES, Motif.GRAVILLONS,
	Motif.CAILLOUX, Motif.GALETS, Motif.COQUILLAGES, Motif.BOIS_FLOTTE, Motif.BLOCS, Motif.HERBES_SECHES,
	Motif.HERBES_DUNES, Motif.BRINS, Motif.FLEURS]
## Motifs that are pressed into the ground (drawn by changing its colour, received through its "marques").
const GROUND_MARKS := [Motif.FLAQUES, Motif.GLACE, Motif.FISSURES, Motif.FRACTURES, Motif.ORNIERES, Motif.SABOTS,
	Motif.PAS, Motif.TRACES_ANIMAUX]
const MAX_FACTOR := 4.0

var id: String
var name: String
var famille: String
var motif: int
var suit_le_trait := false
## Multiplies the number of motifs drawn (0..4).
var quantite := 1.0
## Multiplies the size of the motifs (0..4).
var taille := 1.0


func _init(p_id: String, p_name: String, p_famille: String, p_motif: int, p_suit := false, p_quantite := 1.0,
		p_taille := 1.0) -> void:
	id = p_id
	name = p_name
	famille = p_famille
	motif = p_motif
	suit_le_trait = p_suit
	quantite = clampf(p_quantite, 0.0, MAX_FACTOR)
	taille = clampf(p_taille, 0.0, MAX_FACTOR)


## Rank in the drawing order (lower is drawn first).
var draw_order: int:
	get:
		return DRAW_ORDER.find(motif)
