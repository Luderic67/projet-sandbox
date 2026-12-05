extends TestCase


var _parts: RacePartRegistry


func before_each():
	_parts = RacePartRegistry.new()
	_parts.load_from_file(RacePartRegistry.DEFAULT_PATH)


func _race() -> RaceDef:
	var r := RaceDef.new()
	r.id = 1
	r.name = "Test"
	r.peaux = PackedColorArray([Color("#f3dcc4"), Color("#e2b893"), Color("#b9835e")])
	r.cheveux = PackedColorArray([Color("#4a3426"), Color("#1f1a18")])
	r.tenues = PackedColorArray([Color("#7a8a6a")])
	for part in _parts.part_ids():
		r.permis[part] = PackedStringArray([_parts.variant_ids(part)[0]])
	r.permis["coiffure"] = PackedStringArray(["courte", "meche", "chignon", "longue", "couettes"])
	return r


func test_fnv1a_de_reference():
	assert_eq(RaceRoller.fnv1a(""), 2166136261)
	assert_eq(RaceRoller.fnv1a("a"), 3826002220)


func test_meme_graine_meme_individu():
	var r := _race()
	var a := RaceRoller.look(r, 42, _parts)
	var b := RaceRoller.look(r, 42, _parts)
	assert_eq(a.peau, b.peau)
	assert_eq(a.cheveux, b.cheveux)
	assert_eq(a.variants, b.variants)
	assert_eq(a.size, b.size)
	assert_eq(a.phase, b.phase)
	assert_eq(a.blink_period, b.blink_period)


func test_les_individus_varient():
	var r := _race()
	var seen := {}
	for g in 200:
		seen[RaceRoller.look(r, g, _parts).variants["coiffure"]] = true
	assert_true(seen.size() >= 3, str(seen.keys()))
	for k in seen:
		assert_true(k in r.permis["coiffure"], k)


func test_chances_egales():
	var r := _race()
	r.permis["coiffure"] = PackedStringArray(["courte", "longue", "crete"])
	var counts := {"courte": 0, "longue": 0, "crete": 0}
	for g in 3000:
		counts[RaceRoller.look(r, g, _parts).variants["coiffure"]] += 1
	for k in counts:
		assert_true(absf(counts[k] / 3000.0 - 1.0 / 3.0) < 0.04, "%s : %d" % [k, counts[k]])


func test_decocher_ne_change_que_ceux_qui_la_portaient():
	var r := _race()
	var before := []
	for g in 300:
		before.append(RaceRoller.look(r, g, _parts))
	r.permis["coiffure"] = PackedStringArray(["courte", "meche", "chignon", "couettes"])
	for g in 300:
		var after := RaceRoller.look(r, g, _parts)
		var old: IndividualLook = before[g]
		if old.variants["coiffure"] != "longue":
			assert_eq(after.variants["coiffure"], old.variants["coiffure"], "graine %d" % g)
		assert_eq(after.peau, old.peau)
		assert_eq(after.size, old.size)


func test_ajouter_une_couleur_ne_prend_qu_a_elle_meme():
	var r := _race()
	var before := []
	for g in 300:
		before.append(RaceRoller.look(r, g, _parts))
	var nouvelle := Color("#5a3a2a")
	r.peaux.append(nouvelle)
	var took := 0
	for g in 300:
		var p := RaceRoller.look(r, g, _parts).peau
		if p != (before[g] as IndividualLook).peau:
			assert_eq(p.to_html(false), nouvelle.to_html(false))
			took += 1
	assert_true(took > 0)


func test_taille_dans_l_ecart():
	var r := _race()
	r.ecart = 0.1
	var lo := 9.0
	var hi := 0.0
	for g in 500:
		var s := RaceRoller.look(r, g, _parts).size
		lo = minf(lo, s)
		hi = maxf(hi, s)
	assert_true(lo >= 0.9 and hi <= 1.1, "%f %f" % [lo, hi])
	assert_true(hi - lo > 0.15)
	r.ecart = 0.0
	assert_eq(RaceRoller.look(r, 3, _parts).size, 1.0)


func test_phase_et_clignement_dans_leurs_plages():
	var r := _race()
	for g in 200:
		var l := RaceRoller.look(r, g, _parts)
		assert_true(l.phase >= 0.0 and l.phase < 1.0)
		assert_true(l.blink_period >= 2.5 and l.blink_period <= 6.0)


func test_variante_inconnue_jamais_tiree():
	var r := _race()
	r.permis["cornes"] = PackedStringArray(["antennes", "bosses"])
	for g in 100:
		assert_eq(RaceRoller.look(r, g, _parts).variants["cornes"], "bosses")
	r.permis["cornes"] = PackedStringArray(["antennes"])
	assert_eq(RaceRoller.look(r, 1, _parts).variants["cornes"], "aucune")


func test_repere_au_dessus_de_la_tete():
	var r := _race()
	r.ecart = 0.0
	var l := RaceRoller.look(r, 1, _parts)
	assert_true(RaceRoller.head_anchor(r, l).is_equal_approx(Vector2(0, -24.3)))
	r.taille = 1.4
	r.tete = 1.2
	assert_true(RaceRoller.head_anchor(r, l).is_equal_approx(Vector2(0, -((16.2 + 6.1 * 1.2) * 1.4 + 2.0))))


func test_copie_independante_et_bornes():
	var r := _race()
	var c := r.copy()
	c.permis["coiffure"].append("crete")
	c.peaux.append(Color.RED)
	assert_eq(r.permis["coiffure"].size(), 5)
	assert_eq(r.peaux.size(), 3)
	assert_eq(RaceDef.clamp_value("taille", 3.0), 1.4)
	assert_eq(RaceDef.clamp_value("tete", 0.1), 0.8)
	assert_eq(RaceDef.clamp_value("ecart", -1.0), 0.0)
