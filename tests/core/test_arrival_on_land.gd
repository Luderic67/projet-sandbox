extends TestCase
## Nobody stays on the water (ADR-0022 §7).


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.clock.minutes = GameClock.OPENING
	s.step_simulation(0.1)
	return s


func test_monde_neuf_arrivee_sur_l_ile():
	var s := _session()
	var a := s.world.sim.arrival
	assert_true(a.distance_to(Island.centre()) < Island.RADIUS)
	assert_false(HeightMath.is_water(s.world, a))


func test_arrivee_et_aventuriers_noyes_se_replacent_sur_la_terre():
	var s := _session()
	var st := s.world.sim
	s.simulation.debug_connect_all()
	var before := st.arrival
	dig(s, [before], 200)
	assert_true(HeightMath.is_water(s.world, before))
	assert_false(HeightMath.is_water(s.world, st.arrival))
	assert_true(st.arrival.distance_to(before) < 300.0)
	assert_true(st.online().size() > 0)
	for a in st.online():
		assert_false(HeightMath.is_water(s.world, a.pos), "aventurier en %s" % a.pos)
	var moved := st.arrival
	s.undo()
	assert_eq(st.arrival, moved)
