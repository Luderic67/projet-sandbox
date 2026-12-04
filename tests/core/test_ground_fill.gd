extends TestCase


func test_remplit_la_zone_continue_seulement():
	var w := layer_world()
	# herbe island tx/ty 50..80 in chunk (6,6), surrounded by transparent
	var cv := GroundCanvas.new(w, "prep")
	var slot := cv.ensure_slot(Vector2i(6, 6), "herbe")
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	for ty in range(50, 81):
		for tx in range(50, 81):
			b[0][ChunkData.byte_index(tx, ty, 0)] = 0
			b[0][ChunkData.byte_index(tx, ty, slot)] = 255
	cv.mark_dirty(Vector2i(6, 6), Rect2i(50, 50, 31, 31))
	cv.finish()
	var f := GroundFill.new(GroundCanvas.new(w, "Remplir"), Vector2(6 * 1024 + 260, 6 * 1024 + 260), BrushSettings.of(GroundBrush.Mode.PAINT, "sable"), 0.5)
	while not f.step(1000000):
		pass
	f.finish()
	var c := w.get_chunk(Vector2i(6, 6))
	assert_eq(c.weights_at(65, 65)[c.slot_of("sable")], 1.0) # inside the island
	assert_eq(c.weights_at(10, 10)[c.slot_of(ChunkData.TRANSPARENT)], 1.0) # outside stays slate
	assert_eq(c.slot_of("herbe"), -1) # fully replaced, slot freed
	assert_false(w.is_unlocked(Vector2i(5, 6)))


func test_traverse_les_blocs():
	var w := layer_world()
	var f := GroundFill.new(GroundCanvas.new(w, "Remplir"), Vector2(6 * 1024 + 5, 6 * 1024 + 5), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	var t0 := Time.get_ticks_msec()
	while not f.step(1000000):
		pass
	print("  remplissage 4×4 blocs : %d ms" % (Time.get_ticks_msec() - t0))
	f.finish()
	for c in w.world().unlocked_coords():
		assert_eq(w.get_chunk(c).palette, PackedStringArray(["terre"]))


func test_par_tranches_identique_a_dun_coup():
	var a := layer_world()
	var b := layer_world()
	var fa := GroundFill.new(GroundCanvas.new(a, "R"), Vector2(6500, 6500), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	while not fa.step(1000000):
		pass
	fa.finish()
	var fb := GroundFill.new(GroundCanvas.new(b, "R"), Vector2(6500, 6500), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	var steps := 0
	while not fb.step(200):
		steps += 1
	fb.finish()
	assert_true(steps > 3)
	for c in a.world().unlocked_coords():
		assert_true(a.get_chunk(c).is_equal(b.get_chunk(c)))


func test_annuler_en_cours_restaure():
	var w := layer_world()
	var f := GroundFill.new(GroundCanvas.new(w, "R"), Vector2(6500, 6500), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	f.step(500)
	assert_true(f.progress() > 0.0 and f.progress() < 1.0)
	f.cancel()
	for c in w.world().unlocked_coords():
		assert_null(w.get_chunk(c)) # created on demand, removed by the cancel


func test_meme_type_ou_bloc_verrouille_ne_fait_rien():
	var w := layer_world()
	var f := GroundFill.new(GroundCanvas.new(w, "R"), Vector2(6500, 6500), BrushSettings.of(GroundBrush.Mode.PAINT, ChunkData.TRANSPARENT), 0.5)
	assert_true(f.step(1000))
	assert_null(f.finish())
	var g := GroundFill.new(GroundCanvas.new(w, "R"), Vector2(100, 100), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	assert_true(g.step(1000))
	assert_null(g.finish())
	assert_eq(g.progress(), 1.0)
