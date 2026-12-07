extends TestCase
## The debug gate of the measures (ADR-0017 §7): more players than the settings allow, everyone online.


func test_la_porte_de_debug_depasse_la_borne_sans_etre_sauvee():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.debug_override_count = 40
	s.step_simulation(0.016)
	assert_eq(s.world.sim.adventurers.size(), 40)
	assert_eq(s.world.sim.settings.opening_count, 8)
	assert_false(s.world.sim.settings.to_dict().has("debug_override_count"))


func test_tout_le_monde_se_connecte():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = 6
	s.step_simulation(0.016)
	s.simulation.debug_connect_all()
	assert_eq(s.world.sim.online().size(), 6)


func _opened(count: int) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = count
	s.step_simulation(0.016)
	for a in s.world.sim.adventurers: # everyone offline, whatever their slot
		if a.online:
			s.simulation._disconnect(a, s.world.sim.clock.minutes, "", false)
	return s


func test_un_joueur_au_hasard_se_connecte_pour_sa_duree():
	var s := _opened(5)
	s._set_dirty(false)
	var ids := s.simulation.debug_connect_random(1)
	assert_eq(ids.size(), 1)
	var a := s.world.sim.by_id(ids[0])
	assert_true(a.online)
	assert_eq(a.status, Adventurer.Status.EN_LIGNE)
	assert_almost_eq(a.session_end, s.world.sim.clock.minutes + a.duree)
	assert_eq(a.journal[-1].k, "connexion")
	assert_eq(s.world.sim.online().size(), 1)
	assert_true(s.is_dirty)


func test_un_nombre_choisi_se_connecte():
	var s := _opened(8)
	assert_eq(s.simulation.debug_connect_random(3).size(), 3)
	assert_eq(s.world.sim.online().size(), 3)


func test_plus_que_disponibles_connecte_tous_ceux_qui_restent():
	var s := _opened(4)
	s.simulation.debug_connect_random(1)
	assert_eq(s.simulation.debug_connect_random(10).size(), 3)
	assert_eq(s.world.sim.online().size(), 4)
	assert_eq(s.simulation.debug_connect_random(1).size(), 0)


func test_les_partis_ne_reviennent_pas():
	var s := _opened(3)
	for a in s.world.sim.adventurers:
		a.status = Adventurer.Status.PARTI
	assert_eq(s.simulation.debug_connect_random(3).size(), 0)


func test_rien_avant_louverture_du_serveur():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	assert_eq(s.simulation.debug_connect_random(3).size(), 0)
