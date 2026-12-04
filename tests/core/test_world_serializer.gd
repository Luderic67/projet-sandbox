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
	assert_eq(data["chunks"].size(), 16)
	assert_true(FileAccess.file_exists(dir.path_join("chunks/6_6_ground0.png")))
	assert_true(FileAccess.file_exists(dir.path_join("chunks/6_6_ground1.png")))


func test_resauvegarde_apres_verrouillage_supprime_le_bloc():
	var w := _filled("m", 1, "herbe")
	w.unlock_chunk(Vector2i(0, 0))
	var dir := tmp_dir().path_join("m")
	WorldSerializer.save_world(w, dir)
	w.lock_chunk(Vector2i(0, 0))
	WorldSerializer.save_world(w, dir)
	assert_false(FileAccess.file_exists(dir.path_join("chunks/0_0_ground0.png")))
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
	var txt := FileAccess.get_file_as_string(dir.path_join("world.json")).replace('"format_version": 1', '"format_version": 99')
	_write(dir.path_join("world.json"), txt)
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Ce monde vient d'une version plus récente du jeu (format 99).")


func test_png_manquant():
	var w := _filled("m", 1, "herbe")
	var dir := tmp_dir().path_join("trou")
	WorldSerializer.save_world(w, dir)
	DirAccess.remove_absolute(dir.path_join("chunks/6_6_ground1.png"))
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Données du bloc (6, 6) manquantes ou invalides.")


func test_png_de_mauvaise_taille():
	var w := _filled("m", 1, "herbe")
	var dir := tmp_dir().path_join("taille")
	WorldSerializer.save_world(w, dir)
	Image.create_empty(16, 16, false, Image.FORMAT_RGBA8).save_png(dir.path_join("chunks/7_6_ground0.png"))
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


## Interim (palier 1b, until the format-2 tests of task 8): a world whose layer "Terrain" fills every
## unlocked chunk with one ground type.
func _filled(p_name: String, p_seed: int, ground: String) -> WorldData:
	var w := WorldData.create_new(p_name, p_seed)
	var l := LayerData.new(w, w.new_layer_id(), "Terrain")
	for c in w.unlocked_coords():
		l.set_chunk(ChunkData.create_blank(c, ground))
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	return w
