extends TestCase


func test_masque_des_blocs_debloques_au_depart():
	var w := WorldData.create_new("m", 1)
	var m := BorderMask.new()
	m.bind(w)
	for y in WorldData.MAX_CHUNKS:
		for x in WorldData.MAX_CHUNKS:
			var c := Vector2i(x, y)
			assert_eq(m.value_at(c), 255 if w.is_unlocked(c) else 0)


func test_masque_suit_un_deblocage():
	var w := WorldData.create_new("m", 1)
	var m := BorderMask.new()
	m.bind(w)
	var c: Vector2i = w.unlocked_coords()[0] + Vector2i(-1, 0)
	assert_eq(m.value_at(c), 0)
	assert_true(w.unlock_chunk(c))
	assert_eq(m.value_at(c), 255)


func test_masque_suit_un_reverrouillage():
	var w := WorldData.create_new("m", 1)
	var m := BorderMask.new()
	m.bind(w)
	var c: Vector2i = w.unlocked_coords()[0]
	w.lock_chunk(c)
	assert_eq(m.value_at(c), 0)


func test_masque_change_de_monde():
	var w1 := WorldData.create_new("a", 1)
	var w2 := WorldData.create_new("b", 2)
	var m := BorderMask.new()
	m.bind(w1)
	m.bind(w2)
	var far := Vector2i(0, 0)
	w1.add_unlocked(far)
	w1.chunk_unlocked.emit(far)
	assert_eq(m.value_at(far), 0)


func test_texture_garde_sa_taille():
	var w := WorldData.create_new("m", 1)
	var m := BorderMask.new()
	m.bind(w)
	var t: ImageTexture = m.texture()
	w.unlock_chunk(w.unlocked_coords()[0] + Vector2i(0, -1))
	assert_eq(m.texture(), t)
	assert_eq(t.get_size(), Vector2(WorldData.MAX_CHUNKS, WorldData.MAX_CHUNKS))
