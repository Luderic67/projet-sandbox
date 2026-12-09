extends TestCase


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	return s


func _cov(l: LayerData, p: Vector2) -> float:
	var w := l.get_water(WorldData.chunk_coord_at(p))
	return 0.0 if w == null else w.coverage_at(p)


func _dab(s: WorldSession, p: Vector2, size: float, erase := false) -> void:
	s.begin_water_stroke(size, erase)
	s.water_stroke_to(p)
	s.end_water_stroke()


func test_un_coup_de_pinceau_couvre_un_disque_doux():
	var s := _session()
	var l := s.active_layer()
	_dab(s, Vector2(7000, 7000), 200)
	assert_eq(_cov(l, Vector2(7000, 7000)), 1.0)
	assert_eq(_cov(l, Vector2(7060, 7000)), 1.0)
	var edge := _cov(l, Vector2(7090, 7000))
	assert_true(edge > 0.0 and edge < 1.0, "bord : %f" % edge)
	assert_eq(_cov(l, Vector2(7110, 7000)), 0.0)


func test_retirer_diminue_la_couverture():
	var s := _session()
	var l := s.active_layer()
	_dab(s, Vector2(7000, 7000), 200)
	_dab(s, Vector2(7000, 7000), 80, true)
	assert_eq(_cov(l, Vector2(7000, 7000)), 0.0)
	assert_eq(_cov(l, Vector2(7070, 7000)), 1.0)


func test_tout_retirer_vide_le_bloc():
	var s := _session()
	var l := s.active_layer()
	_dab(s, Vector2(7000, 7000), 100)
	_dab(s, Vector2(7000, 7000), 300, true)
	assert_null(l.get_water(Vector2i(6, 6)))


func test_deux_coups_qui_se_touchent_un_seul_lac():
	var s := _session()
	s.begin_water_stroke(120, false)
	s.water_stroke_to(Vector2(6800, 7000))
	s.water_stroke_to(Vector2(7200, 7000))
	s.end_water_stroke()
	assert_true(s.trace_space.water_at(Vector2(7000, 7000)))
	assert_true(s.trace_space.water_at(Vector2(6900, 7020)))
	assert_false(s.trace_space.water_at(Vector2(7000, 7080)))


func test_un_coup_a_cheval_sur_deux_blocs_les_modifie_tous_les_deux():
	var s := _session()
	var l := s.active_layer()
	_dab(s, Vector2(7168, 7000), 100)
	assert_not_null(l.get_water(Vector2i(6, 6)))
	assert_not_null(l.get_water(Vector2i(7, 6)))
	assert_eq(_cov(l, Vector2(7160, 7000)), 1.0)
	assert_eq(_cov(l, Vector2(7176, 7000)), 1.0)


func test_rien_sur_un_bloc_verrouille():
	var s := _session()
	var l := s.active_layer()
	_dab(s, Vector2(6144, 7000), 200)
	assert_null(l.get_water(Vector2i(5, 6)))
	assert_not_null(l.get_water(Vector2i(6, 6)))


func test_calque_cache_refuse():
	var s := _session()
	var l := s.active_layer()
	l.visible = false
	var msgs := []
	s.notice.connect(func(m: String): msgs.append(m))
	_dab(s, Vector2(7000, 7000), 200)
	assert_null(l.get_water(Vector2i(6, 6)))
	assert_eq(msgs, [WorldSession.MSG_LAYER_HIDDEN])


func test_un_seul_annuler_par_coup_de_pinceau():
	var s := _session()
	var l := s.active_layer()
	s.begin_water_stroke(100, false)
	for x in range(6800, 7300, 20):
		s.water_stroke_to(Vector2(x, 7000))
	s.end_water_stroke()
	assert_eq(_cov(l, Vector2(7000, 7000)), 1.0)
	assert_true(s.undo())
	assert_null(l.get_water(Vector2i(6, 6)))
	assert_null(l.get_water(Vector2i(7, 6)))
	assert_true(s.redo())
	assert_eq(_cov(l, Vector2(7000, 7000)), 1.0)


func test_l_index_suit_les_lacs_et_le_signal_part():
	var s := _session()
	var rects: Array[Rect2] = []
	s.trace_space.changed.connect(func(r: Rect2): rects.append(r))
	_dab(s, Vector2(7000, 7000), 200)
	assert_true(rects.size() >= 1)
	assert_true(rects[0].has_point(Vector2(7000, 7000)))
	assert_true(s.trace_space.blocks_decor(Vector2(7000, 7000), 0.0))
	assert_true(s.trace_space.blocks_decor(Vector2(7100, 7000), 20.0))
	assert_false(s.trace_space.blocks_decor(Vector2(7140, 7000), 20.0))


func test_dupliquer_et_fusionner_gardent_les_lacs():
	var s := _session()
	var lo := s.active_layer()
	var hi_id := s.add_layer("B")
	_dab(s, Vector2(7000, 7000), 200)
	var copy: LayerData = s.world.layer_by_id(s.duplicate_layer(hi_id))
	assert_eq(_cov(copy, Vector2(7000, 7000)), 1.0)
	assert_true(s.merge_layer_down(copy.id))
	assert_true(s.merge_layer_down(hi_id))
	assert_eq(_cov(lo, Vector2(7000, 7000)), 1.0)
	assert_true(s.undo())
	assert_null(lo.get_water(Vector2i(6, 6)))
