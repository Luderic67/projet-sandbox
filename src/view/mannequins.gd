class_name Mannequins
extends RefCounted
## Editing aid (spec « Le mannequin sur la carte », ADR-0016 §3): groups of individuals of the world's races, placed
## on the map to judge the scale of the world. Only holds the groups; CharacterView draws them. Not part of the
## world: never saved, cleared with the world.

## Half-sizes of the click zone of a lone individual around its foot, in units (its shadow, a little wider).
const LONE_PICK := Vector2(9.0, 5.0)

var groups: Array[CharacterGroup] = []
## The graine of the next individual placed (the ghost shows it).
var next_seed := randi() % 1000000
var _next_id := 1


func add(foot: Vector2, race_id: int, n: int, dir: int) -> CharacterGroup:
	var members: Array = []
	for i in n:
		members.append(Vector2i(race_id, next_seed))
		next_seed += 1
	var g := CharacterGroup.make(_next_id, foot, dir, members)
	_next_id += 1
	groups.append(g)
	return g


## The direction a lone individual of graine faces.
static func dir_of(graine: int) -> int:
	return RaceRoller.fnv1a("%d|direction" % graine) % 4


## The index of the group whose ring (or shadow, for a lone individual) contains pos, the last drawn first; -1 when
## none. races: id -> RaceDef. min_radius: the smallest half-size of a zone (10 pixels on screen).
func index_at(pos: Vector2, races: Dictionary, min_radius: float) -> int:
	for i in range(groups.size() - 1, -1, -1):
		var g := groups[i]
		var spread := 0.0
		for m in g.members:
			var r: RaceDef = races.get(m.x)
			if r != null:
				spread = maxf(spread, r.taille * r.carrure)
		var centre := g.foot
		var half := LONE_PICK * maxf(spread, 0.7)
		if g.members.size() > 1:
			var ring := GroupFormation.ring(g.members.size(), g.dir, spread)
			centre += ring.get_center()
			half = ring.size / 2.0
		half = Vector2(maxf(half.x, min_radius), maxf(half.y, min_radius))
		var d := (pos - centre) / half
		if d.length_squared() <= 1.0:
			return i
	return -1


## Removes the groups with a member of a race no longer in races (id -> RaceDef). True when one was removed.
func remove_missing(races: Dictionary) -> bool:
	var kept: Array[CharacterGroup] = []
	for g in groups:
		if g.members.all(func(m: Vector2i) -> bool: return races.has(m.x)):
			kept.append(g)
	var changed := kept.size() != groups.size()
	groups = kept
	return changed


func clear() -> void:
	groups.clear()
