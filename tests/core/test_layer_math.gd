extends TestCase


func _w() -> WorldData:
	var w := WorldData.create_new("m", 1)
	_worlds.append(w)
	return w


## Chunk (6, 6) of a new layer: fill_id at `share` everywhere, the rest transparent.
func _layer(w: WorldData, fill_id: String, share: float) -> LayerData:
	var l := LayerData.new(w, w.new_layer_id(), fill_id)
	var ch := l.ensure_chunk(Vector2i(6, 6))
	var s := ch.ensure_slot(fill_id)
	var b := ch.read_bytes()
	var v := roundi(share * 255)
	for t in 256 * 256:
		b[0][t * 4] = 255 - v # transparent in slot 0
		b[s / 4][t * 4 + s % 4] = v
	ch.write_bytes(b)
	return l


func _img(bytes: PackedByteArray) -> Image:
	return Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, bytes)


func test_detail_encodage():
	assert_eq(DetailMath.encode(127, true), 255)
	assert_eq(DetailMath.encode(200, false), 254)
	assert_eq(DetailMath.density(DetailMath.encode(40, false)), 40)
	assert_false(DetailMath.regular(DetailMath.encode(40, false)))
	assert_true(DetailMath.regular(DetailMath.encode(40, true)))


func test_couverture_et_opacite():
	var w := _w()
	var bas := _layer(w, "herbe", 1.0)
	var haut := _layer(w, "terre", 1.0)
	haut.opacity = 0.25
	w.set_stack([bas, haut] as Array[LayerData], [] as Array[LayerFolder])
	var r := LayerMath.composite(w, Vector2i(6, 6))
	assert_eq(r.palette[0], "vierge")
	var h: int = r.bytes[0][r.palette.find("herbe")]
	var t: int = r.bytes[0][r.palette.find("terre")]
	assert_true(abs(h - 191) <= 1 and abs(t - 64) <= 1, "%d %d" % [h, t])
	assert_eq(r.bytes[0][0], 0) # nothing left of the slate


func test_calque_cache_ignore_et_rien_donne_vierge():
	var w := _w()
	var l := _layer(w, "herbe", 1.0)
	l.visible = false
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	var r := LayerMath.composite(w, Vector2i(6, 6))
	assert_eq(r.palette, PackedStringArray(["vierge"]))
	assert_eq(r.bytes[0][0], 255)
	assert_eq(r.dropped.size(), 0)


func test_dossier_cache_ignore_ses_calques():
	var w := _w()
	var l := _layer(w, "herbe", 1.0)
	var f := LayerFolder.new()
	f.id = w.new_folder_id()
	f.visible = false
	l.folder_id = f.id
	w.set_stack([l] as Array[LayerData], [f] as Array[LayerFolder])
	assert_eq(LayerMath.composite(w, Vector2i(6, 6)).palette, PackedStringArray(["vierge"]))


