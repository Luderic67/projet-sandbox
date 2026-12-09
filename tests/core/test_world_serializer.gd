extends TestCase

var reg: GroundTypeRegistry


func before_each():
	reg = GroundTypeRegistry.new()
	reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_aller_retour_identique():
	var w := _filled("Brumeval", 9007199254740993, "herbe")
	w.unlock_chunk(Vector2i(0, 0))
	w.layers[0].set_chunk(ChunkData.create_blank(Vector2i(0, 0), "terre"))
	w.layers[0].get_chunk(Vector2i(6, 6)).ground[0].set_pixel(17, 33, Color(0.25, 0.75, 0, 0))
	var dir := tmp_dir().path_join("brumeval")
	assert_eq(WorldSerializer.save_world(w, dir), OK)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.world.world_name, "Brumeval")
	assert_eq(r.world.world_seed, 9007199254740993)
	assert_eq(r.world.unlocked_coords(), w.unlocked_coords())
	for c in w.unlocked_coords():
		assert_true(r.world.layers[0].get_chunk(c).is_equal(w.layers[0].get_chunk(c)), "bloc %s" % c)


func test_le_json_est_lisible_et_contient_la_version():
	var w := _filled("Brumeval", 12345, "herbe")
	var dir := tmp_dir().path_join("lisible")
	WorldSerializer.save_world(w, dir)
	var data = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	assert_eq(int(data["format_version"]), WorldSerializer.FORMAT_VERSION)
	assert_eq(data["seed"], "12345")
	assert_eq(data["name"], "Brumeval")
	assert_eq(data["layers"][0]["chunks"].size(), 16)
	assert_eq(data["unlocked"].size(), 16)
	assert_true(FileAccess.file_exists(dir.path_join("layers/1/6_6_ground0.png")))
	assert_true(FileAccess.file_exists(dir.path_join("layers/1/6_6_ground1.png")))
	assert_false(FileAccess.file_exists(dir.path_join("layers/1/6_6_details.png")))


func test_resauvegarde_apres_verrouillage_supprime_le_bloc():
	var w := _filled("m", 1, "herbe")
	w.unlock_chunk(Vector2i(0, 0))
	w.layers[0].set_chunk(ChunkData.create_blank(Vector2i(0, 0), "terre"))
	var dir := tmp_dir().path_join("m")
	WorldSerializer.save_world(w, dir)
	assert_true(FileAccess.file_exists(dir.path_join("layers/1/0_0_ground0.png")))
	w.layers[0].remove_chunk(Vector2i(0, 0))
	w.lock_chunk(Vector2i(0, 0))
	WorldSerializer.save_world(w, dir)
	assert_false(FileAccess.file_exists(dir.path_join("layers/1/0_0_ground0.png")))
	assert_false(WorldSerializer.load_world(dir, reg).world.is_unlocked(Vector2i(0, 0)))


func test_json_illisible():
	var dir := tmp_dir().path_join("casse")
	DirAccess.make_dir_recursive_absolute(dir)
	_write(dir.path_join("world.json"), "{ pas du json")
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Fichier world.json introuvable ou illisible.")


func test_dossier_sans_world_json():
	var dir := tmp_dir().path_join("vide")
	DirAccess.make_dir_recursive_absolute(dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Fichier world.json introuvable ou illisible.")


func test_version_future_refusee():
	var w := _filled("m", 1, "herbe")
	var dir := tmp_dir().path_join("futur")
	WorldSerializer.save_world(w, dir)
	var txt := FileAccess.get_file_as_string(dir.path_join("world.json")).replace('"format_version": %d' % WorldSerializer.FORMAT_VERSION, '"format_version": 99')
	_write(dir.path_join("world.json"), txt)
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Ce monde vient d'une version plus récente du jeu (format 99).")


func test_png_manquant():
	var w := _filled("m", 1, "herbe")
	var dir := tmp_dir().path_join("trou")
	WorldSerializer.save_world(w, dir)
	DirAccess.remove_absolute(dir.path_join("layers/1/6_6_ground1.png"))
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Données du bloc (6, 6) manquantes ou invalides.")


func test_png_de_mauvaise_taille():
	var w := _filled("m", 1, "herbe")
	var dir := tmp_dir().path_join("taille")
	WorldSerializer.save_world(w, dir)
	Image.create_empty(16, 16, false, Image.FORMAT_RGBA8).save_png(dir.path_join("layers/1/7_6_ground0.png"))
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Données du bloc (7, 6) manquantes ou invalides.")


func test_type_de_sol_inconnu_conserve_avec_avertissement():
	var w := _filled("m", 1, "lave")
	var dir := tmp_dir().path_join("lave")
	WorldSerializer.save_world(w, dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.warnings, PackedStringArray(["Type de sol inconnu : lave"]))
	assert_eq(r.world.layers[0].get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["lave"]))


