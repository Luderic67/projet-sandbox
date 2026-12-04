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


func _trace_at(s: WorldSession, tx: int, ty: int, c := Vector2i(6, 6)) -> Color:
	var d := s.active_layer().get_details(c)
	if d == null or d.trace == null:
		return Color(0, 0, 0, 0)
	return d.trace.get_pixel(tx, ty)


func test_trace_du_trait_pour_les_pas():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("", ["pas"], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 512))
	s.stroke_to(Vector2(6 * 1024 + 700, 6 * 1024 + 512))
	s.end_stroke()
	# Texel (125, 131): centre (502, 526) in the chunk, 202 along the stroke, 14 to its left.
	var t := _trace_at(s, 125, 131)
	assert_eq(t.a8, 255)
	assert_eq(t.r8, 0)
	assert_eq(t.g8, 128 + 56)
	assert_eq(t.b8, (202 % 64) * 4)
	assert_eq(_trace_at(s, 125, 125).g8, 128 - 4 * 10) # centre y 502: 10 to the right
	s.undo()
	var l := s.active_layer()
	assert_true(l == null or l.get_details(Vector2i(6, 6)) == null)
	s.redo()
	assert_eq(_trace_at(s, 125, 131).a8, 255)


func test_pas_de_trace_sans_detail_qui_suit_le_trait():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("", ["fleurs"], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 512))
	s.stroke_to(Vector2(6 * 1024 + 700, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(s.active_layer().get_details(Vector2i(6, 6)).trace, null)


func test_gomme_efface_la_trace_sans_pas():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.begin_stroke(_settings("", ["pas", "fleurs"], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 512))
	s.stroke_to(Vector2(6 * 1024 + 700, 6 * 1024 + 512))
	s.end_stroke()
	var g := _settings(ChunkData.TRANSPARENT, [], 1.0)
	g.erase_ground = false
	g.erase_ids = PackedStringArray(["pas"])
	g.diameter = 64.0
	for i in 20:
		s.begin_stroke(g)
		s.stroke_to(Vector2(6 * 1024 + 400, 6 * 1024 + 512))
		s.end_stroke()
	assert_eq(_details_at(s, 100, 128, "pas"), 0)
	assert_eq(_trace_at(s, 100, 128).a8, 0) # no step left here
	assert_eq(_trace_at(s, 150, 128).a8, 255) # steps remain there
	assert_eq(_details_at(s, 100, 128, "fleurs") >> 1, 127)


func test_trace_du_pinceau_egale_strokemath_sur_un_trait_en_biais():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var o := Vector2(6 * 1024, 6 * 1024)
	var pts := [o + Vector2(200, 300), o + Vector2(600, 700), o + Vector2(900, 500)]
	s.begin_stroke(_settings("", ["sabots"], 1.0))
	var m := StrokeMath.new()
	for p in pts:
		s.stroke_to(p)
		m.add_point(p)
	s.end_stroke()
	var checked := 0
	for ty in range(0, 256, 5):
		for tx in range(0, 256, 5):
			var centre := o + Vector2(tx + 0.5, ty + 0.5) * 4.0
			var r := m.nearest(centre)
			if r["dist"] > 64.0 * 0.9: # inside the brush radius (128 / 2), away from its edge
				continue
			var want := StrokeMath.encode(r["angle"], r["across"], r["along"])
			var got := _trace_at(s, tx, ty)
			assert_eq([got.r8, got.g8, got.b8, got.a8], [want.r8, want.g8, want.b8, 255], "texel %d, %d" % [tx, ty])
			checked += 1
	assert_true(checked > 50)
