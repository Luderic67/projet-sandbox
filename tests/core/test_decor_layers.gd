extends TestCase


const MID := Vector2(8.5, 8.5) * 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.decor_seed(7)
	return s


func _put(s: WorldSession, pos: Vector2) -> int:
	var it := DecorItem.new()
	it.type_id = "rocher"
	it.forme = 2
	assert_true(s.place_decor(it, pos))
	var ids := s.active_layer().decor.ids()
	return ids[ids.size() - 1]


func _snapshot(l: LayerData) -> Array:
	var out := []
	for it in l.decor.all():
		out.append([it.id, it.type_id, it.pos, it.forme, it.taille, it.angle, it.opacite])
	return out


func test_fusion_multiplie_l_opacite_et_annulation_rend_tout():
	var s := _session()
	var lo := s.add_layer("Bas")
	var own := _put(s, MID)
	var hi := s.add_layer("Haut")
	for i in 3:
		_put(s, MID + Vector2(60 * (i + 1), 0))
	s.set_layer_opacity(lo, 0.8, 1.0)
	s.set_layer_opacity(hi, 0.5, 1.0)
	var lo_layer := s.world.layer_by_id(lo)
	var hi_layer := s.world.layer_by_id(hi)
	var lo_before := _snapshot(lo_layer)
	var hi_before := _snapshot(hi_layer)
	assert_true(s.merge_layer_down(hi))
	assert_eq(s.world.layers.size(), 1)
	assert_eq(lo_layer.decor.count(), 4)
	assert_almost_eq(lo_layer.decor.get_item(own).opacite, 0.8, "ses éléments prennent son ancienne opacité")
	for id in hi_layer.decor.ids():
		assert_almost_eq(lo_layer.decor.get_item(id).opacite, 0.5, "éléments du calque fusionné")
	assert_almost_eq(lo_layer.opacity, 1.0, "opacité du résultat")
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 2)
	assert_eq(_snapshot(lo_layer), lo_before)
	assert_eq(_snapshot(s.world.layer_by_id(hi)), hi_before)
	assert_true(s.redo())
	assert_eq(lo_layer.decor.count(), 4)


func test_dupliquer_copie_le_decor_et_supprimer_puis_annuler_le_rend():
	var s := _session()
	var a := s.add_layer("A")
	_put(s, MID)
	_put(s, MID + Vector2(80, 0))
	var copy := s.duplicate_layer(a)
	var src := s.world.layer_by_id(a)
	var dup := s.world.layer_by_id(copy)
	assert_eq(dup.decor.count(), 2)
	for id in dup.decor.ids():
		assert_false(src.decor.has(id), "nouveaux ids")
	assert_eq(dup.decor.all()[0].pos, MID)
	var before := _snapshot(src)
	assert_true(s.delete_layer(a))
	assert_null(s.world.layer_by_id(a))
	assert_true(s.undo())
	assert_eq(_snapshot(s.world.layer_by_id(a)), before)


func test_calque_de_decor_seul_se_fusionne_et_se_duplique():
	var s := _session()
	var lo := s.add_layer("Bas")
	var hi := s.add_layer("Haut")
	_put(s, MID)
	assert_eq(s.world.layer_by_id(hi).chunk_coords().size(), 0, "aucun bloc de sol")
	var copy := s.duplicate_layer(hi)
	assert_eq(s.world.layer_by_id(copy).decor.count(), 1)
	assert_true(s.merge_layer_down(copy))
	assert_true(s.merge_layer_down(hi))
	assert_eq(s.world.layer_by_id(lo).decor.count(), 2)


func test_cout_memoire_compte_le_decor_d_un_calque_supprime():
	var s := _session()
	var a := s.add_layer("A")
	for i in 5:
		_put(s, MID + Vector2(60 * i, 0))
	var before := LayerStackCommand.capture(s.world)
	var stack := s.world.layers.duplicate()
	stack.erase(s.world.layer_by_id(a))
	s.world.set_stack(stack, s.world.folders)
	var cmd := LayerStackCommand.new(s.world, "x", before, LayerStackCommand.capture(s.world))
	assert_eq(cmd.memory_cost(), 5 * DecorEditCommand.ITEM_COST)