func test_noms_de_dossier():
	assert_eq(WorldSerializer.sanitize_dir_name("Mon monde: été/2026"), "Mon monde_ été_2026")
	assert_eq(WorldSerializer.sanitize_dir_name("  ..  "), "monde")
	assert_eq(WorldSerializer.sanitize_dir_name("a*b?c\"d<e>f|g\\h"), "a_b_c_d_e_f_g_h")
	assert_eq(WorldSerializer.unique_dir_name("Brumeval", PackedStringArray(["Brumeval", "Brumeval 2"])), "Brumeval 3")
	assert_eq(WorldSerializer.unique_dir_name("Neuf", PackedStringArray(["Brumeval"])), "Neuf")


func test_liste_des_mondes():
	var root := tmp_dir()
	WorldSerializer.save_world(_filled("b", 1, "herbe"), root.path_join("b"))
	WorldSerializer.save_world(_filled("a", 1, "herbe"), root.path_join("a"))
	DirAccess.make_dir_recursive_absolute(root.path_join("vide"))
	assert_eq(WorldSerializer.list_worlds(root), PackedStringArray(["a", "b"]))
	assert_eq(WorldSerializer.list_worlds(root.path_join("absent")), PackedStringArray())


func test_dossier_unique_sans_tenir_compte_de_la_casse():
	assert_eq(WorldSerializer.unique_dir_name("Brumeval", PackedStringArray(["brumeval"])), "Brumeval 2")
	assert_eq(WorldSerializer.unique_dir_name("Brumeval", PackedStringArray(["brumeval", "BRUMEVAL 2"])), "Brumeval 3")


func test_noms_reserves_et_trop_longs():
	assert_eq(WorldSerializer.sanitize_dir_name("Nul"), "Nul_")
	assert_eq(WorldSerializer.sanitize_dir_name("aux.txt"), "aux_.txt")
	assert_eq(WorldSerializer.sanitize_dir_name("COM1"), "COM1_")
	assert_eq(WorldSerializer.sanitize_dir_name("Console"), "Console")
	assert_eq(WorldSerializer.sanitize_dir_name("a".repeat(300)).length(), WorldSerializer.MAX_DIR_NAME_LENGTH)
	var dir := tmp_dir().path_join(WorldSerializer.sanitize_dir_name("Nul"))
	assert_eq(WorldSerializer.save_world(_filled("Nul", 1, "herbe"), dir), OK)


func _load_with_json(text: String) -> WorldLoadResult:
	var dir := tmp_dir().path_join("m")
	WorldSerializer.save_world(_filled("m", 1, "herbe"), dir)
	_write(dir.path_join("world.json"), text)
	return WorldSerializer.load_world(dir, reg)


func test_valeurs_de_mauvais_type_refusees():
	var r := _load_with_json('{"format_version": {}, "name": "m", "seed": "1", "chunks": []}')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_with_json('{"format_version": 1, "name": "m", "seed": [], "chunks": []}')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_with_json('{"format_version": 1, "name": "m", "seed": "1", "chunks": [{"x": null, "y": 6, "palette": ["herbe"]}]}')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_with_json('{"format_version": 1, "name": "m", "seed": "1", "chunks": [{"x": 6, "y": 6, "palette": "herbe"}]}')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_with_json('{"format_version": 1, "name": "m", "seed": "1", "chunks": [{"x": 6, "y": 6, "palette": [3]}]}')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)


func test_genere_intact_aller_retour_et_absent():
	var w := _filled("m", 1, "herbe")
	w.layers[0].get_chunk(Vector2i(6, 6)).genere_intact = true
	var dir := tmp_dir().path_join("m")
	WorldSerializer.save_world(w, dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_true(r.world.layers[0].get_chunk(Vector2i(6, 6)).genere_intact)
	assert_false(r.world.layers[0].get_chunk(Vector2i(7, 6)).genere_intact)
	assert_false(FileAccess.get_file_as_string(dir.path_join("world.json")).contains('"genere_intact": false'))


func test_sauvegarde_palier_0_se_charge():
	var dir := tmp_dir().path_join("old")
	WorldSerializer.save_world(_filled("old", 1, "herbe"), dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.warnings.size(), 0)
	assert_false(r.world.layers[0].get_chunk(Vector2i(6, 6)).genere_intact)


func test_genere_intact_non_booleen_refuse():
	var r := _load_with_json('{"format_version": 1, "name": "m", "seed": "1", "chunks": [{"x": 6, "y": 6, "palette": ["herbe"], "genere_intact": "oui"}]}')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)


