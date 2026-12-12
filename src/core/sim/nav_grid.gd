class_name NavGrid
extends RefCounted
## The hidden navigation grid of the adventurers (ADR-0017 §3), over an AStarGrid2D whose ids are absolute cells of
## CELL units. The region covers the rectangle of the unlocked chunks. A cell is solid on a locked chunk, or when its
## centre is closer than pied × taille + AGENT_RADIUS to the foot of a decor element of any layer (hidden ones too).
## Decor changes update the cells around the element; stack changes and unlocks rebuild everything.
## Palier 2 (ADR-0020 §5): water cells are solid too, except under a bridge deck; paths and worn ground lower the
## weight of their cells, so walkers drift to them.

const CELL := 16.0
const AGENT_RADIUS := 5.0
const SPIRAL := 12
## The cheapest weight a cell can have (a road). AStarGrid2D's heuristic counts 1 per unit, so weights are stored
## divided by it: the heuristic never overestimates and the paths found are the cheapest (ADR-0020 §5).
const W_MIN := 0.45

## Grows at every change of the grid: walkers check their path again.
var revision := 0

var _world: WorldData
var _registry: DecorTypeRegistry
var _astar := AStarGrid2D.new()
var _region := Rect2i()
var _occupants := {} # Vector2i cell -> number of decor elements filling it
var _footprints := {} # decor id -> Array[Vector2i] cells it fills
var _space: TraceSpace
var _wear: WearMap
var _water := {} # Vector2i cell -> true, cells filled by a river
var _decks := {} # Vector2i cell -> true, cells under a bridge: walked on whatever the ground
var _weighted := {} # Vector2i cell -> true, cells whose weight is not 1
var _trace_w := {} # Vector2i cell -> weight of the path or bridge on it (below 1)
var _worn := {} # Vector2i cell -> true, cells whose wear lowers their weight
var _bridge_rects: Array[Rect2] = [] # the bridge decks the grid last saw


func bind(world: WorldData, registry: DecorTypeRegistry, space: TraceSpace = null, wear: WearMap = null) -> void:
	if _world != null:
		_world.layer_decor_changed.disconnect(_on_decor_changed)
		_world.layers_changed.disconnect(rebuild)
		_world.chunk_unlocked.disconnect(_on_unlocked)
		_world.chunk_locked.disconnect(_on_unlocked)
		_world.height_settled.disconnect(_on_height_settled)
	if _space != null:
		_space.changed.disconnect(_on_space_changed)
	_world = world
	_registry = registry
	_space = space
	_wear = wear
	if _space != null:
		_space.changed.connect(_on_space_changed)
	_world.layer_decor_changed.connect(_on_decor_changed)
	_world.layers_changed.connect(rebuild)
	_world.chunk_unlocked.connect(_on_unlocked)
	_world.chunk_locked.connect(_on_unlocked)
	_world.height_settled.connect(_on_height_settled)
	rebuild()


func rebuild() -> void:
	_occupants.clear()
	_footprints.clear()
	_water.clear()
	_decks.clear()
	_weighted.clear()
	_trace_w.clear()
	_worn.clear()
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
	if _region.size != Vector2i.ZERO and _space != null:
		_astar.fill_weight_scale_region(_region, 1.0 / W_MIN)
	if _region.size != Vector2i.ZERO:
		var first := Vector2i(_region.position.x / per, _region.position.y / per)
		var last := Vector2i(_region.end.x / per, _region.end.y / per)
		for cy in range(first.y, last.y):
			for cx in range(first.x, last.x):
				var h := _world.get_height(Vector2i(cx, cy))
				if h == null:
					_astar.fill_solid_region(Rect2i(Vector2i(cx, cy) * per, Vector2i(per, per)), true)
					continue
				for run in h.wet_runs(): # sea, lakes and marshes (ADR-0022 §7)
					_astar.fill_solid_region(Rect2i(cx * per + run[1], cy * per + run[0], run[2] - run[1], 1), true)
		for l in _world.layers:
			for it in l.decor.all():
				_stamp(it)
		if _space != null:
			_bridge_rects.clear()
			for br in _space.bridges():
				_bridge_rects.append(br.rect())
			var r := _space.all_bounds()
			if r.size != Vector2.ZERO:
				_refresh_rect(r)
		if _wear != null:
			refresh_wear(_world.sim.clock.minutes)
	revision += 1


