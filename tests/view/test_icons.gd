extends TestCase


func after_each():
	Icons.release()


func test_chaque_icone_utilisee_existe():
	for n in Icons.NAMES:
		assert_true(FileAccess.file_exists("res://assets/icons/keyline/%s.svg" % n), n)


func test_la_licence_accompagne_les_icones():
	var text := FileAccess.get_file_as_string("res://assets/icons/keyline/LICENSE")
	assert_true(text.begins_with("MIT License"))
	assert_true(text.contains("Keyline Icons"))


func test_texture_a_la_taille_demandee():
	var t := Icons.texture("map", 20)
	assert_not_null(t)
	assert_eq(t.get_size(), Vector2(20, 20))


func test_texture_nette_a_150_pour_cent():
	assert_eq(Icons.texture("map", 20, 1.5).get_size(), Vector2(30, 30))


func test_meme_texture_depuis_le_cache():
	assert_true(Icons.texture("bell", 16) == Icons.texture("bell", 16))
	assert_false(Icons.texture("bell", 16) == Icons.texture("bell", 18))


func test_nom_inconnu_rend_null():
	assert_null(Icons.texture("inconnue", 16))


func test_traits_blancs_teintables():
	var img := Icons.texture("x", 24).get_image()
	var best := Color(0, 0, 0, 0)
	for y in 24:
		for x in 24:
			var c := img.get_pixel(x, y)
			if c.a > best.a:
				best = c
	assert_true(best.a > 0.9)
	assert_true(best.r > 0.95 and best.g > 0.95 and best.b > 0.95)


func test_anciens_ids_ont_leur_icone():
	for old in Icons.LEGACY:
		assert_true(Icons.LEGACY[old] in Icons.NAMES, old)


func test_les_emotes_restent_dessinees():
	for id in ["content", "surpris", "perdu", "ennui", "fache", "reflechit"]:
		assert_true(LineIcons.has(id), id)
	assert_false(LineIcons.has("sprout"))


func test_sim_icon_dessine_une_icone_keyline():
	var i := SimIcon.make("bell", SimTheme.FROST, 16.0)
	assert_true(i.has_icon())
	i.id = "inconnue"
	assert_false(i.has_icon())
	i.free()