## A world whose layer "Terrain" fills every
## unlocked chunk with one ground type.
func _filled(p_name: String, p_seed: int, ground: String) -> WorldData:
	var w := WorldData.create_new(p_name, p_seed)
	var l := LayerData.new(w, w.new_layer_id(), "Terrain")
	for c in w.unlocked_coords():
		l.set_chunk(ChunkData.create_blank(c, ground))
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	return w


# --- Format 2 (calques, ADR-0013) ---

func test_aller_retour_v2_a_lidentique():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var b := BrushSettings.new()
	b.ground_id = "herbe"
	b.detail_ids = PackedStringArray(["fleurs"])
	s.begin_stroke(b)
	s.stroke_to(Vector2(6600, 6600))
	s.end_stroke()
	var f := s.add_folder()
	var haut := s.add_layer("Haut")
	s.move_layer(haut, 1, f)
	s.set_layer_opacity(haut, 0.4, 1.0)
	s.set_folder_collapsed(f, true)
	assert_eq(s.save(), OK)
	var r := WorldSerializer.load_world(root.path_join(s.dir_name), s.registry)
	assert_eq(r.error, "")
	assert_eq(r.world.layers.size(), 2)
	var l0 := r.world.layers[0]
	assert_true(l0.get_chunk(Vector2i(6, 6)).is_equal(s.world.layers[0].get_chunk(Vector2i(6, 6))))
	assert_eq(l0.get_details(Vector2i(6, 6)).image.get_data(), s.world.layers[0].get_details(Vector2i(6, 6)).image.get_data())
	assert_eq(l0.get_details(Vector2i(6, 6)).palette, PackedStringArray(["fleurs"]))
	assert_eq(r.world.layers[1].opacity, 0.4)
	assert_eq(r.world.layers[1].folder_id, f)
	assert_eq(r.world.layers[1].name, "Haut")
	assert_true(r.world.folder_by_id(f).collapsed)
	assert_eq(r.active_layer_id, s.active_layer_id)
	# the counters go on above the ids read
	assert_true(r.world.new_layer_id() > haut)
	assert_true(r.world.new_folder_id() > f)


func test_session_rouvre_le_calque_actif():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	var bid := s.add_layer("B")
	s.set_active_layer(s.world.layers[0].id)
	s.save()
	var s2 := WorldSession.new(root)
	assert_eq(s2.load_world_dir(s.dir_name).error, "")
	assert_eq(s2.active_layer_id, s.world.layers[0].id)
	assert_true(s2.world.layer_by_id(bid) != null)


func test_lecture_v1_devient_un_calque_terrain():
	var dir := _ecrire_monde_v1()
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.world.layers.size(), 1)
	var t := r.world.layers[0]
	assert_eq(t.name, "Terrain")
	assert_eq(t.id, 1)
	assert_eq(r.active_layer_id, 1)
	assert_eq(t.chunk_coords().size(), 2) # le bloc 100 % vierge n'est pas stocké
	assert_true(t.get_chunk(Vector2i(7, 6)).palette.has("transparent"))
	assert_false(t.get_chunk(Vector2i(7, 6)).palette.has("vierge"))
	assert_eq(r.world.unlocked_coords().size(), 3)


func test_rendu_combine_identique_apres_migration():
	var dir := _ecrire_monde_v1()
	var r := WorldSerializer.load_world(dir, reg)
	var comp := LayerMath.composite(r.world, Vector2i(7, 6))
	var palette: PackedStringArray = comp["palette"]
	var bytes: Array = comp["bytes"]
	var v1 := _v1_weights()
	var worst := 0
	for texel in [0, 100, 128 * 256 + 3, 200 * 256 + 250, 256 * 256 - 1]:
		for id in ["herbe", "vierge"]:
			var s := palette.find(id)
			assert_true(s >= 0, id)
			var got: int = bytes[s / 4][texel * 4 + s % 4]
			var expected: int = v1[0][texel * 4 + (0 if id == "herbe" else 1)]
			worst = maxi(worst, absi(got - expected))
	assert_true(worst <= 1, "écart %d" % worst)


func test_id_de_calque_en_double_illisible():
	var r := _load_v2_layers('[{"id": 1, "name": "A", "visible": true, "locked": false, "opacity": 1.0, "folder": -1, "chunks": []},' \
		+ ' {"id": 1, "name": "B", "visible": true, "locked": false, "opacity": 1.0, "folder": -1, "chunks": []}]', "[]")
	assert_null(r.world)
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)


