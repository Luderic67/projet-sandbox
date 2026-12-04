class_name StrokeMath
extends RefCounted
## The polyline of one brush stroke and the stroke coordinates of a point (ADR-0014 §5): the direction of the
## nearest segment, the signed distance across it (to the left of the direction is positive: N = (-T.y, T.x))
## and the length along the stroke. Encoded per texel in the stroke trace as RGBA8.

const ACROSS_MAX := 31.75 # G holds 128 + 4 × across
const ALONG_PERIOD := 64.0 # B holds 4 × (along mod 64)

var _points := PackedVector2Array()
var _starts := PackedFloat32Array() # length along the stroke at each point


func add_point(p: Vector2) -> void:
	if not _points.is_empty():
		var last := _points[_points.size() - 1]
		if last.is_equal_approx(p):
			return
		_starts.append(_starts[_starts.size() - 1] + last.distance_to(p))
	else:
		_starts.append(0.0)
	_points.append(p)


func segment_count() -> int:
	return maxi(_points.size() - 1, 0)


func point(i: int) -> Vector2:
	return _points[i]


## Stroke coordinates of p from the nearest segment: {angle (0..2π), across, along, dist}. Empty without segment.
func nearest(p: Vector2) -> Dictionary:
	return nearest_in(p, 0, segment_count() - 1)


## As nearest(), among segments first..last only (clamped).
func nearest_in(p: Vector2, first: int, last: int) -> Dictionary:
	first = maxi(first, 0)
	last = mini(last, segment_count() - 1)
	var best := {}
	var best_d := INF
	for i in range(first, last + 1):
		var a := _points[i]
		var ab := _points[i + 1] - a
		var len := ab.length()
		var t := clampf((p - a).dot(ab) / (len * len), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_squared_to(q)
		if d < best_d:
			best_d = d
			var tdir := ab / len
			var n := Vector2(-tdir.y, tdir.x)
			best = {"angle": fposmod(atan2(tdir.y, tdir.x), TAU), "across": (p - q).dot(n),
					"along": _starts[i] + len * t, "dist": sqrt(d)}
	return best


## The trace texel: R = angle in 256 steps, G = 128 + 4 × across (clamped), B = 4 × (along mod 64), A = 255.
static func encode(angle: float, across: float, along: float) -> Color:
	var r := roundi(fposmod(angle, TAU) / TAU * 256.0) & 255
	var g := 128 + roundi(4.0 * clampf(across, -ACROSS_MAX, ACROSS_MAX))
	var b := roundi(fposmod(along, ALONG_PERIOD) * 4.0) & 255
	return Color8(r, g, b, 255)


## Length along the stroke at point i.
func start_of(i: int) -> float:
	return _starts[i]
