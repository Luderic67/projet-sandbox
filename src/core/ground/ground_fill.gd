class_name GroundFill
extends RefCounted
## Fill (ADR-0011): from the clicked texel, takes its dominant type D and spreads (4-connectivity, across
## unlocked chunks) over the texels where weight(D) >= threshold, moving weight(D) to the new type.
## Accepted texels also get the checked detail kinds (ADR-0013); with no ground type (""), only those.
## Runs in slices within a time budget, without threads. The result does not depend on the slicing.

const N := WorldData.TEXELS_PER_CHUNK
const W := WorldData.MAX_CHUNKS

var _canvas: GroundCanvas
var _layer: LayerData
var _ground_id: String
var _det_ids := PackedStringArray()
var _det_slots: Dictionary = {} # chunk index -> PackedInt32Array (details slots in that chunk)
var _det_byte := 0 # encoded detail written (density from the strength, distribution)
var _threshold_byte: float
var _dominant := ""
var _done := false
var _processed := 0
var _total := 1

# Per chunk index (cy * W + cx):
var _incoming: Array = [] # Array (of local texel indices) waiting to be checked, or null
var _queue: Array = [] # PackedInt32Array of accepted texels not yet transferred
var _visited: Array = [] # PackedByteArray(N * N) or null
var _dslot := PackedInt32Array() # slot of D, -1 when the chunk cannot be filled
var _tslot := PackedInt32Array() # slot of the new type, -2 = not yet asked
var _dead := PackedByteArray() # refused or locked
var _whole := PackedByteArray() # the chunk holds only D (at 255): accepted whole, without the texel loop
var _work: Array[int] = [] # chunk indices with pending texels


func _init(canvas: GroundCanvas, start_world_pos: Vector2, settings: BrushSettings, threshold: float) -> void:
	_canvas = canvas
	_layer = canvas.layer()
	_ground_id = settings.ground_id
	var ground_id := _ground_id
	if ground_id != ChunkData.TRANSPARENT:
		for id in settings.detail_ids:
			if not _det_ids.has(id):
				_det_ids.append(id)
	_det_byte = DetailMath.encode(roundi(clampf(settings.strength, 0.0, 1.0) * 127), settings.regular)
	_threshold_byte = clampf(threshold, 0.0, 1.0) * 255.0
	var count := W * W
	_incoming.resize(count)
	_queue.resize(count)
	_visited.resize(count)
	_dslot.resize(count)
	_dslot.fill(-2)
	_tslot.resize(count)
	_tslot.fill(-2)
	_dead.resize(count)
	_whole.resize(count)
	var tex := Vector2i((start_world_pos / WorldData.TEXEL_SIZE).floor())
	var c := Vector2i(floori(float(tex.x) / N), floori(float(tex.y) / N))
	# An absent layer chunk is created 100 % transparent (removed again by finish if left empty).
	if not _layer.in_bounds(c) or _canvas.bytes_for(c).is_empty():
		_done = true
		return
	var chunk := _layer.get_chunk(c)
	var w := chunk.weights_at(tex.x - c.x * N, tex.y - c.y * N)
	var best := 0
	for s in chunk.palette.size():
		if w[s] > w[best]:
			best = s
	_dominant = chunk.palette[best]
	if _dominant == ground_id:
		_done = true
		return
	_total = _count_reachable(c) * N * N
	_push(c.y * W + c.x, (tex.y - c.y * N) * N + (tex.x - c.x * N))


## Advances the fill within the budget. True when it is over.
func step(budget_usec: int) -> bool:
	if _done:
		return true
	var start := Time.get_ticks_usec()
	while not _work.is_empty():
		var ci: int = _work[_work.size() - 1]
		if _process_chunk(ci, start, budget_usec):
			_work.erase(ci) # neighbours may have been appended meanwhile
		_canvas.flush()
		if Time.get_ticks_usec() - start >= budget_usec:
			break
	if _work.is_empty():
		_done = true
	return _done


func progress() -> float:
	if _done:
		return 1.0
	return clampf(float(_processed) / _total, 0.0, 0.99)


func finish() -> GroundEditCommand:
	while not step(1000000):
		pass
	return _canvas.finish()


func cancel() -> void:
	_done = true
	_canvas.abort()


func _push(ci: int, local: int) -> void:
	if _dead[ci]:
		return
	if _incoming[ci] == null:
		_incoming[ci] = []
	if _incoming[ci].is_empty() and (_queue[ci] == null or _queue[ci].is_empty()) and not _work.has(ci):
		_work.append(ci)
	_incoming[ci].append(local)


