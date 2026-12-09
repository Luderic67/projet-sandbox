extends TestCase


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.decor_seed(7)
	s.add_layer("A")
	return s


func _rock() -> DecorItem:
	var it := DecorItem.new()
	it.type_id = "rocher"
	return it


func _river_and_road(s: WorldSession) -> void:
	var r := s.new_trace("riviere", Vector2(7000, 6400))
	s.add_trace_point(r, Vector2(7000, 7600))
	var p := s.new_trace("route", Vector2(6600, 7000))
	s.add_trace_point(p, Vector2(7400, 7000))
	s.select_trace(-1)


func test_poser_sur_l_eau_refuse_avec_le_message():
	var s := _session()
	_river_and_road(s)
	var msgs := []
	s.notice.connect(func(m: String): msgs.append(m))
	assert_false(s.place_decor(_rock(), Vector2(7005, 6600)))
	assert_false(s.place_decor(_rock(), Vector2(6700, 7005)))
	assert_eq(msgs, [WorldSession.MSG_DECOR_ON_WATER, WorldSession.MSG_DECOR_ON_WATER])
	assert_eq(WorldSession.MSG_DECOR_ON_WATER, "Pas de décor sur l'eau ni sur un chemin.")
	assert_true(s.place_decor(_rock(), Vector2(6700, 7200)))


func test_poser_sur_un_pont_refuse():
	var s := _session()
	_river_and_road(s)
	assert_false(s.place_decor(_rock(), Vector2(7040, 7000)))


func test_poser_sur_un_lac_refuse():
	var s := _session()
	s.begin_water_stroke(200, false)
	s.water_stroke_to(Vector2(7000, 7000))
	s.end_water_stroke()
	assert_false(s.place_decor(_rock(), Vector2(7000, 7000)))


func test_pinceau_de_decor_saute_l_eau_et_les_chemins():
	var s := _session()
	_river_and_road(s)
	var st := DecorSettings.of(PackedStringArray(["rocher"]))
	st.diametre = 400
	st.densite = 1.0
	st.espacement = 10
	s.begin_decor_stroke(st)
	s.decor_stroke_to(Vector2(7000, 7000))
	s.end_decor_stroke()
	var l := s.active_layer()
	assert_true(l.decor.count() > 50)
	for it in l.decor.all():
		assert_false(s.trace_space.blocks_decor(it.pos, 0.0), "décor en %s" % it.pos)


func test_generation_evite_l_eau():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6200, 6500))
	s.add_trace_point(r, Vector2(7100, 6500))
	s.begin_trace_drag(r, 0, TraceDrag.WIDTH)
	s.trace_drag_to(Vector2(6200, 6580))
	s.end_trace_drag()
	assert_true(s.generate_at(Vector2(6500, 6500)))
	var l := s.active_layer()
	assert_true(l.decor.count() > 0)
	for it in l.decor.all():
		assert_false(s.trace_space.water_at(it.pos), "décor en %s" % it.pos)
