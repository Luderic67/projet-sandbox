extends TestCase


const CATALOGUE := ["chene", "bouleau", "saule", "sapin", "pin", "epicea_neige", "arbre_mort",
	"buisson", "buisson_baies", "ronces", "fougeres", "roseaux", "hautes_herbes", "champignons",
	"rocher", "rocher_moussu", "eboulis", "menhir", "souche", "tronc"]


func _entry(extra := {}) -> Dictionary:
	var e := {"id": "x", "name": "X", "famille": "arbres", "dessin": "chene", "couleur": "#3a4e2d",
		"etendue": 84, "rayon": 26, "ombre": [28, 23], "formes": 3}
	e.merge(extra, true)
	return e


func _load(entries: Array) -> Array:
	var r := DecorTypeRegistry.new()
	var errors := r.load_from_string(JSON.stringify({"decor_types": entries}))
	return [r, errors]


func test_catalogue_par_defaut():
	var r := DecorTypeRegistry.new()
	assert_eq(r.load_from_file(DecorTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(r.warnings.size(), 0)
	assert_eq(r.defs().map(func(d): return d.id), CATALOGUE)
	var chene := r.get_def("chene")
	assert_eq(chene.name, "Chêne")
	assert_eq(chene.famille, "arbres")
	assert_eq(chene.etendue, 108.0)
	assert_eq(chene.rayon, 26.0)
	assert_eq(chene.couleur.to_html(false), "3a4e2d")
	assert_eq(chene.formes, 3)
	assert_eq(r.get_def("tronc").ombre, Vector2(30, 7))
	assert_eq(r.by_family("roches").map(func(d): return d.id), ["rocher", "rocher_moussu", "eboulis", "menhir"])
	assert_eq(r.by_family("bois").map(func(d): return d.id), ["souche", "tronc"])
	assert_true(r.has("menhir"))
	assert_false(r.has("tonneau"))
	for d in r.defs():
		assert_true(d.formes >= 3, d.id)
		assert_true(d.etendue > 0.0 and d.rayon > 0.0, d.id)


func test_champ_manquant_aucun_type():
	var res := _load([_entry({"id": "a"}), _entry({"id": "b"}).duplicate()])
	assert_eq(res[1].size(), 0)
	var bad := _entry({"id": "c"})
	bad.erase("couleur")
	res = _load([_entry({"id": "a"}), bad])
	assert_eq(res[1].size(), 1)
	assert_eq(res[0].defs().size(), 0)


func test_dessin_inconnu_ignore_avec_avertissement():
	var res := _load([_entry({"id": "a"}), _entry({"id": "b", "dessin": "lave"})])
	assert_eq(res[1].size(), 0)
	assert_eq(res[0].defs().map(func(d): return d.id), ["a"])
	assert_eq(res[0].warnings.size(), 1)


func test_moins_de_trois_formes_refuse():
	var res := _load([_entry({"id": "a", "formes": 2})])
	assert_eq(res[1].size(), 1)
	assert_eq(res[0].defs().size(), 0)


func test_famille_et_couleur_invalides_refusees():
	assert_eq(_load([_entry({"famille": "objets"})])[1].size(), 1)
	assert_eq(_load([_entry({"couleur": "vert"})])[1].size(), 1)
	assert_eq(_load([_entry({"id": "a"}), _entry({"id": "a"})])[1].size(), 1)


func test_pied_et_pluriel_du_catalogue():
	var r := DecorTypeRegistry.new()
	assert_eq(r.load_from_file(DecorTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(r.get_def("chene").pied, 8.0)
	assert_eq(r.get_def("chene").pluriel, "chênes")
	assert_eq(r.get_def("fougeres").pied, 0.0)
	assert_eq(r.get_def("rocher_moussu").pied, 17.0)
	assert_eq(r.get_def("saule").pluriel, "saules pleureurs")


func test_pied_absent_vaut_zero_et_pluriel_par_defaut():
	var res := _load([_entry({"id": "a", "name": "Grand Pin"})])
	assert_eq(res[1].size(), 0)
	assert_eq(res[0].get_def("a").pied, 0.0)
	assert_eq(res[0].get_def("a").pluriel, "grand pin")


func test_pied_negatif_refuse():
	assert_eq(_load([_entry({"pied": -1})])[1].size(), 1)
