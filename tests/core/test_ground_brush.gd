extends TestCase


func _world() -> LayerData:
	return layer_world()


func test_peindre_au_centre():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	b.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	var cmd := b.finish()
	var c := w.get_chunk(Vector2i(6, 6))
	assert_true(c.weights_at(128, 128)[c.slot_of("herbe")] > 0.3)
	assert_eq(c.weights_at(0, 0)[c.slot_of(ChunkData.TRANSPARENT)], 1.0)
	cmd.revert()
	assert_null(w.get_chunk(Vector2i(6, 6))) # the chunk did not exist on the layer


func test_trait_a_cheval_sur_deux_blocs():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 128.0, 1.0, 1.0))
	b.stroke_to(Vector2(7 * 1024, 6 * 1024 + 512))
	b.finish()
	assert_false(w.get_chunk(Vector2i(6, 6)).is_blank())
	assert_false(w.get_chunk(Vector2i(7, 6)).is_blank())


func test_bloc_verrouille_ignore():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 128.0, 1.0, 1.0))
	b.stroke_to(Vector2(6 * 1024, 6 * 1024 + 512)) # border with locked (5,6)
	b.finish()
	assert_false(w.is_unlocked(Vector2i(5, 6)))
	assert_false(w.get_chunk(Vector2i(6, 6)).is_blank())


func test_neuvieme_type_sur_un_seul_bloc():
	var w := _world()
	var full := w.ensure_chunk(Vector2i(6, 6))
	for id in ["a", "b", "c", "d", "e", "f", "g"]:
		full.ensure_slot(id)
	var cv := GroundCanvas.new(w, "Peindre")
	var n := [0]
	cv.palette_full.connect(func(): n[0] += 1)
	var b := GroundBrush.new(cv, BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 128.0, 1.0, 1.0))
	b.stroke_to(Vector2(7 * 1024 - 10, 6 * 1024 + 300))
	b.stroke_to(Vector2(7 * 1024 - 10, 6 * 1024 + 700))
	b.finish()
	assert_eq(n[0], 1)
	assert_eq(full.slot_of("herbe"), -1)
	assert_false(w.get_chunk(Vector2i(7, 6)).is_blank())


func test_peindre_un_bloc_intact_le_rend_retouche_et_annuler_restaure():
	var w := _world()
	var g := TerrainGenerator.new(1, GenerationRules.load_from_file())
	var cv := GroundCanvas.new(w, "Générer")
	cv.set_generator(g)
	cv.write_generated(Vector2i(6, 6))
	cv.finish()
	var cv2 := GroundCanvas.new(w, "Peindre")
	cv2.set_generator(g)
	var b := GroundBrush.new(cv2, BrushSettings.of(GroundBrush.Mode.PAINT, "sable", 64.0, 1.0, 1.0))
	b.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	var cmd := b.finish()
	assert_false(w.get_chunk(Vector2i(6, 6)).genere_intact)
	cmd.revert()
	assert_true(w.get_chunk(Vector2i(6, 6)).genere_intact)


func test_adoucir_reduit_un_bord_net():
	var w := _world()
	var p := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 200.0, 1.0, 1.0))
	for i in 6:
		p.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 512))
	p.finish()
	var c := w.get_chunk(Vector2i(6, 6))
	var before := c.weights_at(100, 128)[c.slot_of("herbe")] # just outside the hard edge
	var s := GroundBrush.new(GroundCanvas.new(w, "Adoucir"), BrushSettings.of(GroundBrush.Mode.SMOOTH, "", 200.0, 0.0, 1.0))
	for i in 4:
		s.stroke_to(Vector2(6 * 1024 + 300 + 100, 6 * 1024 + 512))
	s.finish()
	assert_true(c.weights_at(100, 128)[c.slot_of("herbe")] > before)


