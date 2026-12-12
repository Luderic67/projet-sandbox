class_name WaterBodies
extends RefCounted
## The bodies of water of the world (ADR-0022 §4): the wet 16-unit cells joined side by side. A body that reaches the
## edge of the unlocked area is the sea, any other a lake, unless the player chose a type for it. Rivers are not part
## of them. Each chunk is labelled on its own and only again when its ground changed; the labels are then joined
## across the chunk borders, so that a brush step costs one or two chunks whatever the size of the world.

const CELL := HeightChunk.CELL
const N := HeightChunk.CELLS
const SEA_TYPE := "mer"
const LAKE_TYPE := "lac"

## Grows each time the bodies, their types or their colours change.
var version := 0

var _world: WorldData
var _catalog: WaterCatalog
var _parts := {} # Vector2i -> _Part
var _dirty := {} # Vector2i -> true
var _stale := true # the global tables must be rebuilt
var _ids := {} # Vector2i -> PackedInt32Array, local label -> body
var _sizes := PackedInt32Array()
var _edge := PackedByteArray() # 1: reaches the edge of the unlocked area
var _deepest: Array[Vector2i] = [] # world cell
var _deepest_h := PackedInt32Array()
var _choice := {} # body -> index in world.water_choices


## The labels of one chunk.
class _Part:
	var labels := PackedInt32Array() # N², -1 on the land
	var count := 0
	var sizes := PackedInt32Array()
	var deep := PackedInt32Array() # cell index of the deepest cell of each label
	var deep_h := PackedInt32Array()


func bind(world: WorldData, catalog: WaterCatalog) -> void:
	if _world != null:
		_world.height_changed.disconnect(_on_height)
		_world.chunk_unlocked.disconnect(_on_lock)
		_world.chunk_locked.disconnect(_on_lock)
		_world.water_choices_changed.disconnect(_on_choices)
	_world = world
	_catalog = catalog
	_world.height_changed.connect(_on_height)
	_world.chunk_unlocked.connect(_on_lock)
	_world.chunk_locked.connect(_on_lock)
	_world.water_choices_changed.connect(_on_choices)
	_parts.clear()
	_stale = true


func catalog() -> WaterCatalog:
	return _catalog


## The body under p, -1 on the land and on a locked chunk.
func body_at(p: Vector2) -> int:
	return body_of_cell(_wet_cell(p))


## Where to anchor a choice made by a click at p: the middle of the wet cell that body_at() reads.
func anchor_at(p: Vector2) -> Vector2:
	return cell_center(_wet_cell(p))


## The cell under p. Right at the shore p may be wet while the middle of its cell is not: the closest wet cell around.
func _wet_cell(p: Vector2) -> Vector2i:
	var cell := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if body_of_cell(cell) >= 0 or not _world.is_unlocked(WorldData.chunk_coord_at(p)) or not HeightMath.is_water(_world, p):
		return cell
	var best := INF
	var out := cell
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := cell + Vector2i(dx, dy)
			var d := cell_center(n).distance_squared_to(p)
			if d < best and body_of_cell(n) >= 0:
				best = d
				out = n
	return out


func body_of_cell(cell: Vector2i) -> int:
	refresh()
	var c := Vector2i(floori(float(cell.x) / N), floori(float(cell.y) / N))
	if not _ids.has(c):
		return -1
	var local: int = (_parts[c] as _Part).labels[posmod(cell.y, N) * N + posmod(cell.x, N)]
	return -1 if local < 0 else _ids[c][local]


func body_count() -> int:
	refresh()
	return _sizes.size()


## Number of cells.
func size_of(id: int) -> int:
	refresh()
	return _sizes[id]


func touches_edge(id: int) -> bool:
	refresh()
	return _edge[id] == 1


func guessed_type(id: int) -> String:
	return SEA_TYPE if touches_edge(id) else LAKE_TYPE


func type_of(id: int) -> String:
	refresh()
	if _choice.has(id):
		var t: String = _world.water_choices[_choice[id]].type_id
		if _catalog.has_type(t):
			return t
	return guessed_type(id)


