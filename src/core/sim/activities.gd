class_name Activities
extends RefCounted
## How an adventurer picks what to do and where to go (ADR-0017 §4). Activities: "exploration", "social",
## "seek:<metiers|combat|quetes>", "talk" (in a conversation) and "idle" (a short pause).

const RECENT_FAILURES := 2880.0 ## game minutes (2 days)
const EXPLORE_NOTHING := 0.2
const SOCIAL_ALONE := 0.3
const SEEK_MIN := 300.0
const SEEK_MAX := 900.0
## Wish -> the complaint it leaves when it disappoints.
const COMPLAINTS := {"metiers": "recolte", "combat": "monstres", "quetes": "quetes", "social": "personne",
	"exploration": "tour"}
const COMPLAINT_TEXTS := {"recolte": "rien à récolter", "monstres": "aucun monstre", "quetes": "aucune quête",
	"personne": "personne avec qui jouer", "tour": "j'ai fait le tour", "race": "sa race a été supprimée"}
const SEEK_TEXTS := {"metiers": "Cherche un coin à récolter", "combat": "Cherche des monstres",
	"quetes": "Cherche une quête", "social": "Cherche quelqu'un avec qui jouer"}
const RENOUNCE_TEXTS := {"metiers": "Renonce à chercher du minerai", "combat": "Renonce à chercher des monstres",
	"quetes": "Renonce à chercher une quête", "social": "Renonce à chercher de la compagnie"}
## Wish -> [complaint topic, question topic] of the phrasebook.
const SEEK_TOPICS := {"metiers": ["plainte_recolte", "question_recolte"], "combat": ["plainte_monstres",
	"question_monstres"], "quetes": ["plainte_quetes", "question_quetes"], "social": ["plainte_personne", ""]}


static func activity_of(wish: String) -> String:
	return wish if wish == "exploration" or wish == "social" else "seek:" + wish


## Activity -> weight: penchant / (1 + 0.5 × recent failures), exploration × 0.2 when nothing is left to discover,
## social × 0.3 when nobody else is online.
static func weights(a: Adventurer, ctx: Dictionary) -> Dictionary:
	var out := {}
	var failures: Dictionary = ctx.get("recent_failures", {})
	for i in Adventurer.WISHES.size():
		var w: String = Adventurer.WISHES[i]
		var weight := a.penchants[i] / (1.0 + 0.5 * float(failures.get(w, 0)))
		if w == "exploration" and ctx.get("nothing_to_explore", false):
			weight *= EXPLORE_NOTHING
		if w == "social" and int(ctx.get("others_online", 0)) == 0:
			weight *= SOCIAL_ALONE
		out[activity_of(w)] = weight
	return out


static func choose(a: Adventurer, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var w := weights(a, ctx)
	var total := 0.0
	for k in w:
		total += w[k]
	if total <= 0.0:
		return "exploration"
	var r := rng.randf() * total
	for k in w:
		r -= w[k]
		if r < 0.0 and w[k] > 0.0:
			return k
	for k in w:
		if w[k] > 0.0:
			return k
	return "exploration"


## Wish -> number of its complaints in the last 2 game days.
static func failures(a: Adventurer, now: float) -> Dictionary:
	var out := {}
	for w in COMPLAINTS:
		var n := 0
		for t in a.plaintes.get(COMPLAINTS[w], []):
			if now - float(t) <= RECENT_FAILURES:
				n += 1
		if n > 0:
			out[w] = n
	return out


## True when the place cell was never visited or changed since the visit.
static func is_new_place(a: Adventurer, c: Vector2i, state: SimState) -> bool:
	if not a.visites.has(c):
		return true
	return float(state.place_changed.get(c, -INF)) > float(a.visites[c])


## A free point in a new place cell of the unlocked chunks, drawn among the 3 closest; INF when none is left.
static func explore_target(a: Adventurer, state: SimState, nav: NavGrid, world: WorldData,
		rng: RandomNumberGenerator) -> Vector2:
	var per := int(WorldData.CHUNK_SIZE / SimTuning.PLACE_CELL)
	var here := PlaceNamer.cell_of(a.pos)
	var found: Array = [] # [distance, point]
	for ch in world.unlocked_coords():
		for y in per:
			for x in per:
				var c := ch * per + Vector2i(x, y)
				if c == here or not is_new_place(a, c, state):
					continue
				var p := nav.nearest_free(PlaceNamer.cell_center(c), false)
				if not nav.is_free(p):
					continue
				found.append([p.distance_squared_to(a.pos), p])
	if found.is_empty():
		return Vector2.INF
	found.sort_custom(func(u, v): return u[0] < v[0])
	return found[rng.randi_range(0, mini(3, found.size()) - 1)][1]


## A free point 300 to 900 units away; INF when none is found in a few tries.
static func seek_target(a: Adventurer, nav: NavGrid, rng: RandomNumberGenerator) -> Vector2:
	for i in 8:
		var p := nav.nearest_free(a.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(SEEK_MIN, SEEK_MAX), false)
		if nav.is_free(p) and p.distance_to(a.pos) > SEEK_MIN * 0.5:
			return p
	return Vector2.INF
