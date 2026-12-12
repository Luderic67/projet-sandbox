extends TestCase
## Generated chunks and the new ocean world (ADR-0022 §6 and §7).


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _mid(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * WorldData.CHUNK_SIZE


func test_bloc_genere_est_une_terre_avec_des_plages():
	var s := _session()
	var c := Vector2i(6, 6)
	assert_true(s.generate_at(_mid(c)))
	assert_almost_eq(HeightMath.at(s.world, _mid(c)), float(HeightMath.LAND))
	var h := s.world.get_height(c)
	for i in 256: # ocean on the locked sides and on the two plain ocean ones
		assert_true(h.value(0, i) < HeightMath.SEA and h.value(i, 0) < HeightMath.SEA)
		assert_true(h.value(255, i) < HeightMath.SEA)
	assert_true(s.undo())
	assert_eq(s.world.get_height(c).data.count(HeightMath.OCEAN), 65536)


func test_pas_de_plage_entre_deux_blocs_generes():
	var s := _session()
	var a := Vector2i(6, 6)
	var b := Vector2i(6, 7)
	s.generate_at(_mid(a))
	s.generate_at(_mid(b))
	var edge := Vector2(_mid(a).x, 7 * 1024.0)
	for d in [-60, -8, 8, 60]:
		assert_almost_eq(HeightMath.at(s.world, edge + Vector2(0, d)), float(HeightMath.LAND))
	var ha := s.world.get_height(a)
	var hb := s.world.get_height(b)
	var worst := 0
	for x in 256:
		worst = maxi(worst, absi(ha.value(x, 255) - hb.value(x, 0)))
	assert_true(worst <= 6, "marche de %d à la jonction" % worst)
	assert_true(s.undo())
	assert_true(HeightMath.is_water(s.world, edge + Vector2(0, -4)))


func test_hauteur_retouchee_gardee_quand_le_voisin_est_genere():
	var s := _session()
	s.generate_at(_mid(Vector2i(6, 6)))
	var lake := _mid(Vector2i(6, 6))
	dig(s, [lake], 200)
	s.generate_at(_mid(Vector2i(6, 7)))
	assert_true(HeightMath.is_water(s.world, lake))


func test_generation_deterministe():
	var out := []
	for k in 2:
		var s := _session()
		s.generate_at(_mid(Vector2i(6, 6)))
		out.append(s.world.get_height(Vector2i(6, 6)).bytes())
	assert_true(out[0] == out[1])


func test_monde_vierge_a_une_ile_d_herbe_au_centre():
	var s := _session()
	assert_eq(s.world.layers.size(), 1)
	assert_eq(s.active_layer().name, "Calque 1")
	var p := Island.centre()
	assert_true(HeightMath.at(s.world, p) >= HeightMath.FULL)
	var w := s.active_layer().get_chunk(WorldData.chunk_coord_at(p + Vector2(20, 20)))
	assert_eq(w.palette[0], "herbe")
	assert_almost_eq(w.weights_at(5, 5)[0], 1.0)
	assert_true(HeightMath.is_water(s.world, p + Vector2(700, 0)))
