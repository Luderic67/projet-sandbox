extends TestCase


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.decor_seed(7)
	s.add_layer("A")
	return s


func _put(s: WorldSession, pos: Vector2, type_id := "rocher") -> int:
	var it := DecorItem.new()
	it.type_id = type_id
	it.forme = 1
	assert_true(s.place_decor(it, pos))
	return _last_id(s)


func _last_id(s: WorldSession) -> int:
	var best := -1
	for l in s.world.layers:
		for id in l.decor.ids():
			best = maxi(best, id)
	return best


func _has_decor(s: WorldSession, id: int) -> bool:
	for l in s.world.layers:
		if l.decor.has(id):
			return true
	return false


func _river(s: WorldSession) -> int:
	var id := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(id, Vector2(7400, 7000))
	return id


func test_clics_successifs_posent_des_points():
	var s := _session()
	var id := s.new_trace("route", Vector2(6600, 7000))
	assert_eq(s.selected_trace_id, id)
	assert_eq(s.add_trace_point(id, Vector2(7000, 7000)), 1)
	assert_eq(s.add_trace_point(id, Vector2(7000, 7400)), 2)
	var t := s.active_layer().traces.get_trace(id)
	assert_eq(t.points.size(), 3)
	assert_eq(t.points[0].width, 36.0)
	assert_eq(t.points[2].pos, Vector2(7000, 7400))
	assert_true(t.points[2].handle != Vector2.ZERO)
	assert_eq(s.history.undo_label(), "Tracer un chemin")
	assert_true(s.undo())
	assert_eq(s.active_layer().traces.get_trace(id).points.size(), 2)
	s.undo()
	s.undo()
	assert_eq(s.active_layer().traces.count(), 0)


func test_glisser_un_point_modifie_en_direct_puis_un_seul_annuler():
	var s := _session()
	var id := _river(s)
	var l := s.active_layer()
	s.begin_trace_drag(id, 1, TraceDrag.POINT)
	s.trace_drag_to(Vector2(7400, 7100))
	assert_eq(l.traces.get_trace(id).points[1].pos, Vector2(7400, 7100))
	s.trace_drag_to(Vector2(7400, 7200))
	s.end_trace_drag()
	assert_eq(l.traces.get_trace(id).points[1].pos, Vector2(7400, 7200))
	assert_eq(s.history.undo_label(), "Modifier un tracé")
	assert_true(s.undo())
	assert_eq(l.traces.get_trace(id).points[1].pos, Vector2(7400, 7000))


func test_largeur_bornee_par_la_sorte():
	var s := _session()
	var id := _river(s)
	s.begin_trace_drag(id, 0, TraceDrag.WIDTH)
	s.trace_drag_to(Vector2(6600, 7000 + 500))
	s.end_trace_drag()
	assert_eq(s.active_layer().traces.get_trace(id).points[0].width, 160.0)
	s.begin_trace_drag(id, 0, TraceDrag.WIDTH)
	s.trace_drag_to(Vector2(6600, 7003))
	s.end_trace_drag()
	assert_eq(s.active_layer().traces.get_trace(id).points[0].width, 20.0)
	s.begin_trace_drag(id, 0, TraceDrag.WIDTH)
	s.trace_drag_to(Vector2(6600, 7040))
	s.end_trace_drag()
	assert_eq(s.active_layer().traces.get_trace(id).points[0].width, 80.0)


func test_poignee_de_courbure_entrante_opposee():
	var s := _session()
	var id := _river(s)
	s.begin_trace_drag(id, 1, TraceDrag.HANDLE_OUT)
	s.trace_drag_to(Vector2(7450, 7080))
	s.end_trace_drag()
	var p := s.active_layer().traces.get_trace(id).points[1]
	assert_eq(p.handle, Vector2(50, 80))
	assert_eq(p.handle_in, Vector2(-50, -80))
	s.begin_trace_drag(id, 1, TraceDrag.HANDLE_IN)
	s.trace_drag_to(Vector2(7390, 7000))
	s.end_trace_drag()
	p = s.active_layer().traces.get_trace(id).points[1]
	assert_eq(p.handle_in, Vector2(-10, 0))
	assert_eq(p.handle, Vector2(10, 0))


func test_degager_retire_le_decor_de_tous_les_calques_sous_le_trace():
	var s := _session()
	var a := _put(s, Vector2(7000, 7010))
	var b := _put(s, Vector2(7000, 7300))
	s.add_layer("B")
	var c := _put(s, Vector2(6800, 6990), "chene")
	_river(s)
	assert_false(_has_decor(s, a))
	assert_false(_has_decor(s, c))
	assert_true(_has_decor(s, b))


