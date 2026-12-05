extends TestCase


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _names(s: WorldSession) -> Array:
	return s.world.races.map(func(r: RaceDef): return r.name)


func test_un_nouveau_monde_a_les_quatre_races_d_exemple():
	var s := _session()
	assert_eq(_names(s), ["Humains", "Elfes sylvains", "Orcs", "Lapinins"])
	assert_eq(s.world.races.map(func(r: RaceDef): return r.id), [1, 2, 3, 4])
	var orcs := s.world.race_by_id(3)
	assert_eq(orcs.carrure, 1.22)
	assert_eq(Array(orcs.permis["bouche"]), ["defenses"])
	assert_eq(Array(s.world.race_by_id(4).permis["oreilles"]), ["lapin"])
	for r in s.world.races:
		for part in s.race_parts.part_ids():
			assert_true(r.permis.has(part), "%s %s" % [r.name, part])
			for v in r.permis[part]:
				assert_true(s.race_parts.has_variant(part, v), "%s %s %s" % [r.name, part, v])


func test_exemple_avec_le_modele_aussi():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.EXEMPLE)
	assert_eq(s.world.races.size(), 4)


func test_ajouter_deux_races():
	var s := _session()
	var a := s.add_race()
	var b := s.add_race()
	assert_eq(s.world.race_by_id(a).name, "Nouvelle race")
	assert_eq(s.world.race_by_id(b).name, "Nouvelle race 2")
	assert_eq(b, a + 1)
	assert_eq(Array(s.world.race_by_id(a).permis["oreilles"]), ["rondes"])


func test_dupliquer_donne_une_copie_independante():
	var s := _session()
	var id := s.duplicate_race(1)
	var c := s.world.race_by_id(id)
	assert_eq(c.name, "Humains (copie)")
	assert_eq(s.world.race_by_id(s.duplicate_race(1)).name, "Humains (copie 2)")
	assert_true(s.set_race_variant(id, "coiffure", "crete", true))
	assert_false("crete" in s.world.race_by_id(1).permis["coiffure"])
	assert_eq(_names(s).slice(0, 3), ["Humains", "Humains (copie 2)", "Humains (copie)"])


func test_supprimer_jusqu_a_la_derniere():
	var s := _session()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	assert_true(s.remove_race(2))
	assert_true(s.remove_race(3))
	assert_true(s.remove_race(4))
	assert_false(s.remove_race(1))
	assert_eq(notices, [WorldSession.MSG_LAST_RACE])
	assert_eq(_names(s), ["Humains"])
	assert_false(s.remove_race(99))


func test_renommer():
	var s := _session()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	assert_false(s.rename_race(1, "Orcs"))
	assert_eq(notices, [WorldSession.MSG_RACE_NAME_TAKEN])
	assert_false(s.rename_race(1, "   "))
	assert_eq(notices.size(), 1)
	assert_eq(s.world.race_by_id(1).name, "Humains")
	assert_true(s.rename_race(1, "  Nains "))
	assert_eq(s.world.race_by_id(1).name, "Nains")


func test_reglages_bornes():
	var s := _session()
	assert_true(s.set_race_value(1, "taille", 3.0))
	assert_eq(s.world.race_by_id(1).taille, 1.4)
	assert_true(s.set_race_value(1, "ecart", 0.15))
	assert_eq(s.world.race_by_id(1).ecart, 0.15)
	assert_false(s.set_race_value(1, "vitesse", 1.0))


func test_palettes_de_une_a_huit_couleurs():
	var s := _session()
	var rev := s.world.race_by_id(1).revision
	assert_false(s.set_race_colors(1, "peaux", PackedColorArray()))
	var nine := PackedColorArray()
	for i in 9:
		nine.append(Color(i / 9.0, 0.5, 0.5))
	assert_false(s.set_race_colors(1, "peaux", nine))
	assert_eq(s.world.race_by_id(1).revision, rev)
	assert_true(s.set_race_colors(1, "tenues", PackedColorArray([Color.RED])))
	assert_eq(s.world.race_by_id(1).tenues, PackedColorArray([Color.RED]))
	assert_false(s.set_race_colors(1, "yeux", PackedColorArray([Color.RED])))


func test_la_derniere_variante_reste():
	var s := _session()
	var rev := s.world.race_by_id(1).revision
	assert_false(s.set_race_variant(1, "oreilles", "rondes", false))
	assert_eq(Array(s.world.race_by_id(1).permis["oreilles"]), ["rondes"])
	assert_eq(s.world.race_by_id(1).revision, rev)
	assert_false(s.set_race_variant(1, "oreilles", "antennes", true))
	assert_true(s.set_race_variant(1, "oreilles", "elfe", true))
	assert_true(s.set_race_variant(1, "oreilles", "rondes", false))
	assert_eq(Array(s.world.race_by_id(1).permis["oreilles"]), ["elfe"])


func test_chaque_changement_signale_et_rend_le_monde_modifie():
	var s := _session()
	assert_eq(s.save(), OK)
	assert_false(s.is_dirty)
	var count := [0]
	s.world.races_changed.connect(func(): count[0] += 1)
	var rev := s.world.race_by_id(1).revision
	assert_true(s.set_race_value(1, "tete", 1.1))
	assert_eq(count[0], 1)
	assert_true(s.is_dirty)
	assert_eq(s.world.race_by_id(1).revision, rev + 1)
	assert_false(s.history.can_undo())
	s.add_race()
	s.duplicate_race(1)
	s.remove_race(5)
	s.rename_race(1, "X")
	s.surprise_race(3)
	assert_eq(count[0], 6)


func test_race_surprise_reproductible_et_dans_les_plages():
	var a := _session()
	var b := _session()
	var ra := a.world.race_by_id(a.surprise_race(7))
	var rb := b.world.race_by_id(b.surprise_race(7))
	assert_eq(ra.name, "Race surprise")
	assert_eq(JSON.stringify(ra.to_dict()), JSON.stringify(rb.to_dict()))
	assert_eq(a.world.race_by_id(a.surprise_race(7)).name, "Race surprise 2")
	for r: RaceDef in [ra]:
		assert_true(r.taille >= 0.7 and r.taille <= 1.4)
		assert_true(r.carrure >= 0.7 and r.carrure <= 1.4)
		assert_true(r.tete >= 0.8 and r.tete <= 1.25)
		assert_true(r.ecart >= 0.0 and r.ecart <= 0.2)
		for key in RaceDef.PALETTES:
			var n: int = r.palette(key).size()
			assert_true(n >= 2 and n <= 4, "%s %d" % [key, n])
		for part in a.race_parts.part_ids():
			var n: int = r.permis[part].size()
			assert_true(n >= 1 and n <= 3, "%s %d" % [part, n])


func test_aller_retour_dictionnaire():
	var s := _session()
	var r := s.world.race_by_id(2)
	var back := RaceDef.from_dict(r.to_dict())
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(r.to_dict()))
	assert_eq(r.to_dict()["nom"], "Elfes sylvains")
	assert_eq(r.to_dict()["peaux"][0], "#eef1de")


func test_la_palette_rendue_est_une_copie():
	var r := RaceDef.examples()[0]
	var n := r.peaux.size()
	var p := r.palette("peaux")
	p.remove_at(0)
	assert_eq(r.peaux.size(), n)
