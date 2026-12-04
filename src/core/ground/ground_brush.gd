class_name GroundBrush
extends RefCounted
## Ground brush, eraser (PAINT with "transparent") and smoothing (ADR-0011), plus detail painting
## (ADR-0013). A stroke is a queue of dabs spaced a quarter of the radius apart, applied within a time
## budget per frame into a GroundCanvas.
## Dabs only gather per-texel factors: a "keep" product (looked up in a falloff table) for the ground and
## the erased details, and a "cov" maximum of the dab profile for the painted details. The weights and
## details are written once per frame from them, so fast strokes cost little per dab.

enum Mode { PAINT, SMOOTH }

const MIN_DIAMETER := 8.0
const MAX_DIAMETER := 512.0
const STRENGTH_SCALE := 0.35 # intensity of one dab at full strength
const LUT_SIZE := 1024 # falloff tables, indexed by the squared normalised distance

var _canvas: GroundCanvas
var _mode: int
var _ground_id: String
var _radius_units: float
var _hardness: float
var _strength: float
var _paints_ground := false # PAINT with a ground type, or the eraser removing the ground
var _det_ids := PackedStringArray() # painted detail kinds
var _det_slots := {} # Vector2i -> PackedInt32Array: their slots in each chunk's details palette
var _erase_ids := PackedStringArray() # eraser: detail kinds scaled by the keep product
var _regular := false
var _det_q := 0 # target density of the painted details (0..127)
var _needs_keep := false
var _needs_cov := false
var _queue: Array[Vector2] = []
var _prev := Vector2.ZERO
var _next_at := 0.0
var _started := false
var _rng := RandomNumberGenerator.new()
var _keep_lut := PackedFloat32Array() # 1 - dab intensity, by squared distance
var _prof_lut := PackedFloat32Array() # dab profile (0..1), by squared distance
var _keep := {} # Vector2i -> PackedFloat32Array: product of the pending dabs' keep factors per texel
var _cov := {} # Vector2i -> PackedFloat32Array: maximum of the pending dabs' profiles per texel
var _keep_rect := {} # Vector2i -> Rect2i covered by pending dabs
var _slot := {} # Vector2i -> slot of the painted type in that chunk


func _init(canvas: GroundCanvas, settings: BrushSettings) -> void:
	_canvas = canvas
	_mode = settings.mode
	_ground_id = settings.ground_id
	_radius_units = clampf(settings.diameter, MIN_DIAMETER, MAX_DIAMETER) * 0.5
	_hardness = clampf(settings.hardness, 0.0, 1.0)
	_strength = clampf(settings.strength, 0.0, 1.0)
	_regular = settings.regular
	_det_q = roundi(_strength * 127)
	if _mode == Mode.PAINT:
		var eraser := _ground_id == ChunkData.TRANSPARENT
		_paints_ground = not _ground_id.is_empty() and (not eraser or settings.erase_ground)
		if eraser:
			_erase_ids = _unique(settings.erase_ids)
		else:
			_det_ids = _unique(settings.detail_ids)
	_needs_keep = _mode == Mode.SMOOTH or _paints_ground or not _erase_ids.is_empty()
	_needs_cov = not _det_ids.is_empty()
	_rng.seed = 1
	_keep_lut.resize(LUT_SIZE + 1)
	_prof_lut.resize(LUT_SIZE + 1)
	for i in LUT_SIZE + 1:
		var p := WeightMath.dab_falloff(sqrt(float(i) / LUT_SIZE), _hardness)
		_prof_lut[i] = p
		_keep_lut[i] = 1.0 - _strength * STRENGTH_SCALE * p