func region() -> Rect2i:
	return _region


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


static func cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func is_free(p: Vector2) -> bool:
	return _cell_free(cell_of(p))


## The centre of the closest free cell (a spiral of at most SPIRAL cells, then a flood over the grid: the middle of
## a big lake; not when far is false); p itself when its cell is free; p when none.
func nearest_free(p: Vector2, far := true) -> Vector2:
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
	return _flood_free(c, p) if far else p


## Breadth-first over the region from c: the first free cell reached (closest in steps), p when none.
func _flood_free(c: Vector2i, p: Vector2) -> Vector2:
	if not _region.has_point(c):
		return p
	var seen := {c: true}
	var queue: Array[Vector2i] = [c]
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = at + d
			if seen.has(n) or not _region.has_point(n):
				continue
			if _cell_free(n):
				return cell_center(n)
			seen[n] = true
			queue.append(n)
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
	if _weighted.is_empty():
		var i := 0
		while i < raw.size():
			var j := raw.size() - 1
			while j > i and not segment_clear(anchor, raw[j]):
				j -= 1
			out.append(raw[j])
			anchor = raw[j]
			i = j + 1
		return out
	# Weighted grid (ADR-0020 §5): a shortcut is taken only when it costs no more than the raw path it skips, or the
	# walker would leave the road it was routed along.
	var pts := PackedVector2Array([anchor])
	pts.append_array(raw)
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum.append(cum[k - 1] + _line_cost(pts[k - 1], pts[k]))
	var a := 0
	while a < pts.size() - 1:
		var t := pts.size() - 1
		while t > a + 1 and not (segment_clear(pts[a], pts[t]) 				and _line_cost(pts[a], pts[t]) <= (cum[t] - cum[a]) * 1.001 + 0.01):
			t -= 1
		out.append(pts[t])
		a = t
	return out


## Weighted length of the segment, sampled every quarter cell.
func _line_cost(a: Vector2, b: Vector2) -> float:
	var length := a.distance_to(b)
	if length == 0.0:
		return 0.0
	var n := maxi(1, ceili(length / (CELL * 0.25)))
	var total := 0.0
	for k in n:
		total += weight_at(a.lerp(b, (k + 0.5) / n))
	return total * length / n


## False when a cell touched by the segment is solid, outside the region, or weighs more than max_weight.
func segment_clear(a: Vector2, b: Vector2, max_weight := INF) -> bool:
	if max_weight != INF:
		return _segment_ok(a, b, func(c: Vector2i) -> bool: return _cell_free(c) and _weight(c) <= max_weight + 1e-4)
	return _segment_ok(a, b, _cell_free)


## Weight of the cell under p: 1 on grass, less on paths and worn ground (ADR-0020 §5).
func weight_at(p: Vector2) -> float:
	var c := cell_of(p)
	return _weight(c)


## True when the cell under p lies on a drawn path or a bridge.
func is_path(p: Vector2) -> bool:
	return _trace_w.has(cell_of(p))


## A step left wear at p: its cell gets cheaper at once (only the wear is read again, not the traces).
func wear_stepped(p: Vector2, now: float) -> void:
	var c := cell_of(p)
	if _wear == null or not _region.has_point(c) or _is_wet(c) or _occupants.has(c):
		return
	var worn := _wear_weight(c, now)
	if worn < 1.0:
		_worn[c] = true
	var w := minf(float(_trace_w.get(c, 1.0)), worn)
	if w < 1.0:
		_weighted[c] = true
	_astar.set_point_weight_scale(c, w / W_MIN)


func _wear_weight(c: Vector2i, now: float) -> float:
	var u := 0.0
	var base := Vector2i(c.x * 2, c.y * 2)
	for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		u = maxf(u, _wear.cell_value(base + d, now))
	return 1.0 - 0.5 * smoothstep(0.1, 0.7, u)


