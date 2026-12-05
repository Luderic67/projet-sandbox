class_name ExampleTemplate
extends RefCounted
## Starting template « Exemple » (ADR-0013): a small landscape painted by code through the session, on the 4 × 4
## starting chunks, using every ground type and every detail kind. Snow to the north (powder, wind-blown, a packed
## path with steps, ice, animal tracks, rocks), a rocky ridge to the east (moss, cracks, gravel, boulders) over a
## skirt of cracked earth, a meadow in the middle crossed by a rutted road and a footpath, a marsh to the south-west
## (two muds, puddles, roots, leaves) and a beach to the south (fine then ridged sand, dune grass, shells, pebbles,
## driftwood, seaweed). Painted rather than copied from files: Godot imports the PNG files of res://, the raw files
## would be missing in an exported game. Placed so that no block holds more than 8 grounds or 8 detail kinds. A fourth
## layer, « Décors », shows the whole decor catalogue where it belongs (ADR-0015).

const FILL_THRESHOLD := 0.5
const REGION_THRESHOLD := 0.12 # low, so that the fill reaches the core of the outline (no ring of the old ground)
const OUTLINE := 120.0 # diameter of the strokes that close a region before it is filled


static func apply(session: WorldSession) -> void:
	# Terrain: grass everywhere, then the large regions (outline stroke closed against the map edge, then a fill).
	var terrain := session.add_layer("Terrain")
	session.set_active_layer(terrain)
	for y in WorldData.START_UNLOCKED:
		for x in WorldData.START_UNLOCKED:
			_fill(session, "herbe", (Vector2(x, y) + Vector2(0.5, 0.5)) / WorldData.START_UNLOCKED)
	_region(session, "neige_poudreuse", [Vector2(-0.02, 0.26), Vector2(0.1, 0.24), Vector2(0.2, 0.27),
		Vector2(0.32, 0.25), Vector2(0.44, 0.22), Vector2(0.55, 0.24), Vector2(0.64, 0.2), Vector2(0.68, 0.12),
		Vector2(0.7, 0.04), Vector2(0.71, -0.02)], Vector2(0.3, 0.1))
	_region(session, "neige_soufflee", [Vector2(-0.02, 0.15), Vector2(0.08, 0.14), Vector2(0.17, 0.11),
		Vector2(0.22, 0.05), Vector2(0.23, -0.02)], Vector2(0.06, 0.04))
	_region(session, "roche", [Vector2(0.72, -0.02), Vector2(0.73, 0.1), Vector2(0.71, 0.22), Vector2(0.74, 0.34),
		Vector2(0.79, 0.43), Vector2(0.87, 0.47), Vector2(0.95, 0.45), Vector2(1.02, 0.47)], Vector2(0.88, 0.2))
	_region(session, "terre_craquelee", [Vector2(1.02, 0.53), Vector2(0.9, 0.54), Vector2(0.81, 0.56),
		Vector2(0.78, 0.61), Vector2(0.83, 0.66), Vector2(0.93, 0.67), Vector2(1.02, 0.65)], Vector2(0.92, 0.6))
	_region(session, "boue_argileuse", _loop(Vector2(0.16, 0.74), Vector2(0.1, 0.065), 0.25), Vector2(0.16, 0.74))
	_region(session, "sable_fin", [Vector2(-0.02, 0.86), Vector2(0.15, 0.85), Vector2(0.3, 0.87), Vector2(0.5, 0.86),
		Vector2(0.7, 0.88), Vector2(0.85, 0.86), Vector2(1.02, 0.87)], Vector2(0.5, 0.92))
	_region(session, "sable_ride", [Vector2(-0.02, 0.945), Vector2(0.2, 0.935), Vector2(0.4, 0.95),
		Vector2(0.6, 0.935), Vector2(0.8, 0.95), Vector2(1.02, 0.94)], Vector2(0.5, 0.985), 80.0)
	_blob(session, "boue_retournee", Vector2(0.12, 0.73), 0.035)
	_blob(session, "roche", Vector2(0.3, 0.12), 0.03)
	_blob(session, "roche", Vector2(0.47, 0.07), 0.022)
	_blob(session, "roche", Vector2(0.62, 0.1), 0.018)
	# Chemins: a road from the beach to the snow, a packed snow path beyond, a footpath across the meadow; the
	# directional details are painted along the same strokes, so that they follow them.
	session.set_active_layer(session.add_layer("Chemins"))
	var road := _path([Vector2(0.56, 0.86), Vector2(0.53, 0.76), Vector2(0.58, 0.64), Vector2(0.54, 0.52),
		Vector2(0.5, 0.42), Vector2(0.54, 0.31), Vector2(0.55, 0.25)])
	_stroke(session, BrushSettings.of(GroundBrush.Mode.PAINT, "terre_battue", 110.0, 0.35, 0.9), road)
	_stroke(session, _details(["ornieres", "sabots"], 72.0, 0.7), road)
	var snow_path := _path([Vector2(0.55, 0.26), Vector2(0.51, 0.18), Vector2(0.45, 0.11), Vector2(0.42, -0.02)])
	_stroke(session, BrushSettings.of(GroundBrush.Mode.PAINT, "neige_tassee", 90.0, 0.35, 0.9), snow_path)
	_stroke(session, _details(["pas"], 56.0, 0.7), snow_path)
	for points in [[Vector2(-0.02, 0.58), Vector2(0.12, 0.55), Vector2(0.25, 0.6), Vector2(0.4, 0.57),
			Vector2(0.545, 0.555)], [Vector2(0.555, 0.555), Vector2(0.66, 0.5), Vector2(0.74, 0.44), Vector2(0.8, 0.38),
			Vector2(0.86, 0.33)]]:
		var foot := _path(points)
		_stroke(session, BrushSettings.of(GroundBrush.Mode.PAINT, "terre_battue", 56.0, 0.3, 0.75), foot)
		_stroke(session, _details(["pas"], 40.0, 0.6), foot)
	# Détails: patches of each kind, without ground, where they belong.
	session.set_active_layer(session.add_layer("Détails"))
	for p in [
			# snow
			["glace", Vector2(0.14, 0.17), 0.05, 0.6], ["traces_animaux", Vector2(0.6, 0.15), 0.05, 0.6],
			["blocs", Vector2(0.3, 0.12), 0.035, 0.5], ["herbes_seches", Vector2(0.3, 0.27), 0.05, 0.9],
			# ridge and cracked earth
			["fissures", Vector2(0.88, 0.12), 0.07, 0.6], ["mousse", Vector2(0.84, 0.27), 0.06, 0.6],
			["gravillons", Vector2(0.8, 0.4), 0.045, 0.7], ["blocs", Vector2(0.92, 0.42), 0.04, 0.5],
			["fractures", Vector2(0.9, 0.6), 0.06, 0.7],
			# meadow
			["petites_herbes", Vector2(0.28, 0.41), 0.09, 1.0], ["fleurs", Vector2(0.36, 0.37), 0.06, 0.9],
			["petites_herbes", Vector2(0.13, 0.44), 0.07, 1.0], ["fleurs", Vector2(0.08, 0.41), 0.045, 0.9],
			["petites_herbes", Vector2(0.67, 0.62), 0.07, 1.0], ["fleurs", Vector2(0.7, 0.64), 0.045, 0.9],
			["cailloux", Vector2(0.44, 0.47), 0.04, 0.6], ["herbes_seches", Vector2(0.66, 0.35), 0.055, 0.9],
			# marsh
			["flaques", Vector2(0.15, 0.73), 0.065, 0.7], ["racines", Vector2(0.28, 0.71), 0.035, 0.8],
			["feuilles", Vector2(0.21, 0.79), 0.035, 0.8], ["traces_animaux", Vector2(0.08, 0.79), 0.03, 0.6],
			# beach
			["herbes_dunes", Vector2(0.18, 0.885), 0.045, 1.0], ["herbes_dunes", Vector2(0.44, 0.885), 0.045, 1.0],
			["herbes_dunes", Vector2(0.84, 0.89), 0.045, 1.0], ["coquillages", Vector2(0.32, 0.92), 0.04, 0.7],
			["coquillages", Vector2(0.78, 0.925), 0.04, 0.7], ["bois_flotte", Vector2(0.2, 0.95), 0.035, 0.6],
			["bois_flotte", Vector2(0.56, 0.955), 0.035, 0.6], ["galets", Vector2(0.66, 0.96), 0.04, 0.7],
			["galets", Vector2(0.92, 0.96), 0.04, 0.7], ["algues", Vector2(0.05, 0.975), 0.025, 0.45],
			["algues", Vector2(0.11, 0.98), 0.025, 0.45], ["algues", Vector2(0.37, 0.975), 0.025, 0.45],
			["algues", Vector2(0.43, 0.98), 0.025, 0.45]]:
		_spray(session, p[0], p[1], p[2], p[3])
	# Décors (ADR-0015): the whole catalogue, laid with the decor brush and a fixed seed.
	session.set_active_layer(session.add_layer("Décors"))
	session.decor_seed(20261205)
	# a broadleaf wood in the north-west of the meadow, its edge with stumps, logs, mushrooms and ferns
	_decor_area(session, {"chene": 5, "bouleau": 3, "buisson": 2, "buisson_baies": 1}, Vector2(0.19, 0.4),
		Vector2(0.17, 0.085), 260.0, 0.85, 42.0)
	_decor(session, {"souche": 3, "tronc": 2, "champignons": 3, "fougeres": 4}, [Vector2(0.04, 0.51),
		Vector2(0.18, 0.505), Vector2(0.32, 0.5), Vector2(0.42, 0.45), Vector2(0.43, 0.38)], 140.0, 0.6, 34.0)
	# a wood of firs and snowy spruces on the snow, clear of the snow path
	_decor_area(session, {"epicea_neige": 4, "sapin": 3, "pin": 1}, Vector2(0.2, 0.12), Vector2(0.17, 0.085),
		260.0, 0.8, 40.0)
	# rocks, scree and moss-covered boulders on the ridge, a standing stone on its top
	_decor(session, {"rocher": 3, "eboulis": 2, "rocher_moussu": 1, "pin": 1}, [Vector2(0.8, 0.05),
		Vector2(0.93, 0.1), Vector2(0.84, 0.2), Vector2(0.95, 0.3), Vector2(0.86, 0.4)], 240.0, 0.5, 46.0)
	_place(session, "menhir", Vector2(0.88, 0.26), 0)
	_place(session, "menhir", Vector2(0.9, 0.27), 2)
	# reeds, dead trees and a willow in the marsh
	_decor(session, {"roseaux": 5, "arbre_mort": 1}, _loop(Vector2(0.16, 0.74), Vector2(0.09, 0.055), 0.2),
		120.0, 0.9, 26.0)
	_place(session, "saule", Vector2(0.27, 0.69), 0)
	_place(session, "arbre_mort", Vector2(0.06, 0.66), 1)
	# brambles and tall grass in the meadow, east of the road and towards the beach
	_decor(session, {"ronces": 2, "hautes_herbes": 3, "buisson": 1}, [Vector2(0.63, 0.6), Vector2(0.72, 0.66),
		Vector2(0.8, 0.72)], 160.0, 0.6, 34.0)
	_decor(session, {"hautes_herbes": 3, "ronces": 1}, [Vector2(0.3, 0.8), Vector2(0.42, 0.81)], 120.0, 0.5, 30.0)
	session.decor_seed(randi())
	session.set_active_layer(terrain)
	session.history.clear()