func test_sommes_toujours_255():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "terre", 300.0, 0.2, 0.6))
	for i in 10:
		b.stroke_to(Vector2(6 * 1024 + 50 * i, 6 * 1024 + 400))
	b.finish()
	var s2 := GroundBrush.new(GroundCanvas.new(w, "Adoucir"), BrushSettings.of(GroundBrush.Mode.SMOOTH, "", 300.0, 0.0, 1.0))
	s2.stroke_to(Vector2(6 * 1024 + 200, 6 * 1024 + 400))
	s2.finish()
	var bytes := w.get_chunk(Vector2i(6, 6)).read_bytes()
	for t in [0, 1000, 30000, 65535, 25 * 256 + 50, 100 * 256 + 40]:
		var s := 0
		for slot in 8:
			s += bytes[slot / 4][t * 4 + slot % 4]
		assert_eq(s, 255, str(t))


func test_touches_espacees_dun_quart_du_rayon():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 80.0, 1.0, 1.0))
	b.stroke_to(Vector2(6 * 1024, 6 * 1024 + 100))
	b.stroke_to(Vector2(6 * 1024 + 100, 6 * 1024 + 100)) # radius 40 → spacing 10 → 10 more dabs
	assert_eq(b.pending(), 11)
	b.finish()


func test_gomme_vide_le_bloc_et_le_retire_du_calque():
	var l := _world()
	var p := GroundBrush.new(GroundCanvas.new(l, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	p.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	p.finish()
	assert_not_null(l.get_chunk(Vector2i(6, 6)))
	var e := GroundBrush.new(GroundCanvas.new(l, "Gommer"), BrushSettings.of(GroundBrush.Mode.PAINT, ChunkData.TRANSPARENT, 200.0, 1.0, 1.0))
	for i in 30:
		e.stroke_to(Vector2(6 * 1024 + 512 + (i % 2) * 20, 6 * 1024 + 512))
	var cmd := e.finish()
	assert_null(l.get_chunk(Vector2i(6, 6)))
	cmd.revert()
	assert_not_null(l.get_chunk(Vector2i(6, 6)))
	assert_false(l.get_chunk(Vector2i(6, 6)).is_blank())
	cmd.apply()
	assert_null(l.get_chunk(Vector2i(6, 6)))


## Guards against lag on fast strokes: 40 dabs of the largest brush must fit in a few frames.
func test_quarante_touches_de_512_en_moins_de_150_ms():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "terre", 512.0, 0.3, 0.5))
	b.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 500))
	b.stroke_to(Vector2(6 * 1024 + 300 + 64 * 39, 6 * 1024 + 500)) # spacing 64 → 40 dabs
	assert_eq(b.pending(), 40)
	var t := Time.get_ticks_usec()
	b.process(10_000_000)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	assert_true(ms < 150.0, "40 touches de 512 en %.0f ms" % ms)
	b.finish()


## Same guard for smoothing, over a painted patch (several types in each texel).
func test_quarante_touches_adoucir_de_512_en_moins_de_200_ms():
	var w := _world()
	var p := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "terre", 512.0, 0.0, 0.5))
	p.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 500))
	p.stroke_to(Vector2(6 * 1024 + 300 + 64 * 39, 6 * 1024 + 500))
	p.finish()
	var b := GroundBrush.new(GroundCanvas.new(w, "Adoucir"), BrushSettings.of(GroundBrush.Mode.SMOOTH, "", 512.0, 0.3, 0.5))
	b.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 560))
	b.stroke_to(Vector2(6 * 1024 + 300 + 64 * 39, 6 * 1024 + 560))
	assert_eq(b.pending(), 40)
	var t := Time.get_ticks_usec()
	b.process(10_000_000)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	assert_true(ms < 200.0, "40 touches d'adoucissement de 512 en %.0f ms" % ms)
	b.finish()


## A diagonal stroke must not cost the area of its bounding box.
func test_quarante_touches_de_512_en_diagonale_en_moins_de_150_ms():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), BrushSettings.of(GroundBrush.Mode.PAINT, "terre", 512.0, 0.3, 0.5))
	b.stroke_to(Vector2(6 * 1024 + 100, 6 * 1024 + 100))
	b.stroke_to(Vector2(6 * 1024 + 100, 6 * 1024 + 100) + Vector2.ONE.normalized() * (64 * 39 + 0.5))
	assert_eq(b.pending(), 40)
	var t := Time.get_ticks_usec()
	b.process(10_000_000)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	assert_true(ms < 150.0, "40 touches de 512 en diagonale en %.0f ms" % ms)
	b.finish()
