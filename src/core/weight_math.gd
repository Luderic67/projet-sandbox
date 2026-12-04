class_name WeightMath
extends RefCounted
## Ground weight helpers (ADR-0011): bytes that sum to exactly 255, brush dab profile.


## Normalises non-negative weights and rounds them with the largest remainder method:
## the bytes sum to exactly 255. All zero → [255, 0, ...].
static func quantize(w: PackedFloat32Array) -> PackedByteArray:
	var n := w.size()
	var out := PackedByteArray()
	out.resize(n)
	var total := 0.0
	for v in w:
		total += maxf(v, 0.0)
	if total <= 0.0:
		if n > 0:
			out[0] = 255
		return out
	var scale := 255.0 / total
	var used := 0
	var rema := PackedFloat32Array()
	rema.resize(n)
	for i in n:
		var exact := maxf(w[i], 0.0) * scale
		var f := floori(exact)
		out[i] = f
		used += f
		rema[i] = exact - f
	var left := 255 - used
	while left > 0:
		var best := 0
		for i in range(1, n):
			if rema[i] > rema[best]:
				best = i
		out[best] += 1
		rema[best] = -1.0
		left -= 1
	return out


## d: distance relative to the radius. 1 up to hardness * 0.95, then a smoothstep down to 0 at d = 1.
static func dab_falloff(d: float, hardness: float) -> float:
	if d >= 1.0:
		return 0.0
	var inner := clampf(hardness, 0.0, 1.0) * 0.95
	if d <= inner:
		return 1.0
	var t := (d - inner) / (1.0 - inner)
	return 1.0 - t * t * (3.0 - 2.0 * t)