## World position of a point given as fractions of the starting area (0..1 on each axis, y down).
static func _w(f: Vector2) -> Vector2:
	var start := float(WorldData.MAX_CHUNKS - WorldData.START_UNLOCKED) / 2.0
	return (Vector2(start, start) + f * WorldData.START_UNLOCKED) * WorldData.CHUNK_SIZE


## A smooth path through the given points (Catmull-Rom), in world positions.
static func _path(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n - 1:
		var p0: Vector2 = points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(i + 2, n - 1)]
		for k in 8:
			var t := k / 8.0
			out.append(_w(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t)))
	out.append(_w(points[n - 1]))
	return out


## A closed wobbly loop around a centre (fractions), as control points for _path.
static func _loop(center: Vector2, radii: Vector2, wobble: float) -> Array:
	var out := []
	for k in 13:
		var a := TAU * (k % 12) / 12.0
		var r := 1.0 + wobble * sin(a * 3.0 + 1.0) * cos(a * 2.0)
		out.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y) * r)
	return out


## A ground region: a stroke closes it (against the map edge if needed), then a fill from inside covers it.
static func _region(session: WorldSession, ground: String, outline: Array, inside: Vector2, width := OUTLINE) -> void:
	_stroke(session, BrushSettings.of(GroundBrush.Mode.PAINT, ground, width, 0.4, 1.0), _path(outline))
	_fill(session, ground, inside, REGION_THRESHOLD)


