extends TestCase


const MID := Vector2(8.5, 8.5) * 1024.0

var _registry: DecorTypeRegistry
var _atlas: DecorAtlas
var _view: DecorView


func before_each():
	_registry = DecorTypeRegistry.new()
	_registry.load_from_file(DecorTypeRegistry.DEFAULT_PATH)
	_atlas = DecorAtlas.new()
	_atlas.build(_registry)
	_view = DecorView.new()


func after_each():
	_view.free()
	_atlas.free()


func _world_with_layers(n: int) -> WorldData:
	var w := WorldData.create_new("m", 1)
	var stack: Array[LayerData] = []
	for i in n:
		stack.append(LayerData.new(w, w.new_layer_id(), "L%d" % i))
	w.set_stack(stack, [] as Array[LayerFolder])
	return w


func _item(w: WorldData, type_id: String, pos: Vector2) -> DecorItem:
	var it := DecorItem.new()
	it.id = w.new_decor_id()
	it.type_id = type_id
	it.pos = pos
	return it


func test_atlas_place_chaque_forme_dans_une_case():
	assert_eq(_atlas.region("chene", 0), Rect2(0, 0, 192, 192))
	assert_eq(_atlas.region("chene", 2), Rect2(384, 0, 192, 192))
	assert_eq(_atlas.region("bouleau", 0), Rect2(576, 0, 192, 192))
	assert_eq(_atlas.region("saule", 0), Rect2(1152, 0, 192, 192))
	assert_eq(_atlas.region("saule", 2), Rect2(0, 192, 192, 192), "rangée suivante")
	assert_eq(_atlas.region("baobab", 0), Rect2())
	assert_eq(_atlas.textures().size(), 3)
	assert_eq(_atlas.textures()[1].get_size(), Vector2(1536, 1536), "60 formes : 8 rangées")


func test_peintre_connait_les_20_dessins():
	for d in _registry.defs():
		assert_true(DecorPainter.new().has_method("_d_" + d.dessin), d.dessin)


func test_ajouter_cree_noeud_et_ombre_retirer_les_libere():
	var w := _world_with_layers(1)
	var l := w.layers[0]
	_view.bind(w, _registry, _atlas)
	var it := _item(w, "chene", MID)
	l.add_decor(it)
	var node := _view.item_node(l.id, it.id)
	assert_not_null(node)
	assert_not_null(_view.shadow_node(l.id, it.id))
	l.remove_decor(it.id)
	assert_null(_view.item_node(l.id, it.id))
	assert_null(_view.shadow_node(l.id, it.id))
	assert_true(node.is_queued_for_deletion())


func test_noeud_a_la_position_angle_taille_et_couleur():
	var w := _world_with_layers(1)
	var l := w.layers[0]
	var it := _item(w, "rocher", MID + Vector2(3, 4))
	it.angle = 1.25
	it.taille = 1.5
	it.forme = 2
	it.naturelle = false
	it.couleur = Color("#a03c28")
	it.ecart = Vector3(0.02, 0.1, -0.1)
	it.opacite = 0.5
	l.add_decor(it)
	_view.bind(w, _registry, _atlas)
	var node := _view.item_node(l.id, it.id)
	var def := _registry.get_def("rocher")
	assert_eq(node.position, MID + Vector2(3, 4))
	assert_almost_eq(node.rotation, 1.25, "angle")
	assert_almost_eq(node.scale.x, 1.5 * def.etendue / DecorAtlas.CELL, "taille × étendue ÷ case")
	assert_eq(node.region_rect, _atlas.region("rocher", 2))
	var fc := it.final_color(def.couleur)
	assert_true(node.self_modulate.is_equal_approx(Color(fc.r, fc.g, fc.b, 0.5)), str(node.self_modulate))
	var moved := it.copy()
	moved.pos = MID + Vector2(50, 0)
	moved.naturelle = true
	l.replace_decor(moved)
	assert_eq(_view.item_node(l.id, it.id).position, MID + Vector2(50, 0), "suit la modification")
	var natural := moved.final_color(def.couleur)
	assert_true(_view.item_node(l.id, it.id).self_modulate.is_equal_approx(Color(natural.r, natural.g, natural.b, 0.5)))


func test_ombre_decalee_en_bas_a_droite_et_sans_rotation():
	var w := _world_with_layers(1)
	var it := _item(w, "chene", MID)
	it.angle = 2.0
	w.layers[0].add_decor(it)
	_view.bind(w, _registry, _atlas)
	var sh := _view.shadow_node(w.layers[0].id, it.id)
	assert_true(sh.position.x > MID.x and sh.position.y > MID.y, str(sh.position))
	assert_almost_eq(sh.rotation, 0.0, "ne tourne pas")


func test_calques_suivent_ordre_visibilite_et_opacite():
	var w := _world_with_layers(3)
	_view.bind(w, _registry, _atlas)
	var ids := [w.layers[0].id, w.layers[1].id, w.layers[2].id]
	for i in 3:
		assert_eq(_view.layer_node(ids[i]).get_index(), i)
	var stack: Array[LayerData] = [w.layers[2], w.layers[0], w.layers[1]]
	stack[1].visible = false
	stack[2].opacity = 0.4
	w.set_stack(stack, w.folders)
	assert_eq(_view.layer_node(ids[2]).get_index(), 0)
	assert_eq(_view.layer_node(ids[0]).get_index(), 1)
	assert_false(_view.layer_node(ids[0]).visible)
	assert_almost_eq(_view.layer_node(ids[1]).modulate.a, 0.4, "opacité")
	var removed := w.layers[0]
	w.set_stack([w.layers[1], w.layers[2]] as Array[LayerData], w.folders)
	assert_null(_view.layer_node(removed.id))


func test_type_inconnu_sans_noeud():
	var w := _world_with_layers(1)
	var it := _item(w, "baobab", MID)
	w.layers[0].add_decor(it)
	_view.bind(w, _registry, _atlas)
	assert_null(_view.item_node(w.layers[0].id, it.id))
	assert_null(_view.shadow_node(w.layers[0].id, it.id))


func test_fantome_et_selection():
	var w := _world_with_layers(1)
	var it := _item(w, "chene", MID)
	w.layers[0].add_decor(it)
	_view.bind(w, _registry, _atlas)
	var ghost := _item(w, "sapin", MID + Vector2(100, 0))
	_view.set_ghost(ghost)
	assert_true(_view.ghost_node().visible)
	assert_eq(_view.ghost_node().position, MID + Vector2(100, 0))
	_view.set_ghost(null)
	assert_false(_view.ghost_node().visible)
	_view.set_selection(w.layers[0].id, PackedInt32Array([it.id]))
	assert_eq(_view.selection_circles().size(), 1)
	assert_almost_eq(_view.selection_circles()[0].z, _registry.get_def("chene").rayon, "rayon × taille")
