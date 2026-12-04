class_name GroundBrush
extends RefCounted
## Ground brush, eraser (PAINT with "vierge") and smoothing (ADR-0011). A stroke is a queue of dabs spaced
## a quarter of the radius apart, applied within a time budget per frame into a GroundCanvas.
## PAINT dabs only multiply a per-texel "keep" factor (looked up in a falloff table); the weights are
## written once per frame from that product, so fast strokes cost little per dab.

enum Mode { PAINT, SMOOTH }

const MIN_DIAMETER := 8.0
const MAX_DIAMETER := 512.0
const STRENGTH_SCALE := 0.35 # intensity of one dab at full strength
const LUT_SIZE := 1024 # falloff table, indexed by the squared normalised distance

var _canvas: GroundCanvas
var _mode: int
var _ground_id: String
var _radius_units: float
var _hardness: float
var _strength: float
var _queue: Array[Vector2] = []
var _prev := Vector2.ZERO
var _next_at := 0.0
var _started := false
var _rng := RandomNumberGenerator.new()
var _keep_lut := PackedFloat32Array() # 1 - dab intensity, by squared distance
var _keep := {} # Vector2i -> PackedFloat32Array: product of the pending dabs' keep factors per texel
var _keep_rect := {} # Vector2i -> Rect2i covered by pending dabs
var _slot := {} # Vector2i -> slot of the painted type in that chunk


func _init(canvas: GroundCanvas, mode: int, ground_id: String, diameter: float, hardness: float, strength: float) -> void:
	_canvas = canvas
	_mode = mode
	_ground_id = ground_id
	_radius_units = clampf(diameter, MIN_DIAMETER, MAX_DIAMETER) * 0.5
	_hardness = clampf(hardness, 0.0, 1.0)
	_strength = clampf(strength, 0.0, 1.0)
	_rng.seed = 1
	_keep_lut.resize(LUT_SIZE + 1)
	for i in LUT_SIZE + 1:
		_keep_lut[i] = 1.0 - _strength * STRENGTH_SCALE * WeightMath.dab_falloff(sqrt(float(i) / LUT_SIZE), _hardness)


func spacing() -> float:
	return _radius_units / 4.0


## Queues dabs along the path from the previous point. The first call queues one dab.
func stroke_to(world_pos: Vector2) -> void:
	if not _started:
		_started = true
		_queue.append(world_pos)
		_prev = world_pos
		_next_at = spacing()
		return
	var seg := world_pos - _prev
	var length := seg.length()
	if length <= 0.0:
		return
	var dir := seg / length
	var t := _next_at
	while t <= length:
		_queue.append(_prev + dir * t)
		t += spacing()
	_next_at = t - length
	_prev = world_pos


func pending() -> int:
	return _queue.size()


## Applies queued dabs until the budget is spent (at least one), then flushes. True when the queue is empty.
func process(budget_usec: int) -> bool:
	var start := Time.get_ticks_usec()
	while not _queue.is_empty():
		_apply_dab(_queue.pop_front())
		if Time.get_ticks_usec() - start >= budget_usec:
			break
	_write_keep()
	_canvas.flush()
	return _queue.is_empty()


func finish() -> GroundEditCommand:
	while not _queue.is_empty():
		_apply_dab(_queue.pop_front())
	_write_keep()
	return _canvas.finish()


func _apply_dab(pos: Vector2) -> void:
	var n := WorldData.TEXELS_PER_CHUNK
	var center := pos / WorldData.TEXEL_SIZE # in world texels
	var r := _radius_units / WorldData.TEXEL_SIZE
	var lo := Vector2i(floori(center.x - r), floori(center.y - r))
	var hi := Vector2i(ceili(center.x + r), ceili(center.y + r)) # exclusive
	var c_lo := Vector2i(floori(float(lo.x) / n), floori(float(lo.y) / n))
	var c_hi := Vector2i(floori(float(hi.x - 1) / n), floori(float(hi.y - 1) / n))
	for cy in range(c_lo.y, c_hi.y + 1):
		for cx in range(c_lo.x, c_hi.x + 1):
			var c := Vector2i(cx, cy)
			if _canvas.refused.has(c):
				continue
			var origin := c * n
			var rect := Rect2i(lo - origin, hi - lo).intersection(Rect2i(0, 0, n, n))
			if not rect.has_area():
				continue
			if _mode == Mode.PAINT and not _slot.has(c):
				var slot := _canvas.ensure_slot(c, _ground_id)
				if slot < 0:
					continue
				_slot[c] = slot
			elif _mode == Mode.SMOOTH and _canvas.bytes_for(c).is_empty():
				continue
			_accumulate(c, rect, center - Vector2(origin), r)


