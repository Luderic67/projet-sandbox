class_name DecorAtlas
extends Node
## The three decor atlases (ADR-0015 §4), same layout: cells of CELL px, COLUMNS per row, one cell per shape of each
## type in catalogue order. dessous = outlines, masse = grey mass to tint, dessus = accents. Baked once by
## SubViewports at SUPERSAMPLE × the size (smoother edges), read back, reduced, with mipmaps. The colours are
## premultiplied by alpha (what a transparent viewport stores). Headless: empty textures, built is emitted anyway.

signal built

const CELL := 192
const COLUMNS := 8
const SUPERSAMPLE := 2

var is_built := false

var _index := {} # "type_id/forme" -> cell index
var _rows := 1
var _textures: Array[Texture2D] = []
var _painter := DecorPainter.new()


## Lays out the cells for registry, then bakes (asynchronously, over a frame) and emits built.
func build(registry: DecorTypeRegistry) -> void:
	is_built = false
	_index.clear()
	var defs: Array[DecorTypeDef] = []
	var count := 0
	for d in registry.defs():
		defs.append(d)
		for f in d.formes:
			_index["%s/%d" % [d.id, f]] = count
			count += 1
	_rows = maxi(1, ceili(float(count) / COLUMNS))
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_textures.clear()
		for i in 3:
			var img := Image.create_empty(COLUMNS * CELL, _rows * CELL, true, Image.FORMAT_RGBA8)
			_textures.append(ImageTexture.create_from_image(img))
		is_built = true
		built.emit.call_deferred()
		return
	_bake(defs)


## The cell of shape forme of type type_id, in atlas pixels. Empty for an unknown type.
func region(type_id: String, forme: int) -> Rect2:
	var i: int = _index.get("%s/%d" % [type_id, forme], -1)
	if i < 0:
		return Rect2()
	return Rect2((i % COLUMNS) * CELL, (i / COLUMNS) * CELL, CELL, CELL)


## The size of each atlas in pixels, known from the layout as soon as build() returns (before the textures are baked).
func size() -> Vector2:
	return Vector2(COLUMNS * CELL, _rows * CELL)


## [dessous, masse, dessus]; empty before the first build.
func textures() -> Array[Texture2D]:
	return _textures


func _bake(defs: Array[DecorTypeDef]) -> void:
	var size := Vector2i(COLUMNS * CELL, _rows * CELL) * SUPERSAMPLE
	var viewports: Array[SubViewport] = []
	for pass_index in 3:
		var vp := SubViewport.new()
		vp.size = size
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var canvas := _PassCanvas.new()
		canvas.painter = _painter
		canvas.defs = defs
		canvas.pass_index = pass_index
		canvas.index = _index
		vp.add_child(canvas)
		add_child(vp)
		viewports.append(vp)
	await RenderingServer.frame_post_draw
	_textures.clear()
	for vp in viewports:
		var img := vp.get_texture().get_image()
		img.resize(COLUMNS * CELL, _rows * CELL, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		_textures.append(ImageTexture.create_from_image(img))
		vp.queue_free()
	is_built = true
	built.emit()


## Draws every cell of one pass.
class _PassCanvas:
	extends Node2D

	var painter: DecorPainter
	var defs: Array[DecorTypeDef]
	var pass_index := 0
	var index := {}

	func _draw() -> void:
		var scale := float(CELL * SUPERSAMPLE) / DecorPainter.SKETCH
		for d in defs:
			for f in d.formes:
				var i: int = index["%s/%d" % [d.id, f]]
				var origin := Vector2((i % COLUMNS) * CELL, (i / COLUMNS) * CELL) * SUPERSAMPLE
				var base := Transform2D(0.0, Vector2(scale, scale), 0.0, origin)
				painter.paint(self, d.dessin, f, pass_index, d.couleur, base)
		draw_set_transform_matrix(Transform2D.IDENTITY)
