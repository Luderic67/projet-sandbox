extends TestCase


func _default() -> TraceTypeRegistry:
	var r := TraceTypeRegistry.new()
	assert_eq(r.load_from_file(TraceTypeRegistry.DEFAULT_PATH).size(), 0)
	return r


func test_trois_sortes_dans_l_ordre():
	assert_eq(_default().ids(), PackedStringArray(["riviere", "route", "sentier"]))


func test_largeurs_de_la_spec():
	var r := _default()
	var expected := {"riviere": [20.0, 48.0, 160.0], "route": [24.0, 36.0, 60.0], "sentier": [8.0, 14.0, 24.0]}
	for id in expected:
		var d := r.get_def(id)
		assert_eq([d.largeur_min, d.largeur_defaut, d.largeur_max], expected[id], id)


func test_ponts_et_couts():
	var r := _default()
	var riv := r.get_def("riviere")
	assert_eq(riv.famille, "eau")
	assert_eq(riv.pont, "")
	assert_eq(riv.name, "Rivière")
	var route := r.get_def("route")
	assert_eq(route.famille, "chemin")
	assert_eq(route.pont, "pierre")
	assert_almost_eq(route.cout, 0.45)
	assert_true(route.ornieres)
	var sentier := r.get_def("sentier")
	assert_eq(sentier.pont, "planches")
	assert_almost_eq(sentier.cout, 0.6)
	assert_false(sentier.ornieres)
	assert_true(route.couleurs.has("coeur"))
	assert_true(riv.couleurs.has("fond"))


func test_fichier_invalide_donne_une_erreur():
	var r := TraceTypeRegistry.new()
	var bad := {"trace_types": [{"id": "x", "name": "X", "famille": "eau", "largeur": [50, 40, 30], "pont": null,
		"cout": 1, "ornieres": false, "couleurs": {}}]}
	assert_eq(r.load_from_string(JSON.stringify(bad)).size(), 1)
	assert_eq(r.ids().size(), 0)
	assert_null(r.get_def("x"))
