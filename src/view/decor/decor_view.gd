class_name DecorView
extends Node2D
## The decor above all the grounds (ADR-0015 §4). One node per layer, in stack order, whose visibility and opacity
## follow the layer; it holds the shadows (blurred ellipses, always down-right, under every element of the layer)
## and the elements (a Sprite2D each, sorted by the y of their foot). Then the ghost of the place tool and the
## selection outlines on top.

const SHADER := preload("res://src/view/shaders/decor.gdshader")
const SHADOW_COLOR := Color(10 / 255.0, 14 / 255.0, 8 / 255.0, 0.38)
const SHADOW_TEXTURE_SIZE := 64
## Shadow centre offset, as a share of the shadow's x radius (the sketches: 10 for a radius of 40).
const SHADOW_OFFSET := 0.25
const GHOST_ALPHA := 0.55
const SELECTION_COLOR := Color("#e8d9a8")

var _world: WorldData
var _registry: DecorTypeRegistry
var _atlas: DecorAtlas
var _material := ShaderMaterial.new()
var _shadow_texture: Texture2D
var _layers := {} # layer id -> _LayerNodes
var _ghost: Sprite2D
var _overlay: _Overlay


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material.shader = SHADER
	_shadow_texture = _make_shadow_texture()
	_ghost = Sprite2D.new()
	_ghost.material = _material
	_ghost.region_enabled = true
	_ghost.visible = false
	_ghost.z_index = 1
	add_child(_ghost)
	_overlay = _Overlay.new()
	_overlay.view = self
	_overlay.z_index = 2
	add_child(_overlay)


func bind(world: WorldData, registry: DecorTypeRegistry, atlas: DecorAtlas) -> void:
	if _world != null:
		_world.layers_changed.disconnect(_on_layers_changed)
		_world.layer_decor_changed.disconnect(_on_decor_changed)
	for ln in _layers.values():
		ln.node.queue_free()
		remove_child(ln.node)
	_layers.clear()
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


func item_node(layer_id: int, id: int) -> Sprite2D:
	var ln: _LayerNodes = _layers.get(layer_id)
	return ln.sprites.get(id) if ln != null else null


func shadow_node(layer_id: int, id: int) -> Sprite2D:
	var ln: _LayerNodes = _layers.get(layer_id)
	return ln.shades.get(id) if ln != null else null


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
	var sprites := {} # id -> Sprite2D
	var shades := {} # id -> Sprite2D

	func _init(layer_id: int) -> void:
		node.name = "Calque%d" % layer_id
		items.y_sort_enabled = true
		node.add_child(shadows)
		node.add_child(items)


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


func _update_item(l: LayerData, ln: _LayerNodes, id: int) -> void:
	var it := l.decor.get_item(id)
	var def := _registry.get_def(it.type_id) if it != null else null
	if def == null:
		for d in [ln.sprites, ln.shades]:
			var n: Node = d.get(id)
			if n != null:
				d.erase(id)
				n.queue_free()
		return
	var sprite: Sprite2D = ln.sprites.get(id)
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.material = _material
		sprite.region_enabled = true
		ln.items.add_child(sprite)
		ln.sprites[id] = sprite
		var shade := Sprite2D.new()
		shade.texture = _shadow_texture
		ln.shadows.add_child(shade)
		ln.shades[id] = shade
	_setup_sprite(sprite, it, def)
	var sh: Sprite2D = ln.shades[id]
	var r := def.ombre * it.taille
	sh.position = it.pos + Vector2.ONE * r.x * SHADOW_OFFSET
	sh.scale = r * 2.0 / SHADOW_TEXTURE_SIZE
	sh.modulate.a = it.opacite


func _setup_sprite(sprite: Sprite2D, it: DecorItem, def: DecorTypeDef) -> void:
	var tex := _atlas.textures()
	sprite.texture = tex[1] if tex.size() == 3 else null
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
	_material.set_shader_parameter("dessous_tex", tex[0])
	_material.set_shader_parameter("dessus_tex", tex[2])
	for ln in _layers.values():
		for s in ln.sprites.values():
			s.texture = tex[1]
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
