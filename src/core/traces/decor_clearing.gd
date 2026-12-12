class_name DecorClearing
extends RefCounted
## The decor a trace or a lake clears, on every layer (ADR-0020 §3): an element goes when its foot (pied × taille)
## touches the water or the path.


## layer id -> Array[DecorItem] under the sampled trace.
static func for_samples(world: WorldData, registry: DecorTypeRegistry, s: TraceSamples) -> Dictionary:
	var out := {}
	if s == null or s.pos.is_empty():
		return out
	var area := TraceGeometry.samples_bounds(s).grow(_max_foot(registry))
	for l in world.layers:
		var items: Array[DecorItem] = []
		for it in l.decor.in_rect(area):
			var d := TraceGeometry.distance(s, it.pos)
			if d.x < d.y * 0.5 + _foot(registry, it):
				items.append(it)
		if not items.is_empty():
			out[l.id] = items
	return out


## layer id -> Array[DecorItem] whose foot is under water in the area (ADR-0022 §2).
static func for_water(world: WorldData, area: Rect2) -> Dictionary:
	var out := {}
	for l in world.layers:
		var items: Array[DecorItem] = []
		for it in l.decor.in_rect(area):
			if world.is_unlocked(WorldData.chunk_coord_at(it.pos)) and HeightMath.is_water(world, it.pos):
				items.append(it)
		if not items.is_empty():
			out[l.id] = items
	return out


## Removes the elements and returns one applied DecorEditCommand per layer.
static func apply(world: WorldData, cleared: Dictionary, label: String) -> Array[EditCommand]:
	var out: Array[EditCommand] = []
	for lid in cleared:
		var l := world.layer_by_id(lid)
		var cmd := DecorEditCommand.new(l, label, cleared[lid], [] as Array[DecorItem])
		cmd.apply()
		out.append(cmd)
	return out


## Ids of every element in a result of for_samples or for_water.
static func ids(cleared: Dictionary) -> Dictionary:
	var out := {}
	for lid in cleared:
		for it in cleared[lid]:
			out[it.id] = true
	return out


static func _foot(registry: DecorTypeRegistry, it: DecorItem) -> float:
	var def := registry.get_def(it.type_id)
	return def.pied * it.taille if def != null else 0.0


static func _max_foot(registry: DecorTypeRegistry) -> float:
	var m := 0.0
	for d in registry.defs():
		m = maxf(m, d.pied)
	return m * DecorItem.MAX_TAILLE
