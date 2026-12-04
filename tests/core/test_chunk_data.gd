extends TestCase


func test_bloc_vierge_est_entierement_du_type_donne():
	var c := ChunkData.create_blank(Vector2i(3, 4), "herbe")
	assert_eq(c.coord, Vector2i(3, 4))
	assert_eq(c.palette, PackedStringArray(["herbe"]))
	assert_eq(c.ground.size(), 2)
	assert_eq(c.ground[0].get_size(), Vector2i(256, 256))
	assert_eq(c.ground[1].get_size(), Vector2i(256, 256))
	var w := c.weights_at(0, 0)
	assert_eq(w.size(), 8)
	assert_eq(w[0], 1.0)
	for i in range(1, 8):
		assert_eq(w[i], 0.0)
	assert_eq(c.weights_at(255, 255)[0], 1.0)


func test_egalite_detecte_une_difference_de_pixel():
	var a := ChunkData.create_blank(Vector2i(0, 0), "herbe")
	var b := ChunkData.create_blank(Vector2i(0, 0), "herbe")
	assert_true(a.is_equal(b))
	b.ground[1].set_pixel(10, 10, Color(0, 0, 0, 1))
	assert_false(a.is_equal(b))


func test_egalite_detecte_palette_et_coordonnees():
	var a := ChunkData.create_blank(Vector2i(0, 0), "herbe")
	assert_false(a.is_equal(ChunkData.create_blank(Vector2i(1, 0), "herbe")))
	assert_false(a.is_equal(ChunkData.create_blank(Vector2i(0, 0), "terre")))


func test_slots_et_nettoyage():
	var c := ChunkData.create_blank(Vector2i(6, 6), ChunkData.TRANSPARENT)
	assert_eq(c.ensure_slot("herbe"), 1)
	assert_eq(c.ensure_slot("herbe"), 1)
	for id in ["a", "b", "c", "d", "e", "f"]:
		c.ensure_slot(id)
	assert_eq(c.ensure_slot("g"), -1)
	c.free_unused_slots()
	assert_eq(c.palette, PackedStringArray([ChunkData.TRANSPARENT]))
	assert_true(c.is_blank())


func test_nettoyage_compacte_les_canaux():
	var c := ChunkData.create_blank(Vector2i(0, 0), ChunkData.TRANSPARENT)
	for id in ["a", "b", "c", "d", "e"]:
		c.ensure_slot(id)
	var b := c.read_bytes()
	b[0][ChunkData.byte_index(3, 4, 0)] = 0
	b[1][ChunkData.byte_index(3, 4, 5)] = 255 # "e" (slot 5) gets texel (3,4)
	c.write_bytes(b)
	c.free_unused_slots()
	assert_eq(c.palette, PackedStringArray([ChunkData.TRANSPARENT, "e"]))
	assert_eq(c.weights_at(3, 4)[1], 1.0)
	assert_false(c.is_blank())


func test_genere_intact_compte_dans_legalite():
	var a := ChunkData.create_blank(Vector2i(0, 0), "vierge")
	var b := ChunkData.create_blank(Vector2i(0, 0), "vierge")
	assert_true(a.is_equal(b))
	b.genere_intact = true
	assert_false(a.is_equal(b))
