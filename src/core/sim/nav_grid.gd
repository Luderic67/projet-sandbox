class_name NavGrid
extends RefCounted
## The hidden navigation grid of the adventurers (ADR-0017 §3), over an AStarGrid2D whose ids are absolute cells of
## CELL units. The region covers the rectangle of the unlocked chunks. A cell is solid on a locked chunk, or when its
## centre is closer than pied × taille + AGENT_RADIUS to the foot of a decor element of any layer (hidden ones too).
## Decor changes update the cells around the element; stack changes and unlocks rebuild everything.

const CELL := 16.0
const AGENT_RADIUS := 5.0
const SPIRAL := 12

## Grows at every change of the grid: walkers check their path again.
var revision := 0

var _world: WorldData
var _registry: DecorTypeRegistry
var _astar := AStarGrid2D.new()
var _region := Rect2i()
var _occupants := {} # Vector2i cell -> number of decor elements filling it
var _footprints := {} # decor id -> Array[Vector2i] cells it fills


func bind(world: WorldData, registry: DecorTypeRegistry) -> void:
	if _world != null:
		_world.layer_decor_changed.disconnect(_on_decor_changed)
		_world.layers_changed.disconnect(rebuild)
		_world.chunk_unlocked.disconnect(_on_unlocked)
		_world.chunk_locked.disconnect(_on_unlocked)
	_world = world
	_registry = registry
	_world.layer_decor_changed.connect(_on_decor_changed)
	_world.layers_changed.connect(rebuild)
	_world.chunk_unlocked.connect(_on_unlocked)
	_world.chunk_locked.connect(_on_unlocked)
	rebuild()


func rebuild() -> void:
	_occupants.clear()
	_footprints.clear()
	_region = Rect2i()
	var per := int(WorldData.CHUNK_SIZE / CELL)
	for c in _world.unlocked_coords():
		var r := Rect2i(c * per, Vector2i(per, per))
		_region = r if _region.size == Vector2i.ZERO else _region.merge(r)
	_astar = AStarGrid2D.new()
	_astar.region = _region
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.offset = Vector2(CELL, CELL) / 2.0
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	if _region.size != Vector2i.ZERO:
		var first := Vector2i(_region.position.x / per, _region.position.y / per)
		var last := Vector2i(_region.end.x / per, _region.end.y / per)
		for cy in range(first.y, last.y):
			for cx in range(first.x, last.x):
				if not _world.is_unlocked(Vector2i(cx, cy)):
					_astar.fill_solid_region(Rect2i(Vector2i(cx, cy) * per, Vector2i(per, per)), true)
		for l in _world.layers:
			for it in l.decor.all():
				_stamp(it)
	revision += 1


func region() -> Rect2i:
	return _region


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


static func cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func is_free(p: Vector2) -> bool:
	return _cell_free(cell_of(p))


## The centre of the closest free cell (a spiral of at most SPIRAL cells); p itself when its cell is free; p when none.
func nearest_free(p: Vector2) -> Vector2:
	var c := cell_of(p)
	if _cell_free(c):
		return p
	for r in range(1, SPIRAL + 1):
		var best := Vector2.INF
		var best_d := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if _cell_free(n):
					var centre := cell_center(n)
					var d := centre.distance_squared_to(p)
					if d < best_d:
						best_d = d
						best = centre
		if best != Vector2.INF:
			return best
	return p


## The points to walk through from `from` (excluded) to `to`, pulled straight where nothing is in the way; the last
## point is `to`, or the closest free cell when `to` is not free. Empty when unreachable.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var start := nearest_free(from)
	var goal := nearest_free(to)
	if not is_free(start) or not is_free(goal):
		return out
	var ids := _astar.get_id_path(cell_of(start), cell_of(goal))
	if ids.is_empty():
		return out
	var raw := PackedVector2Array()
	for i in range(1, ids.size() - 1):
		raw.append(cell_center(ids[i]))
	raw.append(goal)
	# string pulling: from the anchor, jump to the furthest point still in straight sight
	var anchor := from if is_free(from) else start
	if anchor != from:
		out.append(start)
	var i := 0
	while i < raw.size():
		var j := raw.size() - 1
		while j > i and not segment_clear(anchor, raw[j]):
			j -= 1
		out.append(raw[j])
		anchor = raw[j]
		i = j + 1
	return out


## False when a cell touched by the segment is solid or outside the region.
func segment_clear(a: Vector2, b: Vector2) -> bool:
	var c := cell_of(a)
	var end := cell_of(b)
	if not _cell_free(c):
		return false
	var d := b - a
	var step := Vector2i(signi(int(signf(d.x))), signi(int(signf(d.y))))
	var t_max := Vector2(INF, INF)
	var t_delta := Vector2(INF, INF)
	if d.x != 0.0:
		var next_x := (c.x + (1 if step.x > 0 else 0)) * CELL
		t_max.x = (next_x - a.x) / d.x
		t_delta.x = CELL / absf(d.x)
	if d.y != 0.0:
		var next_y := (c.y + (1 if step.y > 0 else 0)) * CELL
		t_max.y = (next_y - a.y) / d.y
		t_delta.y = CELL / absf(d.y)
	var steps := absi(end.x - c.x) + absi(end.y - c.y) + 2
	while c != end and steps > 0:
		steps -= 1
		if absf(t_max.x - t_max.y) < 1e-9:
			# through a corner: both neighbours must be free
			if not _cell_free(c + Vector2i(step.x, 0)) or not _cell_free(c + Vector2i(0, step.y)):
				return false
			c += step
			t_max += t_delta
			steps -= 1
		elif t_max.x < t_max.y:
			c.x += step.x
			t_max.x += t_delta.x
		else:
			c.y += step.y
			t_max.y += t_delta.y
		if not _cell_free(c):
			return false
	return _cell_free(end)


func _cell_free(c: Vector2i) -> bool:
	return _region.has_point(c) and not _astar.is_point_solid(c)


func _on_unlocked(_c: Vector2i) -> void:
	rebuild()


func _on_decor_changed(layer_id: int, id: int) -> void:
	_unstamp(id)
	var l := _world.layer_by_id(layer_id)
	if l != null:
		var it := l.decor.get_item(id)
		if it != null:
			_stamp(it)
	revision += 1


func _stamp(it: DecorItem) -> void:
	var def := _registry.get_def(it.type_id) if _registry != null else null
	if def == null or def.pied <= 0.0:
		return
	var radius := def.pied * it.taille + AGENT_RADIUS
	var lo := cell_of(it.pos - Vector2(radius, radius))
	var hi := cell_of(it.pos + Vector2(radius, radius))
	var cells: Array[Vector2i] = []
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var c := Vector2i(cx, cy)
			if cell_center(c).distance_to(it.pos) >= radius:
				continue
			cells.append(c)
			_occupants[c] = int(_occupants.get(c, 0)) + 1
			if _region.has_point(c):
				_astar.set_point_solid(c, true)
	_footprints[it.id] = cells


func _unstamp(id: int) -> void:
	var cells: Array = _footprints.get(id, [])
	_footprints.erase(id)
	var per := int(WorldData.CHUNK_SIZE / CELL)
	for c in cells:
		var n := int(_occupants.get(c, 0)) - 1
		if n > 0:
			_occupants[c] = n
			continue
		_occupants.erase(c)
		if _region.has_point(c):
			var chunk := Vector2i(floori(float(c.x) / per), floori(float(c.y) / per))
			_astar.set_point_solid(c, not _world.is_unlocked(chunk))