static func _unique(ids: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids:
		if not id.is_empty() and not out.has(id):
			out.append(id)
	return out


## Slots of the erased kinds present in c's details palette.
func _erase_slots(c: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in _erase_ids:
		var s := _canvas.detail_slot_of(c, id)
		if s >= 0:
			out.append(s)
	return out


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
	_write_frame()
	_canvas.flush()
	return _queue.is_empty()


func finish() -> GroundEditCommand:
	while not _queue.is_empty():
		_apply_dab(_queue.pop_front())
	_write_frame()
	return _canvas.finish()


func _apply_dab(pos: Vector2) -> void:
	if not _needs_keep and not _needs_cov:
		return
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
			if _needs_cov and not _det_slots.has(c):
				var ds := _canvas.detail_slots(c, _det_ids)
				if ds.is_empty():
					continue # locked, or more than 8 detail kinds: refused for the whole stroke
				_det_slots[c] = ds
			if _mode == Mode.PAINT and _paints_ground:
				if not _slot.has(c):
					var slot := _canvas.ensure_slot(c, _ground_id)
					if slot < 0:
						continue
					_slot[c] = slot
			elif _canvas.bytes_for(c).is_empty():
				continue
			_accumulate(c, rect, center - Vector2(origin), r)


## Gathers the keep factors and the coverage of the texels under the dab. Written by _write_frame().
func _accumulate(c: Vector2i, rect: Rect2i, center: Vector2, r: float) -> void:
	var n := WorldData.TEXELS_PER_CHUNK
	var keep := PackedFloat32Array()
	var cov := PackedFloat32Array()
	if _needs_keep:
		if _keep.has(c):
			keep = _keep[c]
			_keep[c] = PackedFloat32Array() # keep a single reference so the array is written in place
		else:
			keep.resize(n * n)
			keep.fill(1.0)
	if _needs_cov:
		if _cov.has(c):
			cov = _cov[c]
			_cov[c] = PackedFloat32Array()
		else:
			cov.resize(n * n)
	var inv_r := 1.0 / r
	var lut := _keep_lut
	var plut := _prof_lut
	var do_keep := _needs_keep
	var do_cov := _needs_cov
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
			var li := int(d2 * LUT_SIZE)
			if do_keep:
				keep[row + tx] *= lut[li]
			if do_cov:
				var p := plut[li]
				if p > cov[row + tx]:
					cov[row + tx] = p
	if do_keep:
		_keep[c] = keep
	if do_cov:
		_cov[c] = cov
	_keep_rect[c] = _keep_rect[c].merge(rect) if _keep_rect.has(c) else rect


## Writes the weights and details from the factors gathered since the last call, then resets them.
func _write_frame() -> void:
	var n := WorldData.TEXELS_PER_CHUNK
	for c in _keep_rect:
		var rect: Rect2i = _keep_rect[c]
		var keep := PackedFloat32Array()
		var cov := PackedFloat32Array()
		if _needs_keep:
			keep = _keep[c]
			_keep[c] = PackedFloat32Array()
		if _needs_cov:
			cov = _cov[c]
			_cov[c] = PackedFloat32Array()
		var changed := false
		if _mode == Mode.SMOOTH:
			changed = _write_smooth(c, rect, keep)
		elif _paints_ground:
			changed = _write_paint(c, rect, keep)
		if changed:
			_canvas.mark_dirty(c, rect)
		if not _erase_ids.is_empty() or _needs_cov:
			var det := _canvas.details_for(c)
			var det_changed := false
			if not _erase_ids.is_empty():
				det_changed = _erase_details(det, rect, keep, _erase_slots(c)) or det_changed
			if _needs_cov:
				det_changed = _paint_details(det, rect, cov, _det_slots.get(c, PackedInt32Array())) or det_changed
			if det_changed:
				_canvas.mark_details_dirty(c, rect, det)
		for ty in range(rect.position.y, rect.end.y):
			var row := ty * n
			for tx in range(rect.position.x, rect.end.x):
				if _needs_keep:
					keep[row + tx] = 1.0
				if _needs_cov:
					cov[row + tx] = 0.0
		if _needs_keep:
			_keep[c] = keep
		if _needs_cov:
			_cov[c] = cov
	_keep_rect.clear()


## Each painted channel reaches max(old, q × cov); the distribution follows where the value rose.
func _paint_details(det: PackedByteArray, rect: Rect2i, cov: PackedFloat32Array, slots: PackedInt32Array) -> bool:
	var n := WorldData.TEXELS_PER_CHUNK
	var reg := int(_regular)
	var changed := false
	for ty in range(rect.position.y, rect.end.y):
		for tx in range(rect.position.x, rect.end.x):
			var i := ty * n + tx
			var cv := cov[i]
			if cv <= 0.0:
				continue
			var v := roundi(_det_q * cv)
			if v <= 0:
				continue
			for s in slots:
				var idx := DetailMath.index(i, s)
				if v > (det[idx] >> 1):
					det[idx] = (v << 1) | reg
					changed = true
	return changed


## Erased channels are scaled by the keep product (rounded down for strong touches, unbiased for light ones).
func _erase_details(det: PackedByteArray, rect: Rect2i, keep: PackedFloat32Array, slots: PackedInt32Array) -> bool:
	var n := WorldData.TEXELS_PER_CHUNK
	var changed := false
	for ty in range(rect.position.y, rect.end.y):
		for tx in range(rect.position.x, rect.end.x):
			var i := ty * n + tx
			var f := keep[i]
			if f >= 1.0:
				continue
			var jitter := f > 0.95
			for s in slots:
				var idx := DetailMath.index(i, s)
				var b := det[idx]
				if b == 0:
					continue
				var d := floori((b >> 1) * f + (_rng.randf() if jitter else 0.0))
				det[idx] = (d << 1) | (b & 1) if d > 0 else 0
				changed = true
	return changed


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
