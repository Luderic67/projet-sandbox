extends TestCase


func _setup() -> Array: # [world, generator]
	var w := WorldData.create_new("m", 42, "vierge")
	return [w, TerrainGenerator.new(42, GenerationRules.load_from_file())]


func _generate(w: WorldData, g: TerrainGenerator, c: Vector2i) -> GroundEditCommand:
	var cv := GroundCanvas.new(w, "Générer")
	cv.set_generator(g)
	cv.write_generated(c)
	return cv.finish()


func test_bord_vers_ardoise_est_vierge():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6))
	var c: ChunkData = s[0].get_chunk(Vector2i(6, 6))
	var v := c.slot_of("vierge")
	assert_true(v >= 0)
	assert_eq(c.weights_at(0, 128)[v], 1.0) # left neighbor (5,6) is locked
	assert_true(c.weights_at(128, 128)[v] < 0.01) # center untouched by bands
	assert_true(c.genere_intact)


func test_ordre_indifferent():
	var a := _setup()
	var b := _setup()
	_generate(a[0], a[1], Vector2i(6, 6))
	_generate(a[0], a[1], Vector2i(7, 6))
	_generate(b[0], b[1], Vector2i(7, 6))
	_generate(b[0], b[1], Vector2i(6, 6))
	assert_true(a[0].get_chunk(Vector2i(6, 6)).is_equal(b[0].get_chunk(Vector2i(6, 6))))
	assert_true(a[0].get_chunk(Vector2i(7, 6)).is_equal(b[0].get_chunk(Vector2i(7, 6))))


func test_pas_de_bande_entre_deux_generes_intacts():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6))
	_generate(s[0], s[1], Vector2i(7, 6))
	var base: ChunkData = s[1].base_chunk(Vector2i(6, 6))
	var c: ChunkData = s[0].get_chunk(Vector2i(6, 6))
	assert_eq(c.weights_at(255, 128)[c.slot_of("herbe")], base.weights_at(255, 128)[base.slot_of("herbe")])


func test_annuler_restaure_bandes_et_statut():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6))
	var src: ChunkData = s[0].get_chunk(Vector2i(6, 6))
	var ref := ChunkData.from_images(Vector2i(6, 6), src.palette.duplicate(), src.ground[0].duplicate(), src.ground[1].duplicate())
	ref.genere_intact = true
	var cmd := _generate(s[0], s[1], Vector2i(7, 6)) # removes (6,6)'s right band
	assert_false(s[0].get_chunk(Vector2i(6, 6)).is_equal(ref))
	cmd.revert()
	assert_true(s[0].get_chunk(Vector2i(6, 6)).is_equal(ref))
	assert_true(s[0].get_chunk(Vector2i(7, 6)).is_blank())
	assert_false(s[0].get_chunk(Vector2i(7, 6)).genere_intact)


func test_voisin_retouche_bord_fondu_vers_sa_rangee():
	var s := _setup()
	var w: WorldData = s[0]
	# Paint (5,6)... locked; use (7,6): paint its left column in sable by hand.
	var cv := GroundCanvas.new(w, "Peindre")
	var slot := cv.ensure_slot(Vector2i(7, 6), "sable")
	var b: Array = cv.bytes_for(Vector2i(7, 6))
	for y in 256:
		b[0][ChunkData.byte_index(0, y, 0)] = 0
		b[0][ChunkData.byte_index(0, y, slot)] = 255
	cv.mark_dirty(Vector2i(7, 6), Rect2i(0, 0, 1, 256))
	cv.finish()
	_generate(w, s[1], Vector2i(6, 6))
	var c := w.get_chunk(Vector2i(6, 6))
	assert_eq(c.weights_at(255, 100)[c.slot_of("sable")], 1.0)
	assert_eq(w.get_chunk(Vector2i(7, 6)).weights_at(0, 100)[w.get_chunk(Vector2i(7, 6)).slot_of("sable")], 1.0)


func test_ecriture_doutil_retire_le_statut_intact():
	var s := _setup()
	var w: WorldData = s[0]
	_generate(w, s[1], Vector2i(6, 6))
	var cv := GroundCanvas.new(w, "Peindre")
	cv.set_generator(s[1])
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	b[0][ChunkData.byte_index(128, 128, 0)] = b[0][ChunkData.byte_index(128, 128, 0)]
	cv.mark_dirty(Vector2i(6, 6), Rect2i(128, 128, 1, 1))
	var cmd := cv.finish()
	assert_false(w.get_chunk(Vector2i(6, 6)).genere_intact)
	cmd.revert()
	assert_true(w.get_chunk(Vector2i(6, 6)).genere_intact)


func test_composite_applique_et_defait_dans_lordre():
	var w := WorldData.create_new("m", 1, "vierge")
	var parts: Array[EditCommand] = [UnlockChunkCommand.new(w, Vector2i(0, 0), "vierge"), UnlockChunkCommand.new(w, Vector2i(1, 0), "vierge")]
	var cmd := CompositeCommand.new(parts, "Deux")
	cmd.apply()
	assert_true(w.is_unlocked(Vector2i(0, 0)) and w.is_unlocked(Vector2i(1, 0)))
	cmd.revert()
	assert_false(w.is_unlocked(Vector2i(0, 0)) or w.is_unlocked(Vector2i(1, 0)))
	assert_eq(cmd.label(), "Deux")
