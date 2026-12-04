extends TestCase


func test_sortes_par_defaut():
	var r := DetailTypeRegistry.new()
	assert_eq(r.load_from_file(DetailTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(r.defs().map(func(d): return d.id), ["petites_herbes", "fleurs", "cailloux"])
	assert_eq(r.by_channel(1).motif, DetailTypeDef.Motif.FLEURS)


func test_canal_en_double_et_motif_inconnu():
	var r := DetailTypeRegistry.new()
	var errs := r.load_from_string('{"detail_types":[{"id":"a","name":"A","channel":0,"motif":"brins"},{"id":"b","name":"B","channel":0,"motif":"brins"}]}')
	assert_eq(errs, PackedStringArray(["Sorte de détail « b » : canal 0 déjà utilisé."]))
	r.load_from_string('{"detail_types":[{"id":"c","name":"C","channel":1,"motif":"spirales"}]}')
	assert_eq(r.warnings, PackedStringArray(["Sorte de détail « c » : motif inconnu « spirales », ignorée."]))
	assert_eq(r.defs().size(), 0)


func test_canal_invalide_et_identifiant_en_double():
	var r := DetailTypeRegistry.new()
	assert_eq(r.load_from_string('{"detail_types":[{"id":"a","name":"A","channel":4,"motif":"brins"}]}'),
		PackedStringArray(["Sorte de détail « a » : canal invalide (0 à 3)."]))
	assert_eq(r.load_from_string('{"detail_types":[{"id":"a","name":"A","channel":0,"motif":"brins"},{"id":"a","name":"A","channel":1,"motif":"brins"}]}'),
		PackedStringArray(["Sorte de détail « a » : identifiant en double."]))


func test_quantite_et_taille_bornees():
	var r := DetailTypeRegistry.new()
	r.load_from_string('{"detail_types":[{"id":"a","name":"A","channel":0,"motif":"brins","quantite":9,"taille":-1}]}')
	assert_eq(r.by_channel(0).quantite, 4.0)
	assert_eq(r.by_channel(0).taille, 0.0)
