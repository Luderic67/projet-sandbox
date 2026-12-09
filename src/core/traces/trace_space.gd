class_name TraceSpace
extends RefCounted
## Where the water, the paths and the bridges are, over all layers, hidden ones included (ADR-0020 §3). Kept up to
## date from the world's signals; shared by the session, the navigation and the simulation. Nothing counts on a
## locked chunk.

## Water, a path or a bridge changed inside the rectangle (emitted once per touched box).
signal changed(rect: Rect2)

const BRIDGE_MARGIN := 30.0
const BRIDGE_CAP := 3.0
const BRIDGE_WIDEN := 10.0

var _world: WorldData
var _registry: TraceTypeRegistry
var _entries := {} # Vector2i(layer_id, trace_id) -> _Entry
var _bridges: Array[Bridge] = []
var _bridges_dirty := true
## Crossings of a path and a river, by the pair of their entries (a changed trace gets a new entry): moving one
## trace computes only its own crossings again.
var _crossing_cache := {} # Vector2i(path entry instance id, river entry instance id) -> Array[Bridge]
var _water_seen := {} # Vector2i -> WaterChunk of some layer, to tell which lakes a stack change removed


class _Entry:
	var trace: Trace
	var def: TraceTypeDef
	var samples: TraceSamples
	var bounds: Rect2


func bind(world: WorldData, registry: TraceTypeRegistry) -> void:
	unbind()
	_world = world
	_registry = registry
	_world.layer_trace_changed.connect(_on_trace_changed)
	_world.layer_water_changed.connect(_on_water_changed)
	_world.layers_changed.connect(_on_layers_changed)
	_world.chunk_unlocked.connect(_on_chunk_lock)
	_world.chunk_locked.connect(_on_chunk_lock)
	_rebuild(false)


func unbind() -> void:
	if _world == null:
		return
	_world.layer_trace_changed.disconnect(_on_trace_changed)
	_world.layer_water_changed.disconnect(_on_water_changed)
	_world.layers_changed.disconnect(_on_layers_changed)
	_world.chunk_unlocked.disconnect(_on_chunk_lock)
	_world.chunk_locked.disconnect(_on_chunk_lock)
	_world = null
	_entries.clear()
	_bridges.clear()


func registry() -> TraceTypeRegistry:
	return _registry


## True when water is within margin of p (a river closer than half its width plus margin, or a lake covering p
## more than half).
func water_at(p: Vector2, margin := 0.0) -> bool:
	if not _open(p):
		return false
	if lake_at(p) > 0.5:
		return true
	for e in _near(p, margin):
		if e.def.is_water():
			var d := TraceGeometry.distance(e.samples, p)
			if d.x <= d.y * 0.5 + margin:
				return true
	return false


## Highest lake coverage (0..1) under p, over all layers.
func lake_at(p: Vector2) -> float:
	var c := WorldData.chunk_coord_at(p)
	var best := 0.0
	for l in _world.layers:
		var w := l.get_water(c)
		if w != null:
			best = maxf(best, w.coverage_at(p))
	return best


## The sort of the cheapest path within margin of p, null when none.
func path_at(p: Vector2, margin := 0.0) -> TraceTypeDef:
	if not _open(p):
		return null
	var best: TraceTypeDef = null
	for e in _near(p, margin):
		if not e.def.is_water() and (best == null or e.def.cout < best.cout):
			var d := TraceGeometry.distance(e.samples, p)
			if d.x <= d.y * 0.5 + margin:
				best = e.def
	return best


## Half the width of the path under p (0 when none): how far from its middle one may walk.
func path_half_width_at(p: Vector2) -> float:
	var best := 0.0
	if not _open(p):
		return best
	for e in _near(p, 0.0):
		if not e.def.is_water():
			var d := TraceGeometry.distance(e.samples, p)
			if d.x <= d.y * 0.5:
				best = maxf(best, d.y * 0.5)
	return best


func on_bridge(p: Vector2) -> Bridge:
	if not _open(p):
		return null
	for b in bridges():
		if b.contains(p):
			return b
	return null


