extends TestCase


func test_interieur_et_bordure_du_voisin():
	var w := WorldData.create_new("m", 1, "vierge")
	var right := w.get_chunk(Vector2i(7, 6))
	var slot := right.ensure_slot("herbe")
	var b := right.read_bytes()
	b[0][ChunkData.byte_index(0, 50, 0)] = 0
	b[0][ChunkData.byte_index(0, 50, slot)] = 255
	right.write_bytes(b)
	w.get_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_size(), Vector2i(258, 258))
	assert_eq(imgs[0].get_pixel(1, 1), w.get_chunk(Vector2i(6, 6)).ground[0].get_pixel(0, 0))
	assert_eq(imgs[0].get_pixel(257, 51).g, 1.0) # neighbor's herbe in our slot 1


func test_type_absent_reprend_le_bord_du_bloc():
	var w := WorldData.create_new("m", 1, "vierge")
	var right := w.get_chunk(Vector2i(7, 6))
	var slot := right.ensure_slot("roche")
	var b := right.read_bytes()
	b[0][ChunkData.byte_index(0, 50, 0)] = 0
	b[0][ChunkData.byte_index(0, 50, slot)] = 255
	right.write_bytes(b)
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6)) # (6,6) has no roche slot
	assert_eq(imgs[0].get_pixel(257, 51), imgs[0].get_pixel(256, 51))


func test_voisin_verrouille_recopie_le_bord():
	var w := WorldData.create_new("m", 1, "vierge")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6)) # (5,6) locked
	assert_eq(imgs[0].get_pixel(0, 40), imgs[0].get_pixel(1, 40))


func test_coin_vient_du_voisin_diagonal():
	var w := WorldData.create_new("m", 1, "vierge")
	var diag := w.get_chunk(Vector2i(7, 7))
	var slot := diag.ensure_slot("herbe")
	var b := diag.read_bytes()
	b[0][ChunkData.byte_index(0, 0, 0)] = 0
	b[0][ChunkData.byte_index(0, 0, slot)] = 255
	diag.write_bytes(b)
	w.get_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_pixel(257, 257).g, 1.0)


func test_sauvegarde_palier_0_en_herbe_se_construit():
	var w := WorldData.create_new("old", 1, "herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_pixel(128, 128).r, 1.0)
