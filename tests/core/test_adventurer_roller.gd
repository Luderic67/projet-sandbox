extends TestCase
## Each adventurer's personality, habits and name (ADR-0017 §1 and §4).

var _names := AdventurerRoller.load_names()


func _race(race_name: String) -> RaceDef:
	for r in RaceDef.examples():
		if r.name == race_name:
			return r
	var r := RaceDef.examples()[0]
	r.name = race_name
	return r


func _roll(graine: int, race := "Humains", taken := {}) -> Adventurer:
	return AdventurerRoller.roll(graine, graine, _race(race), _names, taken, 1080.0)


func test_meme_graine_meme_aventurier():
	var a := _roll(42)
	var b := _roll(42)
	assert_eq(a.nom, b.nom)
	assert_eq(a.penchants, b.penchants)
	assert_eq(a.caractere, b.caractere)
	assert_eq(a.debut, b.debut)


func test_repartitions_sur_400_graines():
	var cars := [0, 0, 0]
	var soir := 0
	for g in 400:
		var a := _roll(g + 1)
		var strong := 0
		for p in a.penchants:
			if p >= 0.6:
				strong += 1
			else:
				assert_true(p <= 0.45 + 1e-6, "penchant faible %f" % p)
		assert_true(strong == 1 or strong == 2, "1 ou 2 envies fortes")
		cars[a.caractere] += 1
		if a.profil == "soir":
			soir += 1
		assert_true(a.duree >= 30 and a.duree <= 240, str(a.duree))
		var r: Array = AdventurerRoller.PROFILES[a.profil]
		var d := a.debut if a.debut >= r[0] else a.debut + 1440
		assert_true(d >= r[0] and d <= r[1], "%s %d" % [a.profil, a.debut])
	assert_almost_eq(cars[0] / 400.0, 0.30, "enjoués", 0.06)
	assert_almost_eq(cars[1] / 400.0, 0.45, "neutres", 0.06)
	assert_almost_eq(cars[2] / 400.0, 0.25, "ronchons", 0.06)
	assert_true(soir >= 176 and soir <= 224, "soir %d" % soir)


func test_noms_par_race():
	assert_true(_roll(3, "Orcs").nom in _names["orcs"])
	assert_true(_roll(3, "Elfes sylvains").nom in _names["elfes"])
	assert_true(_roll(3, "Sylvains").nom in _names["commune"])


func test_pas_de_doublon():
	var taken := {}
	for g in 40:
		var a := _roll(g + 7, "Orcs", taken)
		assert_false(taken.has(a.nom), a.nom)
		taken[a.nom] = true
	assert_eq(taken.size(), 40)
	# the common list too can run out: numbered names
	var all := {}
	for n in _names["orcs"] + _names["commune"]:
		all[n] = true
	var extra := _roll(99, "Orcs", all)
	assert_true(extra.nom.ends_with(" 2"), extra.nom)


func test_humeur_de_depart():
	for g in 50:
		var a := _roll(g + 1)
		var expected := 70.0 + (8.0 if a.caractere == Adventurer.Caractere.ENJOUE else (-8.0 if a.caractere == Adventurer.Caractere.RONCHON else 0.0))
		assert_eq(a.humeur, expected)


func test_aller_retour_dictionnaire():
	var a := _roll(5)
	a.status = Adventurer.Status.PARTI
	a.pos = Vector2(10, 20)
	a.temps_de_jeu = 300.0
	a.plaintes = {"recolte": [1200.0, 1300.0]}
	a.depart = {"t": 1400.0, "raison": "recolte", "changes": 3}
	a.visites = {Vector2i(2, 3): 1100.0}
	a.coins = {Vector2i(2, 3): 6.0}
	var e := JournalEntry.make(1100.0, "pense", "Joli coin.")
	a.journal.append(e)
	var rel := Relation.new()
	rel.other = 9
	rel.affinite = 0.5
	rel.rencontres = 2
	a.relations[9] = rel
	var b := Adventurer.from_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	assert_eq(b.nom, a.nom)
	assert_eq(b.status, Adventurer.Status.PARTI)
	assert_eq(b.pos, Vector2(10, 20))
	assert_eq(b.penchants.size(), 5)
	assert_true(is_equal_approx(b.penchants[0], a.penchants[0]))
	assert_eq(b.plaintes["recolte"].size(), 2)
	assert_eq(b.depart["raison"], "recolte")
	assert_eq(b.visites[Vector2i(2, 3)], 1100.0)
	assert_eq(b.coins[Vector2i(2, 3)], 6.0)
	assert_eq(b.journal.size(), 1)
	assert_eq(b.journal[0].txt, "Joli coin.")
	assert_eq(b.relations[9].affinite, 0.5)
	assert_eq(b.debut, a.debut)
	assert_eq(b.frequence, a.frequence)
	assert_eq(b.graine, a.graine)
