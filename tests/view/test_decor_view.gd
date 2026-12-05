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
func test_ajouter_cree_instance_et_ombre_retirer_les_enleve():
	var w := _world_with_layers(1)
	var l := w.layers[0]
	_view.bind(w, _registry, _atlas)
	var it := _item(w, "chene", MID)
	l.add_decor(it)
	assert_false(_view.item_instance(l.id, it.id).is_empty())
	assert_false(_view.shadow_instance(l.id, it.id).is_empty())
	assert_eq(_view.draw_order(l.id), PackedInt32Array([it.id]))
	l.remove_decor(it.id)
	assert_true(_view.item_instance(l.id, it.id).is_empty())
	assert_true(_view.shadow_instance(l.id, it.id).is_empty())
	assert_eq(_view.draw_order(l.id).size(), 0)


func test_instance_a_la_position_angle_taille_et_couleur():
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
	var inst: Dictionary = _view.item_instance(l.id, it.id)
	var def := _registry.get_def("rocher")
	var t: Transform2D = inst["transform"]
	assert_true(t.origin.is_equal_approx(MID + Vector2(3, 4)), str(t.origin))
	assert_almost_eq(t.get_rotation(), 1.25, "angle")
	assert_almost_eq(t.get_scale().x, 1.5 * def.etendue / DecorAtlas.CELL, "taille × étendue ÷ case")
	assert_eq(inst["region"], _atlas.region("rocher", 2))
	var fc := it.final_color(def.couleur)
	var c: Color = inst["color"]
	assert_true(c.is_equal_approx(Color(fc.r, fc.g, fc.b, 0.5)), str(c))
	var moved := it.copy()
	moved.pos = MID + Vector2(50, 0)
	moved.naturelle = true
	l.replace_decor(moved)
	inst = _view.item_instance(l.id, it.id)
	assert_true((inst["transform"] as Transform2D).origin.is_equal_approx(MID + Vector2(50, 0)), "suit la modification")
	var natural := moved.final_color(def.couleur)
	assert_true((inst["color"] as Color).is_equal_approx(Color(natural.r, natural.g, natural.b, 0.5)))


func test_ombre_decalee_en_bas_a_droite_et_sans_rotation():
	var w := _world_with_layers(1)
	var it := _item(w, "chene", MID)
	it.angle = 2.0
	w.layers[0].add_decor(it)
	_view.bind(w, _registry, _atlas)
	var t: Transform2D = _view.shadow_instance(w.layers[0].id, it.id)["transform"]
	assert_true(t.origin.x > MID.x and t.origin.y > MID.y, str(t.origin))
	assert_almost_eq(t.get_rotation(), 0.0, "ne tourne pas")


func test_dessin_du_haut_vers_le_bas_par_rangees_de_blocs():
	var w := _world_with_layers(1)
	var l := w.layers[0]
	_view.bind(w, _registry, _atlas)
	var low := _item(w, "chene", MID + Vector2(0, 300))
	l.add_decor(low)
	var high := _item(w, "sapin", MID + Vector2(40, 100))
	l.add_decor(high)
	var mid := _item(w, "rocher", MID + Vector2(-40, 200))
	l.add_decor(mid)
	var next_row := _item(w, "chene", MID + Vector2(0, 1024))
	l.add_decor(next_row)
	var row_above := _item(w, "pin", MID - Vector2(0, 1024))
	l.add_decor(row_above)
	assert_eq(_view.draw_order(l.id), PackedInt32Array([row_above.id, high.id, mid.id, low.id, next_row.id]))
	assert_eq(_view.row_count(l.id), 3, "une rangée par rangée de blocs occupée")
	var moved := high.copy()
	moved.pos = MID + Vector2(40, 1100)
	l.replace_decor(moved)
	assert_eq(_view.draw_order(l.id), PackedInt32Array([row_above.id, mid.id, low.id, next_row.id, high.id]),
		"change de rangée en se déplaçant")
	for id in [row_above.id, next_row.id, high.id]:
		l.remove_decor(id)
	assert_eq(_view.row_count(l.id), 1, "une rangée vide disparaît")


func test_type_inconnu_sans_instance():
	var w := _world_with_layers(1)
	var it := _item(w, "baobab", MID)
	w.layers[0].add_decor(it)
	_view.bind(w, _registry, _atlas)
	assert_true(_view.item_instance(w.layers[0].id, it.id).is_empty())
	assert_true(_view.shadow_instance(w.layers[0].id, it.id).is_empty())


func test_case_de_l_atlas_connue_avant_la_cuisson_des_textures():
	# En jeu, les éléments arrivent avant que les atlas soient cuits : la case ne dépend que de la disposition.
	_atlas._textures.clear()
	var w := _world_with_layers(1)
	var it := _item(w, "chene", MID)
	it.forme = 2
	w.layers[0].add_decor(it)
	_view.bind(w, _registry, _atlas)
	assert_eq(_atlas.size(), Vector2(1536, 1536))
	var l := w.layers[0]
	assert_eq(_view.item_instance(l.id, it.id)["region"], Rect2(384, 0, 192, 192))
	var uv: Rect2 = _view.item_instance(l.id, it.id)["uv"]
	assert_true(uv.is_equal_approx(Rect2(0.25, 0.0, 0.125, 0.125)), "case en UV : %s" % uv)


func test_etendue_donne_au_dessin_la_taille_de_son_rayon():
	# La masse de chaque dessin, une fois la case mise à l'étendue, mesure son rayon dans le monde : c'est le rayon
	# qui suit l'échelle de la spec (un grand arbre ≈ trois aventuriers de large, un buisson ≈ un).
	for d in _registry.defs():
		assert_true(DecorPainter.MASS_RADIUS.has(d.dessin), d.dessin)
		var world_radius: float = DecorPainter.MASS_RADIUS.get(d.dessin, 0.0) * d.etendue / DecorPainter.SKETCH
		assert_true(absf(world_radius - d.rayon) <= d.rayon * 0.1,
			"%s : masse dessinée %.1f, rayon %.1f" % [d.id, world_radius, d.rayon])