## Multiplies the keep factors of the texels under the dab. The weights are written by _write_keep().
func _accumulate(c: Vector2i, rect: Rect2i, center: Vector2, r: float) -> void:
	var n := WorldData.TEXELS_PER_CHUNK
	var keep: PackedFloat32Array
	if _keep.has(c):
		keep = _keep[c]
		_keep[c] = PackedFloat32Array() # keep a single reference so the array is written in place
	else:
		keep.resize(n * n)
		keep.fill(1.0)
	var inv_r := 1.0 / r
	var lut := _keep_lut
	for ty in range(rect.position.y, rect.end.y):
		var dy := (ty + 0.5 - center.y) * inv_r
		var dy2 := dy * dy
		if dy2 >= 1.0:
			continue
		var half := sqrt(1.0 - dy2) * r # texels with |tx + 0.5 - center.x| < half are inside
		var x0 := maxi(rect.position.x, ceili(center.x - half - 0.5))
		var x1 := mini(rect.end.x, ceili(center.x + half - 0.5))
		var row := ty * n
		for tx in range(x0, x1):
			var dx := (tx + 0.5 - center.x) * inv_r
			var d2 := dx * dx + dy2
			if d2 >= 1.0:
				continue
			keep[row + tx] *= lut[int(d2 * LUT_SIZE)]
	_keep[c] = keep
	_keep_rect[c] = _keep_rect[c].merge(rect) if _keep_rect.has(c) else rect


## Writes the weights from the keep factors gathered since the last call, then resets them.
func _write_keep() -> void:
	for c in _keep_rect:
		var keep: PackedFloat32Array = _keep[c]
		_keep[c] = PackedFloat32Array()
		var rect: Rect2i = _keep_rect[c]
		var changed := _write_paint(c, rect, keep) if _mode == Mode.PAINT else _write_smooth(c, rect, keep)
		var n := WorldData.TEXELS_PER_CHUNK
		for ty in range(rect.position.y, rect.end.y):
			var row := ty * n
			for tx in range(rect.position.x, rect.end.x):
				keep[row + tx] = 1.0
		_keep[c] = keep
		if changed:
			_canvas.mark_dirty(c, rect)
	_keep_rect.clear()


## Every other type is scaled by the keep product, the painted type takes the rest.
func _write_paint(c: Vector2i, rect: Rect2i, keep: PackedFloat32Array) -> bool:
	var n := WorldData.TEXELS_PER_CHUNK
	var slot: int = _slot[c]
	var b: Array = _canvas.bytes_for(c)
	var k := _canvas.palette_size(c)
	var g0: PackedByteArray = b[0]
	var g1: PackedByteArray = b[1]
	b[0] = PackedByteArray() # keep a single reference so the arrays are written in place
	b[1] = PackedByteArray()
	var changed := false
	for ty in range(rect.position.y, rect.end.y):
		for tx in range(rect.position.x, rect.end.x):
			var i := ty * n + tx
			var f := keep[i]
			if f >= 1.0:
				continue
			var jitter := f > 0.95 # unbiased rounding for light touches, always down for strong ones
			var base := i * 4
			var others := 0
			for s in k:
				if s == slot:
					continue
				var idx := base + s % 4
				var v: int = g0[idx] if s < 4 else g1[idx]
				if v == 0:
					continue
				var nv := floori(v * f + (_rng.randf() if jitter else 0.0))
				if s < 4:
					g0[idx] = nv
				else:
					g1[idx] = nv
				others += nv
			var t_idx := base + slot % 4
			if slot < 4:
				g0[t_idx] = 255 - others
			else:
				g1[t_idx] = 255 - others
			changed = true
	b[0] = g0
	b[1] = g1
	return changed


