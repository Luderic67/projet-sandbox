class_name PlaceNamer
extends RefCounted
## Places as the adventurers name them (ADR-0017 §4): cells of PLACE_CELL units, and a name made of the dominant decor
## family within 300 units and the direction from the arrival point, in 8 sectors (north is up: y negative).

const NEAR_ARRIVAL := 400.0
const SENSE_RADIUS := 300.0
const PLACES := {"arbres": "la forêt", "roches": "les rochers", "vegetation": "les buissons", "bois": "les vieux bois",
	"": "la plaine"}
## From east, clockwise on screen (y down): east, south-east, south…
const SECTORS := ["à l'est", "au sud-est", "au sud", "au sud-ouest", "à l'ouest", "au nord-ouest", "au nord",
	"au nord-est"]


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / SimTuning.PLACE_CELL), floori(p.y / SimTuning.PLACE_CELL))


static func cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * SimTuning.PLACE_CELL


static func name_of(p: Vector2, arrival: Vector2, world: WorldData, registry: DecorTypeRegistry) -> String:
	if p.distance_to(arrival) < NEAR_ARRIVAL:
		return "près de l'arrivée"
	var family: String = DecorSense.around(p, SENSE_RADIUS, world, registry)["dominant_family"]
	return "%s %s" % [PLACES.get(family, "la plaine"), direction(arrival, p)]


static func direction(from: Vector2, to: Vector2) -> String:
	var a := (to - from).angle() # 0 east, PI/2 south on screen
	var i := posmod(int(round(a / (PI / 4.0))), 8)
	return SECTORS[i]