func test_opacite_non_numerique_et_dossier_inconnu_illisibles():
	var r := _load_v2_layers('[{"id": 1, "name": "A", "visible": true, "locked": false, "opacity": "forte", "folder": -1, "chunks": []}]', "[]")
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_v2_layers('[{"id": 1, "name": "A", "visible": true, "locked": false, "opacity": 1.0, "folder": 7, "chunks": []}]', "[]")
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_v2_layers("[]", '[{"id": 2, "name": "D", "visible": true, "locked": false, "collapsed": false},' \
		+ ' {"id": 2, "name": "E", "visible": true, "locked": false, "collapsed": false}]')
	assert_eq(r.error, WorldSerializer.ERR_UNREADABLE)
	r = _load_v2_layers('[{"id": 1, "name": "A", "visible": true, "locked": false, "opacity": 1.0, "folder": 2, "chunks": []}]',
		'[{"id": 2, "name": "D", "visible": false, "locked": false, "collapsed": false}]')
	assert_eq(r.error, "")
	assert_false(r.world.layer_visible(r.world.layers[0]))


func test_sauvegarde_v2_supprime_lancien_dossier_chunks_et_les_calques_retires():
	var dir := _ecrire_monde_v1()
	var r := WorldSerializer.load_world(dir, reg)
	var w := r.world
	var extra := LayerData.new(w, w.new_layer_id(), "Extra")
	extra.set_chunk(ChunkData.create_blank(Vector2i(6, 6), "terre"))
	w.set_stack([w.layers[0], extra] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(WorldSerializer.save_world(w, dir, 1), OK)
	assert_false(DirAccess.dir_exists_absolute(dir.path_join("chunks")))
	assert_true(FileAccess.file_exists(dir.path_join("layers/%d/6_6_ground0.png" % extra.id)))
	w.set_stack([w.layers[0]] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(WorldSerializer.save_world(w, dir, 1), OK)
	assert_false(DirAccess.dir_exists_absolute(dir.path_join("layers/%d" % extra.id)))
	assert_eq(WorldSerializer.load_world(dir, reg).world.layers.size(), 1)


func test_details_retires_supprimes_a_la_sauvegarde():
	var w := _filled("m", 1, "herbe")
	var d := DetailChunk.create()
	for id in ["k0", "k1", "k2", "k3", "pas"]:
		d.palette.append(id)
	d.image.set_pixel(3, 4, Color8(254, 0, 0, 0))
	d.image.set_pixel(3, 260, Color8(200, 0, 0, 0))
	d.trace = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	d.trace.set_pixel(5, 5, Color8(10, 140, 200, 255))
	w.layers[0].set_details(Vector2i(6, 6), d)
	var dir := tmp_dir().path_join("d")
	WorldSerializer.save_world(w, dir)
	for name in ["6_6_details0.png", "6_6_details1.png", "6_6_trace.png"]:
		assert_true(FileAccess.file_exists(dir.path_join("layers/1/" + name)), name)
	var r := WorldSerializer.load_world(dir, reg)
	var l := r.world.layers[0].get_details(Vector2i(6, 6))
	assert_eq(l.palette, d.palette)
	assert_eq(l.image.get_data(), d.image.get_data())
	assert_eq(l.trace.get_data(), d.trace.get_data())
	assert_null(r.world.layers[0].get_details(Vector2i(7, 6)))
	w.layers[0].set_details(Vector2i(6, 6), null)
	WorldSerializer.save_world(w, dir)
	assert_false(FileAccess.file_exists(dir.path_join("layers/1/6_6_details0.png")))
	assert_false(FileAccess.file_exists(dir.path_join("layers/1/6_6_trace.png")))


func test_monde_version_2_converti():
	var w := _filled("m", 1, "herbe")
	w.layers[0].get_chunk(Vector2i(6, 6)).ensure_slot("terre_battue")
	var d := DetailChunk.create()
	d.palette = PackedStringArray(["fleurs"])
	d.image.set_pixel(3, 4, Color8(DetailMath.encode(77, true), 0, 0, 0))
	w.layers[0].set_details(Vector2i(6, 6), d)
	var dir := tmp_dir().path_join("v2c")
	WorldSerializer.save_world(w, dir)
	# Rewritten as a palier 1b world: format 2, a details image with flowers in channel 1, the old dirt id.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	data["format_version"] = 2
	for ce in data["layers"][0]["chunks"]:
		if ce.has("details"):
			ce["details"] = true
		if ce["x"] == 6 and ce["y"] == 6:
			ce["palette"] = (ce["palette"] as Array).map(func(id): return "terre" if id == "terre_battue" else id)
	_write(dir.path_join("world.json"), JSON.stringify(data))
	var old := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	old.set_pixel(3, 4, Color8(0, DetailMath.encode(77, true), 0, 9))
	old.save_png(dir.path_join("layers/1/6_6_details.png"))
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.warnings.size(), 0, str(r.warnings))
	assert_true(r.world.layers[0].get_chunk(Vector2i(6, 6)).slot_of("terre_battue") >= 0)
	var l := r.world.layers[0].get_details(Vector2i(6, 6))
	assert_eq(l.palette, PackedStringArray(["fleurs"]))
	assert_eq(l.image.get_data()[DetailMath.index(4 * 256 + 3, 0)], DetailMath.encode(77, true))


func _load_v2_layers(layers_json: String, folders_json: String) -> WorldLoadResult:
	var dir := tmp_dir().path_join("v2")
	DirAccess.make_dir_recursive_absolute(dir)
	_write(dir.path_join("world.json"), '{"format_version": 2, "name": "m", "seed": "1", "size_in_chunks": 16, ' \
		+ '"unlocked": [[6, 6]], "active_layer": -1, "folders": %s, "layers": %s}' % [folders_json, layers_json])
	return WorldSerializer.load_world(dir, reg)


## Weights of the mixed chunk (7, 6) of _ecrire_monde_v1: palette ["herbe", "vierge"], a gradient.
func _v1_weights() -> Array:
	var b0 := PackedByteArray()
	b0.resize(256 * 256 * 4)
	for t in 256 * 256:
		var h := (t % 256)
		b0[t * 4] = h
		b0[t * 4 + 1] = 255 - h
	var b1 := PackedByteArray()
	b1.resize(256 * 256 * 4)
	return [b0, b1]


## A format-1 world (palier 1): (6, 6) 100 % vierge, (7, 6) herbe/vierge, (8, 6) 100 % herbe.
func _ecrire_monde_v1() -> String:
	var dir := tmp_dir().path_join("v1")
	DirAccess.make_dir_recursive_absolute(dir.path_join("chunks"))
	var full := PackedByteArray()
	full.resize(256 * 256 * 4)
	for t in 256 * 256:
		full[t * 4] = 255
	var zero := PackedByteArray()
	zero.resize(256 * 256 * 4)
	var mixed := _v1_weights()
	var grounds := {Vector2i(6, 6): [full, zero], Vector2i(7, 6): mixed, Vector2i(8, 6): [full, zero]}
	for c in grounds:
		for i in 2:
			Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, grounds[c][i]) \
				.save_png(dir.path_join("chunks/%d_%d_ground%d.png" % [c.x, c.y, i]))
	_write(dir.path_join("world.json"), JSON.stringify({"format_version": 1, "name": "ancien", "seed": "5",
		"size_in_chunks": 16, "chunks": [
			{"x": 6, "y": 6, "palette": ["vierge"]},
			{"x": 7, "y": 6, "palette": ["herbe", "vierge"]},
			{"x": 8, "y": 6, "palette": ["herbe"], "genere_intact": true}]}, "\t"))
	return dir


