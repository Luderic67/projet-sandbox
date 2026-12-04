extends TestCase


func test_charge_les_types_par_defaut():
	var reg := GroundTypeRegistry.new()
	assert_eq(reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(reg.ids(), PackedStringArray(["vierge", "herbe", "terre", "roche", "sable", "boue", "neige"]))
	assert_eq(reg.get_def("terre").display_name, "Terre")
	assert_eq(reg.color_of("herbe"), Color("#5f7040"))
	assert_eq(reg.color_of("vierge"), Color("#34322e"))
	assert_eq(GroundTypeRegistry.DEFAULT_GROUND_ID, "vierge")


func test_identifiant_inconnu_donne_null_et_couleur_de_repli():
	var reg := GroundTypeRegistry.new()
	reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH)
	assert_null(reg.get_def("lave"))
	assert_false(reg.has("lave"))
	assert_eq(reg.color_of("lave"), GroundTypeRegistry.FALLBACK_COLOR)


func test_identifiant_en_double_est_une_erreur():
	var reg := GroundTypeRegistry.new()
	var errs := reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#000000","priority":0},{"id":"a","name":"B","base_color":"#ffffff","priority":1}]}')
	assert_eq(errs.size(), 1)
	assert_true(errs[0].contains("« a »"), errs[0])
	assert_eq(reg.ids().size(), 0)


func test_champ_manquant_ou_couleur_invalide_est_une_erreur():
	var reg := GroundTypeRegistry.new()
	assert_eq(reg.load_from_string('{"ground_types":[{"id":"a","base_color":"#000000","priority":0}]}').size(), 1)
	assert_eq(reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"pas une couleur","priority":0}]}').size(), 1)


func test_json_illisible_est_une_erreur():
	assert_eq(GroundTypeRegistry.new().load_from_string("{ pas du json").size(), 1)


func test_textures_par_defaut():
	var reg := GroundTypeRegistry.new()
	assert_eq(reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(reg.warnings.size(), 0)
	assert_eq(reg.get_def("herbe").texture.motif, GroundTexture.Motif.PRAIRIE)
	assert_eq(reg.get_def("terre").texture.motif, GroundTexture.Motif.CAILLOUX)
	assert_eq(reg.get_def("roche").texture.motif, GroundTexture.Motif.FISSURES)
	assert_eq(reg.get_def("sable").texture.motif, GroundTexture.Motif.GRAIN)
	assert_eq(reg.get_def("vierge").texture.motif, GroundTexture.Motif.APLAT)


func test_texture_absente_donne_un_aplat_sans_avertissement():
	var reg := GroundTypeRegistry.new()
	reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#102030","priority":0}]}')
	assert_eq(reg.get_def("a").texture.motif, GroundTexture.Motif.APLAT)
	assert_eq(reg.warnings.size(), 0)


func test_motif_inconnu_donne_un_aplat_et_un_avertissement():
	var reg := GroundTypeRegistry.new()
	var errs := reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#102030","priority":0,"texture":{"motif":"spirales","nuance":0.5}}]}')
	assert_eq(errs.size(), 0)
	assert_eq(reg.get_def("a").texture.motif, GroundTexture.Motif.APLAT)
	assert_eq(reg.warnings, PackedStringArray(["Type de sol « a » : motif inconnu « spirales », affiché en aplat."]))


func test_parametres_bornes_entre_0_et_1():
	var reg := GroundTypeRegistry.new()
	reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#102030","priority":0,"texture":{"motif":"grain","nuance":2,"grain":-1,"densite":0.25,"contraste":"x"}}]}')
	var t := reg.get_def("a").texture
	assert_eq(t.params(), Vector4(1.0, 0.0, 0.25, 0.0))


func test_identifiant_transparent_reserve():
	var reg := GroundTypeRegistry.new()
	var errs := reg.load_from_string('{"ground_types":[{"id":"transparent","name":"T","base_color":"#000000","priority":0}]}')
	assert_eq(errs, PackedStringArray(["Type de sol « transparent » : identifiant réservé."]))
