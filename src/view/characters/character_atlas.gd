class_name CharacterAtlas
extends Node
## The three atlases of the character parts (ADR-0016 §2), same layout: cells of CELL px covering UNITS units (6 px
## per unit), COLUMNS per row, one cell per drawing: the body (CharacterPainter.BODY), the catalogue's drawings, then
## the back views of the hairstyles. Each cell is centred on its drawing's anchor (CharacterPainter.anchor).
## dessous = outlines, masse = grey mass to tint, dessus = fixed colours. Baked once like DecorAtlas: SubViewports at
## SUPERSAMPLE × the size, read back, reduced, with mipmaps. Headless: empty textures, built is emitted anyway.

signal built

const CELL := 192
const COLUMNS := 8
const UNITS := 32.0
const SUPERSAMPLE := 2

var is_built := false

var _index := {} # dessin -> cell index
var _order := PackedStringArray()
var _rows := 1
var _textures: Array[Texture2D] = []
var _painter := CharacterPainter.new()


## Lays out the cells for the catalogue parts, then bakes (asynchronously, over a frame) and emits built.
func build(parts: RacePartRegistry) -> void:
	is_built = false
	_index.clear()
	_order = PackedStringArray()
	var all: Array = CharacterPainter.BODY.duplicate()
	all.append_array(Array(parts.dessins()))
	all.append_array(CharacterPainter.BACK.values())
	for d in all:
		if not _index.has(d) and _painter.known(d):
			_index[d] = _order.size()
			_order.append(d)
	_rows = maxi(1, ceili(float(_order.size()) / COLUMNS))
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_textures.clear()
		for i in 3:
			var img := Image.create_empty(COLUMNS * CELL, _rows * CELL, true, Image.FORMAT_RGBA8)
			_textures.append(ImageTexture.create_from_image(img))
		is_built = true
		built.emit.call_deferred()
		return
	_bake()


## The cell of drawing dessin, or -1 when it has none.
func cell(dessin: String) -> int:
	return _index.get(dessin, -1)


## Cell c, in atlas pixels.
func region(c: int) -> Rect2:
	return Rect2((c % COLUMNS) * CELL, (c / COLUMNS) * CELL, CELL, CELL)


## The size of each atlas in pixels, known from the layout as soon as build() returns.
func size() -> Vector2:
	return Vector2(COLUMNS * CELL, _rows * CELL)


## [dessous, masse, dessus]; empty before the first build.
func textures() -> Array[Texture2D]:
	return _textures


func _bake() -> void:
	var px := Vector2i(COLUMNS * CELL, _rows * CELL) * SUPERSAMPLE
	var viewports: Array[SubViewport] = []
	for pass_index in 3:
		var vp := SubViewport.new()
		vp.size = px
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var canvas := _PassCanvas.new()
		canvas.painter = _painter
		canvas.order = _order
		canvas.pass_index = pass_index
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

	var painter: CharacterPainter
	var order := PackedStringArray()
	var pass_index := 0

	func _draw() -> void:
		var k := float(CELL * SUPERSAMPLE) / UNITS
		for i in order.size():
			var centre := (Vector2((i % COLUMNS) * CELL, (i / COLUMNS) * CELL) + Vector2(CELL, CELL) / 2.0) * SUPERSAMPLE
			painter.paint(self, order[i], pass_index, Transform2D(0.0, Vector2(k, k), 0.0, centre))
		draw_set_transform_matrix(Transform2D.IDENTITY)
