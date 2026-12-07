class_name DecorView
extends Node2D
## The decor above all the grounds (ADR-0015 §4). One node per layer, in stack order, whose visibility and opacity
## follow the layer; it holds the shadows (blurred ellipses, always down-right, under every element of the layer)
## and the elements. Both are cut in rows of chunks (ADR-0015, update of task 12): per row, one MultiMeshInstance2D
## of shadows and one of elements, the elements in the order of the y of their foot. The rows are drawn from top to
## bottom, which gives the order of a y-sort: every foot of a row is below every foot of the rows above. Changes mark
## their rows, rebuilt once per frame. Then the ghost of the place tool and the selection outlines on top.

const SHADER := preload("res://src/view/shaders/decor.gdshader")
const SHADOW_COLOR := Color(10 / 255.0, 14 / 255.0, 8 / 255.0, 0.38)
const SHADOW_TEXTURE_SIZE := 64
## Shadow centre offset, as a share of the shadow's x radius (the sketches: 10 for a radius of 40).
const SHADOW_OFFSET := 0.25
const GHOST_ALPHA := 0.55
const SELECTION_COLOR := Color("#e8d9a8")
## Height of a row of elements: a row of chunks.
const ROW := float(WorldData.CHUNK_SIZE)
## Floats per instance in the buffers: Transform2D (8), colour (4) and, for the elements, the atlas cell (4).
const ITEM_FLOATS := 16
const SHADOW_FLOATS := 12
## Sort key: the foot's y within its row, in 1/64 of a unit, above the id.
const KEY_STEPS := 64.0

var _world: WorldData
var _registry: DecorTypeRegistry
var _atlas: DecorAtlas
var _item_material := ShaderMaterial.new()
var _sprite_material := ShaderMaterial.new()
var _item_mesh := _quad(DecorAtlas.CELL)
var _shadow_mesh := _quad(SHADOW_TEXTURE_SIZE)
var _shadow_texture: Texture2D
var _layers := {} # layer id -> _LayerNodes
var _dirty: Array = [] # [_LayerNodes, _Row] to rebuild
var _ghost: Sprite2D
var _overlay: _Overlay


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_item_material.shader = SHADER
	_item_material.set_shader_parameter("instanced", true)
	_sprite_material.shader = SHADER
	_shadow_texture = _make_shadow_texture()
	_ghost = Sprite2D.new()
	_ghost.material = _sprite_material
	_ghost.region_enabled = true
	_ghost.visible = false
	_ghost.z_index = 1
	add_child(_ghost)
	_overlay = _Overlay.new()
	_overlay.view = self
	_overlay.z_index = 2
	add_child(_overlay)


func _process(_delta: float) -> void:
	if not _dirty.is_empty():
		_flush()


func bind(world: WorldData, registry: DecorTypeRegistry, atlas: DecorAtlas) -> void:
	if _world != null:
		_world.layers_changed.disconnect(_on_layers_changed)
		_world.layer_decor_changed.disconnect(_on_decor_changed)
	for ln in _layers.values():
		ln.node.queue_free()
		remove_child(ln.node)
	_layers.clear()
	_dirty.clear()
	_world = world
	_registry = registry
	if _atlas != atlas:
		if _atlas != null and _atlas.built.is_connected(_on_atlas_built):
			_atlas.built.disconnect(_on_atlas_built)
		_atlas = atlas
		_atlas.built.connect(_on_atlas_built)
	_on_atlas_built()
	_overlay.layer_id = -1
	_overlay.ids = PackedInt32Array()
	_world.layers_changed.connect(_on_layers_changed)
	_world.layer_decor_changed.connect(_on_decor_changed)
	_on_layers_changed()


## The element shown under the cursor by the place tool (null hides it).
func set_ghost(item: DecorItem) -> void:
	if item == null or _registry == null or not _registry.has(item.type_id):
		_ghost.visible = false
		return
	_setup_sprite(_ghost, item, _registry.get_def(item.type_id))
	_ghost.self_modulate.a *= GHOST_ALPHA
	_ghost.visible = true


func set_selection(layer_id: int, ids: PackedInt32Array) -> void:
	_overlay.layer_id = layer_id
	_overlay.ids = ids
	_overlay.queue_redraw()


