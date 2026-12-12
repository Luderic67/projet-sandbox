extends TestCase


func test_quatre_types_dans_l_ordre():
	var c := WaterCatalog.load_default()
	assert_eq(c.errors.size(), 0)
	assert_eq(c.type_ids(), PackedStringArray(["mer", "lac", "marais", "riviere"]))
	assert_eq(c.type_name("riviere"), "Rivière")


func test_cinq_couleurs_et_leurs_noms():
	var c := WaterCatalog.load_default()
	var names := PackedStringArray()
	for id in c.colour_ids():
		names.append(c.colour_name(id))
	assert_eq(names, PackedStringArray(["Eau de mer", "Eau claire", "Eau calme", "Eau sale", "Eau marécageuse"]))
	assert_eq(c.colour("eau_de_mer")["profond"], Color8(16, 36, 50))


func test_couleur_par_defaut_de_chaque_type():
	var c := WaterCatalog.load_default()
	assert_eq(c.default_colour("mer"), "eau_de_mer")
	assert_eq(c.default_colour("lac"), "eau_calme")
	assert_eq(c.default_colour("marais"), "eau_marecageuse")
	assert_eq(c.default_colour("riviere"), "eau_claire")


func test_animations_de_la_maquette():
	var c := WaterCatalog.load_default()
	assert_almost_eq(c.anim("mer").x, 1.0)
	assert_almost_eq(c.anim("lac").y, 0.6)
	assert_almost_eq(c.anim("marais").w, 1.0)
	assert_almost_eq(c.anim("riviere").z, 1.0)


func test_identifiant_inconnu_donne_le_defaut_avec_avertissement():
	var c := WaterCatalog.load_default()
	assert_eq(c.type_index("soupe"), 0)
	assert_eq(c.colour_index("rose"), 0)
	assert_eq(c.warnings.size(), 2)


func test_fichier_illisible_signale():
	var c := WaterCatalog.new()
	assert_true(c.load_strings("{}", "{}").size() > 0)
