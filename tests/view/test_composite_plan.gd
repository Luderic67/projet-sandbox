extends TestCase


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


func _world() -> WorldData:
	var w := WorldData.create_new("m", 1)
	_worlds.append(w)
	return w


func test_palette_vierge_dabord_puis_par_presence_et_tranches_visibles():
	var w := _world()
	var a := _layer(w, "terre", 0.3)
	var b := _layer(w, "herbe", 1.0)
	var c := _layer(w, "roche", 1.0)
	c.visible = false
	w.set_stack([a, b, c] as Array[LayerData], [] as Array[LayerFolder])
	var ids := PackedInt32Array([a.id, b.id, c.id])
	var p := CompositePlan.build(w, Vector2i(6, 6), ids)
	assert_eq(p.palette, PackedStringArray(["vierge", "herbe", "terre"]))
	assert_eq(p.slices.size(), 2)
	assert_eq(p.slices[0].array_index, 0)
	assert_eq(p.slices[1].array_index, 1)
	assert_eq(p.slices[1].remap[b.get_chunk(Vector2i(6, 6)).slot_of("herbe")], 1)
	assert_eq(p.slices[1].remap[0], -1) # transparent
	assert_eq(p.slices[0].opacity, 1.0)
	assert_false(p.slices[0].has_g1)
	assert_eq(p.slices[0].details_index, -1)
	assert_eq(p.prebaked_below, 0)
	assert_eq(p.dropped.size(), 0)


func test_tranches_dans_lordre_des_calques_avec_index_des_tableaux():
	var w := _world()
	var a := _layer(w, "terre", 1.0)
	var b := _layer(w, "herbe", 1.0)
	var bd := DetailChunk.create()
	bd.palette = PackedStringArray(["fleurs", "ornieres"])
	b.set_details(Vector2i(6, 6), bd)
	b.opacity = 0.5
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	# arrays built in another order (layers reordered since): only the indices follow
	var p := CompositePlan.build(w, Vector2i(6, 6), PackedInt32Array([b.id, a.id]))
	assert_eq(p.slices[0].array_index, 1)
	assert_eq(p.slices[1].array_index, 0)
	assert_eq(p.slices[1].opacity, 0.5)
	assert_eq(p.slices[1].details_index, 0)
	assert_eq(p.slices[1].trace_index, -1)


func test_au_dela_de_32_tranches_le_bas_est_pre_combine():
	var w := _world()
	var layers: Array[LayerData] = []
	var ids := PackedInt32Array()
	for i in 40:
		var l := _layer(w, "terre" if i % 2 == 0 else "herbe", 0.5)
		layers.append(l)
		ids.append(l.id)
	w.set_stack(layers, [] as Array[LayerFolder])
	var p := CompositePlan.build(w, Vector2i(6, 6), ids)
	assert_eq(p.slices.size(), 40)
	assert_eq(p.prebaked_below, 40 - CompositePlan.MAX_SLICES_PER_PASS + 1)


func test_dossier_cache_retire_ses_calques():
	var w := _world()
	var a := _layer(w, "terre", 1.0)
	var b := _layer(w, "herbe", 1.0)
	var f := LayerFolder.new()
	f.id = w.new_folder_id()
	f.visible = false
	b.folder_id = f.id
	w.set_stack([a, b] as Array[LayerData], [f] as Array[LayerFolder])
	var p := CompositePlan.build(w, Vector2i(6, 6), PackedInt32Array([a.id, b.id]))
	assert_eq(p.slices.size(), 1)
	assert_eq(p.slices[0].array_index, 0)
	assert_eq(p.palette, PackedStringArray(["vierge", "terre"]))


func test_plus_de_8_types_le_moins_present_est_ecarte():
	var w := _world()
	var types := ["herbe", "terre", "roche", "sable", "eau", "neige", "boue", "lave"]
	var layers: Array[LayerData] = []
	var ids := PackedInt32Array()
	for i in types.size():
		var l := _layer(w, types[i], 0.9 - i * 0.1)
		layers.append(l)
		ids.append(l.id)
	w.set_stack(layers, [] as Array[LayerFolder])
	var p := CompositePlan.build(w, Vector2i(6, 6), ids)
	assert_eq(p.palette.size(), 8)
	assert_eq(p.dropped, PackedStringArray(["lave"]))
	assert_eq(p.slices[7].remap[layers[7].get_chunk(Vector2i(6, 6)).slot_of("lave")], -2)


func test_estimations_reprises_du_cache():
	var w := _world()
	var a := _layer(w, "terre", 0.3)
	var b := _layer(w, "herbe", 1.0)
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	var ids := PackedInt32Array([a.id, b.id])
	var cache := {}
	assert_eq(CompositePlan.build(w, Vector2i(6, 6), ids, cache).palette, PackedStringArray(["vierge", "herbe", "terre"]))
	assert_eq(cache.keys().size(), 2)
	var est := PackedFloat32Array()
	est.resize(ChunkData.MAX_PALETTE)
	est[a.get_chunk(Vector2i(6, 6)).slot_of("terre")] = 1e9 # a stale estimate is used as is
	cache[a.id] = est
	assert_eq(CompositePlan.build(w, Vector2i(6, 6), ids, cache).palette, PackedStringArray(["vierge", "terre", "herbe"]))