## The selection rectangle being dragged, in world units.
func set_selection_rect(r: Rect2, visible_flag: bool) -> void:
	_overlay.rect = r.abs()
	_overlay.rect_visible = visible_flag
	_overlay.queue_redraw()


## The instance drawn for an element: {"transform": Transform2D, "color": Color, "uv": Rect2 (the atlas cell in UV),
## "region": Rect2 (the same in atlas pixels)};
## empty when the element is not drawn.
func item_instance(layer_id: int, id: int) -> Dictionary:
	var at := _instance_at(layer_id, id)
	if at.is_empty():
		return {}
	var row: _Row = at[0]
	var b := row.item_buffer.slice(at[1] * ITEM_FLOATS, (at[1] + 1) * ITEM_FLOATS)
	var size := _atlas_size()
	var uv := Rect2(b[12], b[13], b[14], b[15])
	return {"transform": _transform_of(b), "color": Color(b[8], b[9], b[10], b[11]), "uv": uv,
		"region": Rect2(uv.position * size, uv.size * size)}


## The material and texture of the elements, for views that draw some of them again (OcclusionPlanner).
func item_material() -> ShaderMaterial:
	return _item_material


func mass_texture() -> Texture2D:
	return _mass_texture()


## The shadow drawn for an element: {"transform": Transform2D, "color": Color}; empty when not drawn.
func shadow_instance(layer_id: int, id: int) -> Dictionary:
	var at := _instance_at(layer_id, id)
	if at.is_empty():
		return {}
	var row: _Row = at[0]
	var b := row.shadow_buffer.slice(at[1] * SHADOW_FLOATS, (at[1] + 1) * SHADOW_FLOATS)
	return {"transform": _transform_of(b), "color": Color(b[8], b[9], b[10], b[11])}


## The ids of a layer's elements in the order they are drawn.
func draw_order(layer_id: int) -> PackedInt32Array:
	_flush()
	var out := PackedInt32Array()
	var ln: _LayerNodes = _layers.get(layer_id)
	if ln == null:
		return out
	var rows := ln.rows.keys()
	rows.sort()
	for r in rows:
		out.append_array((ln.rows[r] as _Row).order)
	return out


## The number of rows of a layer holding elements.
func row_count(layer_id: int) -> int:
	var ln: _LayerNodes = _layers.get(layer_id)
	return ln.rows.size() if ln != null else 0


func layer_node(layer_id: int) -> Node2D:
	var ln: _LayerNodes = _layers.get(layer_id)
	return ln.node if ln != null else null


func ghost_node() -> Sprite2D:
	return _ghost


## The outlines drawn for the selection: (x, y, radius) per selected element still there.
func selection_circles() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var l := _world.layer_by_id(_overlay.layer_id) if _world != null else null
	if l == null:
		return out
	for id in _overlay.ids:
		var it := l.decor.get_item(id)
		var def := _registry.get_def(it.type_id) if it != null else null
		if def != null:
			out.append(Vector3(it.pos.x, it.pos.y, def.rayon * it.taille))
	return out


# --- Internals -------------------------------------------------------------------------------------------

class _LayerNodes:
	var node := Node2D.new()
	var shadows := Node2D.new()
	var items := Node2D.new()
	var rows := {} # row index -> _Row
	var row_of := {} # id -> row index
	var keys := {} # id -> sort key
	var item_data := {} # id -> PackedFloat32Array (ITEM_FLOATS)
	var shadow_data := {} # id -> PackedFloat32Array (SHADOW_FLOATS)

	func _init(layer_id: int) -> void:
		node.name = "Calque%d" % layer_id
		node.add_child(shadows)
		node.add_child(items)


class _Row:
	var index := 0
	var ids := {} # id -> true
	var order := PackedInt32Array()
	var item_buffer := PackedFloat32Array()
	var shadow_buffer := PackedFloat32Array()
	var items := MultiMeshInstance2D.new()
	var shadows := MultiMeshInstance2D.new()
	var dirty := false
	var gone := false


class _Overlay:
	extends Node2D

	var view: DecorView
	var layer_id := -1
	var ids := PackedInt32Array()
	var rect := Rect2()
	var rect_visible := false

	func _draw() -> void:
		var zoom := get_viewport().get_canvas_transform().get_scale().x if get_viewport() != null else 1.0
		var w := 1.5 / maxf(zoom, 0.01)
		for c in view.selection_circles():
			draw_arc(Vector2(c.x, c.y), c.z, 0, TAU, 40, Color(0, 0, 0, 0.5), w * 2.2)
			draw_arc(Vector2(c.x, c.y), c.z, 0, TAU, 40, SELECTION_COLOR, w)
		if rect_visible:
			draw_rect(rect, Color(SELECTION_COLOR, 0.12))
			draw_rect(rect, SELECTION_COLOR, false, w)