## Returns true when the chunk has nothing left to do, false when the budget ran out.
func _process_chunk(ci: int, start: int, budget_usec: int) -> bool:
	var c := Vector2i(ci % W, ci / W)
	if _dslot[ci] == -2:
		_init_chunk(ci, c)
	if _dead[ci]:
		_incoming[ci] = null
		_queue[ci] = null
		return true
	if _whole[ci]:
		_whole[ci] = 0
		if _fill_whole(ci, c):
			_incoming[ci] = null
			_queue[ci] = null
			return true
	var b: Array = _canvas.bytes_for(c)
	var g0: PackedByteArray = b[0]
	var g1: PackedByteArray = b[1]
	var visited: PackedByteArray = _visited[ci]
	b[0] = PackedByteArray() # single reference: written in place
	b[1] = PackedByteArray()
	_visited[ci] = null
	var ds := _dslot[ci]
	var dch := ds % 4
	var d_in_0 := ds < 4
	var queue: PackedInt32Array = _queue[ci] if _queue[ci] != null else PackedInt32Array()
	_queue[ci] = null
	var head := 0
	# Check the texels sent by the neighbouring chunks.
	var incoming: Array = _incoming[ci] if _incoming[ci] != null else []
	_incoming[ci] = null
	for l in incoming:
		if visited[l]:
			continue
		visited[l] = 1
		var v: int = g0[l * 4 + dch] if d_in_0 else g1[l * 4 + dch]
		if v > 0 and v >= _threshold_byte:
			queue.append(l)
	if not queue.is_empty() and not _det_ids.is_empty() and not _dead[ci] and _slots_for(ci, c).is_empty():
		_dead[ci] = 1 # more than 8 detail kinds: the chunk is left as it is (ADR-0014 §4)
	if not queue.is_empty() and _tslot[ci] == -2 and not _dead[ci]:
		if _ground_id.is_empty():
			_tslot[ci] = -1 # details only: no weight moves
		else:
			_tslot[ci] = _canvas.ensure_slot(c, _ground_id)
			if _tslot[ci] < 0:
				_dead[ci] = 1
	var ts := _tslot[ci]
	var moves := ts >= 0
	var tch := ts % 4
	var t_in_0 := ts < 4
	var det := PackedByteArray()
	var slots := PackedInt32Array()
	if not _det_ids.is_empty() and not _dead[ci] and not queue.is_empty():
		slots = _slots_for(ci, c)
		det = _canvas.details_for(c)
	var det_q := _det_byte >> 1
	var det_changed := false
	var min_x := N
	var min_y := N
	var max_x := -1
	var max_y := -1
	var finished := true
	if not _dead[ci]:
		while head < queue.size():
			var l := queue[head]
			head += 1
			var x := l % N
			var y := l / N
			if moves: # transfer weight(D) to the new type
				var di := l * 4 + dch
				var ti := l * 4 + tch
				var dv: int = g0[di] if d_in_0 else g1[di]
				if t_in_0:
					g0[ti] += dv
				else:
					g1[ti] += dv
				if d_in_0:
					g0[di] = 0
				else:
					g1[di] = 0
			if not det.is_empty():
				for s in slots:
					var di := DetailMath.index(l, s)
					if det_q > (det[di] >> 1):
						det[di] = _det_byte
						det_changed = true
			min_x = mini(min_x, x)
			max_x = maxi(max_x, x)
			min_y = mini(min_y, y)
			max_y = maxi(max_y, y)
			_processed += 1
			# Neighbours.
			for k in 4:
				var nx := x + (-1 if k == 0 else (1 if k == 1 else 0))
				var ny := y + (-1 if k == 2 else (1 if k == 3 else 0))
				if nx >= 0 and ny >= 0 and nx < N and ny < N:
					var nl := ny * N + nx
					if visited[nl]:
						continue
					visited[nl] = 1
					var nv: int = g0[nl * 4 + dch] if d_in_0 else g1[nl * 4 + dch]
					if nv > 0 and nv >= _threshold_byte:
						queue.append(nl)
				else:
					var ncx := c.x + (-1 if nx < 0 else (1 if nx >= N else 0))
					var ncy := c.y + (-1 if ny < 0 else (1 if ny >= N else 0))
					if ncx < 0 or ncy < 0 or ncx >= W or ncy >= W:
						continue
					_push(ncy * W + ncx, posmod(ny, N) * N + posmod(nx, N))
			if (head & 1023) == 0 and Time.get_ticks_usec() - start >= budget_usec:
				finished = head >= queue.size()
				break
	if not finished:
		_queue[ci] = queue.slice(head)
	b[0] = g0
	b[1] = g1
	_visited[ci] = visited
	if max_x >= 0:
		var r := Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
		if moves:
			_canvas.mark_dirty(c, r)
		if det_changed:
			_canvas.mark_details_dirty(c, r, det)
	if finished and _incoming[ci] != null and not _incoming[ci].is_empty():
		return false # texels came back from a neighbour meanwhile (not possible within one chunk, kept for safety)
	return finished


