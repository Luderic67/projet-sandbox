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