func colour_of(id: int) -> String:
	refresh()
	if _choice.has(id):
		var c: String = _world.water_choices[_choice[id]].colour_id
		if _catalog.has_colour(c):
			return c
	return _catalog.default_colour(type_of(id))


## The player's choice for the body, null when there is none.
func choice_of(id: int) -> WaterChoice:
	refresh()
	return _world.water_choices[_choice[id]] if _choice.has(id) else null


## Labels of the cells of a chunk (N², row-major, -1 on the land).
func labels_of(c: Vector2i) -> PackedInt32Array:
	refresh()
	return (_parts[c] as _Part).labels if _parts.has(c) else PackedInt32Array()


## Changes of identity when the labels of the chunk do (the view keeps what it made of them until then).
func part_of(c: Vector2i) -> RefCounted:
	refresh()
	return _parts.get(c)


## The body of each label of a chunk.
func ids_of(c: Vector2i) -> PackedInt32Array:
	refresh()
	return _ids.get(c, PackedInt32Array())


static func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


## Brings everything up to date with the ground and the choices (cheap when nothing changed).
func refresh() -> void:
	if not _stale or _world == null:
		return
	_stale = false
	for c in _parts.keys():
		if not _world.is_unlocked(c):
			_parts.erase(c)
	for c in _world.unlocked_coords():
		if not _parts.has(c) or _dirty.has(c):
			_parts[c] = _label(_world.get_height(c))
	_dirty.clear()
	_join()
	_choice.clear()
	for i in _world.water_choices.size():
		var id := body_of_cell(Vector2i((_world.water_choices[i].anchor / CELL).floor()))
		if id >= 0:
			_choice[id] = i
	version += 1


## A copy of the present state, to compare with after a stroke (reconcile).
func snapshot() -> WaterBodies:
	refresh()
	var s := WaterBodies.new()
	s._catalog = _catalog
	s._stale = false
	s._parts = _parts.duplicate()
	s._ids = _ids # rebuilt as new objects at each refresh, never written again
	s._sizes = _sizes
	s._edge = _edge
	s._choice = _choice.duplicate()
	return s


## The choices after the ground changed from `old` (a snapshot, with its choices) to now: a body keeps the choice of
## the largest body it comes from, so a lake cut in two keeps it on both sides, and two waters that meet take that of
## the larger. A choice whose body is gone is dropped.
func reconcile(old: WaterBodies, old_choices: Array) -> Array[WaterChoice]:
	refresh()
	var out: Array[WaterChoice] = []
	if old_choices.is_empty():
		return out
	var from := {} # body -> {old body: true}
	for c in _parts:
		if not old._parts.has(c):
			continue
		var now_part: _Part = _parts[c]
		var old_part: _Part = old._parts[c]
		var ids: PackedInt32Array = _ids[c]
		var old_ids: PackedInt32Array = old._ids[c]
		if now_part == old_part:
			for l in now_part.count:
				_link(from, ids[l], old_ids[l])
			continue
		var seen := {}
		for i in N * N:
			var a := now_part.labels[i]
			var b := old_part.labels[i]
			if a >= 0 and b >= 0 and not seen.has(a * 4096 + b):
				seen[a * 4096 + b] = true
				_link(from, ids[a], old_ids[b])
	var bodies := from.keys()
	bodies.sort()
	for id in bodies:
		var biggest := -1
		for o in from[id]:
			if biggest < 0 or old._sizes[o] > old._sizes[biggest]:
				biggest = o
		if not old._choice.has(biggest):
			continue
		var choice: WaterChoice = old_choices[old._choice[biggest]].copy()
		if body_of_cell(Vector2i((choice.anchor / CELL).floor())) != id:
			choice.anchor = cell_center(_deepest[id])
		out.append(choice)
	return out


static func _link(from: Dictionary, id: int, old_id: int) -> void:
	if not from.has(id):
		from[id] = {}
	from[id][old_id] = true