func test_degager_desactive_garde_le_decor():
	var s := _session()
	var a := _put(s, Vector2(7000, 7010))
	s.clear_decor = false
	_river(s)
	assert_true(_has_decor(s, a))


func test_pendant_le_glissement_le_decor_est_seulement_masque():
	var s := _session()
	var a := _put(s, Vector2(7000, 7400))
	var id := _river(s)
	s.begin_trace_drag(id, 1, TraceDrag.POINT)
	s.trace_drag_to(Vector2(7000, 7400))
	assert_true(_has_decor(s, a))
	assert_true(s.decor_preview_cleared().has(a))
	s.trace_drag_to(Vector2(7400, 7000))
	assert_false(s.decor_preview_cleared().has(a))
	s.trace_drag_to(Vector2(7000, 7400))
	s.end_trace_drag()
	assert_false(_has_decor(s, a))
	assert_true(s.decor_preview_cleared().is_empty())


func test_annuler_remet_trace_et_decor_sur_deux_calques():
	var s := _session()
	var a := _put(s, Vector2(7000, 7400))
	s.add_layer("B")
	var b := _put(s, Vector2(7005, 7395))
	var id := _river(s)
	s.begin_trace_drag(id, 1, TraceDrag.POINT)
	s.trace_drag_to(Vector2(7000, 7400))
	s.end_trace_drag()
	assert_false(_has_decor(s, a))
	assert_false(_has_decor(s, b))
	assert_true(s.undo())
	assert_true(_has_decor(s, a))
	assert_true(_has_decor(s, b))
	assert_eq(s.active_layer().traces.get_trace(id).points[1].pos, Vector2(7400, 7000))


func test_inserer_un_point_sur_le_trace():
	var s := _session()
	var id := _river(s)
	assert_eq(s.insert_trace_point(id, Vector2(7000, 7010)), 1)
	var t := s.active_layer().traces.get_trace(id)
	assert_eq(t.points.size(), 3)
	assert_true(t.points[1].pos.distance_to(Vector2(7000, 7000)) < 1.0)
	assert_eq(s.insert_trace_point(id, Vector2(7000, 7300)), -1)


func test_retirer_sous_deux_points_refuse():
	var s := _session()
	var id := _river(s)
	assert_false(s.remove_trace_point(id, 0))
	s.add_trace_point(id, Vector2(7400, 7400))
	assert_true(s.remove_trace_point(id, 1))
	var t := s.active_layer().traces.get_trace(id)
	assert_eq(t.points.size(), 2)
	assert_eq(t.points[1].pos, Vector2(7400, 7400))


func test_supprimer_le_trace():
	var s := _session()
	var id := _river(s)
	s.delete_trace(id)
	assert_eq(s.active_layer().traces.count(), 0)
	assert_eq(s.selected_trace_id, -1)
	assert_eq(s.history.undo_label(), "Supprimer un tracé")
	s.undo()
	assert_eq(s.active_layer().traces.count(), 1)


func test_changer_de_sorte_change_le_trace_choisi():
	var s := _session()
	var id := s.new_trace("route", Vector2(6600, 7000))
	s.add_trace_point(id, Vector2(7400, 7000))
	s.set_trace_type(id, "sentier")
	var t := s.active_layer().traces.get_trace(id)
	assert_eq(t.type_id, "sentier")
	assert_eq(t.points[0].width, 24.0)
	s.undo()
	assert_eq(s.active_layer().traces.get_trace(id).type_id, "route")


func test_calque_verrouille_refuse():
	var s := _session()
	var id := _river(s)
	s.active_layer().locked = true
	var msgs := []
	s.notice.connect(func(m: String): msgs.append(m))
	assert_eq(s.add_trace_point(id, Vector2(7400, 7400)), -1)
	assert_eq(s.new_trace("riviere", Vector2(7000, 7000)), -1)
	assert_eq(msgs, [WorldSession.MSG_LAYER_LOCKED, WorldSession.MSG_LAYER_LOCKED])


func test_peindre_un_lac_degage_le_decor():
	var s := _session()
	var a := _put(s, Vector2(7000, 7000))
	var b := _put(s, Vector2(7300, 7000))
	s.begin_water_stroke(200, false)
	s.water_stroke_to(Vector2(7000, 7000))
	s.end_water_stroke()
	assert_false(_has_decor(s, a))
	assert_true(_has_decor(s, b))
	s.undo()
	assert_true(_has_decor(s, a))