func _init_chunk(ci: int, c: Vector2i) -> void:
	var b := _canvas.bytes_for(c)
	if b.is_empty():
		_dead[ci] = 1
		_dslot[ci] = -1
		return
	_dslot[ci] = _canvas.palette_of(c).find(_dominant)
	if _dslot[ci] < 0:
		_dead[ci] = 1
		return
	var visited := PackedByteArray()
	visited.resize(N * N)
	_visited[ci] = visited
	_whole[ci] = 1 if _canvas.palette_of(c).size() == 1 else 0


## Unlocked chunks connected to c through unlocked 4-neighbours.
func _count_reachable(c: Vector2i) -> int:
	var seen := {c: true}
	var stack: Array[Vector2i] = [c]
	while not stack.is_empty():
		var cur: Vector2i = stack.pop_back()
		for nc in _layer.neighbors4(cur):
			if not seen.has(nc) and _layer.is_unlocked(nc):
				seen[nc] = true
				stack.append(nc)
	return seen.size()


## A chunk holding only D (every texel at 255, above any threshold, all 4-connected) is accepted whole:
## its bytes are written at once instead of texel by texel (a new layer is fully transparent, so this is
## the usual fill of a blank layer). False when its details already hold something: the texel loop then
## keeps the max with the existing details.
func _fill_whole(ci: int, c: Vector2i) -> bool:
	var det := PackedByteArray()
	var slots := PackedInt32Array()
	if not _det_ids.is_empty():
		det = _canvas.details_for(c)
		if det.count(0) != det.size():
			return false
		slots = _slots_for(ci, c)
		if slots.is_empty():
			_dead[ci] = 1
			return true
	if _tslot[ci] == -2:
		_tslot[ci] = -1 if _ground_id.is_empty() else _canvas.ensure_slot(c, _ground_id)
		if not _ground_id.is_empty() and _tslot[ci] < 0:
			_dead[ci] = 1
			return true
	var ts := _tslot[ci]
	var all := Rect2i(0, 0, N, N)
	if ts >= 0:
		var b: Array = _canvas.bytes_for(c)
		b[0] = _solid(PackedInt32Array([ts]) if ts < 4 else PackedInt32Array(), 255)
		if ts >= 4 or not (b[1] as PackedByteArray).is_empty():
			b[1] = _solid(PackedInt32Array([ts - 4]) if ts >= 4 else PackedInt32Array(), 255)
		_canvas.mark_dirty(c, all)
	if not det.is_empty() and (_det_byte >> 1) > 0:
		_canvas.mark_details_dirty(c, all, _solid_details(slots, _det_byte))
	var visited: PackedByteArray = _visited[ci]
	visited.fill(1)
	_visited[ci] = visited
	_processed += N * N
	# Every edge texel was accepted: its neighbours across the edge are checked.
	for k in N:
		if c.x > 0:
			_push(ci - 1, k * N + N - 1)
		if c.x < W - 1:
			_push(ci + 1, k * N)
		if c.y > 0:
			_push(ci - W, (N - 1) * N + k)
		if c.y < W - 1:
			_push(ci + W, k)
	return true


## N × N RGBA8 bytes holding value in the given channels, 0 elsewhere.
static func _solid(channels: PackedInt32Array, value: int) -> PackedByteArray:
	var v := [0, 0, 0, 0]
	for ch in channels:
		v[ch] = value
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color8(v[0], v[1], v[2], v[3]))
	return img.get_data()


## 256 × 512 details bytes (DetailChunk) holding value in the given slots, 0 elsewhere.
static func _solid_details(slots: PackedInt32Array, value: int) -> PackedByteArray:
	var v := [0, 0, 0, 0, 0, 0, 0, 0]
	for s in slots:
		v[s] = value
	var img := Image.create_empty(N, N * 2, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 0, N, N), Color8(v[0], v[1], v[2], v[3]))
	img.fill_rect(Rect2i(0, N, N, N), Color8(v[4], v[5], v[6], v[7]))
	return img.get_data()


## The details slots of the checked kinds in chunk ci (resolved once; empty when the chunk refused them).
func _slots_for(ci: int, c: Vector2i) -> PackedInt32Array:
	if not _det_slots.has(ci):
		_det_slots[ci] = _canvas.detail_slots(c, _det_ids)
	return _det_slots[ci]
