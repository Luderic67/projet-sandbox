extends TestCase


func test_depot_puis_decroissance_paresseuse():
	var w := WearMap.new()
	w.deposit(Vector2(7004, 7004), 0.5, 100.0)
	assert_almost_eq(w.value_at(Vector2(7004, 7004), 100.0), 0.5)
	assert_almost_eq(w.value_at(Vector2(7004, 7004), 100.0 + SimTuning.WEAR_TAU), 0.5 * exp(-1.0))
	# A second deposit adds to the decayed value.
	w.deposit(Vector2(7004, 7004), 0.1, 100.0 + SimTuning.WEAR_TAU)
	assert_almost_eq(w.value_at(Vector2(7004, 7004), 100.0 + SimTuning.WEAR_TAU), 0.5 * exp(-1.0) + 0.1)


func test_plafond_a_1():
	var w := WearMap.new()
	for i in 30:
		w.deposit(Vector2(7004, 7004), 0.2, 0.0)
	assert_eq(w.value_at(Vector2(7004, 7004), 0.0), 1.0)


func test_voisines_recoivent_la_moitie():
	var w := WearMap.new()
	w.deposit(Vector2(7004, 7004), 0.4, 0.0)
	assert_almost_eq(w.value_at(Vector2(7012, 7004), 0.0), 0.2)
	assert_almost_eq(w.value_at(Vector2(6996, 7004), 0.0), 0.2)
	assert_almost_eq(w.value_at(Vector2(7004, 7012), 0.0), 0.2)
	assert_eq(w.value_at(Vector2(7012, 7012), 0.0), 0.0)


func test_voisine_dans_le_bloc_d_a_cote():
	var w := WearMap.new()
	w.deposit(Vector2(7164, 7004), 0.4, 0.0) # last cell of chunk 6
	assert_almost_eq(w.value_at(Vector2(7172, 7004), 0.0), 0.2)
	assert_true(w.has_chunk(Vector2i(7, 6)))


func test_case_oubliee_sous_le_seuil():
	var w := WearMap.new()
	w.deposit(Vector2(7004, 7004), 0.5, 0.0)
	assert_eq(w.worn_cells(0.0).size(), 5)
	assert_eq(w.worn_cells(SimTuning.WEAR_TAU * 10).size(), 0)


func test_bloc_cree_au_premier_pas_seulement():
	var w := WearMap.new()
	assert_false(w.has_chunk(Vector2i(6, 6)))
	assert_eq(w.value_at(Vector2(7004, 7004), 0.0), 0.0)
	assert_false(w.has_chunk(Vector2i(6, 6)))
	var got := []
	w.chunk_worn.connect(func(c: Vector2i): got.append(c))
	w.deposit(Vector2(7004, 7004), 0.1, 0.0)
	assert_true(w.has_chunk(Vector2i(6, 6)))
	assert_eq(got, [Vector2i(6, 6)])


func test_chunk_values_cuit_la_valeur_a_now():
	var w := WearMap.new()
	w.deposit(Vector2(6144 + 4, 6144 + 4), 1.0, 0.0)
	var b := w.chunk_values(Vector2i(6, 6), 0.0)
	assert_eq(b.size(), WearMap.PER_CHUNK * WearMap.PER_CHUNK)
	assert_eq(b[0], 255)
	assert_eq(b[1], 128)
	var later := w.chunk_values(Vector2i(6, 6), SimTuning.WEAR_TAU)
	assert_eq(later[0], roundi(255 * exp(-1.0)))
	var w2 := WearMap.new()
	w2.load_chunk(Vector2i(6, 6), b, 50.0)
	assert_almost_eq(w2.value_at(Vector2(6148, 6148), 50.0), 1.0)
	assert_almost_eq(w2.value_at(Vector2(6156, 6148), 50.0), 128.0 / 255.0)


func test_gomme_efface_et_s_annule():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	var wear := s.simulation.state.wear
	var now := s.simulation.state.clock.minutes
	wear.deposit(Vector2(7004, 7004), 0.8, now)
	wear.deposit(Vector2(7404, 7004), 0.8, now)
	var st := BrushSettings.of(GroundBrush.Mode.PAINT, ChunkData.TRANSPARENT, 64.0)
	st.erase_ground = false
	st.erase_wear = true
	s.begin_stroke(st)
	s.stroke_to(Vector2(7004, 7004))
	s.end_stroke()
	assert_eq(wear.value_at(Vector2(7004, 7004), now), 0.0)
	assert_almost_eq(wear.value_at(Vector2(7404, 7004), now), 0.8)
	assert_true(s.undo())
	assert_almost_eq(wear.value_at(Vector2(7004, 7004), now), 0.8)
	assert_true(s.redo())
	assert_eq(wear.value_at(Vector2(7004, 7004), now), 0.0)