func test_rafraichir_une_tranche_oublie_son_estimation():
	var w := _world()
	var a := _layer(w, "terre", 0.3)
	var b := _layer(w, "herbe", 1.0)
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	var comp := ChunkCompositor.new()
	comp.bind(w)
	comp.result_texture(Vector2i(6, 6))
	comp._render(Vector2i(6, 6), true)
	var st = comp._chunks[Vector2i(6, 6)]
	assert_eq(st.estimates.keys().size(), 2)
	comp.refresh_slice(a.id, Vector2i(6, 6))
	assert_false(st.estimates.has(a.id))
	assert_true(st.estimates.has(b.id))
	comp._render(Vector2i(6, 6), true) # arrays rebuilt: every estimate is computed again
	assert_eq(st.estimates.keys().size(), 2)
	comp.free()


func test_budget_des_tranches_libere_dabord_les_blocs_hors_ecran():
	var w := _world()
	var layers: Array[LayerData] = []
	for id in ["terre", "herbe"]:
		var l := _layer(w, id, 1.0)
		var ch := l.ensure_chunk(Vector2i(7, 6))
		ch.ensure_slot(id)
		layers.append(l)
	w.set_stack(layers, [] as Array[LayerFolder])
	var comp := ChunkCompositor.new()
	comp.bind(w)
	var per_chunk := 2 * ChunkCompositor.SIZE * ChunkCompositor.SIZE * 4 # 2 weight slices, no g1, no details
	comp.slice_budget_bytes = per_chunk
	comp.set_view_rect(Rect2(Vector2(6, 6) * 1024.0, Vector2(1024, 1024))) # only (6, 6) on screen
	for c in [Vector2i(7, 6), Vector2i(6, 6)]:
		comp.result_texture(c)
	comp._process(0.0) # both rendered: over budget, nothing released in the frame of the render
	assert_eq(comp.slice_bytes(), 2 * per_chunk)
	comp._process(0.0) # next frame: the off-screen chunk gives its arrays back
	assert_eq(comp.slice_bytes(), per_chunk)
	assert_true(comp._chunks[Vector2i(6, 6)].built)
	assert_false(comp._chunks[Vector2i(7, 6)].built)
	comp.refresh_slice(layers[0].id, Vector2i(7, 6)) # a later change rebuilds them
	comp._process(0.0)
	assert_true(comp._chunks[Vector2i(7, 6)].built)
	comp.free()


func test_tranche_dun_calque_absent_du_bloc_ne_reconstruit_rien():
	var w := _world()
	var a := _layer(w, "terre", 1.0)
	var vide := LayerData.new(w, w.new_layer_id(), "vide") # no chunk at (6, 6)
	w.set_stack([a, vide] as Array[LayerData], [] as Array[LayerFolder])
	var comp := ChunkCompositor.new()
	comp.bind(w)
	comp.result_texture(Vector2i(6, 6))
	comp._process(0.0)
	assert_false(comp._pending.has(Vector2i(6, 6)))
	comp.refresh_slice(vide.id, Vector2i(6, 6)) # painting the empty layer next door changed its edges
	assert_false(comp._pending.has(Vector2i(6, 6)))
	comp.free()


func test_pre_combinaison_reprise_tant_que_le_bas_ne_change_pas():
	var w := _world()
	var layers: Array[LayerData] = []
	for i in 34:
		layers.append(_layer(w, "terre" if i % 2 == 0 else "herbe", 0.5))
	w.set_stack(layers, [] as Array[LayerFolder])
	var comp := ChunkCompositor.new()
	comp.bind(w)
	comp.result_texture(Vector2i(6, 6))
	comp._process(0.0)
	assert_eq(comp.prebake_count, 1)
	comp.refresh_slice(layers[-1].id, Vector2i(6, 6)) # top layer painted
	comp._process(0.0)
	assert_eq(comp.prebake_count, 1)
	comp.refresh_slice(layers[0].id, Vector2i(6, 6)) # a pre-combined layer painted
	comp._process(0.0)
	assert_eq(comp.prebake_count, 2)
	layers[1].opacity = 0.5
	comp.request(Vector2i(6, 6))
	comp._process(0.0)
	assert_eq(comp.prebake_count, 3)
	comp.free()


func test_palette_de_details_combinee_et_sources():
	var w := _world()
	var a := _layer(w, "terre", 1.0)
	var da := DetailChunk.create()
	da.palette = PackedStringArray(["cailloux", "pas"])
	da.image.fill_rect(Rect2i(0, 0, 256, 256), Color8(40, 200, 0, 0))
	da.trace = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	a.set_details(Vector2i(6, 6), da)
	var b := _layer(w, "herbe", 1.0)
	var db := DetailChunk.create()
	db.palette = PackedStringArray(["fleurs", "cailloux"])
	db.image.fill_rect(Rect2i(0, 0, 256, 256), Color8(100, 10, 0, 0))
	b.set_details(Vector2i(6, 6), db)
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	var p := CompositePlan.build(w, Vector2i(6, 6), PackedInt32Array([a.id, b.id]), {}, PackedStringArray(["pas"]))
	assert_eq(p.detail_palette, PackedStringArray(["cailloux", "pas", "fleurs"]))
	assert_eq(p.detail_dir.slice(0, 3), PackedInt32Array([0, 1, 0]))
	assert_eq(p.slices[0].det_src.slice(0, 3), PackedInt32Array([0, 1, -1]))
	assert_eq(p.slices[1].det_src.slice(0, 3), PackedInt32Array([1, -1, 0]))
	assert_eq(p.slices[0].trace_index, 0)
	assert_eq(p.slices[1].trace_index, -1)