## Recomputes the cells of the worn ground (the trails regrow); once per game hour. The traces have not changed:
## their cost is read from _trace_w, and only the cells worn now or before are visited.
func refresh_wear(now: float) -> void:
	if _wear == null:
		return
	var cells := _worn.duplicate()
	var per := int(CELL / WearMap.CELL)
	for wc in _wear.worn_cells(now):
		cells[Vector2i(floori(float(wc.x) / per), floori(float(wc.y) / per))] = true
	for c in cells:
		if _region.has_point(c):
			_apply_weight(c, now)
	revision += 1


## The weight of a cell from its path cost and its wear (not on water nor under decor, which are solid anyway).
func _apply_weight(c: Vector2i, now: float) -> void:
	var w := float(_trace_w.get(c, 1.0))
	var worn := 1.0
	if _wear != null and not _is_wet(c):
		worn = _wear_weight(c, now)
	if worn < 1.0:
		_worn[c] = true
	else:
		_worn.erase(c)
	w = minf(w, worn)
	if w < 1.0:
		_weighted[c] = true
	else:
		_weighted.erase(c)
	_astar.set_point_weight_scale(c, w / W_MIN)


func _segment_ok(a: Vector2, b: Vector2, ok: Callable) -> bool:
	var c := cell_of(a)
	var end := cell_of(b)
	if not ok.call(c):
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
			if not ok.call(c + Vector2i(step.x, 0)) or not ok.call(c + Vector2i(0, step.y)):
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
		if not ok.call(c):
			return false
	return ok.call(end)


func _cell_free(c: Vector2i) -> bool:
	return _region.has_point(c) and not _astar.is_point_solid(c)


func _on_unlocked(_c: Vector2i) -> void:
	rebuild()


func _weight(c: Vector2i) -> float:
	if not _weighted.has(c) or not _region.has_point(c):
		return 1.0
	return _astar.get_point_weight_scale(c) * W_MIN


## A bridge can reach beyond the traces that changed (a shallow crossing makes a long deck): the decks touching the
## box, before and after, are refreshed too.
func _on_space_changed(r: Rect2) -> void:
	var boxes: Array[Rect2] = [r]
	var near := r.grow(CELL)
	var now_rects: Array[Rect2] = []
	if _space != null:
		for br in _space.bridges():
			var b := br.rect()
			now_rects.append(b)
			if b.intersects(near) and not r.encloses(b):
				boxes.append(b)
	for b in _bridge_rects:
		if b.intersects(near) and not r.encloses(b):
			boxes.append(b)
	_bridge_rects = now_rects
	for b in boxes:
		_refresh_rect(b)
	revision += 1


func _refresh_rect(r: Rect2) -> void:
	var lo := cell_of(r.position - Vector2.ONE * CELL) # the path margin is half a cell, the water one AGENT_RADIUS
	var hi := cell_of(r.end + Vector2.ONE * CELL)
	lo = Vector2i(maxi(lo.x, _region.position.x), maxi(lo.y, _region.position.y))
	hi = Vector2i(mini(hi.x, _region.end.x - 1), mini(hi.y, _region.end.y - 1))
	if hi.x < lo.x or hi.y < lo.y:
		return
	var now := _world.sim.clock.minutes if _world.sim != null else 0.0
	var marks := _stamp_traces(Rect2i(lo, hi - lo + Vector2i.ONE))
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			_refresh_cell(Vector2i(cx, cy), now, marks)


