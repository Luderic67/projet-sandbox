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


func by_id(id: int) -> Adventurer:
	for a in adventurers:
		if a.id == id:
			return a
	return null


func online() -> Array[Adventurer]:
	return adventurers.filter(func(a: Adventurer): return a.online)
