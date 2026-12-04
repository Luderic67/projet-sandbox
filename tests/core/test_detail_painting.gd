extends TestCase

const IDS := ["petites_herbes", "fleurs", "cailloux"]


func _settings(ground: String, kinds: Array, strength: float) -> BrushSettings:
	var b := BrushSettings.new()
	b.ground_id = ground
	for k in kinds:
		b.detail_ids.append(IDS[k] if typeof(k) == TYPE_INT else k)
	b.diameter = 128.0
	b.hardness = 1.0
	b.strength = strength
	return b


func _details_at(s: WorldSession, tx: int, ty: int, kind, c := Vector2i(6, 6)) -> int:
	var d := s.active_layer().get_details(c)
	if d == null:
		return 0
	var slot := d.slot_of(IDS[kind] if typeof(kind) == TYPE_INT else kind)
	return 0 if slot < 0 else d.image.get_data()[DetailMath.index(ty * 256 + tx, slot)]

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
	s.begin_stroke(_settings("terre_battue", [], 1.0))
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
	g.erase_ids = PackedStringArray(["fleurs"])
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


const HUIT := ["petites_herbes", "fleurs", "herbes_seches", "herbes_dunes", "mousse", "racines", "algues", "cailloux"]


func test_neuvieme_sorte_refusee_dans_le_bloc_seulement():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("", HUIT, 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(s.active_layer().get_details(Vector2i(6, 6)).palette, PackedStringArray(HUIT))
	var notices: Array[String] = []
	s.notice.connect(func(t: String): notices.append(t))
	s.begin_stroke(_settings("", ["glace"], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.stroke_to(Vector2(7 * 1024 + 512, 6 * 1024 + 512)) # crosses into (7,6)
	s.end_stroke()
	assert_eq(s.active_layer().get_details(Vector2i(6, 6)).palette, PackedStringArray(HUIT))
	assert_eq(_details_at(s, 128, 128, "glace", Vector2i(7, 6)) >> 1, 127)
	assert_eq(notices, ["Ce bloc contient déjà 8 sortes de détails sur ce calque. Gommez-en une pour en peindre une nouvelle."])


func test_annuler_retire_la_palette_creee():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("Détails")
	s.begin_stroke(_settings("", ["sabots", "flaques"], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(s.active_layer().get_details(Vector2i(6, 6)).palette, PackedStringArray(["sabots", "flaques"]))
	s.undo()
	assert_null(s.active_layer().get_details(Vector2i(6, 6)))
	s.redo()
	assert_eq(_details_at(s, 128, 128, "flaques") >> 1, 127)


func test_sorte_entierement_gommee_libere_son_emplacement():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("herbe", [0, 1, 2], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	var g := _settings(ChunkData.TRANSPARENT, [], 1.0)
	g.erase_ground = false
	g.erase_ids = PackedStringArray(["petites_herbes"])
	g.diameter = 512.0
	for i in 20:
		s.begin_stroke(g)
		s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
		s.end_stroke()
	var d := s.active_layer().get_details(Vector2i(6, 6))
	assert_eq(d.palette, PackedStringArray(["fleurs", "cailloux"]))
	assert_eq(_details_at(s, 128, 128, "fleurs") >> 1, 127)
	s.undo()
	assert_eq(s.active_layer().get_details(Vector2i(6, 6)).palette, PackedStringArray(["petites_herbes", "fleurs", "cailloux"]))
