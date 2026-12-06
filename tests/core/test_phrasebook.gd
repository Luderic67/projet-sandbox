extends TestCase
## The adventurers' phrases (ADR-0017 §4): the shipped file, its checks, no immediate repeat, and the place-holders.

const VARS := {"decor": "chênes", "lieu": "la forêt au nord", "nom": "Brakka"}


func _book() -> Phrasebook:
	var b := Phrasebook.new()
	var errors := b.load_from_file()
	assert_eq(errors, PackedStringArray())
	return b


func test_le_fichier_livre_se_charge():
	var b := _book()
	for topic in Phrasebook.TOPICS:
		for c in 3:
			assert_true(b.count(topic, c) >= 8, "%s %d" % [topic, c])


func test_phrases_de_la_spec_presentes():
	var b := _book()
	for p in ["Quelqu'un sait où on trouve du minerai ?", "Aucune idée, j'ai rien vu non plus.", "Joli coin, ces {decor}.",
			"C'est vide par ici.", "Plein de {decor} ici… dommage qu'on ne puisse rien en faire.",
			"Encore rien à récolter par ici…", "Si demain c'est pareil, j'arrête.", "J'ai fait le tour.",
			"Il n'y a rien à récolter ici…"]:
		assert_true(b.has_template(p), p)


func test_un_sujet_a_7_tournures_est_une_erreur():
	var data := {}
	for topic in Phrasebook.TOPICS:
		data[topic] = {}
		for key in Adventurer.CARACTERE_KEYS:
			data[topic][key] = ["a", "b", "c", "d", "e", "f", "g", "h"]
	data["salut"]["ronchon"] = ["a", "b", "c", "d", "e", "f", "g"]
	var path := tmp_dir().path_join("phrases.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var errors := Phrasebook.new().load_from_file(path)
	assert_eq(errors.size(), 1)
	assert_true("salut" in errors[0] and "ronchon" in errors[0], errors[0] if errors.size() > 0 else "")


func test_un_sujet_manquant_est_une_erreur():
	var path := tmp_dir().path_join("phrases.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	assert_eq(Phrasebook.new().load_from_file(path).size(), Phrasebook.TOPICS.size())


func test_jamais_deux_fois_de_suite():
	var b := _book()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var last := ""
	for i in 50:
		var p := b.pick("plainte_recolte", Adventurer.Caractere.NEUTRE, rng, VARS, PackedStringArray([last]))
		assert_true(p != last, p)
		last = p


func test_reperes_remplaces():
	var b := _book()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := 0
	for i in 20:
		if "chênes" in b.pick("decor_dense", Adventurer.Caractere.ENJOUE, rng, VARS):
			seen += 1
	assert_true(seen > 0, "{decor} jamais remplacé par chênes")
	for topic in Phrasebook.TOPICS:
		for c in 3:
			for i in 10:
				var s := b.pick(topic, c, rng, VARS)
				assert_false("{" in s, s)
				assert_true(s != "", topic)


func test_repere_absent_ne_laisse_pas_d_accolade():
	var b := _book()
	var rng := RandomNumberGenerator.new()
	for i in 20:
		assert_false("{" in b.pick("decor_dense", 1, rng), "sans variables")