func bridges() -> Array[Bridge]:
	if _bridges_dirty:
		_compute_bridges()
	return _bridges


## True when a decor foot of this radius at p would touch water, a path or a bridge.
func blocks_decor(p: Vector2, radius: float) -> bool:
	if not _open(p):
		return false
	for e in _near(p, radius):
		var d := TraceGeometry.distance(e.samples, p)
		if d.x < d.y * 0.5 + radius:
			return true
	if lake_at(p) > 0.5:
		return true
	if radius > 0.0:
		for i in 8:
			var q := p + Vector2.from_angle(TAU * i / 8.0) * radius
			if _open(q) and lake_at(q) > 0.5:
				return true
	for b in bridges():
		if b.contains(p, radius):
			return true
	return false


## Traces (all layers) whose bounds meet r.
func traces_near(r: Rect2) -> Array[Trace]:
	var out: Array[Trace] = []
	for e in _entries_in(r):
		out.append(e.trace)
	return out


## Bounds of every trace, merged; an empty Rect2 when there is none.
func all_bounds() -> Rect2:
	var r := Rect2()
	for e in _entries.values():
		r = e.bounds if r.size == Vector2.ZERO else r.merge(e.bounds)
	return r


func samples_of(layer_id: int, trace_id: int) -> TraceSamples:
	var e: _Entry = _entries.get(Vector2i(layer_id, trace_id))
	return e.samples if e != null else null


func _open(p: Vector2) -> bool:
	return _world != null and _world.is_unlocked(WorldData.chunk_coord_at(p))


## The traces whose bounds meet r, as [TraceTypeDef, TraceSamples] pairs, all layers (the navigation stamps them).
func traces_in(r: Rect2) -> Array:
	var out := []
	for e in _entries_in(r):
		out.append([e.def, e.samples])
	return out


func _near(p: Vector2, radius: float) -> Array:
	return _entries_in(Rect2(p, Vector2.ZERO).grow(radius + 1.0))


func _entries_in(r: Rect2) -> Array:
	var out := []
	for e in _entries.values():
		if (e.bounds as Rect2).intersects(r):
			out.append(e)
	return out


func _make_entry(t: Trace) -> _Entry:
	var def := _registry.get_def(t.type_id)
	if def == null or t.points.size() < 2:
		return null
	var e := _Entry.new()
	e.trace = t
	e.def = def
	e.samples = TraceGeometry.sample(t)
	e.bounds = TraceGeometry.samples_bounds(e.samples)
	return e


func _on_trace_changed(layer_id: int, id: int) -> void:
	var key := Vector2i(layer_id, id)
	var old: _Entry = _entries.get(key)
	_entries.erase(key)
	var l := _world.layer_by_id(layer_id)
	var t: Trace = l.traces.get_trace(id) if l != null else null
	var e: _Entry = _make_entry(t) if t != null else null
	if e != null:
		_entries[key] = e
	_bridges_dirty = true
	if old != null and e != null and old.bounds.intersects(e.bounds):
		changed.emit(old.bounds.merge(e.bounds)) # a drag: one box for both
		return
	if old != null:
		changed.emit(old.bounds)
	if e != null:
		changed.emit(e.bounds)


func _on_layers_changed() -> void:
	_rebuild(true)


func _on_water_changed(_layer_id: int, c: Vector2i) -> void:
	changed.emit(Rect2(Vector2(c) * WorldData.CHUNK_SIZE, Vector2.ONE * WorldData.CHUNK_SIZE))


func _on_chunk_lock(c: Vector2i) -> void:
	var r := Rect2(Vector2(c) * WorldData.CHUNK_SIZE, Vector2.ONE * WorldData.CHUNK_SIZE)
	if not _entries_in(r).is_empty():
		changed.emit(r)


