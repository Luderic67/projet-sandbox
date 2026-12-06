extends TestCase
## The journal grouped by session, its lines, and the relation labels (spec « Le journal », ADR-0017 §4).

const DAY := 1440.0


func _hm(day: int, h: int, m: int) -> float:
	return (day - 1) * DAY + h * 60 + m


func _names(id: int) -> String:
	return {7: "Brakka"}.get(id, "?")


func _two_sessions() -> Array[JournalEntry]:
	var j: Array[JournalEntry] = []
	j.append(JournalEntry.make(_hm(1, 21, 5), "connexion"))
	j.append(JournalEntry.make(_hm(1, 22, 51), "pense", "Si demain c'est pareil, j'arrête."))
	j.append(JournalEntry.make(_hm(1, 23, 10), "deconnexion", "Part fâché, une heure plus tôt que d'habitude"))
	j.append(JournalEntry.make(_hm(2, 20, 58), "connexion"))
	j.append(JournalEntry.make(_hm(2, 21, 29), "rencontre", "", 7, 5))
	j.append(JournalEntry.make(_hm(2, 21, 40), "pense", "Encore rien à récolter par ici…"))
	return j


func test_sessions_les_plus_recentes_en_haut():
	var s := JournalFormat.sessions(_two_sessions(), _hm(2, 21, 45))
	assert_eq(s.size(), 2)
	assert_eq(s[0]["title"], "Ce soir")
	assert_eq(s[0]["range"], "20:58 – maintenant")
	assert_eq(s[1]["title"], "Hier")
	assert_eq(s[1]["range"], "21:05 – 23:10")
	var first: Array = s[0]["entries"]
	assert_eq(first.size(), 3)
	assert_eq(first[0].k, "pense")
	assert_eq(first[2].k, "connexion")
	assert_eq(s[1]["entries"][0].k, "deconnexion")


func test_titres_aujourdhui_et_jour_n():
	var j: Array[JournalEntry] = [JournalEntry.make(_hm(1, 9, 0), "connexion"), JournalEntry.make(_hm(1, 10, 0), "deconnexion"),
		JournalEntry.make(_hm(4, 9, 0), "connexion")]
	var s := JournalFormat.sessions(j, _hm(4, 9, 30))
	assert_eq(s[0]["title"], "Aujourd'hui")
	assert_eq(s[1]["title"], "Jour 1")


func test_un_depart_hors_session_est_sa_propre_session():
	var j: Array[JournalEntry] = [JournalEntry.make(_hm(1, 21, 0), "connexion"), JournalEntry.make(_hm(1, 22, 0), "deconnexion"),
		JournalEntry.make(_hm(1, 22, 0), "depart", "Quitte le jeu : rien à récolter")]
	var s := JournalFormat.sessions(j, _hm(3, 12, 0))
	assert_eq(s.size(), 2)
	assert_eq(s[0]["entries"][0].k, "depart")
	assert_eq(s[0]["range"], "22:00")


func test_etiquettes_aux_bornes():
	var r := Relation.new()
	for c in [[0.45, "Ami"], [0.44, "Connaissance"], [-0.2, "Connaissance"], [-0.21, "Le froisse"]]:
		r.affinite = c[0]
		assert_eq(r.label(), c[1], str(c[0]))


func test_lignes():
	var meet := JournalFormat.line(JournalEntry.make(0, "rencontre", "", 7, 5), _names)
	assert_eq(meet["text"], "Retrouve Brakka, 5ᵉ fois")
	assert_eq(meet["who_name"], "Brakka")
	assert_eq(JournalFormat.line(JournalEntry.make(0, "rencontre", "", 7, 1), _names)["text"], "Rencontre Brakka")
	var rep := JournalFormat.line(JournalEntry.make(0, "repond", "Aucune idée.", 7), _names)
	assert_eq(rep["verb"], "répond")
	assert_eq(rep["who_name"], "Brakka")
	assert_eq(rep["text"], "« Aucune idée. »")
	assert_eq(JournalFormat.line(JournalEntry.make(0, "pense", "Joli coin."), _names)["verb"], "pense")
	assert_eq(JournalFormat.line(JournalEntry.make(0, "connexion"), _names)["text"], "Se connecte")


func test_depuis():
	assert_eq(JournalFormat.since(0, 42), "42 min")
	assert_eq(JournalFormat.since(0, 72), "1 h 12")
	assert_eq(JournalFormat.since(_hm(1, 20, 0), _hm(2, 10, 0)), "hier")
	assert_eq(JournalFormat.since(_hm(1, 20, 0), _hm(4, 10, 0)), "3 jours")


func test_vu():
	var a := Adventurer.new()
	a.online = true
	assert_eq(JournalFormat.seen(a, 500.0), "maintenant")
	a.online = false
	a.derniere_presence = 200.0
	assert_eq(JournalFormat.seen(a, 500.0), "il y a 5 h")
	assert_eq(JournalFormat.seen(a, 200.0 + 3 * DAY), "il y a 3 j")


func test_filtres():
	assert_eq(JournalEntry.FILTERS["paroles"], ["dit", "repond"])
	assert_eq(JournalEntry.FUTURE_FILTERS.size(), 5)


func test_aller_retour():
	var e := JournalEntry.from_dict(JSON.parse_string(JSON.stringify(JournalEntry.make(12.5, "repond", "Oui.", 3, 0).to_dict())))
	assert_eq([e.t, e.k, e.txt, e.who], [12.5, "repond", "Oui.", 3])
	var r := Relation.new()
	r.other = 4
	r.affinite = -0.3
	r.rencontres = 2
	r.derniere = 99.0
	var b := Relation.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_eq([b.other, b.affinite, b.rencontres, b.derniere], [4, -0.3, 2, 99.0])
	assert_eq(b.label(), "Le froisse")
