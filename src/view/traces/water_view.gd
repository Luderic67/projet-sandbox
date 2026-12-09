class_name WaterView
extends Node2D
## The water on the map (ADR-0020 §4.4): one Sprite2D per wet chunk, textured by its WaterRaster coverage and drawn
## by the water shader. A change of the traces or lakes re-rasterises only the chunks of the changed area, once per
## frame; a change of the visible layers redraws every chunk.

const SHADER := preload("res://src/view/shaders/water.gdshader")

## Rasterisations done (tests, debugging).
var raster_count := 0
## Chunks rasterised by the last flush.
var last_rastered: Array[Vector2i] = []

var _world: WorldData
var _space: TraceSpace
var _sprites := {} # Vector2i -> Sprite2D
var _dirty := {} # Vector2i -> true
var _material := ShaderMaterial.new()
var _visible_sig := ""


func bind(world: WorldData, space: TraceSpace) -> void:
	if _space != null and _space.changed.is_connected(_on_changed):
		_space.changed.disconnect(_on_changed)
	if _world != null and _world.layers_changed.is_connected(_on_layers_changed):
		_world.layers_changed.disconnect(_on_layers_changed)
	_world = world
	_space = space
	_material.shader = SHADER
	_apply_colors()
	_space.changed.connect(_on_changed)
	_world.layers_changed.connect(_on_layers_changed)
	_visible_sig = _visible_signature()
	rebuild()


## Re-rasterises every chunk that may hold water.
func rebuild() -> void:
	for c in _sprites.keys():
		_dirty[c] = true
	for c in _wet_candidates():
		_dirty[c] = true
	flush()


func sprite_of(c: Vector2i) -> Sprite2D:
	return _sprites.get(c)


func _process(_delta: float) -> void:
	if not _dirty.is_empty():
		flush()


## Re-rasterises the chunks marked dirty.
func flush() -> void:
	last_rastered.clear()
	if _world == null:
		_dirty.clear()
		return
	var todo := _dirty.keys()
	_dirty.clear()
	for c in todo:
		_raster(c)


func _raster(c: Vector2i) -> void:
	var img := WaterRaster.coverage(_world, _space, c)
	raster_count += 1
	last_rastered.append(c)
	var data := img.get_data()
	var sprite: Sprite2D = _sprites.get(c)
	if data.count(0) == data.size():
		if sprite != null:
			sprite.queue_free()
			_sprites.erase(c)
		return
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.material = _material
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.scale = Vector2.ONE * WorldData.TEXEL_SIZE
		# Only the chunk itself is drawn: the border is there for the shader's rings, and neighbouring sprites must
		# not overlap.
		sprite.region_enabled = true
		sprite.region_rect = Rect2(WaterRaster.BORDER, WaterRaster.BORDER, WaterRaster.N, WaterRaster.N)
		sprite.position = Vector2(c) * WorldData.CHUNK_SIZE
		add_child(sprite)
		_sprites[c] = sprite
	sprite.texture = ImageTexture.create_from_image(img)


## Chunks that may hold water: lakes of any layer, and the chunks under the water traces.
func _wet_candidates() -> Array[Vector2i]:
	var out := {}
	for l in _world.layers:
		for c in l.water_coords():
			out[c] = true
		for t in l.traces.all():
			var s := _space.samples_of(l.id, t.id)
			var def := _space.registry().get_def(t.type_id)
			if s != null and def != null and def.is_water():
				for c in _chunks_of(TraceGeometry.samples_bounds(s)):
					out[c] = true
	var arr: Array[Vector2i] = []
	for c in out:
		if _world.is_unlocked(c):
			arr.append(c)
	return arr


func _on_changed(r: Rect2) -> void:
	# the border of a chunk's coverage reaches into its neighbours
	for c in _chunks_of(r.grow(WaterRaster.BORDER * WorldData.TEXEL_SIZE)):
		_dirty[c] = true


func _on_layers_changed() -> void:
	var sig := _visible_signature()
	if sig != _visible_sig:
		_visible_sig = sig
		rebuild()


func _visible_signature() -> String:
	var parts := PackedStringArray()
	for l in _world.layers:
		parts.append("%d%s" % [l.id, "v" if l.visible else "h"])
	return ",".join(parts)


func _apply_colors() -> void:
	var reg := _space.registry()
	if reg == null:
		return
	for id in reg.ids():
		var def := reg.get_def(id)
		if def.is_water():
			for k in ["bord", "milieu", "fond", "berge", "berge_mouillee"]:
				if def.couleurs.has(k):
					_material.set_shader_parameter(k, def.couleurs[k])
			return


static func _chunks_of(r: Rect2) -> Array[Vector2i]:
	var lo := WorldData.chunk_coord_at(r.position)
	var hi := WorldData.chunk_coord_at(r.end)
	var out: Array[Vector2i] = []
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			out.append(Vector2i(x, y))
	return out