# --- Format 4 (décor, ADR-0015) ---

func _decor_registry() -> DecorTypeRegistry:
	var r := DecorTypeRegistry.new()
	r.load_from_file(DecorTypeRegistry.DEFAULT_PATH)
	return r


func _with_decor() -> WorldData:
	var w := _filled("m", 1, "herbe")
	var l := w.layers[0]
	var a := DecorItem.new()
	a.id = w.new_decor_id()
	a.type_id = "chene"
	a.pos = Vector2(6500.25, 6600.5)
	a.forme = 2
	a.taille = 1.37
	a.angle = deg_to_rad(123.0)
	a.ecart = Vector3(0.01, -0.2, 0.15)
	l.add_decor(a)
	var b := DecorItem.new()
	b.id = w.new_decor_id()
	b.type_id = "rocher"
	b.pos = Vector2(6700, 6550)
	b.naturelle = false
	b.couleur = Color("#a03c28")
	b.opacite = 0.5
	l.add_decor(b)
	return w


func test_decor_aller_retour_garde_chaque_champ():
	var w := _with_decor()
	var dir := tmp_dir().path_join("d4")
	assert_eq(WorldSerializer.save_world(w, dir), OK)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	assert_eq(int(data["format_version"]), WorldSerializer.FORMAT_VERSION)
	var entries: Array = data["layers"][0]["decors"]
	assert_eq(entries.size(), 2)
	assert_almost_eq(float(entries[0]["angle"]), 123.0, "angle en degrés", 1e-4)
	assert_eq(entries[0]["couleur"], "naturelle")
	assert_false(entries[0].has("opacite"), "opacité 1 omise")
	assert_eq(entries[1]["couleur"], "#a03c28")
	var r := WorldSerializer.load_world(dir, reg, _decor_registry())
	assert_eq(r.error, "")
	assert_eq(r.warnings.size(), 0, str(r.warnings))
	var src := w.layers[0].decor.all()
	var got := r.world.layers[0].decor.all()
	assert_eq(got.size(), 2)
	for i in 2:
		assert_eq(got[i].id, src[i].id)
		assert_eq(got[i].type_id, src[i].type_id)
		assert_eq(got[i].pos, src[i].pos)
		assert_eq(got[i].forme, src[i].forme)
		assert_almost_eq(got[i].taille, src[i].taille, "taille", 1e-6)
		assert_almost_eq(got[i].angle, src[i].angle, "angle", 1e-6)
		assert_eq(got[i].naturelle, src[i].naturelle)
		assert_eq(got[i].couleur.to_html(false), src[i].couleur.to_html(false))
		assert_true(got[i].ecart.is_equal_approx(src[i].ecart), str(got[i].ecart))
		assert_almost_eq(got[i].opacite, src[i].opacite, "opacité", 1e-6)


