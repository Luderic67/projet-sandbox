class_name GroundBrush
extends RefCounted
## Ground brush, eraser (PAINT with "vierge") and smoothing (ADR-0011). A stroke is a queue of dabs spaced
## a quarter of the radius apart, applied within a time budget per frame into a GroundCanvas.

enum Mode { PAINT, SMOOTH }

const MIN_DIAMETER := 8.0
const MAX_DIAMETER := 512.0
const STRENGTH_SCALE := 0.35 # intensity of one dab at full strength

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


func _init(canvas: GroundCanvas, mode: int, ground_id: String, diameter: float, hardness: float, strength: float) -> void:
	_canvas = canvas
	_mode = mode
	_ground_id = ground_id
	_radius_units = clampf(diameter, MIN_DIAMETER, MAX_DIAMETER) * 0.5
	_hardness = clampf(hardness, 0.0, 1.0)
	_strength = clampf(strength, 0.0, 1.0)
	_rng.seed = 1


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
	_canvas.flush()
	return _queue.is_empty()


func finish() -> GroundEditCommand:
	while not _queue.is_empty():
		_apply_dab(_queue.pop_front())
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
			if _mode == Mode.PAINT:
				_paint_chunk(c, rect, center - Vector2(origin), r)
			else:
				_smooth_chunk(c, rect, center - Vector2(origin), r)


func _paint_chunk(c: Vector2i, rect: Rect2i, center: Vector2, r: float) -> void:
	var slot := _canvas.ensure_slot(c, _ground_id)
	if slot < 0:
		return
	var b: Array = _canvas.bytes_for(c)
	var k := _canvas.palette_size(c)
	var g0: PackedByteArray = b[0]
	var g1: PackedByteArray = b[1]
	b[0] = PackedByteArray() # keep a single reference so the arrays are written in place
	b[1] = PackedByteArray()
	var n := WorldData.TEXELS_PER_CHUNK
	var changed := false
	for ty in range(rect.position.y, rect.end.y):
		var dy := (ty + 0.5 - center.y) / r
		for tx in range(rect.position.x, rect.end.x):
			var dx := (tx + 0.5 - center.x) / r
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				continue
			var a := _strength * STRENGTH_SCALE * WeightMath.dab_falloff(d, _hardness)
			if a <= 0.0:
				continue
			var keep := 1.0 - a
			var jitter := a < 0.05 # unbiased rounding for light touches, always down for strong ones
			var base := (ty * n + tx) * 4
			var others := 0
			for s in k:
				if s == slot:
					continue
				var idx := base + s % 4
				var v: int = g0[idx] if s < 4 else g1[idx]
				if v == 0:
					continue
				var nv := floori(v * keep + (_rng.randf() if jitter else 0.0))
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
	if changed:
		_canvas.mark_dirty(c, rect)


func _smooth_chunk(c: Vector2i, rect: Rect2i, center: Vector2, r: float) -> void:
	var b: Array = _canvas.bytes_for(c)
	if b.is_empty():
		return
	var palette := _canvas.palette_of(c)
	var k := palette.size()
	var n := WorldData.TEXELS_PER_CHUNK
	# Source values over the rect grown by 1 texel, in this chunk's slots (read across chunks).
	var src_rect := rect.grow(1)
	var sw := src_rect.size.x
	var src := PackedFloat32Array()
	src.resize(sw * src_rect.size.y * k)
	var valid := PackedByteArray()
	valid.resize(sw * src_rect.size.y)
	var remaps := {}
	for sy in src_rect.size.y:
		for sx in sw:
			var tx := src_rect.position.x + sx
			var ty := src_rect.position.y + sy
			var oc := c + Vector2i(floori(float(tx) / n), floori(float(ty) / n))
			var lx := posmod(tx, n)
			var ly := posmod(ty, n)
			var ob: Array = b if oc == c else _canvas.bytes_for(oc)
			if ob.is_empty():
				continue
			if not remaps.has(oc):
				var rm := PackedInt32Array()
				for id in _canvas.palette_of(oc):
					rm.append(palette.find(id))
				remaps[oc] = rm
			var rm: PackedInt32Array = remaps[oc]
			var i := sy * sw + sx
			valid[i] = 1
			var base := (ly * n + lx) * 4
			var total := 0.0
			for os in rm.size():
				var dst := rm[os]
				if dst < 0:
					continue
				var v: float = ob[os / 4][base + os % 4]
				src[i * k + dst] = v
				total += v
			if total > 0.0:
				for s in k:
					src[i * k + s] /= total
			else:
				valid[i] = 0
	var g0: PackedByteArray = b[0]
	var g1: PackedByteArray = b[1]
	b[0] = PackedByteArray()
	b[1] = PackedByteArray()
	var avg := PackedFloat32Array()
	avg.resize(k)
	var out := PackedFloat32Array()
	out.resize(k)
	var changed := false
	for ty in range(rect.position.y, rect.end.y):
		var dy := (ty + 0.5 - center.y) / r
		for tx in range(rect.position.x, rect.end.x):
			var dx := (tx + 0.5 - center.x) / r
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				continue
			var a := _strength * STRENGTH_SCALE * WeightMath.dab_falloff(d, _hardness)
			if a <= 0.0:
				continue
			avg.fill(0.0)
			var count := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var i := (ty - src_rect.position.y + oy) * sw + (tx - src_rect.position.x + ox)
					if valid[i] == 0:
						continue
					count += 1
					for s in k:
						avg[s] += src[i * k + s]
			if count == 0:
				continue
			var ci := (ty - src_rect.position.y) * sw + (tx - src_rect.position.x)
			for s in k:
				out[s] = lerpf(src[ci * k + s], avg[s] / count, a)
			var q := WeightMath.quantize(out)
			var base := (ty * n + tx) * 4
			for s in k:
				if s < 4:
					g0[base + s] = q[s]
				else:
					g1[base + s % 4] = q[s]
			changed = true
	b[0] = g0
	b[1] = g1
	if changed:
		_canvas.mark_dirty(c, rect)
