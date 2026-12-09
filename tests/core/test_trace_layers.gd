extends TestCase


func _trace(l: LayerData, pts: Array, type_id := "route") -> Trace:
	return Trace.from_array(l.world().new_trace_id(), type_id, pts)


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func test_index_par_bloc_suit_un_trace_modifie():
	var l := layer_world()
	var t := _trace(l, [[6200, 6500, 0, 0, 30], [6400, 6500, 0, 0, 30]])
	l.add_trace(t)
	assert_eq(l.traces.count(), 1)
	assert_eq(l.traces.in_chunk(Vector2i(6, 6)).size(), 1)
	assert_eq(l.traces.in_chunk(Vector2i(5, 6)).size(), 0) # the box starts at 6185, chunk 6 at 6144
	var moved := t.copy()
	moved.points[0].pos = Vector2(7300, 6500)
	moved.points[1].pos = Vector2(7400, 6500)
	l.replace_trace(moved)
	assert_eq(l.traces.in_chunk(Vector2i(6, 6)).size(), 0)
	assert_eq(l.traces.in_chunk(Vector2i(7, 6)).size(), 1)
	assert_eq(l.traces.get_trace(t.id).points[0].pos, Vector2(7300, 6500))
	var removed := l.remove_trace(t.id)
	assert_eq(removed.id, t.id)
	assert_eq(l.traces.count(), 0)
	assert_eq(l.traces.in_chunk(Vector2i(7, 6)).size(), 0)
	assert_null(l.remove_trace(t.id))


func test_un_trace_a_cheval_sur_deux_blocs_est_dans_les_deux():
	var l := layer_world()
	l.add_trace(_trace(l, [[6100, 6500, 0, 0, 30], [6200, 6500, 0, 0, 30]]))
	assert_eq(l.traces.in_chunk(Vector2i(5, 6)).size(), 1)
	assert_eq(l.traces.in_chunk(Vector2i(6, 6)).size(), 1)
	assert_eq(l.traces.in_rect(Rect2(6000, 6400, 50, 200)).size(), 0)
	assert_eq(l.traces.in_rect(Rect2(6150, 6400, 10, 200)).size(), 1)


func test_signal_relaye_par_le_monde():
	var l := layer_world()
	var got := []
	l.world().layer_trace_changed.connect(func(lid: int, id: int): got.append([lid, id]))
	var t := _trace(l, [[6200, 6500, 0, 0, 30], [6400, 6500, 0, 0, 30]])
	l.add_trace(t)
	l.remove_trace(t.id)
	assert_eq(got, [[l.id, t.id], [l.id, t.id]])


func test_identifiants_jamais_reutilises():
	var w := WorldData.create_new("m", 1)
	var a := w.new_trace_id()
	var b := w.new_trace_id()
	assert_true(b > a)
	w.reserve_trace_ids(40)
	assert_eq(w.new_trace_id(), 41)
	w.reserve_trace_ids(3)
	assert_eq(w.new_trace_id(), 42)


func test_dupliquer_un_calque_copie_ses_traces_sous_de_nouveaux_ids():
	var s := _session()
	var l: LayerData = s.world.layer_by_id(s.add_layer("A"))
	var t := _trace(l, [[6200, 6500, 0, 0, 30], [6400, 6500, 0, 0, 30]])
	l.add_trace(t)
	var copy_id := s.duplicate_layer(l.id)
	var copy: LayerData = s.world.layer_by_id(copy_id)
	assert_eq(copy.traces.count(), 1)
	var ct: Trace = copy.traces.all()[0]
	assert_true(ct.id != t.id)
	assert_eq(ct.points[1].pos, Vector2(6400, 6500))
	ct.points[0].width = 50.0
	assert_eq(t.points[0].width, 30.0)


func test_fusionner_vers_le_bas_garde_les_traces():
	var s := _session()
	var lo: LayerData = s.world.layer_by_id(s.add_layer("Bas"))
	var hi_id := s.add_layer("Haut")
	var hi: LayerData = s.world.layer_by_id(hi_id)
	var t := _trace(hi, [[6200, 6500, 0, 0, 30], [6400, 6500, 0, 0, 30]])
	hi.add_trace(t)
	assert_true(s.merge_layer_down(hi_id))
	assert_eq(lo.traces.count(), 1)
	assert_eq(lo.traces.get_trace(t.id).points[0].pos, Vector2(6200, 6500))
	assert_true(s.undo())
	assert_eq(lo.traces.count(), 0)
	assert_eq(s.world.layer_by_id(hi_id).traces.count(), 1)
	assert_true(s.redo())
	assert_eq(lo.traces.count(), 1)


func test_supprimer_un_calque_emet_layers_changed_et_ses_traces_partent_avec():
	var s := _session()
	var hi_id := s.add_layer("Haut")
	var hi: LayerData = s.world.layer_by_id(hi_id)
	hi.add_trace(_trace(hi, [[6200, 6500, 0, 0, 30], [6400, 6500, 0, 0, 30]]))
	var changed := [0]
	s.world.layers_changed.connect(func(): changed[0] += 1)
	assert_true(s.delete_layer(hi_id))
	assert_eq(changed[0], 1)
	for l in s.world.layers:
		assert_eq(l.traces.count(), 0)
	assert_true(s.undo())
	assert_eq(s.world.layer_by_id(hi_id).traces.count(), 1)