func test_compteur_d_ids_de_decor_repart_au_dessus():
	var w := _with_decor()
	var dir := tmp_dir().path_join("d4ids")
	WorldSerializer.save_world(w, dir)
	var txt := FileAccess.get_file_as_string(dir.path_join("world.json")).replace('"id": 2,', '"id": 57,')
	_write(dir.path_join("world.json"), txt)
	var r := WorldSerializer.load_world(dir, reg, _decor_registry())
	assert_eq(r.error, "")
	assert_true(r.world.layers[0].decor.has(57))
	assert_eq(r.world.new_decor_id(), 58)


func test_monde_format_3_s_ouvre_sans_decor():
	var w := _with_decor()
	var dir := tmp_dir().path_join("d3")
	WorldSerializer.save_world(w, dir)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	data["format_version"] = 3
	data["layers"][0].erase("decors")
	_write(dir.path_join("world.json"), JSON.stringify(data))
	var r := WorldSerializer.load_world(dir, reg, _decor_registry())
	assert_eq(r.error, "")
	assert_true(r.world.layers[0].decor.is_empty())
	assert_eq(r.world.new_decor_id(), 1)


func test_type_de_decor_inconnu_garde_et_reecrit_avec_avertissement():
	var w := _with_decor()
	var dir := tmp_dir().path_join("d4inc")
	WorldSerializer.save_world(w, dir)
	var txt := FileAccess.get_file_as_string(dir.path_join("world.json")).replace('"rocher"', '"baobab"')
	_write(dir.path_join("world.json"), txt)
	var r := WorldSerializer.load_world(dir, reg, _decor_registry())
	assert_eq(r.error, "")
	assert_eq(r.warnings, PackedStringArray(["Type de décor inconnu : baobab"]))
	assert_eq(r.world.layers[0].decor.get_item(2).type_id, "baobab")
	var dir2 := tmp_dir().path_join("d4inc2")
	WorldSerializer.save_world(r.world, dir2)
	assert_true(FileAccess.get_file_as_string(dir2.path_join("world.json")).contains('"baobab"'))


func test_entree_de_decor_invalide_illisible():
	var w := _with_decor()
	var dir := tmp_dir().path_join("d4bad")
	WorldSerializer.save_world(w, dir)
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	var bad_entries := [
		"pas un objet",
		{"id": 1, "type": "chene", "x": 1, "y": 2, "forme": 0, "taille": 1, "angle": 0, "couleur": "naturelle"},
		{"id": 1, "type": "chene", "x": "a", "y": 2, "forme": 0, "taille": 1, "angle": 0, "couleur": "naturelle", "ecart": [0, 0, 0]},
		{"id": 1, "type": "chene", "x": 1, "y": 2, "forme": 0, "taille": 1, "angle": 0, "couleur": "rouge", "ecart": [0, 0, 0]},
		{"id": 1, "type": "chene", "x": 1, "y": 2, "forme": 0, "taille": 1, "angle": 0, "couleur": "naturelle", "ecart": [0, 0]},
		{"id": 0, "type": "chene", "x": 1, "y": 2, "forme": 0, "taille": 1, "angle": 0, "couleur": "naturelle", "ecart": [0, 0, 0]},
		{"id": 1, "type": "chene", "x": 1, "y": 2, "forme": 0, "taille": 1, "angle": 0, "couleur": "naturelle", "ecart": [0, 0, 0], "opacite": "x"},
	]
	for bad in bad_entries:
		var data: Dictionary = good.duplicate(true)
		data["layers"][0]["decors"] = [bad]
		_write(dir.path_join("world.json"), JSON.stringify(data))
		var r := WorldSerializer.load_world(dir, reg, _decor_registry())
		assert_eq(r.error, WorldSerializer.ERR_UNREADABLE, str(bad))
	var dup: Dictionary = good.duplicate(true)
	dup["layers"][0]["decors"] = [good["layers"][0]["decors"][0], good["layers"][0]["decors"][0]]
	_write(dir.path_join("world.json"), JSON.stringify(dup))
	assert_eq(WorldSerializer.load_world(dir, reg, _decor_registry()).error, WorldSerializer.ERR_UNREADABLE, "id en double")
	var not_list: Dictionary = good.duplicate(true)
	not_list["layers"][0]["decors"] = {}
	_write(dir.path_join("world.json"), JSON.stringify(not_list))
	assert_eq(WorldSerializer.load_world(dir, reg, _decor_registry()).error, WorldSerializer.ERR_UNREADABLE, "pas une liste")


