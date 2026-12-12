class_name ExampleTemplate
extends RefCounted
## Starting template « Exemple » (ADR-0022 §7): a main island and a few islets on the 4 × 4 starting chunks, with
## everything the game can show. The map is baked by tools/example_map.js into data/example_map/ (relief, drainage,
## moisture, then blended grounds, details, rivers, paths and decor); here it is only put in place. The images are
## imported as Image resources, so that they are there in an exported game. A few strokes are then painted through the
## session, for the details that follow the brush.

const FOLDER := "res://data/example_map/"
const N := WorldData.TEXELS_PER_CHUNK
const BLOCKS := WorldData.START_UNLOCKED
const ORIGIN := Vector2i.ONE * ((WorldData.MAX_CHUNKS - BLOCKS) / 2)


static func apply(session: WorldSession) -> void:
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "map.json"))
	var world := session.world
	var terrain := _layer(world, "Terrain")
	var details := _layer(world, "Détails")
	var traces := _layer(world, "Eau et chemins")
	var decor := _layer(world, "Décors")
	_ground(world, terrain, details, map)
	world.set_stack([terrain, details, traces, decor] as Array[LayerData], [] as Array[LayerFolder])
	for t in map["traces"]:
		var trace := Trace.from_array(world.new_trace_id(), t["type"], t["points"])
		for p in trace.points:
			p.pos += _origin()
		traces.add_trace(trace)
	_decor(world, decor, map)
	world.sim.arrival = _point(map["arrival"])
	_marshes(session, map["marsh"])
	# Where the walkers come and go: these details follow the stroke.
	session.set_active_layer(details.id)
	for s in map["strokes"]:
		_stroke(session, s["details"], s["diameter"], s["density"], s["points"])
	session.set_active_layer(terrain.id)
	session.history.clear()


## World position of the corner of the starting area.
static func _origin() -> Vector2:
	return Vector2(ORIGIN * WorldData.CHUNK_SIZE)


static func _layer(world: WorldData, layer_name: String) -> LayerData:
	return LayerData.new(world, world.new_layer_id(), layer_name)


static func _image(file: String) -> Image:
	return load(FOLDER + file)


## Heights, ground weights and details of the starting chunks.
static func _ground(world: WorldData, terrain: LayerData, details: LayerData, map: Dictionary) -> void:
	var height := _image("height.png")
	var grounds := [_image("ground0.png"), _image("ground1.png")]
	var kinds := [_image("details0.png"), _image("details1.png")]
	for y in BLOCKS:
		for x in BLOCKS:
			var c := ORIGIN + Vector2i(x, y)
			var r := Rect2i(x * N, y * N, N, N)
			world.set_height(c, HeightChunk.from_bytes(c, height.get_region(r).get_data()))
			terrain.set_chunk(ChunkData.from_images(c, PackedStringArray(map["grounds"][y * BLOCKS + x]),
					grounds[0].get_region(r), grounds[1].get_region(r)))
			var ids := PackedStringArray(map["details"][y * BLOCKS + x])
			if not ids.is_empty():
				details.set_details(c, DetailChunk.from_bytes(ids,
						kinds[0].get_region(r).get_data() + kinds[1].get_region(r).get_data()))


static func _decor(world: WorldData, layer: LayerData, map: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261212
	var types: Array = map["decor_types"]
	for e in map["decor"]:
		var it := DecorItem.new()
		it.id = world.new_decor_id()
		it.type_id = types[int(e[0])]
		it.pos = _origin() + Vector2(e[1], e[2])
		it.forme = int(e[3])
		it.taille = e[4]
		it.angle = e[5]
		it.ecart = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * DecorPicker.ECART_MAX * 0.6
		layer.add_decor(it)


## The pools of the marsh are small lakes of their own: each gets the marsh type.
static func _marshes(session: WorldSession, marsh: Array) -> void:
	var centre := _origin() + Vector2(marsh[0], marsh[1])
	var world := session.world
	world.notify_height(Rect2(_origin(), Vector2.ONE * BLOCKS * WorldData.CHUNK_SIZE))
	var bodies := session.water_bodies
	var choices: Array[WaterChoice] = []
	var seen := {}
	var reach := int(float(marsh[2]) / WaterBodies.CELL)
	var mid := Vector2i((centre / WaterBodies.CELL).floor())
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := mid + Vector2i(x, y)
			var id := bodies.body_of_cell(cell)
			if id < 0 or seen.has(id) or bodies.touches_edge(id):
				continue
			seen[id] = true
			choices.append(WaterChoice.make(WaterBodies.cell_center(cell), "marais", ""))
	world.set_water_choices(choices)


static func _point(p: Array) -> Vector2:
	return _origin() + Vector2(p[0], p[1])


static func _stroke(session: WorldSession, ids: Array, diameter: float, density: float, points: Array) -> void:
	var b := BrushSettings.of(GroundBrush.Mode.PAINT, "", diameter, 0.3, density)
	b.detail_ids = PackedStringArray(ids)
	session.begin_stroke(b)
	for i in points.size() - 1:
		var a := _point(points[i])
		var d := _point(points[i + 1])
		var before := _point(points[maxi(i - 1, 0)])
		var after := _point(points[mini(i + 2, points.size() - 1)])
		for k in 8:
			session.stroke_to(a.cubic_interpolate(d, before, after, k / 8.0))
	session.end_stroke()
