class_name RaceSurprise
extends RefCounted
## A whole race drawn at random, as a starting point (spec « Race surprise », plan task 4): body settings within
## their ranges, 2 to 4 colours per palette around a base, 1 to 3 variants per part. The caller names it.


static func make(rng_seed: int, parts: RacePartRegistry) -> RaceDef:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var r := RaceDef.new()
	r.taille = rng.randf_range(0.7, 1.4)
	r.carrure = rng.randf_range(0.7, 1.4)
	r.tete = rng.randf_range(0.8, 1.25)
	r.ecart = rng.randf_range(0.0, 0.2)
	if rng.randf() < 0.5:
		r.peaux = _palette(rng, rng.randf_range(0.03, 0.10), rng.randf_range(0.2, 0.55), rng.randf_range(0.35, 0.95))
	else:
		r.peaux = _palette(rng, rng.randf(), rng.randf_range(0.2, 0.45), rng.randf_range(0.5, 0.9))
	r.cheveux = _palette(rng, rng.randf(), rng.randf_range(0.2, 0.6), rng.randf_range(0.15, 0.85))
	r.tenues = _palette(rng, rng.randf(), rng.randf_range(0.1, 0.35), rng.randf_range(0.3, 0.6))
	for part in parts.part_ids():
		var ids := Array(parts.variant_ids(part))
		var chosen := PackedStringArray()
		var k := rng.randi_range(1, 3)
		while chosen.size() < k and not ids.is_empty():
			chosen.append(ids.pop_at(rng.randi_range(0, ids.size() - 1)))
		r.permis[part] = chosen
	return r


static func _palette(rng: RandomNumberGenerator, h: float, s: float, v: float) -> PackedColorArray:
	var out := PackedColorArray()
	for i in rng.randi_range(2, 4):
		var c := Color.from_hsv(fposmod(h + rng.randf_range(-0.02, 0.02), 1.0), clampf(s + rng.randf_range(-0.08, 0.08), 0.0, 1.0),
			clampf(v + rng.randf_range(-0.12, 0.12), 0.0, 1.0))
		out.append(Color.html(c.to_html(false))) # 8-bit channels, as saved
	return out