# --- Races, format 5 (ADR-0016 §5) ------------------------------------------------------------------------

func _races_session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("Peuples", "4", WorldSession.Template.VIERGE)
	return s


func _parts() -> RacePartRegistry:
	var p := RacePartRegistry.new()
	p.load_from_file(RacePartRegistry.DEFAULT_PATH)
	return p


func _edit_json(dir: String, change: Callable) -> void:
	var path := dir.path_join("world.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	change.call(data)
	_write(path, JSON.stringify(data, "\t"))


func _race_dicts(w: WorldData) -> String:
	return JSON.stringify(w.races.map(func(r: RaceDef): return r.to_dict()))


func test_races_aller_retour():
	var s := _races_session()
	s.set_race_value(2, "taille", 1.3)
	s.set_race_colors(3, "tenues", PackedColorArray([Color("#123456"), Color("#abcdef")]))
	s.set_race_variant(4, "ailes", "fee", true)
	var sid := s.surprise_race(11)
	s.remove_race(1)
	var dir := tmp_dir().path_join("peuples")
	assert_eq(WorldSerializer.save_world(s.world, dir), OK)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	assert_eq(int(data["format_version"]), WorldSerializer.FORMAT_VERSION)
	assert_eq(data["races"][0]["nom"], "Elfes sylvains")
	var r := WorldSerializer.load_world(dir, reg, null, _parts())
	assert_eq(r.error, "")
	assert_eq(r.warnings.size(), 0)
	assert_eq(_race_dicts(r.world), _race_dicts(s.world))
	assert_true(r.world.new_race_id() > sid)


func test_monde_de_format_4_recoit_les_races_d_exemple():
	var s := _races_session()
	s.remove_race(1)
	var dir := tmp_dir().path_join("ancien")
	WorldSerializer.save_world(s.world, dir)
	_edit_json(dir, func(d: Dictionary): d["format_version"] = 4; d.erase("races"))
	var r := WorldSerializer.load_world(dir, reg, null, _parts())
	assert_eq(r.error, "")
	assert_eq(r.world.races.map(func(x: RaceDef): return x.name), ["Humains", "Elfes sylvains", "Orcs", "Lapinins"])
	assert_eq(r.world.new_race_id(), 5)


func test_variante_inconnue_gardee_avec_avertissement():
	var s := _races_session()
	var dir := tmp_dir().path_join("retouche")
	WorldSerializer.save_world(s.world, dir)
	_edit_json(dir, func(d: Dictionary): d["races"][0]["pieces"]["cornes"] = ["antennes", "bosses"])
	var r := WorldSerializer.load_world(dir, reg, null, _parts())
	assert_eq(r.error, "")
	assert_eq(Array(r.warnings), [WorldSerializer.WARN_UNKNOWN_VARIANT % "antennes"])
	assert_eq(Array(r.world.race_by_id(1).permis["cornes"]), ["antennes", "bosses"])
	var dir2 := tmp_dir().path_join("retouche2")
	WorldSerializer.save_world(r.world, dir2)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir2.path_join("world.json")))
	assert_eq(data["races"][0]["pieces"]["cornes"], ["antennes", "bosses"])


func test_piece_absente_prend_sa_premiere_variante():
	var s := _races_session()
	var dir := tmp_dir().path_join("sans_ailes")
	WorldSerializer.save_world(s.world, dir)
	_edit_json(dir, func(d: Dictionary): d["races"][1]["pieces"].erase("ailes"))
	var r := WorldSerializer.load_world(dir, reg, null, _parts())
	assert_eq(r.error, "")
	assert_eq(Array(r.world.race_by_id(2).permis["ailes"]), ["aucune"])


func test_race_sans_nom_rend_le_monde_illisible():
	var s := _races_session()
	var dir := tmp_dir().path_join("sans_nom")
	WorldSerializer.save_world(s.world, dir)
	_edit_json(dir, func(d: Dictionary): d["races"][2].erase("nom"))
	assert_eq(WorldSerializer.load_world(dir, reg, null, _parts()).error, WorldSerializer.ERR_UNREADABLE)
	_edit_json(dir, func(d: Dictionary): d["races"][2] = 3)
	assert_eq(WorldSerializer.load_world(dir, reg, null, _parts()).error, WorldSerializer.ERR_UNREADABLE)


