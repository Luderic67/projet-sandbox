extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _view() -> WorldView:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var v := WorldView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	_nodes.append(v)
	v.bind_world(s.world, s.registry, null, null, s.race_parts)
	return v


func test_fond_du_vide_lit_le_masque():
	var v := _view()
	var mat := v.background_material()
	assert_eq(mat.shader.resource_path, "res://src/view/shaders/border_void.gdshader")
	assert_eq(mat.get_shader_parameter("mask"), v.border_mask().texture())


func test_pas_des_points_inchange():
	var v := _view()
	assert_almost_eq(float(v.background_material().get_shader_parameter("cell_size")), 128.0)


func test_la_souris_passe_au_shader():
	var v := _view()
	v.set_pointer(Vector2(300, 400), true)
	var mat := v.background_material()
	assert_eq(mat.get_shader_parameter("pointer_world"), Vector2(300, 400))
	assert_true(mat.get_shader_parameter("pointer_on"))


func test_souris_hors_carte_eteint_le_halo():
	var v := _view()
	v.set_pointer(Vector2(300, 400), true)
	v.set_pointer(Vector2(300, 400), false)
	assert_false(v.background_material().get_shader_parameter("pointer_on"))


func test_brume_devant_au_dessus_des_personnages():
	var v := _view()
	assert_true(v.edge_fog().z_index > 9, "au-dessus des personnages (9) et des aventuriers (8)")
	assert_true(v.edge_fog().z_index > v.decor_z(), "au-dessus du décor")


func test_brume_devant_sous_les_noms():
	var v := _view()
	assert_true(v.edge_fog().z_index < v.adventurers.z_index + v.adventurers._names.z_index)


func test_brume_devant_couvre_le_monde():
	var v := _view()
	assert_eq(v.edge_fog().rect, Rect2(0, 0, 16 * 1024, 16 * 1024))


func test_brume_devant_lit_le_meme_masque():
	var v := _view()
	assert_eq(v.edge_fog().shader_material().get_shader_parameter("mask"), v.border_mask().texture())


func test_nuages_au_dessus_du_decor_et_des_personnages():
	var v := _view()
	assert_eq(v.cloud_shadows().z_index, 10)


func test_nuages_sous_la_brume():
	var v := _view()
	assert_true(v.cloud_shadows().get_index() < v.edge_fog().get_index())


func test_nuages_lisent_le_masque():
	var v := _view()
	assert_eq(v.cloud_shadows().shader_material().get_shader_parameter("mask"), v.border_mask().texture())


func _voisin_debloquable(v: WorldView) -> Vector2i:
	var w := v.border_mask()._world
	for c in w.unlocked_coords():
		for n in w.neighbors4(c):
			if w.can_unlock(n):
				return n
	return Vector2i(-1, -1)


func test_contour_sur_un_bloc_debloquable():
	var v := _view()
	var c := _voisin_debloquable(v)
	v.set_hover_chunk(c, true)
	assert_true(v.unlock_hover().visible)
	assert_eq(v.unlock_hover().chunk, c)


func test_pas_de_contour_hors_du_monde():
	var v := _view()
	v.set_hover_chunk(Vector2i(-1, 3), true)
	assert_false(v.unlock_hover().visible)


func test_pas_de_contour_sur_un_bloc_debloque():
	var v := _view()
	v.set_hover_chunk(v.border_mask()._world.unlocked_coords()[0], true)
	assert_false(v.unlock_hover().visible)


func test_contour_disparait_quand_l_outil_change():
	var v := _view()
	v.set_hover_chunk(_voisin_debloquable(v), true)
	v.set_hover_chunk(Vector2i.ZERO, false)
	assert_false(v.unlock_hover().visible)


func test_pastille_debloquer_ce_bloc():
	var v := _view()
	assert_eq(v.unlock_hover().label_text(), "Débloquer ce bloc")


func test_contour_au_dessus_de_la_brume():
	var v := _view()
	assert_true(v.unlock_hover().z_index > v.edge_fog().z_index)


func test_anneau_du_pinceau_blanc():
	var v := _view()
	v.set_brush_cursor(Vector2(10, 10), 64.0, true)
	assert_eq(WorldView.BRUSH_COLOR, Color("#f0f4f8"))


func test_anneau_garde_la_taille_du_pinceau():
	var v := _view()
	v.set_brush_cursor(Vector2(10, 10), 64.0, true)
	assert_almost_eq(v.brush_cursor().radius, 32.0)


func test_anneau_au_dessus_de_la_brume():
	var v := _view()
	v.set_brush_cursor(Vector2(10, 10), 64.0, true)
	assert_true(v.brush_cursor().z_index > v.edge_fog().z_index)
