extends TestCase
## Departures, returns and race edits (ADR-0017 §4, spec « Partir et revenir » and « Races »).

const DAY := 1440.0


func _session(count := 2) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = count
	s.step_simulation(0.016)
	return s


func _reset(a: Adventurer, humeur: float, bad: int) -> void:
	a.status = Adventurer.Status.HORS_LIGNE
	a.depart = {}
	a.humeur = humeur
	a.mauvaises_sessions = bad
	a.session_renounced = false


func test_un_joueur_decu_part_souvent_un_content_jamais():
	var s := _session()
	var a: Adventurer = s.world.sim.adventurers[0]
	var left := 0
	for i in 200:
		_reset(a, 10.0, 3)
		if s.simulation.after_session(a, s.world.sim.clock.minutes):
			left += 1
	assert_true(left >= 180, str(left))
	for i in 200:
		_reset(a, 60.0, 0)
		assert_false(s.simulation.after_session(a, s.world.sim.clock.minutes))
	assert_eq(a.mauvaises_sessions, 0)


func test_la_raison_est_la_plainte_la_plus_frequente():
	var s := _session()
	var a: Adventurer = s.world.sim.adventurers[0]
	var now := s.world.sim.clock.minutes
	a.plaintes = {"recolte": [now - 30, now - 20, now - 10], "personne": [now - 5], "tour": [now - 5000, now - 4900, now - 4800, now - 4700]}
	assert_eq(s.simulation.departure_reason(a, now), "recolte")
	a.plaintes = {}
	assert_eq(s.simulation.departure_reason(a, now), "tour")
	_reset(a, 0.0, 5)
	a.plaintes = {"recolte": [now]}
	assert_true(s.simulation.after_session(a, now))
	assert_eq(a.status, Adventurer.Status.PARTI)
	assert_eq(a.depart["raison"], "recolte")
	assert_eq(a.journal[a.journal.size() - 1].txt, "Quitte le jeu : rien à récolter")


func test_retours():
	var s := _session(1)
	var st := s.world.sim
	var a: Adventurer = st.adventurers[0]
	var t0 := 3.0 * DAY
	a.status = Adventurer.Status.PARTI
	a.depart = {"t": t0, "raison": "recolte", "changes": 0}
	st.world_changes = 50
	for d in range(3, 6): # days 0, 1 and 2 after leaving
		s.simulation.check_returns(float(d) * DAY + 720.0)
	assert_eq(a.status, Adventurer.Status.PARTI, "pas avant 3 jours")
	var back := 0
	for seed_i in 100:
		a.status = Adventurer.Status.PARTI
		a.retours = 0
		st.world_changes = 20
		s.simulation.rng.seed = seed_i + 1
		for d in range(13, 23):
			s.simulation.check_returns(float(d) * DAY + 720.0)
			if a.status == Adventurer.Status.REVENU:
				back += 1
				break
	assert_true(back >= 80, str(back))
	assert_eq(a.retours, 1)
	assert_true(a.journal[a.journal.size() - 1].txt.begins_with("Revient voir si le jeu a changé, après "))


func test_un_revenu_decu_repart():
	var s := _session(1)
	var a: Adventurer = s.world.sim.adventurers[0]
	a.status = Adventurer.Status.REVENU
	a.retours = 1
	a.humeur = 5.0
	a.mauvaises_sessions = 2
	a.plaintes = {"recolte": [s.world.sim.clock.minutes]}
	assert_true(s.simulation.after_session(a, s.world.sim.clock.minutes))
	assert_eq(a.status, Adventurer.Status.PARTI)
	assert_eq(a.journal[a.journal.size() - 1].txt, "Repart : toujours rien à récolter")


func test_supprimer_une_race_jouee():
	var s := _session(4)
	var st := s.world.sim
	var orcs: RaceDef = null
	for r in s.world.races:
		if r.name == "Orcs":
			orcs = r
	for i in 4:
		st.adventurers[i].race_id = orcs.id if i < 2 else s.world.races[0].id
	for i in 400:
		if st.adventurers[0].online:
			break
		s.step_simulation(0.5)
	assert_true(st.adventurers[0].online)
	st.adventurers[1].online = false
	assert_eq(s.race_player_count(orcs.id), 2)
	assert_true(s.remove_race(orcs.id))
	for i in 2:
		var a: Adventurer = st.adventurers[i]
		assert_eq(a.status, Adventurer.Status.PARTI)
		assert_false(a.online)
		assert_eq(a.depart["raison"], "race")
		assert_eq(a.race_snapshot["nom"], "Orcs")
	assert_eq(s.race_player_count(orcs.id), 0)
	assert_eq(st.adventurers[0].journal[st.adventurers[0].journal.size() - 1].txt, "Quitte le jeu : sa race a été supprimée")
	# never back
	st.world_changes = 1000
	for d in range(5, 40):
		s.simulation.check_returns(float(d) * DAY + 720.0)
	assert_eq(st.adventurers[0].status, Adventurer.Status.PARTI)


func test_peindre_compte_un_changement_par_bloc_et_par_minute():
	var s := _session(1)
	var st := s.world.sim
	var before := st.world_changes
	for i in 5:
		s.world.layer_chunk_changed.emit(1, Vector2i(8, 8))
	assert_eq(st.world_changes, before + 1)
	s.world.layer_chunk_changed.emit(1, Vector2i(9, 8))
	assert_eq(st.world_changes, before + 2)
	s.step_simulation(1.5)
	s.world.layer_chunk_changed.emit(1, Vector2i(8, 8))
	assert_eq(st.world_changes, before + 3)
