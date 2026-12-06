extends TestCase
## The simulation core (ADR-0017 §2 to §4): opening, the day's slots, movement on the navigation grid.

const MID := Vector2(8.5, 8.5) * 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _run(s: WorldSession, minutes: float, dt := 0.5) -> void:
	var n := int(ceil(minutes / dt))
	for i in n:
		s.step_simulation(dt)


func _put(s: WorldSession, type_id: String, p: Vector2) -> void:
	var it := DecorItem.new()
	it.type_id = type_id
	it.taille = 1.0
	s.place_decor(it, p)


func _kinds(a: Adventurer) -> Array:
	return a.journal.map(func(e): return e.k)


func test_la_premiere_image_ouvre_le_serveur():
	var s := _session()
	assert_false(s.world.sim.opened)
	s.step_simulation(0.016)
	var st := s.world.sim
	assert_true(st.opened)
	assert_eq(st.adventurers.size(), 8)
	assert_true(st.clock.minutes >= GameClock.OPENING)
	var names := {}
	for a in st.adventurers:
		names[a.nom] = true
		assert_eq(a.inscrit, GameClock.OPENING)
	assert_eq(names.size(), 8)
	assert_true(s.simulation.nav().is_free(st.arrival))


func test_tous_viennent_le_soir_de_l_ouverture():
	var s := _session()
	var firsts := {}
	var st := s.world.sim
	var on_connect := func(id):
		if not firsts.has(id):
			firsts[id] = st.by_id(id).pos
	s.simulation.connected.connect(on_connect)
	_run(s, 181.0)
	s.simulation.connected.disconnect(on_connect)
	assert_eq(firsts.size(), 8)
	for id in firsts:
		assert_true(firsts[id].distance_to(s.world.sim.arrival) < 32.0, str(firsts[id]))
		assert_true(s.simulation.nav().is_free(firsts[id]))


func test_deconnexion_a_la_fin_de_session():
	var s := _session()
	_run(s, 181.0)
	var a: Adventurer = s.world.sim.online()[0]
	var end := a.session_end
	_run(s, end - s.world.sim.clock.minutes + 1.0)
	assert_false(a.online)
	assert_eq(a.status, Adventurer.Status.HORS_LIGNE)
	var k := _kinds(a)
	assert_true(k.find("connexion") >= 0 and k.find("deconnexion") > k.find("connexion"), str(k))
	assert_true(a.temps_de_jeu > 0.0)
	assert_almost_eq(a.derniere_presence, s.world.sim.clock.minutes, "dernière présence", 1.0)


func test_jour_2_a_son_heure():
	var s := _session()
	s.step_simulation(0.016)
	var a: Adventurer = s.world.sim.adventurers[0]
	a.frequence = "quotidien"
	a.debut = 600
	_run(s, 1440.0 + 600.0 + 31.0 - s.world.sim.clock.minutes, 1.0)
	var day2 := []
	for e in a.journal:
		if e.k == "connexion" and e.t >= 1440.0:
			day2.append(e.t)
	assert_eq(day2.size(), 1, str(day2))
	assert_true(absf(day2[0] - (1440.0 + 600.0)) <= 30.0, str(day2))


func test_ne_traverse_jamais_une_case_pleine():
	var s := _session()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 400:
		_put(s, ["chene", "rocher", "sapin", "buisson"][i % 4], MID + Vector2(rng.randf_range(-1400, 1400), rng.randf_range(-1400, 1400)))
	var nav := s.simulation.nav()
	for i in 2000:
		s.step_simulation(0.1)
		for a in s.world.sim.online():
			assert_true(nav.is_free(a.pos), "%s en %s" % [a.nom, a.pos])
			if not nav.is_free(a.pos):
				return


func test_un_chene_pose_sur_le_chemin_ou_sur_le_pied():
	var s := _session()
	_run(s, 181.0)
	var a: Adventurer = s.world.sim.online()[0]
	a.pos = MID
	a.path = PackedVector2Array([MID + Vector2(400, 0)])
	a.next_think = 1e9
	_put(s, "chene", MID + Vector2(200, 0))
	s.step_simulation(0.05)
	var nav := s.simulation.nav()
	var from := a.pos
	for p in a.path:
		assert_true(nav.segment_clear(from, p), "chemin recalculé")
		from = p
	_put(s, "chene", a.pos)
	s.step_simulation(0.05)
	assert_true(nav.is_free(a.pos), "poussé hors du chêne")


func test_un_bloc_debloque_devient_un_lieu_change():
	var s := _session()
	_run(s, 181.0)
	var now := s.world.sim.clock.minutes
	var changes := s.world.sim.world_changes
	s.world.unlock_chunk(Vector2i(10, 8))
	var c := PlaceNamer.cell_of(Vector2(10.5, 8.5) * 1024.0)
	assert_true(s.world.sim.place_changed.has(c))
	assert_eq(s.world.sim.place_changed[c], now)
	assert_eq(s.world.sim.world_changes, changes + 1)
	_run(s, 5.0)
	for a in s.world.sim.online():
		assert_true(s.simulation.nav().is_free(a.pos))


func test_meme_graine_memes_positions():
	var s1 := _session()
	var s2 := _session()
	for i in 600:
		s1.step_simulation(0.5)
		s2.step_simulation(0.5)
	var p1 := s1.world.sim.adventurers.map(func(a): return a.pos)
	var p2 := s2.world.sim.adventurers.map(func(a): return a.pos)
	assert_eq(p1, p2)


func test_pause():
	var s := _session()
	s.step_simulation(0.016)
	var m := s.world.sim.clock.minutes
	s.toggle_pause()
	s.step_simulation(5.0)
	assert_eq(s.world.sim.clock.minutes, m)
	s.toggle_pause()
	s.step_simulation(5.0)
	assert_almost_eq(s.world.sim.clock.minutes, m + 5.0)
