extends TestCase


func test_nouveau_monde_debloque_4x4_au_centre():
	var w := WorldData.create_new("Brumeval", 42, "herbe")
	assert_eq(w.world_name, "Brumeval")
	assert_eq(w.world_seed, 42)
	assert_eq(w.unlocked_coords().size(), 16)
	assert_true(w.is_unlocked(Vector2i(6, 6)))
	assert_true(w.is_unlocked(Vector2i(9, 9)))
	assert_false(w.is_unlocked(Vector2i(5, 6)))
	assert_false(w.is_unlocked(Vector2i(10, 9)))
	assert_eq(w.world_rect(), Rect2(0, 0, 16384, 16384))


func test_coordonnees_debloquees_sont_triees():
	var w := WorldData.create_new("m", 1, "herbe")
	var coords := w.unlocked_coords()
	assert_eq(coords[0], Vector2i(6, 6))
	assert_eq(coords[1], Vector2i(7, 6))
	assert_eq(coords[15], Vector2i(9, 9))


func test_debloquer_hors_limites_ou_deja_debloque_ne_fait_rien():
	var w := WorldData.create_new("m", 1, "herbe")
	assert_null(w.unlock_chunk(Vector2i(16, 0), "herbe"))
	assert_null(w.unlock_chunk(Vector2i(-1, 3), "herbe"))
	assert_null(w.unlock_chunk(Vector2i(6, 6), "herbe"))
	assert_eq(w.unlocked_coords().size(), 16)
	assert_false(w.can_unlock(Vector2i(6, 6)))
	assert_true(w.can_unlock(Vector2i(0, 0)))


func test_debloquer_puis_verrouiller_emet_les_signaux():
	var w := WorldData.create_new("m", 1, "herbe")
	var events := []
	w.chunk_unlocked.connect(func(c): events.append(["u", c]))
	w.chunk_locked.connect(func(c): events.append(["l", c]))
	assert_not_null(w.unlock_chunk(Vector2i(0, 0), "terre"))
	assert_eq(w.get_chunk(Vector2i(0, 0)).palette, PackedStringArray(["terre"]))
	w.lock_chunk(Vector2i(0, 0))
	w.lock_chunk(Vector2i(0, 0))
	assert_false(w.is_unlocked(Vector2i(0, 0)))
	assert_null(w.get_chunk(Vector2i(0, 0)))
	assert_eq(events, [["u", Vector2i(0, 0)], ["l", Vector2i(0, 0)]])


func test_coordonnees_de_bloc_depuis_une_position():
	assert_eq(WorldData.chunk_coord_at(Vector2(0, 0)), Vector2i(0, 0))
	assert_eq(WorldData.chunk_coord_at(Vector2(1023.9, 1024)), Vector2i(0, 1))
	assert_eq(WorldData.chunk_coord_at(Vector2(-1, -1)), Vector2i(-1, -1))


func test_analyse_de_la_graine():
	assert_eq(WorldData.parse_seed(" 12345 "), 12345)
	assert_eq(WorldData.parse_seed("9007199254740993"), 9007199254740993)
	assert_eq(WorldData.parse_seed("Brumeval"), "Brumeval".hash())
	assert_true(WorldData.parse_seed("") is int)


func test_voisins_dans_les_limites():
	var w := WorldData.create_new("m", 1, "vierge")
	assert_eq(w.neighbors4(Vector2i(6, 6)), [Vector2i(5, 6), Vector2i(7, 6), Vector2i(6, 5), Vector2i(6, 7)])
	assert_eq(w.neighbors4(Vector2i(0, 0)), [Vector2i(1, 0), Vector2i(0, 1)])