func _on_layers_changed() -> void:
	var present := {}
	for i in _world.layers.size():
		var l := _world.layers[i]
		present[l.id] = true
		var ln: _LayerNodes = _layers.get(l.id)
		if ln == null:
			ln = _LayerNodes.new(l.id)
			_layers[l.id] = ln
			add_child(ln.node)
			for it in l.decor.all():
				_update_item(l, ln, it.id)
		move_child(ln.node, i)
		ln.node.visible = _world.layer_visible(l)
		ln.node.modulate.a = l.opacity
	for id in _layers.keys():
		if not present.has(id):
			var gone: _LayerNodes = _layers[id]
			_layers.erase(id)
			for row in gone.rows.values():
				row.gone = true
			gone.node.queue_free()
			remove_child(gone.node)
	_overlay.queue_redraw()


func _on_decor_changed(layer_id: int, id: int) -> void:
	var l := _world.layer_by_id(layer_id)
	var ln: _LayerNodes = _layers.get(layer_id)
	if l == null or ln == null:
		return
	_update_item(l, ln, id)
	if layer_id == _overlay.layer_id and _overlay.ids.has(id):
		_overlay.queue_redraw()


## Takes the element out of its row, then puts it back in the row of its foot with its instance data.
func _update_item(l: LayerData, ln: _LayerNodes, id: int) -> void:
	var it := l.decor.get_item(id)
	var def := _registry.get_def(it.type_id) if it != null else null
	if ln.row_of.has(id):
		var old: _Row = ln.rows[ln.row_of[id]]
		old.ids.erase(id)
		ln.row_of.erase(id)
		if old.ids.is_empty():
			_remove_row(ln, old)
		else:
			_mark(ln, old)
	if def == null:
		ln.keys.erase(id)
		ln.item_data.erase(id)
		ln.shadow_data.erase(id)
		return
	var r := floori(it.pos.y / ROW)
	var row: _Row = ln.rows.get(r)
	if row == null:
		row = _add_row(ln, r)
	row.ids[id] = true
	ln.row_of[id] = r
	var local := clampi(int((it.pos.y - r * ROW) * KEY_STEPS), 0, int(ROW * KEY_STEPS) - 1)
	ln.keys[id] = (local << 32) | id
	ln.item_data[id] = _item_floats(it, def)
	ln.shadow_data[id] = _shadow_floats(it, def)
	_mark(ln, row)


func _add_row(ln: _LayerNodes, r: int) -> _Row:
	var row := _Row.new()
	row.index = r
	var at := 0
	for other in ln.rows:
		if other < r:
			at += 1
	ln.rows[r] = row
	row.items.name = "Rangee%d" % r
	row.items.multimesh = _multimesh(_item_mesh, true)
	row.items.material = _item_material
	row.items.texture = _mass_texture()
	ln.items.add_child(row.items)
	ln.items.move_child(row.items, at)
	row.shadows.name = "Rangee%d" % r
	row.shadows.multimesh = _multimesh(_shadow_mesh, false)
	row.shadows.texture = _shadow_texture
	ln.shadows.add_child(row.shadows)
	ln.shadows.move_child(row.shadows, at)
	return row


func _remove_row(ln: _LayerNodes, row: _Row) -> void:
	row.gone = true
	ln.rows.erase(row.index)
	for n in [row.items, row.shadows]:
		n.get_parent().remove_child(n)
		n.queue_free()


func _mark(ln: _LayerNodes, row: _Row) -> void:
	if not row.dirty:
		row.dirty = true
		_dirty.append([ln, row])