## One pass per call: each covered texel moves towards the 3 × 3 average around it by 1 - keep.
## Neighbour chunks are read through their palette; a border texel that is locked or holds a type
## absent from this chunk repeats this chunk's own edge texel.
func _write_smooth(c: Vector2i, rect: Rect2i, keep: PackedFloat32Array) -> bool:
	var n := WorldData.TEXELS_PER_CHUNK
	var b: Array = _canvas.bytes_for(c)
	var palette := _canvas.palette_of(c)
	var k := palette.size()
	var g0: PackedByteArray = b[0]
	var g1: PackedByteArray = b[1]
	# Source bytes over the rect grown by 1 texel, k values per texel.
	var src_rect := rect.grow(1)
	var sx0 := src_rect.position.x
	var sy0 := src_rect.position.y
	var sw := src_rect.size.x
	var sh := src_rect.size.y
	var src := PackedInt32Array()
	src.resize(sw * sh * k)
	var inner := src_rect.intersection(Rect2i(0, 0, n, n))
	for ty in range(inner.position.y, inner.end.y):
		var o := ((ty - sy0) * sw + inner.position.x - sx0) * k
		var base := (ty * n + inner.position.x) * 4
		for tx in range(inner.position.x, inner.end.x):
			for s in k:
				src[o + s] = g0[base + s] if s < 4 else g1[base + s - 4]
			o += k
			base += 4
	if inner != src_rect:
		_fill_smooth_border(c, src, src_rect, inner, palette)
	# Horizontal sums of 3, then vertical sums of 3 while writing.
	var hsum := PackedInt32Array()
	hsum.resize(sw * sh * k)
	for sy in sh:
		var row := sy * sw * k
		for sx in range(1, sw - 1):
			var o := row + sx * k
			for s in k:
				hsum[o + s] = src[o - k + s] + src[o + s] + src[o + k + s]
	b[0] = PackedByteArray() # keep a single reference so the arrays are written in place
	b[1] = PackedByteArray()
	var vals := PackedInt32Array()
	vals.resize(k)
	var changed := false
	var row_k := sw * k
	for ty in range(rect.position.y, rect.end.y):
		for tx in range(rect.position.x, rect.end.x):
			var a := 1.0 - keep[ty * n + tx]
			if a <= 0.0:
				continue
			var o := ((ty - sy0) * sw + tx - sx0) * k
			var total := 0
			var big := 0
			for s in k:
				var avg := (hsum[o - row_k + s] + hsum[o + s] + hsum[o + row_k + s]) / 9.0
				var v := src[o + s]
				var nv := roundi(v + (avg - v) * a)
				vals[s] = nv
				total += nv
				if nv > vals[big]:
					big = s
			vals[big] += 255 - total
			var base := (ty * n + tx) * 4
			for s in k:
				if s < 4:
					g0[base + s] = vals[s]
				else:
					g1[base + s - 4] = vals[s]
			changed = true
	b[0] = g0
	b[1] = g1
	return changed


## Fills the source texels of src_rect outside the chunk (its 1-texel ring) from the neighbours.
func _fill_smooth_border(c: Vector2i, src: PackedInt32Array, src_rect: Rect2i, inner: Rect2i, palette: PackedStringArray) -> void:
	var n := WorldData.TEXELS_PER_CHUNK
	var k := palette.size()
	var sw := src_rect.size.x
	var remaps := {}
	for sy in src_rect.size.y:
		for sx in sw:
			var tx := src_rect.position.x + sx
			var ty := src_rect.position.y + sy
			if inner.has_point(Vector2i(tx, ty)):
				continue
			var o := (sy * sw + sx) * k
			var oc := c + Vector2i(floori(float(tx) / n), floori(float(ty) / n))
			var ob: Array = _canvas.bytes_for(oc) if oc != c else []
			var ok := not ob.is_empty()
			if ok:
				if not remaps.has(oc):
					var rm := PackedInt32Array()
					for id in _canvas.palette_of(oc):
						rm.append(palette.find(id))
					remaps[oc] = rm
				var rm: PackedInt32Array = remaps[oc]
				var base := (posmod(ty, n) * n + posmod(tx, n)) * 4
				for s in k:
					src[o + s] = 0
				for os in rm.size():
					var v: int = ob[os / 4][base + os % 4]
					if v == 0:
						continue
					if rm[os] < 0:
						ok = false
						break
					src[o + rm[os]] += v
			if not ok: # repeat the nearest texel of this chunk
				var cx := clampi(tx, inner.position.x, inner.end.x - 1)
				var cy := clampi(ty, inner.position.y, inner.end.y - 1)
				var co := ((cy - src_rect.position.y) * sw + cx - src_rect.position.x) * k
				for s in k:
					src[o + s] = src[co + s]
