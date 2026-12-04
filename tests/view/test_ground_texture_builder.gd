extends TestCase


func test_interieur_et_bordure_du_voisin():
	var w := layer_world()
	var right := w.ensure_chunk(Vector2i(7, 6))
	var slot := right.ensure_slot("herbe")
	var b := right.read_bytes()
	b[0][ChunkData.byte_index(0, 50, 0)] = 0
	b[0][ChunkData.byte_index(0, 50, slot)] = 255
	right.write_bytes(b)
	w.ensure_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_size(), Vector2i(258, 258))
	assert_eq(imgs[0].get_pixel(1, 1), w.ensure_chunk(Vector2i(6, 6)).ground[0].get_pixel(0, 0))
	assert_eq(imgs[0].get_pixel(257, 51).g, 1.0) # neighbor's herbe in our slot 1


func test_type_absent_reprend_le_bord_du_bloc():
	var w := layer_world()
	var right := w.ensure_chunk(Vector2i(7, 6))
	var slot := right.ensure_slot("roche")
	var b := right.read_bytes()
	b[0][ChunkData.byte_index(0, 50, 0)] = 0
	b[0][ChunkData.byte_index(0, 50, slot)] = 255
	right.write_bytes(b)
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6)) # (6,6) has no roche slot
	assert_eq(imgs[0].get_pixel(257, 51), imgs[0].get_pixel(256, 51))


func test_voisin_verrouille_recopie_le_bord():
	var w := layer_world()
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6)) # (5,6) locked
	assert_eq(imgs[0].get_pixel(0, 40), imgs[0].get_pixel(1, 40))


func test_coin_vient_du_voisin_diagonal():
	var w := layer_world()
	var diag := w.ensure_chunk(Vector2i(7, 7))
	var slot := diag.ensure_slot("herbe")
	var b := diag.read_bytes()
	b[0][ChunkData.byte_index(0, 0, 0)] = 0
	b[0][ChunkData.byte_index(0, 0, slot)] = 255
	diag.write_bytes(b)
	w.ensure_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_pixel(257, 257).g, 1.0)


func test_bloc_plein_dherbe_se_construit():
	var w := layer_world()
	w.set_chunk(ChunkData.create_blank(Vector2i(6, 6), "herbe"))
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_pixel(128, 128).r, 1.0)


func test_bloc_absent_est_transparent():
	var w := layer_world()
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_pixel(128, 128), Color(1, 0, 0, 0))


func test_bordure_lue_dans_le_meme_calque_seulement():
	var w := layer_world()
	var autre := LayerData.new(w.world(), w.world().new_layer_id(), "Autre")
	w.world().set_stack([w, autre] as Array[LayerData], [] as Array[LayerFolder])
	w.set_chunk(ChunkData.create_blank(Vector2i(6, 6), "terre"))
	autre.set_chunk(ChunkData.create_blank(Vector2i(7, 6), "terre")) # painted on another layer
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	# (7, 6) is absent from this layer: 100 % transparent, absent from (6, 6)'s palette -> own edge repeated
	assert_eq(imgs[0].get_pixel(257, 60), imgs[0].get_pixel(256, 60))
	assert_eq(imgs[0].get_pixel(257, 60).r, 1.0) # terre, not the other layer's value


func test_details_deux_bandes_et_trace_avec_bordure():
	var w := layer_world()
	w.ensure_chunk(Vector2i(6, 6))
	w.ensure_chunk(Vector2i(7, 6))
	var d := DetailChunk.create()
	d.trace = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	d.trace.set_pixel(0, 9, Color8(0, 200, 0, 255))
	w.set_details(Vector2i(7, 6), d)
	var own := DetailChunk.create()
	own.image.set_pixel(0, 40, Color8(100, 0, 0, 0))
	own.image.set_pixel(5, 256 + 7, Color8(0, 0, 60, 0))
	own.trace = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	own.trace.set_pixel(0, 40, Color8(100, 0, 0, 255))
	w.set_details(Vector2i(6, 6), own)
	var img := GroundTextureBuilder.build_details(w, Vector2i(6, 6))
	assert_eq(img.get_size(), Vector2i(258, 516))
	assert_eq(img.get_pixel(1, 41).r8, 100) # band 0 interior
	assert_eq(img.get_pixel(6, 258 + 8).b8, 60) # band 1 interior
	var tr := GroundTextureBuilder.build_trace(w, Vector2i(6, 6))
	assert_eq(tr.get_size(), Vector2i(258, 258))
	assert_eq(tr.get_pixel(257, 10).g8, 200) # from the neighbour on this layer
	assert_eq(tr.get_pixel(1, 41).r8, 100) # interior
	assert_eq(tr.get_pixel(0, 41).r8, 100) # (5, 6) locked: own edge repeated
	assert_eq(tr.get_pixel(128, 0), Color(0, 0, 0, 0)) # (6, 5) unlocked, absent: no trace