## Labels the wet runs of a chunk, joining the runs that touch from one row to the next.
static func _label(h: HeightChunk) -> _Part:
	var part := _Part.new()
	part.labels.resize(N * N)
	var runs := h.wet_runs()
	var cells := h.cells()
	if not runs.is_empty() and cells.count(cells[0]) == cells.size(): # open ocean
		part.count = 1
		part.sizes.append(N * N)
		part.deep.append(N * N / 2 + N / 2)
		part.deep_h.append(cells[0])
		return part
	part.labels.fill(-1)
	var parent := PackedInt32Array()
	var above := 0 # first run of the previous row that may still touch
	for i in runs.size():
		parent.append(i)
		var r: Array = runs[i]
		while above < i and runs[above][0] < r[0] - 1:
			above += 1
		var j := above
		while j < i and runs[j][0] == r[0] - 1:
			if runs[j][1] < r[2] and r[1] < runs[j][2]:
				_union(parent, i, j)
			j += 1
	var local := {} # root -> label
	for i in runs.size():
		var root := _find(parent, i)
		if not local.has(root):
			local[root] = part.count
			part.count += 1
			part.sizes.append(0)
			part.deep.append(-1)
			part.deep_h.append(256)
		var l: int = local[root]
		var r: Array = runs[i]
		part.sizes[l] += r[2] - r[1]
		for k in range(r[0] * N + r[1], r[0] * N + r[2]):
			part.labels[k] = l
			if cells[k] < part.deep_h[l]:
				part.deep_h[l] = cells[k]
				part.deep[l] = k
	return part


## Joins the labels of all the chunks across their borders into bodies.
func _join() -> void:
	var coords := _parts.keys()
	coords.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var first := {} # chunk -> number of its label 0 among all the labels
	var parent := PackedInt32Array()
	for c in coords:
		first[c] = parent.size()
		for l in (_parts[c] as _Part).count:
			parent.append(parent.size())
	for c in coords:
		var a: _Part = _parts[c]
		if a.count == 0:
			continue
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			var b: _Part = _parts.get(c + d)
			if b == null or b.count == 0:
				continue
			var right: bool = d == Vector2i.RIGHT
			var last := -1
			for i in N:
				var la := a.labels[i * N + N - 1 if right else (N - 1) * N + i]
				var lb := b.labels[i * N if right else i]
				if la < 0 or lb < 0 or la * 4096 + lb == last:
					continue
				last = la * 4096 + lb
				_union(parent, first[c] + la, first[c + d] + lb)
	_ids = {}
	_sizes = PackedInt32Array()
	_edge = PackedByteArray()
	_deepest = []
	_deepest_h = PackedInt32Array()
	var body := {} # root -> body
	var sides := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for c in coords:
		var part: _Part = _parts[c]
		var ids := PackedInt32Array()
		for l in part.count:
			var root := _find(parent, first[c] + l)
			if not body.has(root):
				body[root] = _sizes.size()
				_sizes.append(0)
				_edge.append(0)
				_deepest.append(Vector2i.ZERO)
				_deepest_h.append(256)
			var id: int = body[root]
			ids.append(id)
			_sizes[id] += part.sizes[l]
			if part.deep_h[l] < _deepest_h[id]:
				_deepest_h[id] = part.deep_h[l]
				_deepest[id] = c * N + Vector2i(part.deep[l] % N, part.deep[l] / N)
		_ids[c] = ids
		if part.count == 0:
			continue
		for side in 4:
			if _parts.has(c + sides[side]):
				continue
			for i in N:
				var k: int = [i * N, i * N + N - 1, i, (N - 1) * N + i][side]
				if part.labels[k] >= 0:
					_edge[ids[part.labels[k]]] = 1


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[maxi(ra, rb)] = mini(ra, rb)


func _on_height(area: Rect2) -> void:
	var lo := WorldData.chunk_coord_at(area.position)
	var hi := WorldData.chunk_coord_at(area.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			_dirty[Vector2i(x, y)] = true
	_stale = true


func _on_lock(c: Vector2i) -> void:
	_dirty[c] = true
	_stale = true


func _on_choices() -> void:
	_stale = true
