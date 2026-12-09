class_name TraceGeometry
extends RefCounted
## Curves of a trace (ADR-0020 §2): one cubic Bézier per segment, sampled every STEP world units.

const STEP := 8.0
const _FINE := 32


static func control_points(t: Trace, seg: int) -> PackedVector2Array:
	var a := t.points[seg]
	var b := t.points[seg + 1]
	return PackedVector2Array([a.pos, a.pos + a.handle, b.pos + b.handle_in, b.pos])


static func bezier(c: PackedVector2Array, u: float) -> Vector2:
	return c[0].bezier_interpolate(c[1], c[2], c[3], u)


static func sample(t: Trace) -> TraceSamples:
	var s := TraceSamples.new()
	if t.points.size() < 2:
		return s
	var total := 0.0
	for seg in t.points.size() - 1:
		var c := control_points(t, seg)
		# Fine table of (arc length, u), then uniform steps along the arc.
		var fine_len := PackedFloat32Array([0.0])
		var prev := c[0]
		for k in range(1, _FINE + 1):
			var p := bezier(c, float(k) / _FINE)
			fine_len.append(fine_len[k - 1] + prev.distance_to(p))
			prev = p
		var seg_len := fine_len[_FINE]
		var n := maxi(1, ceili(seg_len / STEP))
		var w0 := t.points[seg].width
		var w1 := t.points[seg + 1].width
		var j := 0
		for k in range(0 if seg == 0 else 1, n + 1):
			var target := seg_len * k / n
			while j < _FINE - 1 and fine_len[j + 1] < target:
				j += 1
			var span := fine_len[j + 1] - fine_len[j]
			var f := 0.0 if span <= 0.0 else clampf((target - fine_len[j]) / span, 0.0, 1.0)
			var u := (j + f) / _FINE
			if k == n:
				u = 1.0
			s.pos.append(c[3] if k == n else bezier(c, u))
			s.width.append(lerpf(w0, w1, smoothstep(0.0, 1.0, u)))
			s.length_at.append(total + target)
			s.segment.append(seg)
		total += seg_len
	var m := s.pos.size()
	s.normal.resize(m)
	for i in m:
		var d := s.pos[mini(i + 1, m - 1)] - s.pos[maxi(i - 1, 0)]
		d = d.normalized() if d.length_squared() > 0.0 else Vector2.RIGHT
		s.normal[i] = Vector2(d.y, -d.x)
	return s


## Sample bounds grown by half the largest width; an empty Rect2 below two points.
static func bounds(t: Trace) -> Rect2:
	return samples_bounds(sample(t))


static func samples_bounds(s: TraceSamples) -> Rect2:
	if s.pos.is_empty():
		return Rect2()
	var r := Rect2(s.pos[0], Vector2.ZERO)
	var wmax := 0.0
	for i in s.pos.size():
		r = r.expand(s.pos[i])
		wmax = maxf(wmax, s.width[i])
	return r.grow(wmax * 0.5)


## x: distance from p to the middle line (INF without samples); y: width there.
static func distance(s: TraceSamples, p: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	var m := s.pos.size()
	if m == 1:
		return Vector2(p.distance_to(s.pos[0]), s.width[0])
	for i in m - 1:
		var a := s.pos[i]
		var ab := s.pos[i + 1] - a
		var l2 := ab.length_squared()
		var f := 0.0 if l2 == 0.0 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var d := p.distance_to(a + ab * f)
		if d < best.x:
			best = Vector2(d, lerpf(s.width[i], s.width[i + 1], f))
	return best


static func nearest_index(s: TraceSamples, p: Vector2) -> int:
	var best := -1
	var bd := INF
	for i in s.pos.size():
		var d := p.distance_squared_to(s.pos[i])
		if d < bd:
			bd = d
			best = i
	return best


## Finds the Bézier parameter of the curve point nearest to p: [segment, u], or [] below two points.
static func nearest_param(t: Trace, p: Vector2) -> Array:
	if t.points.size() < 2:
		return []
	var best := [0, 0.0]
	var bd := INF
	for seg in t.points.size() - 1:
		var c := control_points(t, seg)
		for k in 65:
			var u := k / 64.0
			var d := p.distance_squared_to(bezier(c, u))
			if d < bd:
				bd = d
				best = [seg, u]
	# Refine around the best coarse parameter.
	var c := control_points(t, best[0])
	var lo := maxf(0.0, best[1] - 1.0 / 64.0)
	var hi := minf(1.0, best[1] + 1.0 / 64.0)
	for _i in 20:
		var a := lerpf(lo, hi, 1.0 / 3.0)
		var b := lerpf(lo, hi, 2.0 / 3.0)
		if p.distance_squared_to(bezier(c, a)) < p.distance_squared_to(bezier(c, b)):
			hi = b
		else:
			lo = a
	return [best[0], (lo + hi) * 0.5]


## A copy of t with a point inserted at parameter u of segment seg; the curve does not move (de Casteljau).
static func split_at(t: Trace, seg: int, u: float) -> Trace:
	var out := t.copy()
	var c := control_points(t, seg)
	var ab := c[0].lerp(c[1], u)
	var bc := c[1].lerp(c[2], u)
	var cd := c[2].lerp(c[3], u)
	var l := ab.lerp(bc, u)
	var r := bc.lerp(cd, u)
	var m := l.lerp(r, u)
	var a := out.points[seg]
	var b := out.points[seg + 1]
	a.handle = ab - a.pos
	b.handle_in = cd - b.pos
	var mid := TracePoint.new()
	mid.pos = m
	mid.handle = r - m
	mid.handle_in = l - m
	mid.width = lerpf(a.width, b.width, smoothstep(0.0, 1.0, u))
	out.points.insert(seg + 1, mid)
	return out
