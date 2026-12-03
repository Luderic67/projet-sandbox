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