## What the traces put on the cells of the box (ADR-0020 §5), stamped trace by trace rather than asked cell by cell:
## {"wet": cell -> true (a river within AGENT_RADIUS), "path": cell -> cheapest path cost (within half a cell),
## "bridge": cell -> bridge cost}. A cell's centre counts, as in water_at() and path_at().
func _stamp_traces(box: Rect2i) -> Dictionary:
	var wet := {}
	var path := {}
	var bridge := {}
	var marks := {"wet": wet, "path": path, "bridge": bridge}
	if _space == null:
		return marks
	var area := Rect2(Vector2(box.position) * CELL, Vector2(box.size) * CELL)
	for entry in _space.traces_in(area):
		var def: TraceTypeDef = entry[0]
		var s: TraceSamples = entry[1]
		var water := def.is_water()
		var margin := AGENT_RADIUS if water else CELL * 0.5
		var m := s.pos.size()
		for i in maxi(m - 1, 1):
			var a := s.pos[i]
			var b := s.pos[mini(i + 1, m - 1)]
			var wa := s.width[i]
			var wb := s.width[mini(i + 1, m - 1)]
			var reach := maxf(wa, wb) * 0.5 + margin
			var lo := cell_of(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * reach)
			var hi := cell_of(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * reach)
			lo = Vector2i(maxi(lo.x, box.position.x), maxi(lo.y, box.position.y))
			hi = Vector2i(mini(hi.x, box.end.x - 1), mini(hi.y, box.end.y - 1))
			var ab := b - a
			var l2 := ab.length_squared()
			for cy in range(lo.y, hi.y + 1):
				for cx in range(lo.x, hi.x + 1):
					var c := Vector2i(cx, cy)
					if water and wet.has(c):
						continue
					var p := cell_center(c)
					var f := 0.0 if l2 == 0.0 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
					if p.distance_to(a + ab * f) > lerpf(wa, wb, f) * 0.5 + margin:
						continue
					if water:
						wet[c] = true
					elif def.cout < float(path.get(c, INF)):
						path[c] = def.cout
	for br in _space.bridges():
		var r := br.rect()
		if not r.intersects(area):
			continue
		var lo := cell_of(r.position)
		var hi := cell_of(r.end)
		lo = Vector2i(maxi(lo.x, box.position.x), maxi(lo.y, box.position.y))
		hi = Vector2i(mini(hi.x, box.end.x - 1), mini(hi.y, box.end.y - 1))
		for cy in range(lo.y, hi.y + 1):
			for cx in range(lo.x, hi.x + 1):
				var c := Vector2i(cx, cy)
				if not bridge.has(c) and br.contains(cell_center(c)):
					bridge[c] = br.cout
	return marks


## Water and weight of one cell, from the traces, the lakes and the wear. marks: _stamp_traces() of a box holding
## the cell (else the cell is stamped alone, so that a cell has one definition).
func _refresh_cell(c: Vector2i, now := -1.0, marks := {}) -> void:
	if now < 0.0:
		now = _world.sim.clock.minutes if _world.sim != null else 0.0
	var per := int(WorldData.CHUNK_SIZE / CELL)
	var locked := not _world.is_unlocked(Vector2i(floori(float(c.x) / per), floori(float(c.y) / per)))
	var wet := false
	var w := 1.0
	if marks.is_empty():
		marks = _stamp_traces(Rect2i(c, Vector2i.ONE))
	if _space != null and not locked:
		if marks["bridge"].has(c):
			w = marks["bridge"][c]
			_decks[c] = true
		else:
			wet = marks["wet"].has(c)
			w = marks["path"].get(c, 1.0)
			_decks.erase(c)
	if w < 1.0:
		_trace_w[c] = w
	else:
		_trace_w.erase(c)
	if wet:
		_water[c] = true
	else:
		_water.erase(c)
	_apply_weight(c, now)
	_astar.set_point_solid(c, locked or _is_wet(c) or _occupants.has(c))


## Under a river, or under the level of the sea, and not under a bridge.
func _is_wet(c: Vector2i) -> bool:
	if _water.has(c):
		return true
	if _decks.has(c):
		return false
	var per := HeightChunk.CELLS
	var h := _world.get_height(Vector2i(floori(float(c.x) / per), floori(float(c.y) / per)))
	return h != null and h.cells()[posmod(c.y, per) * per + posmod(c.x, per)] < HeightMath.SEA


## The ground rose or was dug: only the cells that went from dry to wet, or back, change.
func _on_height_settled(area: Rect2) -> void:
	var lo := cell_of(area.position)
	var hi := cell_of(area.end)
	lo = Vector2i(maxi(lo.x, _region.position.x), maxi(lo.y, _region.position.y))
	hi = Vector2i(mini(hi.x, _region.end.x - 1), mini(hi.y, _region.end.y - 1))
	var per := HeightChunk.CELLS
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var c := Vector2i(cx, cy)
			if not _world.is_unlocked(Vector2i(cx / per, cy / per)):
				continue
			var solid := _is_wet(c) or _occupants.has(c)
			if solid != _astar.is_point_solid(c):
				_astar.set_point_solid(c, solid)
	revision += 1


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
			_astar.set_point_solid(c, not _world.is_unlocked(chunk) or _is_wet(c))