## Rebuilds the marked rows: their elements sorted by the y of their foot, in one buffer per MultiMesh.
func _flush() -> void:
	var pending := _dirty
	_dirty = []
	for pair in pending:
		var ln: _LayerNodes = pair[0]
		var row: _Row = pair[1]
		row.dirty = false
		if row.gone:
			continue
		var keys := PackedInt64Array()
		keys.resize(row.ids.size())
		var i := 0
		for id in row.ids:
			keys[i] = ln.keys[id]
			i += 1
		keys.sort()
		row.order.resize(keys.size())
		row.item_buffer = PackedFloat32Array()
		row.shadow_buffer = PackedFloat32Array()
		for k in keys.size():
			var id := keys[k] & 0xFFFFFFFF
			row.order[k] = id
			row.item_buffer.append_array(ln.item_data[id])
			row.shadow_buffer.append_array(ln.shadow_data[id])
		row.items.multimesh.instance_count = keys.size()
		row.items.multimesh.buffer = row.item_buffer
		row.shadows.multimesh.instance_count = keys.size()
		row.shadows.multimesh.buffer = row.shadow_buffer
		# Godot keeps a canvas item's culling rect until it is redrawn, not when its buffer changes.
		row.items.queue_redraw()
		row.shadows.queue_redraw()


## [row, index in the row] of a drawn element, empty when not drawn.
func _instance_at(layer_id: int, id: int) -> Array:
	_flush()
	var ln: _LayerNodes = _layers.get(layer_id)
	if ln == null or not ln.row_of.has(id):
		return []
	var row: _Row = ln.rows[ln.row_of[id]]
	return [row, row.order.find(id)]


func _item_floats(it: DecorItem, def: DecorTypeDef) -> PackedFloat32Array:
	var s := it.taille * def.etendue / DecorAtlas.CELL
	var t := Transform2D(it.angle, Vector2(s, s), 0.0, it.pos)
	var c := it.final_color(def.couleur)
	var region := _atlas.region(it.type_id, it.forme)
	var size := _atlas_size()
	return PackedFloat32Array([t.x.x, t.y.x, 0.0, t.origin.x, t.x.y, t.y.y, 0.0, t.origin.y,
		c.r, c.g, c.b, it.opacite,
		region.position.x / size.x, region.position.y / size.y, region.size.x / size.x, region.size.y / size.y])


func _shadow_floats(it: DecorItem, def: DecorTypeDef) -> PackedFloat32Array:
	var r := def.ombre * it.taille
	var s := r * 2.0 / SHADOW_TEXTURE_SIZE
	var o := it.pos + Vector2.ONE * r.x * SHADOW_OFFSET
	return PackedFloat32Array([s.x, 0.0, 0.0, o.x, 0.0, s.y, 0.0, o.y, 1.0, 1.0, 1.0, it.opacite])


static func _transform_of(b: PackedFloat32Array) -> Transform2D:
	return Transform2D(Vector2(b[0], b[4]), Vector2(b[1], b[5]), Vector2(b[3], b[7]))


func _multimesh(mesh: Mesh, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	return mm


## A square of side size centred on the origin, UV 0..1.
static func _quad(size: float) -> ArrayMesh:
	var h := size / 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _mass_texture() -> Texture2D:
	var tex := _atlas.textures() if _atlas != null else []
	return tex[1] if tex.size() == 3 else null


func _atlas_size() -> Vector2:
	return _atlas.size() if _atlas != null else Vector2.ONE


func _setup_sprite(sprite: Sprite2D, it: DecorItem, def: DecorTypeDef) -> void:
	sprite.texture = _mass_texture()
	sprite.region_rect = _atlas.region(it.type_id, it.forme)
	sprite.position = it.pos
	sprite.rotation = it.angle
	sprite.scale = Vector2.ONE * it.taille * def.etendue / DecorAtlas.CELL
	var c := it.final_color(def.couleur)
	sprite.self_modulate = Color(c.r, c.g, c.b, it.opacite)


func _on_atlas_built() -> void:
	var tex := _atlas.textures()
	if tex.size() != 3:
		return
	for m in [_item_material, _sprite_material]:
		m.set_shader_parameter("dessous_tex", tex[0])
		m.set_shader_parameter("dessus_tex", tex[2])
	for ln in _layers.values():
		for row in ln.rows.values():
			row.items.texture = tex[1]
	if _ghost.texture != null or _ghost.visible:
		_ghost.texture = tex[1]


static func _make_shadow_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([SHADOW_COLOR, Color(SHADOW_COLOR, 0.3), Color(SHADOW_COLOR, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = SHADOW_TEXTURE_SIZE
	t.height = SHADOW_TEXTURE_SIZE
	return t
