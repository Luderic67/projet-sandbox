class_name SimState
extends RefCounted
## Everything the simulation saves with the world (ADR-0017 §1 and §6).

var clock := GameClock.new()
var settings := SimSettings.new()
## Where newcomers appear; INF until the server opens.
var arrival := Vector2.INF
var opened := false
## Grows at every change of the world (decor, unlock, painting): returns depend on it.
var world_changes := 0
var place_changed := {} # Vector2i place cell -> game minute of its last change
var chunks_unlocked := {} # Vector2i chunk -> game minute it was unlocked (« nouveau bloc »)
var next_id := 1
var rng_state := 0
var adventurers: Array[Adventurer] = []
## How worn the ground is (ADR-0020): saved as images next to the world, not in this dictionary.
var wear := WearMap.new()
## One snapshot per game hour, {t, online, mood}, for the HUD's deltas (not saved: empty after a load).
var hourly: Array = []


func by_id(id: int) -> Adventurer:
	for a in adventurers:
		if a.id == id:
			return a
	return null


func online() -> Array[Adventurer]:
	return adventurers.filter(func(a: Adventurer): return a.online)


func to_dict() -> Dictionary:
	var places := []
	for c in place_changed:
		places.append([c.x, c.y, place_changed[c]])
	var chunks := []
	for c in chunks_unlocked:
		chunks.append([c.x, c.y, chunks_unlocked[c]])
	return {
		"minutes": clock.minutes, "paused": clock.paused, "settings": settings.to_dict(),
		"arrival": [arrival.x, arrival.y] if arrival != Vector2.INF else null, "opened": opened,
		"world_changes": world_changes, "place_changed": places, "chunks_unlocked": chunks, "next_id": next_id,
		"rng_state": str(rng_state), # string: JSON numbers are floats and would lose precision
		"adventurers": adventurers.map(func(a: Adventurer): return a.to_dict()),
	}


## Unreadable parts fall back to defaults; adventurers without an id are skipped.
static func from_dict(d: Dictionary) -> SimState:
	var s := SimState.new()
	s.clock.minutes = maxf(0.0, float(d.get("minutes", 0.0)))
	s.clock.paused = bool(d.get("paused", false))
	var st = d.get("settings", {})
	s.settings = SimSettings.from_dict(st if st is Dictionary else {})
	var ar = d.get("arrival")
	if ar is Array and ar.size() == 2:
		s.arrival = Vector2(float(ar[0]), float(ar[1]))
	s.opened = bool(d.get("opened", false))
	s.world_changes = int(d.get("world_changes", 0))
	for e in _triples(d.get("place_changed", [])):
		s.place_changed[Vector2i(int(e[0]), int(e[1]))] = float(e[2])
	for e in _triples(d.get("chunks_unlocked", [])):
		s.chunks_unlocked[Vector2i(int(e[0]), int(e[1]))] = float(e[2])
	s.next_id = maxi(1, int(d.get("next_id", 1)))
	s.rng_state = str(d.get("rng_state", "0")).to_int()
	var advs = d.get("adventurers", [])
	if advs is Array:
		for e in advs:
			if e is Dictionary and e.has("id"):
				var a := Adventurer.from_dict(e)
				s.adventurers.append(a)
				s.next_id = maxi(s.next_id, a.id + 1)
	if s.arrival == Vector2.INF:
		s.opened = false
	return s


static func _triples(v) -> Array:
	var out := []
	if v is Array:
		for e in v:
			if e is Array and e.size() == 3:
				out.append(e)
	return out
