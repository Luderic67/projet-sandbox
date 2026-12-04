extends TestCase


const CATALOGUE := ["petites_herbes", "fleurs", "herbes_seches", "herbes_dunes", "mousse", "racines", "algues",
	"cailloux", "gravillons", "galets", "blocs", "coquillages", "bois_flotte", "feuilles",
	"pas", "sabots", "ornieres", "traces_animaux", "fractures", "fissures", "flaques", "glace"]


func test_catalogue_par_defaut():
	var r := DetailTypeRegistry.new()
	assert_eq(r.load_from_file(DetailTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(r.warnings.size(), 0)
	assert_eq(r.defs().map(func(d): return d.id), CATALOGUE)
	assert_eq(r.get_def("fleurs").motif, DetailTypeDef.Motif.FLEURS)
	assert_eq(DetailTypeDef.MOTIF_NAMES[r.get_def("bois_flotte").motif], "bois_flotte")
	assert_eq(r.get_def("pas").famille, "traces")
	assert_eq(r.by_family("eau").map(func(d): return d.id), ["flaques", "glace"])
	assert_true(r.has("glace"))
	assert_false(r.has("lave"))


func test_seuls_pas_sabots_et_ornieres_suivent_le_trait():
	var r := DetailTypeRegistry.new()
	r.load_from_file(DetailTypeRegistry.DEFAULT_PATH)
	var suivent := r.defs().filter(func(d): return d.suit_le_trait).map(func(d): return d.id)
	assert_eq(suivent, ["pas", "sabots", "ornieres"])
	assert_eq(r.directional_ids(), PackedStringArray(["pas", "sabots", "ornieres"]))


func test_traces_et_eau_dessinees_avant_les_plantes():
	var r := DetailTypeRegistry.new()
	r.load_from_file(DetailTypeRegistry.DEFAULT_PATH)
	assert_true(r.get_def("flaques").draw_order < r.get_def("petites_herbes").draw_order)
	assert_true(r.get_def("pas").draw_order < r.get_def("cailloux").draw_order)


func test_motif_inconnu_et_identifiant_en_double():
	var r := DetailTypeRegistry.new()
	r.load_from_string('{"detail_types":[{"id":"c","name":"C","famille":"objets","motif":"spirales"}]}')
	assert_eq(r.warnings, PackedStringArray(["Sorte de détail « c » : motif inconnu « spirales », ignorée."]))
	assert_eq(r.defs().size(), 0)
	assert_eq(r.load_from_string('{"detail_types":[{"id":"a","name":"A","famille":"plantes","motif":"brins"},{"id":"a","name":"A","famille":"plantes","motif":"brins"}]}'),
		PackedStringArray(["Sorte de détail « a » : identifiant en double."]))


func test_famille_invalide():
	var r := DetailTypeRegistry.new()
	assert_eq(r.load_from_string('{"detail_types":[{"id":"a","name":"A","famille":"meubles","motif":"brins"}]}'),
		PackedStringArray(["Sorte de détail « a » : famille invalide."]))


func test_quantite_et_taille_bornees():
	var r := DetailTypeRegistry.new()
	r.load_from_string('{"detail_types":[{"id":"a","name":"A","famille":"plantes","motif":"brins","quantite":9,"taille":-1}]}')
	assert_eq(r.get_def("a").quantite, 4.0)
	assert_eq(r.get_def("a").taille, 0.0)