func test_details_seuls_visibles_et_recouverts_par_un_sol_au_dessus():
	var w := _w()
	var fleurs := LayerData.new(w, w.new_layer_id(), "Fleurs")
	fleurs.ensure_chunk(Vector2i(6, 6))
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0, DetailMath.encode(100, true), 0, 0))
	fleurs.set_details(Vector2i(6, 6), img)
	w.set_stack([fleurs] as Array[LayerData], [] as Array[LayerFolder])
	var r := LayerMath.composite(w, Vector2i(6, 6))
	assert_eq(DetailMath.density(r.details[1]), 100)
	assert_true(DetailMath.regular(r.details[1]))
	var herbe := _layer(w, "herbe", 0.5)
	w.set_stack([fleurs, herbe] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(DetailMath.density(LayerMath.composite(w, Vector2i(6, 6)).details[1]), 50)


func test_fusion_garde_lapparence():
	var w := _w()
	var bas := _layer(w, "herbe", 0.8)
	var haut := _layer(w, "terre", 0.6)
	bas.opacity = 0.5
	w.set_stack([bas, haut] as Array[LayerData], [] as Array[LayerFolder])
	var avant := LayerMath.composite(w, Vector2i(6, 6))
	var m := LayerMath.merge(bas, haut, Vector2i(6, 6))
	assert_eq(m.palette[0], ChunkData.TRANSPARENT)
	var seul := LayerData.new(w, w.new_layer_id(), "fusion")
	seul.set_chunk(ChunkData.from_images(Vector2i(6, 6), m.palette, _img(m.bytes[0]), _img(m.bytes[1])))
	w.set_stack([seul] as Array[LayerData], [] as Array[LayerFolder])
	var apres := LayerMath.composite(w, Vector2i(6, 6))
	for id in ["vierge", "herbe", "terre"]:
		assert_true(abs(avant.bytes[0][avant.palette.find(id)] - apres.bytes[0][apres.palette.find(id)]) <= 2, id)


func test_fusion_des_details_garde_lapparence():
	var w := _w()
	var bas := _layer(w, "herbe", 0.4)
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color8(DetailMath.encode(120, false), 0, 0, 0))
	bas.set_details(Vector2i(6, 6), img)
	var haut := _layer(w, "terre", 0.5)
	haut.opacity = 0.6
	w.set_stack([bas, haut] as Array[LayerData], [] as Array[LayerFolder])
	var avant := LayerMath.composite(w, Vector2i(6, 6))
	var m := LayerMath.merge(bas, haut, Vector2i(6, 6))
	var seul := LayerData.new(w, w.new_layer_id(), "fusion")
	seul.set_chunk(ChunkData.from_images(Vector2i(6, 6), m.palette, _img(m.bytes[0]), _img(m.bytes[1])))
	seul.set_details(Vector2i(6, 6), _img(m.details))
	w.set_stack([seul] as Array[LayerData], [] as Array[LayerFolder])
	var apres := LayerMath.composite(w, Vector2i(6, 6))
	assert_true(absi(DetailMath.density(avant.details[0]) - DetailMath.density(apres.details[0])) <= 1)


func test_fusion_au_dela_de_8_entrees_refusee():
	var w := _w()
	var bas := _layer(w, "t1", 0.5)
	var haut := _layer(w, "t5", 0.5)
	for id in ["t2", "t3", "t4"]:
		bas.get_chunk(Vector2i(6, 6)).ensure_slot(id)
	for id in ["t6", "t7", "t8"]:
		haut.get_chunk(Vector2i(6, 6)).ensure_slot(id)
	# zero-weight slots do not count: 1 + 2 types fit
	assert_false(LayerMath.merge(bas, haut, Vector2i(6, 6)).is_empty())
	var b := bas.get_chunk(Vector2i(6, 6)).read_bytes()
	b[0][1] = 0
	b[0][2] = 1 # t2 present on texel 0
	b[0][3] = 1 # t3
	b[1][0] = 1 # t4
	b[0][0] = 255 - 3
	bas.get_chunk(Vector2i(6, 6)).write_bytes(b)
	var bh := haut.get_chunk(Vector2i(6, 6)).read_bytes()
	bh[0][1] = 0
	bh[0][2] = 1 # t6
	bh[0][3] = 1 # t7
	bh[1][0] = 1 # t8
	bh[0][0] = 255 - 3
	haut.get_chunk(Vector2i(6, 6)).write_bytes(bh)
	assert_true(LayerMath.merge(bas, haut, Vector2i(6, 6)).is_empty()) # transparent + 8 types


func test_plus_de_8_types_garde_les_plus_presents():
	var w := _w()
	var stack: Array[LayerData] = []
	for i in range(1, 10):
		stack.append(_layer(w, "t%d" % i, 0.01 * i))
	w.set_stack(stack, [] as Array[LayerFolder])
	var r := LayerMath.composite(w, Vector2i(6, 6))
	assert_eq(r.palette.size(), 8)
	assert_eq(r.palette[0], "vierge")
	assert_eq(r.dropped, PackedStringArray(["t1", "t2"]))
	assert_eq(r.palette[1], "t9")
	var total := 0
	for s in 8:
		total += r.bytes[s / 4][s % 4]
	assert_eq(total, 255)
