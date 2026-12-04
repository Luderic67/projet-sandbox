extends TestCase


func _settings(ground: String, channels: Array, strength: float) -> BrushSettings:
	var b := BrushSettings.new()
	b.ground_id = ground
	b.detail_channels = PackedInt32Array(channels)
	b.diameter = 128.0
	b.hardness = 1.0
	b.strength = strength
	return b


func _details_at(s: WorldSession, tx: int, ty: int, ch: int) -> int:
	var img := s.active_layer().get_details(Vector2i(6, 6))
	return 0 if img == null else img.get_data()[(ty * 256 + tx) * 4 + ch]


func test_force_vise_une_quantite_sans_la_depasser():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	for i in 5:
		s.begin_stroke(_settings("herbe", [1], 0.3))
		s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
		s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), roundi(0.3 * 127))
	s.begin_stroke(_settings("herbe", [1], 0.1))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), roundi(0.3 * 127))


func test_sol_seul_garde_les_details_du_calque():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("herbe", [1], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	s.begin_stroke(_settings("terre", [], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), 127)


func test_details_sans_sol_et_repartition_uniforme():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var b := _settings("", [2], 1.0)
	b.regular = true
	s.begin_stroke(b)
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	var ch := s.active_layer().get_chunk(Vector2i(6, 6))
	assert_true(ch.is_blank()) # aucun sol peint
	assert_true(DetailMath.regular(_details_at(s, 128, 128, 2)))
	assert_eq(s.history._undo[-1].label(), "Peindre des détails")


func test_gomme_ciblee_et_annulation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("herbe", [0, 1], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	var ch := s.active_layer().get_chunk(Vector2i(6, 6))
	var herbe_avant: float = ch.weights_at(128, 128)[ch.slot_of("herbe")]
	var g := _settings(ChunkData.TRANSPARENT, [], 1.0)
	g.erase_ground = false
	g.erase_channels = PackedInt32Array([1])
	for i in 20:
		s.begin_stroke(g)
		s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
		s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), 0)
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 0)), 127)
	assert_eq(ch.weights_at(128, 128)[ch.slot_of("herbe")], herbe_avant) # sol intact
	for i in 20:
		s.undo()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), 127)


func test_remplissage_applique_les_details_coches():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var b := _settings("herbe", [1], 0.5)
	s.start_fill(Vector2(6600, 6600), b, 0.5)
	while not s.process_fill(1_000_000):
		pass
	assert_eq(DetailMath.density(_details_at(s, 10, 10, 1)), roundi(0.5 * 127))


func test_remplissage_sans_sol_ne_pose_que_les_details():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.start_fill(Vector2(6600, 6600), _settings("", [2], 1.0), 0.5)
	while not s.process_fill(1_000_000):
		pass
	assert_true(s.active_layer().get_chunk(Vector2i(6, 6)).is_blank())
	assert_eq(DetailMath.density(_details_at(s, 10, 10, 2)), 127)
	s.undo()
	assert_eq(s.active_layer(), null)
