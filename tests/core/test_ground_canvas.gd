extends TestCase


func test_canevas_produit_une_commande_exacte():
	var w := WorldData.create_new("m", 1, "vierge")
	var before := w.get_chunk(Vector2i(6, 6)).read_bytes()
	var cv := GroundCanvas.new(w, "Peindre")
	var slot := cv.ensure_slot(Vector2i(6, 6), "herbe")
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	b[0][ChunkData.byte_index(10, 10, 0)] = 0
	b[0][ChunkData.byte_index(10, 10, slot)] = 255
	cv.mark_dirty(Vector2i(6, 6), Rect2i(10, 10, 1, 1))
	var cmd := cv.finish()
	assert_not_null(cmd)
	assert_eq(w.get_chunk(Vector2i(6, 6)).weights_at(10, 10)[1], 1.0)
	cmd.revert()
	assert_eq(w.get_chunk(Vector2i(6, 6)).read_bytes(), before)
	assert_eq(w.get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["vierge"]))
	cmd.apply()
	assert_eq(w.get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["vierge", "herbe"]))


func test_canevas_sans_changement_ne_donne_rien_et_bloc_verrouille_ignore():
	var w := WorldData.create_new("m", 1, "vierge")
	var cv := GroundCanvas.new(w, "x")
	assert_eq(cv.bytes_for(Vector2i(0, 0)), [])
	assert_null(cv.finish())


func test_abort_restaure_tout():
	var w := WorldData.create_new("m", 1, "vierge")
	var ref := w.get_chunk(Vector2i(6, 6)).read_bytes()
	var cv := GroundCanvas.new(w, "x")
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	b[0][0] = 7
	cv.mark_dirty(Vector2i(6, 6), Rect2i(0, 0, 1, 1))
	cv.flush()
	cv.abort()
	assert_eq(w.get_chunk(Vector2i(6, 6)).read_bytes(), ref)


func test_palette_pleine_emise_une_fois():
	var w := WorldData.create_new("m", 1, "vierge")
	var c := w.get_chunk(Vector2i(6, 6))
	for id in ["a", "b", "c", "d", "e", "f", "g"]:
		c.ensure_slot(id)
	var cv := GroundCanvas.new(w, "x")
	var n := [0]
	cv.palette_full.connect(func(): n[0] += 1)
	assert_eq(cv.ensure_slot(Vector2i(6, 6), "h"), -1)
	assert_eq(cv.ensure_slot(Vector2i(6, 6), "h"), -1)
	assert_eq(n[0], 1)
	assert_true(cv.refused.has(Vector2i(6, 6)))


func test_flush_emet_chunk_ground_changed():
	var w := WorldData.create_new("m", 1, "vierge")
	var seen: Array[Vector2i] = []
	w.chunk_ground_changed.connect(func(c): seen.append(c))
	var cv := GroundCanvas.new(w, "x")
	var b: Array = cv.bytes_for(Vector2i(7, 7))
	b[0][0] = 7
	cv.mark_dirty(Vector2i(7, 7), Rect2i(0, 0, 1, 1))
	cv.flush()
	assert_eq(seen, [Vector2i(7, 7)])
	cv.flush()
	assert_eq(seen.size(), 1)
