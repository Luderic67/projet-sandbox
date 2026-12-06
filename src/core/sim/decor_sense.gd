class_name DecorSense
extends RefCounted
## What an adventurer sees around him (ADR-0017 §4): the decor within a radius, every layer counted (hidden ones
## too, like the navigation grid).


## {count, dominant_type, dominant_family, by_family}; the dominants are "" when nothing is around. Ties go to the
## first family of DecorTypeDef.FAMILIES, and to the first type met.
static func around(p: Vector2, radius: float, world: WorldData, registry: DecorTypeRegistry) -> Dictionary:
	var by_type := {}
	var by_family := {}
	for f in DecorTypeDef.FAMILIES:
		by_family[f] = 0
	var count := 0
	for l in world.layers:
		for it in l.decor.in_circle(p, radius):
			var def := registry.get_def(it.type_id)
			if def == null:
				continue
			count += 1
			by_type[it.type_id] = int(by_type.get(it.type_id, 0)) + 1
			by_family[def.famille] = int(by_family.get(def.famille, 0)) + 1
	var dominant_type := ""
	for t in by_type:
		if dominant_type == "" or by_type[t] > by_type[dominant_type]:
			dominant_type = t
	var dominant_family := ""
	for f in DecorTypeDef.FAMILIES:
		if by_family[f] > 0 and (dominant_family == "" or by_family[f] > by_family[dominant_family]):
			dominant_family = f
	return {"count": count, "dominant_type": dominant_type, "dominant_family": dominant_family,
		"by_family": by_family}
