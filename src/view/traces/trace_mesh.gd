class_name TraceMesh
extends RefCounted
## The triangle strip of a path along its samples (ADR-0020 §4.3): two vertices per sample, UV.x from −1 (left)
## to 1 (right) across, UV.y the distance along the trace.


static func strip(s: TraceSamples, widen: float) -> ArrayMesh:
	var n := s.pos.size()
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	verts.resize(n * 2)
	uvs.resize(n * 2)
	colors.resize(n * 2)
	var total := s.length_at[n - 1] if n > 0 else 0.0
	for i in n:
		var half := s.width[i] * 0.5 + widen
		verts[2 * i] = s.pos[i] + s.normal[i] * half
		verts[2 * i + 1] = s.pos[i] - s.normal[i] * half
		uvs[2 * i] = Vector2(-1.0, s.length_at[i])
		uvs[2 * i + 1] = Vector2(1.0, s.length_at[i])
		# alpha: the two ends fade out over about a width
		var fade := clampf(minf(s.length_at[i], total - s.length_at[i]) / maxf(1.0, s.width[i] * 0.8), 0.0, 1.0)
		colors[2 * i] = Color(1, 1, 1, fade)
		colors[2 * i + 1] = Color(1, 1, 1, fade)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return mesh
