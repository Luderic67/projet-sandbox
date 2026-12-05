extends TestCase


const O := 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.decor_seed(11)
	s.add_layer("A")
	return s


func _settings(ids: Array, densite := 1.0, espacement := 40.0) -> DecorSettings:
	var st := DecorSettings.of(PackedStringArray(ids))
	st.densite = densite
	st.espacement = espacement
	st.diametre = 256.0
	return st


func _stroke(s: WorldSession, st: DecorSettings, pts: Array) -> void:
	s.begin_decor_stroke(st)
	for p in pts:
		s.decor_stroke_to(p)
	s.end_decor_stroke()


func _min_distance(l: LayerData) -> float:
	var items := l.decor.all()
	var best := INF
	for i in items.size():
		for j in range(i + 1, items.size()):
			best = minf(best, items[i].pos.distance_to(items[j].pos))
	return best


const LINE := [Vector2(6.3, 7.5) * O, Vector2(7.0, 7.5) * O, Vector2(7.7, 7.6) * O]


func test_espacement_respecte_meme_en_repassant():
	var s := _session()
	_stroke(s, _settings(["chene", "buisson"]), LINE)
	var l := s.active_layer()
	assert_true(l.decor.count() > 20, "le trait pose des éléments (%d)" % l.decor.count())
	assert_true(_min_distance(l) >= 40.0 - 1e-3, "espacement %.1f" % _min_distance(l))
	var n := l.decor.count()
	_stroke(s, _settings(["chene", "buisson"]), LINE)
	assert_true(_min_distance(l) >= 40.0 - 1e-3, "espacement après un second passage %.1f" % _min_distance(l))
	assert_true(l.decor.count() >= n)


func test_densite():
	var a := _session()
	_stroke(a, _settings(["buisson"], 1.0), LINE)
	var b := _session()
	_stroke(b, _settings(["buisson"], 0.3), LINE)
	var dense := a.active_layer().decor.count()
	var sparse := b.active_layer().decor.count()
	assert_true(dense >= 2 * sparse, "densité 1 : %d, densité 0,3 : %d" % [dense, sparse])
	assert_true(sparse > 0)


func test_rien_sur_un_bloc_verrouille_et_une_etape():
	var s := _session()
	var steps := s.history._undo.size()
	# From the start area (chunk 6) into the locked chunk 5.
	_stroke(s, _settings(["rocher"]), [Vector2(6.2, 7.0) * O, Vector2(5.5, 7.0) * O])
	var l := s.active_layer()
	assert_true(l.decor.count() > 0)
	for it in l.decor.all():
		assert_true(s.world.is_unlocked(WorldData.chunk_coord_at(it.pos)), str(it.pos))
	assert_eq(s.history._undo.size(), steps + 1)
	assert_eq(s.history._undo[-1].label(), "Pinceau de décor")
	assert_true(s.undo())
	assert_eq(l.decor.count(), 0)


func test_sans_type_coche_rien_ne_commence():
	var s := _session()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	s.begin_decor_stroke(DecorSettings.of(PackedStringArray()))
	assert_false(s.is_busy())
	assert_eq(notices, [WorldSession.MSG_NO_DECOR_TYPE])


func test_occupe_pendant_le_trait():
	var s := _session()
	s.begin_decor_stroke(_settings(["chene"]))
	assert_true(s.is_busy())
	s.end_decor_stroke()
	assert_false(s.is_busy())


func _eraser(diameter: float, ids: Array, ground := false) -> BrushSettings:
	var b := BrushSettings.of(GroundBrush.Mode.PAINT, ChunkData.TRANSPARENT, diameter, 0.3, 1.0)
	b.erase_ground = ground
	b.erase_decor = true
	b.erase_decor_ids = PackedStringArray(ids)
	return b


func test_gomme_limitee_a_certains_types():
	var s := _session()
	_stroke(s, _settings(["chene", "rocher"]), LINE)
	var l := s.active_layer()
	var oaks := l.decor.all().filter(func(it): return it.type_id == "chene").size()
	assert_true(oaks > 0)
	s.begin_stroke(_eraser(512.0, ["rocher"]))
	for p in LINE:
		s.stroke_to(p)
	s.end_stroke()
	var left := l.decor.all()
	assert_eq(left.filter(func(it): return it.type_id == "rocher").size(), 0)
	assert_eq(left.filter(func(it): return it.type_id == "chene").size(), oaks)
	assert_true(s.undo())
	assert_true(l.decor.all().filter(func(it): return it.type_id == "rocher").size() > 0)


func test_gomme_sol_et_decor_en_une_etape():
	var s := _session()
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 512.0, 1.0, 1.0))
	for p in LINE:
		s.stroke_to(p)
	s.end_stroke()
	_stroke(s, _settings(["buisson"]), LINE)
	var l := s.active_layer()
	var n := l.decor.count()
	var steps := s.history._undo.size()
	s.begin_stroke(_eraser(512.0, ["buisson"], true))
	for p in LINE:
		s.stroke_to(p)
	s.end_stroke()
	assert_eq(l.decor.count(), 0)
	assert_eq(s.history._undo.size(), steps + 1)
	assert_true(s.undo())
	assert_eq(l.decor.count(), n)
	assert_eq(s.history._undo.size(), steps)


func test_gomme_sans_decor_ne_touche_pas_au_decor():
	var s := _session()
	_stroke(s, _settings(["buisson"]), LINE)
	var l := s.active_layer()
	var n := l.decor.count()
	var b := _eraser(512.0, ["buisson"], true)
	b.erase_decor = false
	s.begin_stroke(b)
	for p in LINE:
		s.stroke_to(p)
	s.end_stroke()
	assert_eq(l.decor.count(), n)


func test_foret_dense_sur_quatre_blocs_reste_rapide():
	# Density 1, spacing 40 on 2 × 2 blocks (about 1 800 elements): the spacing checks must stay local.
	var s := _session()
	var st := _settings(["chene", "buisson"])
	st.diametre = 512.0
	var t0 := Time.get_ticks_msec()
	s.begin_decor_stroke(st)
	var y := 6.0 * O + 180.0
	var k := 0
	while y < 8.0 * O:
		s.decor_stroke_to(Vector2(6.0 * O + 180.0 if k % 2 == 0 else 8.0 * O - 180.0, y))
		s.decor_stroke_to(Vector2(8.0 * O - 180.0 if k % 2 == 0 else 6.0 * O + 180.0, y))
		y += 360.0
		k += 1
	s.end_decor_stroke()
	var ms := Time.get_ticks_msec() - t0
	var n := s.active_layer().decor.count()
	print("forêt dense 2 × 2 blocs : %d éléments en %d ms" % [n, ms])
	assert_true(n > 1200, "forêt dense : %d" % n)
	assert_true(ms < 500, "posée en %d ms" % ms)
	assert_true(_min_distance(s.active_layer()) >= 40.0 - 1e-3)
