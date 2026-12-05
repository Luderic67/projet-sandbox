class_name CrowdPlacer
extends RefCounted
## A crowd of mannequins (spec « Le mannequin sur la carte »): groups of 1 to 3 scattered in a circle around a point,
## never two groups too close, only where can_stand(foot) allows. Deterministic for a seed.

const RADIUS := 200.0
const MIN_GAP := 44.0
const TRIES := 40


## [{"foot": Vector2, "n": int, "dir": int}], the n summing to total, or less when room runs out.
static func place(center: Vector2, total: int, rng_seed: int, can_stand: Callable) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array[Dictionary] = []
	var left := total
	while left > 0:
		var n := mini(left, rng.randi_range(1, 3))
		var placed := false
		for _t in TRIES:
			var foot := center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * RADIUS
			if _clear(out, foot) and can_stand.call(foot):
				out.append({"foot": foot, "n": n, "dir": rng.randi_range(0, 3)})
				placed = true
				break
		if not placed:
			break
		left -= n
	return out


static func _clear(groups: Array[Dictionary], foot: Vector2) -> bool:
	for g in groups:
		if (g["foot"] as Vector2).distance_to(foot) < MIN_GAP:
			return false
	return true