func test_la_session_recharge_ses_races():
	var s := _races_session()
	s.rename_race(1, "Gens")
	assert_eq(s.save(), OK)
	var s2 := WorldSession.new(s._worlds_root)
	assert_eq(s2.load_world_dir(s.dir_name).error, "")
	assert_eq(s2.world.race_by_id(1).name, "Gens")


# --- The simulation, format 6 (ADR-0017 §6) -----------------------------------------------------------------

func _sim_session(dir_root: String) -> WorldSession:
	var s := WorldSession.new(dir_root)
	s.new_world("Serveur", "7", WorldSession.Template.VIERGE)
	return s


func _sim_signature(w: WorldData) -> String:
	var st := w.sim
	var advs := st.adventurers.map(func(a: Adventurer): return a.to_dict())
	return JSON.stringify([st.clock.minutes, st.clock.paused, st.settings.to_dict(), st.arrival, st.opened,
		st.world_changes, st.next_id, str(st.rng_state), advs])


func _reload(s: WorldSession) -> WorldSession:
	assert_eq(s.save(), OK)
	var s2 := WorldSession.new(s._worlds_root)
	assert_eq(s2.load_world_dir(s.dir_name).error, "")
	return s2


func test_simulation_aller_retour():
	var s := _sim_session(tmp_dir())
	s.world.sim.settings.patience_index = 3
	for i in 400:
		s.step_simulation(0.5)
	var st := s.world.sim
	assert_true(st.online().size() > 0, "quelqu'un en ligne")
	var data_dir := s._worlds_root.path_join(s.dir_name)
	var s2 := _reload(s)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_dir.path_join("world.json")))
	assert_eq(int(data["format_version"]), WorldSerializer.FORMAT_VERSION)
	assert_true(data.has("simulation"))
	assert_eq(_sim_signature(s2.world), _sim_signature(s.world))
	assert_eq(s2.world.sim.place_changed, st.place_changed)
	assert_eq(s2.world.sim.chunks_unlocked, st.chunks_unlocked)
	# two loads of the same save then run the same way
	var s3 := WorldSession.new(s._worlds_root)
	s3.load_world_dir(s.dir_name)
	for i in 200:
		s2.step_simulation(0.5)
		s3.step_simulation(0.5)
	assert_eq(s2.world.sim.adventurers.map(func(a): return a.pos), s3.world.sim.adventurers.map(func(a): return a.pos))


func test_sauvegarde_pendant_une_conversation():
	var s := _sim_session(tmp_dir())
	s.world.sim.settings.opening_count = 2
	s.step_simulation(0.016)
	var st := s.world.sim
	for i in 400:
		if st.online().size() == 2:
			break
		s.step_simulation(0.5)
	var a: Adventurer = st.adventurers[0]
	var b: Adventurer = st.adventurers[1]
	b.pos = a.pos + Vector2(20, 0)
	s.simulation.start_talk(a, b)
	s.step_simulation(0.5)
	var s2 := _reload(s)
	var a2: Adventurer = s2.world.sim.by_id(a.id)
	var b2: Adventurer = s2.world.sim.by_id(b.id)
	assert_true(a2.online and b2.online)
	for x in [a2, b2]:
		assert_eq(x.talk_with, -1)
		assert_eq(x.activity, "")
		assert_eq(s2.simulation.talk_starter(x.id), -1)
		assert_true(x.session_end > s2.world.sim.clock.minutes)
	s2.step_simulation(1.5)
	assert_true(a2.activity != "" and b2.activity != "")


func test_monde_de_format_5_ouvre_son_serveur():
	var s := _sim_session(tmp_dir())
	assert_eq(s.save(), OK)
	var dir := s._worlds_root.path_join(s.dir_name)
	_edit_json(dir, func(d: Dictionary): d["format_version"] = 5; d.erase("simulation"))
	var s2 := WorldSession.new(s._worlds_root)
	assert_eq(s2.load_world_dir(s.dir_name).error, "")
	assert_false(s2.world.sim.opened)
	s2.step_simulation(0.016)
	assert_true(s2.world.sim.opened)
	assert_eq(s2.world.sim.adventurers.size(), 8)


func test_race_inconnue_fait_partir():
	var s := _sim_session(tmp_dir())
	s.step_simulation(0.016)
	var a: Adventurer = s.world.sim.adventurers[0]
	a.race_id = 99
	var s2 := _reload(s)
	var a2: Adventurer = s2.world.sim.by_id(a.id)
	assert_eq(a2.status, Adventurer.Status.PARTI)
	assert_eq(a2.depart["raison"], "race")
	assert_true(a2.race_snapshot.is_empty())
