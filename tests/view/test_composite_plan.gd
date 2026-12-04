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
	b.set_details(Vector2i(6, 6), Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
	b.opacity = 0.5
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	# arrays built in another order (layers reordered since): only the indices follow
	var p := CompositePlan.build(w, Vector2i(6, 6), PackedInt32Array([b.id, a.id]))
	assert_eq(p.slices[0].array_index, 1)
	assert_eq(p.slices[1].array_index, 0)
	assert_eq(p.slices[1].opacity, 0.5)
	assert_eq(p.slices[1].details_index, 0)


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
