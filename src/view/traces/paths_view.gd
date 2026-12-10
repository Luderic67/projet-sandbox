class_name PathsView
extends Node2D
## The drawn paths (ADR-0020 §4.3): one MeshInstance2D per path and per pass. Every edge (a widened strip, faded
## and noisy) is drawn under every core (earth, gravel, ruts), so crossings blend. Hidden layers are not drawn; a
## changed trace rebuilds its own two meshes only.

const SHADER := preload("res://src/view/shaders/path.gdshader")

var edges := Node2D.new()
var cores := Node2D.new()
## Meshes built (tests, debugging).
var build_count := 0
## One texel per chunk of the world, white where it is unlocked: the path shader draws nothing elsewhere (spec: a
## trace's part on a locked chunk is not drawn).
var open_image := Image.create_empty(WorldData.MAX_CHUNKS, WorldData.MAX_CHUNKS, false, Image.FORMAT_L8)
var open_mask := ImageTexture.create_from_image(open_image)

var _world: WorldData
var _space: TraceSpace
var _shown := {} # Vector2i(layer id, trace id) -> [Trace, MeshInstance2D edge, MeshInstance2D core]
var _materials := {} # "sort|edge" -> ShaderMaterial
var _dirty := false


func _init() -> void:
	edges.name = "Edges"
	cores.name = "Cores"
	add_child(edges)
	add_child(cores)


func bind(world: WorldData, space: TraceSpace) -> void:
	if _space != null and _space.changed.is_connected(_on_changed):
		_space.changed.disconnect(_on_changed)
		_world.layers_changed.disconnect(_on_changed_any)
	_world = world
	_space = space
	_space.changed.connect(_on_changed)
	_world.layers_changed.connect(_on_changed_any)
	for k in _shown.keys():
		_drop(k)
	flush()


func _process(_delta: float) -> void:
	if _dirty:
		flush()


## Brings the meshes in line with the visible path traces.
func flush() -> void:
	_dirty = false
	if _world == null:
		return
	_update_mask()
	var want := {}
	for l in _world.layers:
		if not l.visible:
			continue
		for t in l.traces.all():
			var def := _space.registry().get_def(t.type_id)
			if def != null and not def.is_water():
				want[Vector2i(l.id, t.id)] = t
	for k in _shown.keys():
		if not want.has(k) or _shown[k][0] != want[k]:
			_drop(k)
	for k in want:
		if not _shown.has(k):
			_build(k, want[k])


func _build(k: Vector2i, t: Trace) -> void:
	var s := _space.samples_of(k.x, k.y)
	var def := _space.registry().get_def(t.type_id)
	if s == null or def == null:
		return
	build_count += 1
	var edge := MeshInstance2D.new()
	edge.mesh = TraceMesh.strip(s, maxf(4.0, s.width[0] * 0.3))
	edge.material = _material(def, true)
	edges.add_child(edge)
	var core := MeshInstance2D.new()
	core.mesh = TraceMesh.strip(s, 0.0)
	core.material = _material(def, false)
	cores.add_child(core)
	_shown[k] = [t, edge, core]


func _drop(k: Vector2i) -> void:
	var e: Array = _shown[k]
	_shown.erase(k)
	for n in [e[1], e[2]]:
		n.get_parent().remove_child(n)
		n.queue_free()


func _update_mask() -> void:
	open_image.fill(Color.BLACK)
	for c in _world.unlocked_coords():
		if c.x >= 0 and c.y >= 0 and c.x < WorldData.MAX_CHUNKS and c.y < WorldData.MAX_CHUNKS:
			open_image.set_pixelv(c, Color.WHITE)
	open_mask.update(open_image)


func _material(def: TraceTypeDef, edge: bool) -> ShaderMaterial:
	var key := "%s|%s" % [def.id, edge]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("edge_pass", edge)
	m.set_shader_parameter("ruts", def.ornieres)
	m.set_shader_parameter("open_chunks", open_mask)
	m.set_shader_parameter("world_size", float(WorldData.MAX_CHUNKS * WorldData.CHUNK_SIZE))
	for k in ["bord", "coeur", "usure", "orniere"]:
		if def.couleurs.has(k):
			m.set_shader_parameter(k, def.couleurs[k])
	_materials[key] = m
	return m


func _on_changed(_r: Rect2) -> void:
	_dirty = true


func _on_changed_any() -> void:
	_dirty = true