## A small irregular patch of ground: a few overlapping discs (spiral strokes) of uneven sizes around the centre.
static func _blob(session: WorldSession, ground: String, center: Vector2, radius: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(center)
	_disc(session, ground, center, radius * 0.7)
	for k in 4:
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / 4.0
		var off := Vector2(cos(a), sin(a) * 0.8) * radius * rng.randf_range(0.35, 0.6)
		_disc(session, ground, center + off, radius * rng.randf_range(0.35, 0.55))


static func _disc(session: WorldSession, ground: String, center: Vector2, radius: float) -> void:
	var d := minf(radius * WorldData.START_UNLOCKED * WorldData.CHUNK_SIZE * 1.2, GroundBrush.MAX_DIAMETER)
	_stroke(session, BrushSettings.of(GroundBrush.Mode.PAINT, ground, d, 0.3, 0.9), _spiral(center, radius, d))


## A patch of one detail kind, without ground, natural distribution.
static func _spray(session: WorldSession, id: String, center: Vector2, radius: float, density: float) -> void:
	var d := minf(radius * WorldData.START_UNLOCKED * WorldData.CHUNK_SIZE * 1.2, GroundBrush.MAX_DIAMETER)
	_stroke(session, _details([id], d, density), _spiral(center, radius, d))


## A spiral from the centre that covers a disc of the given radius (fractions) with a brush of diameter d (units).
static func _spiral(center: Vector2, radius: float, d: float) -> PackedVector2Array:
	var out := PackedVector2Array([_w(center), _w(center) + Vector2(1, 0)])
	var r_max := radius * WorldData.START_UNLOCKED * WorldData.CHUNK_SIZE - d * 0.5
	if r_max <= 0.0:
		return out
	var pitch := d * 0.45 # distance between turns
	var a := 0.0
	var a_end := INF # one last full turn on the edge
	while a < a_end:
		var r := minf(pitch * a / TAU, r_max)
		a += d * 0.3 / maxf(r, d * 0.3) # about d × 0.3 between points
		r = minf(pitch * a / TAU, r_max)
		if r >= r_max and a_end == INF:
			a_end = a + TAU
		out.append(_w(center) + Vector2(cos(a), sin(a)) * r)
	return out


static func _details(ids: Array, diameter: float, density: float) -> BrushSettings:
	var b := BrushSettings.of(GroundBrush.Mode.PAINT, "", diameter, 0.3, density)
	b.detail_ids = PackedStringArray(ids)
	return b


static func _fill(session: WorldSession, ground: String, at: Vector2, threshold := FILL_THRESHOLD) -> void:
	session.start_fill(_w(at), BrushSettings.of(GroundBrush.Mode.PAINT, ground), threshold)
	while session.is_busy() and not session.process_fill(1_000_000):
		pass


static func _stroke(session: WorldSession, settings: BrushSettings, points: PackedVector2Array) -> void:
	session.begin_stroke(settings)
	for p in points:
		session.stroke_to(p)
	session.end_stroke()


## A decor brush stroke along a path (fractions) with the given types and proportions.
static func _decor(session: WorldSession, types: Dictionary, points: Array, diameter: float, density: float,
		spacing: float) -> void:
	var s := DecorSettings.new()
	for id in types:
		s.choices.append({"type": id, "proportion": float(types[id]), "couleur": Color.WHITE, "naturelle": true})
	s.diametre = diameter
	s.densite = density
	s.espacement = spacing
	session.begin_decor_stroke(s)
	for p in _path(points):
		session.decor_stroke_to(p)
	session.end_decor_stroke()


## One decor element at a point (fractions), in its natural colour.
static func _place(session: WorldSession, type_id: String, at: Vector2, forme: int) -> void:
	var it := DecorItem.new()
	it.type_id = type_id
	it.forme = forme
	it.angle = at.x * 37.0
	session.place_decor(it, _w(at))


## Decor over a wobbly oval (centre and radii in fractions): back-and-forth strokes, rows 0.7 × the brush apart.
static func _decor_area(session: WorldSession, types: Dictionary, center: Vector2, radii: Vector2, diameter: float,
		density: float, spacing: float) -> void:
	var row := diameter * 0.7 / (WorldData.START_UNLOCKED * WorldData.CHUNK_SIZE)
	var points: Array = []
	var y := -radii.y
	var k := 0
	while y <= radii.y:
		var half := radii.x * sqrt(maxf(1.0 - (y / radii.y) * (y / radii.y), 0.0)) * (0.85 + 0.15 * sin(k * 2.3))
		var a := center + Vector2(-half, y)
		var b := center + Vector2(half, y)
		points.append(a if k % 2 == 0 else b)
		points.append(b if k % 2 == 0 else a)
		y += row
		k += 1
	_decor(session, types, points, diameter, density, spacing)
