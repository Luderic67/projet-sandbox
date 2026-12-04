extends TestCase


func _gen(world_seed := 42) -> TerrainGenerator:
	return TerrainGenerator.new(world_seed, GenerationRules.load_from_file())


func test_meme_graine_meme_bloc():
	assert_true(_gen().base_chunk(Vector2i(3, 9)).is_equal(_gen().base_chunk(Vector2i(3, 9))))
	assert_false(_gen(42).base_chunk(Vector2i(3, 9)).is_equal(_gen(43).base_chunk(Vector2i(3, 9))))


func test_continuite_entre_blocs():
	var g := _gen()
	var both := g.base_rect_values(Rect2i(256 * 6, 256 * 6, 512, 256))
	var left := g.base_rect_values(Rect2i(256 * 6, 256 * 6, 256, 256))
	var right := g.base_rect_values(Rect2i(256 * 7, 256 * 6, 256, 256))
	for layer in both.size():
		assert_eq(both[layer][255], left[layer][255])
		assert_eq(both[layer][256], right[layer][0])


func test_palette_et_somme():
	var c := _gen().base_chunk(Vector2i(6, 6))
	assert_eq(c.palette, PackedStringArray(["herbe", "terre_battue", "roche", "boue_retournee"]))
	assert_true(c.genere_intact)
	var w := c.weights_at(100, 37)
	var s := 0.0
	for v in w:
		s += v
	assert_true(absf(s - 1.0) < 0.001)


func test_regles_invalides():
	var r := GenerationRules.new()
	r.load_from_string('{"base":"herbe","layers":[{"ground":"terre"}]}')
	assert_true(r.errors.size() > 0)
	assert_eq(r.layers.size(), 0)


func test_regles_par_defaut_valides():
	var r := GenerationRules.load_from_file()
	assert_eq(r.errors.size(), 0)
	assert_eq(r.base, "herbe")
	assert_eq(r.band_texels, 16)
	assert_eq(r.layers.size(), 3)


func test_le_bloc_rendu_est_une_copie():
	var g := _gen()
	var a := g.base_chunk(Vector2i(6, 6))
	a.ground[0].set_pixel(0, 0, Color(0, 0, 0, 0))
	assert_false(a.is_equal(g.base_chunk(Vector2i(6, 6))))