func _rebuild(emit: bool) -> void:
	var old := _entries
	_entries = {}
	for l in _world.layers:
		for t in l.traces.all():
			var e := _make_entry(t)
			if e != null:
				_entries[Vector2i(l.id, t.id)] = e
	_bridges_dirty = true
	if not emit:
		return
	var r := Rect2()
	# Lakes of layers that came or went.
	var water_now := {}
	for l in _world.layers:
		for c in l.water_coords():
			water_now[c] = l.get_water(c)
	for c in _water_seen:
		if not water_now.has(c) or water_now[c] != _water_seen[c]:
			var cr := Rect2(Vector2(c) * WorldData.CHUNK_SIZE, Vector2.ONE * WorldData.CHUNK_SIZE)
			r = cr if r.size == Vector2.ZERO else r.merge(cr)
	for c in water_now:
		if not _water_seen.has(c):
			var cr := Rect2(Vector2(c) * WorldData.CHUNK_SIZE, Vector2.ONE * WorldData.CHUNK_SIZE)
			r = cr if r.size == Vector2.ZERO else r.merge(cr)
	_water_seen = water_now
	for k in old:
		if not _entries.has(k) or _entries[k].trace != old[k].trace:
			r = old[k].bounds if r.size == Vector2.ZERO else r.merge(old[k].bounds)
	for k in _entries:
		if not old.has(k) or old[k].trace != _entries[k].trace:
			r = _entries[k].bounds if r.size == Vector2.ZERO else r.merge(_entries[k].bounds)
	if r.size != Vector2.ZERO:
		changed.emit(r)


func _compute_bridges() -> void:
	_bridges_dirty = false
	_bridges.clear()
	var paths := []
	var rivers := []
	for k in _entries:
		var e: _Entry = _entries[k]
		if e.def.is_water():
			rivers.append(e)
		elif not e.def.pont.is_empty():
			paths.append([k, e])
	var cache := {}
	for pk in paths:
		var pe: _Entry = pk[1]
		for re in rivers:
			if not pe.bounds.intersects(re.bounds):
				continue
			var key := Vector2i(pe.get_instance_id(), re.get_instance_id())
			var found: Array[Bridge] = _crossing_cache[key] if _crossing_cache.has(key) else _crossings(pe, re)
			cache[key] = found
			for b in found:
				b.path_key = pk[0]
				_bridges.append(b)
	_crossing_cache = cache


static func _crossings(path: _Entry, river: _Entry) -> Array[Bridge]:
	var out: Array[Bridge] = []
	var ps := path.samples
	var rs := river.samples
	for i in ps.pos.size() - 1:
		var a := ps.pos[i]
		var b := ps.pos[i + 1]
		var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y))
		var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
		if not Rect2(lo, hi - lo).intersects(river.bounds, true):
			continue
		for j in rs.pos.size() - 1:
			var c := rs.pos[j]
			var d := rs.pos[j + 1]
			if maxf(c.x, d.x) < lo.x or minf(c.x, d.x) > hi.x or maxf(c.y, d.y) < lo.y or minf(c.y, d.y) > hi.y:
				continue
			var hit = Geometry2D.segment_intersects_segment(a, b, c, d)
			if hit == null:
				continue
			var dup := false
			for o in out:
				if o.pos.distance_to(hit) < TraceGeometry.STEP:
					dup = true
			if dup:
				continue
			var dp := (b - a).normalized()
			var dr := (rs.pos[j + 1] - rs.pos[j]).normalized()
			var f := (hit as Vector2).distance_to(rs.pos[j]) / maxf(0.001, rs.pos[j].distance_to(rs.pos[j + 1]))
			var wr := lerpf(rs.width[j], rs.width[j + 1], f)
			var fp := (hit as Vector2).distance_to(a) / maxf(0.001, a.distance_to(b))
			var wp := lerpf(ps.width[i], ps.width[i + 1], fp)
			var sinv := absf(dp.cross(dr))
			var br := Bridge.new()
			br.pos = hit
			br.angle = dp.angle()
			br.length = minf((wr + BRIDGE_MARGIN) / maxf(sinv, 0.001), BRIDGE_CAP * wr)
			br.width = wp + BRIDGE_WIDEN
			br.style = path.def.pont
			br.cout = path.def.cout
			out.append(br)
	return out
