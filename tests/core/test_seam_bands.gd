extends TestCase


func _setup() -> Array: # [world, generator]
	var w := layer_world()
	return [w, TerrainGenerator.new(42, GenerationRules.load_from_file())]


func _generate(w: LayerData, g: TerrainGenerator, c: Vector2i) -> GroundEditCommand:
	var cv := GroundCanvas.new(w, "Générer")
	cv.set_generator(g)
	cv.write_generated(c)
	return cv.finish()


func test_bord_vers_bloc_verrouille_est_transparent():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6))
	var c: ChunkData = s[0].get_chunk(Vector2i(6, 6))
	var v := c.slot_of(ChunkData.TRANSPARENT)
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
	var right: ChunkData = s[0].get_chunk(Vector2i(7, 6))
	assert_true(right == null or right.is_blank()) # absent, or created by (6,6) to carry its edge types
	assert_true(right == null or not right.genere_intact)


func test_voisin_retouche_bord_fondu_vers_sa_rangee():
	var s := _setup()
	var w: LayerData = s[0]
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
	var w: LayerData = s[0]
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
	var w := layer_world()
	var parts: Array[EditCommand] = [UnlockChunkCommand.new(w.world(), Vector2i(0, 0)), UnlockChunkCommand.new(w.world(), Vector2i(1, 0))]
	var cmd := CompositeCommand.new(parts, "Deux")
	cmd.apply()
	assert_true(w.is_unlocked(Vector2i(0, 0)) and w.is_unlocked(Vector2i(1, 0)))
	cmd.revert()
	assert_false(w.is_unlocked(Vector2i(0, 0)) or w.is_unlocked(Vector2i(1, 0)))
	assert_eq(cmd.label(), "Deux")


func _paint_rect(w: LayerData, c: Vector2i, id: String, rect: Rect2i, g: TerrainGenerator = null) -> GroundCanvas:
	var cv := GroundCanvas.new(w, "Peindre")
	if g != null:
		cv.set_generator(g)
	var slot := cv.ensure_slot(c, id)
	var b: Array = cv.bytes_for(c)
	var g0: PackedByteArray = b[0]
	var g1: PackedByteArray = b[1]
	for ty in range(rect.position.y, rect.end.y):
		for tx in range(rect.position.x, rect.end.x):
			for s in 8:
				if s < 4:
					g0[ChunkData.byte_index(tx, ty, s)] = 0
				else:
					g1[ChunkData.byte_index(tx, ty, s)] = 0
			if slot < 4:
				g0[ChunkData.byte_index(tx, ty, slot)] = 255
			else:
				g1[ChunkData.byte_index(tx, ty, slot)] = 255
	b[0] = g0
	b[1] = g1
	cv.mark_dirty(c, rect)
	return cv


func test_trait_au_centre_dun_bloc_retouche_ne_regenere_pas_les_voisins_intacts():
	var s := _setup()
	var w: LayerData = s[0]
	_paint_rect(w, Vector2i(6, 6), "herbe", Rect2i(100, 100, 10, 10), s[1]).finish() # (6,6) retouched
	_generate(w, s[1], Vector2i(7, 6))
	var cv := _paint_rect(w, Vector2i(6, 6), "terre", Rect2i(120, 120, 10, 10), s[1])
	cv.finish()
	assert_false(cv.touched.has(Vector2i(7, 6)))
	var cv2 := _paint_rect(w, Vector2i(6, 6), "terre", Rect2i(250, 120, 6, 10), s[1]) # reaches the right edge
	cv2.finish()
	assert_true(cv2.touched.has(Vector2i(7, 6)))


func test_le_voisin_recoit_les_types_du_bord_pour_eviter_une_couture():
	var w := layer_world()
	_paint_rect(w, Vector2i(6, 6), "sable", Rect2i(255, 10, 1, 10)).finish() # only (6,6)'s last column
	var right := w.get_chunk(Vector2i(7, 6))
	var slot := right.slot_of("sable")
	assert_true(slot >= 0)
	assert_true(right.is_blank())
	var imgs := GroundTextureBuilder.build(w, Vector2i(7, 6))
	assert_eq(imgs[slot / 4].get_pixel(0, 11)[slot % 4], 1.0)
	# Editing the neighbour later keeps that slot while (6,6)'s edge holds sable.
	_paint_rect(w, Vector2i(7, 6), "herbe", Rect2i(100, 100, 5, 5)).finish()
	assert_true(right.slot_of("sable") >= 0)


func test_bande_vers_transparent_si_le_voisin_na_rien_sur_ce_calque():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.generate_at(Vector2(6.5, 6.5) * 1024) # creates « Calque 1 »
	var terrain := s.active_layer()
	var autre := LayerData.new(s.world, s.world.new_layer_id(), "Autre")
	s.world.set_stack([terrain, autre] as Array[LayerData], [] as Array[LayerFolder])
	s.set_active_layer(autre.id)
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "roche", 512.0, 1.0, 1.0))
	for i in 8:
		s.stroke_to(Vector2(7 * 1024 + 128 * i, 6 * 1024 + 512))
	s.end_stroke()
	s.set_active_layer(terrain.id)
	s.generate_at(Vector2(7.5, 6.5) * 1024)
	var ch := terrain.get_chunk(Vector2i(7, 6))
	# right edge (toward (8, 6), empty on this layer): fades to transparent
	var t := ch.slot_of(ChunkData.TRANSPARENT)
	assert_true(t >= 0)
	assert_eq(ch.weights_at(255, 128)[t], 1.0)
	assert_eq(ch.slot_of("vierge"), -1)
	# nothing from the other layer: same chunk as in a world without it
	var s2 := WorldSession.new(tmp_dir())
	s2.new_world("m", "1", WorldSession.Template.VIERGE)
	s2.generate_at(Vector2(6.5, 6.5) * 1024)
	s2.generate_at(Vector2(7.5, 6.5) * 1024)
	assert_true(ch.is_equal(s2.active_layer().get_chunk(Vector2i(7, 6))))


func test_generer_efface_les_details_du_bloc_et_sannule():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var b := BrushSettings.new()
	b.ground_id = "herbe"
	b.detail_ids = PackedStringArray(["fleurs"])
	b.diameter = 128.0
	b.hardness = 1.0
	b.strength = 1.0
	s.begin_stroke(b)
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	var layer := s.active_layer()
	var before := layer.get_details(Vector2i(6, 6)).image.get_data()
	assert_true(s.generate_at(Vector2(6.5, 6.5) * 1024))
	assert_eq(layer.get_details(Vector2i(6, 6)), null)
	s.undo()
	assert_true(layer.get_details(Vector2i(6, 6)) != null)
	assert_eq(layer.get_details(Vector2i(6, 6)).image.get_data(), before)
