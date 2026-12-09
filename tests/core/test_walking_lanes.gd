extends TestCase
## Walking without single file, and wearing the ground (ADR-0020 §6).


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	s.step_simulation(0.016) # opens the server
	for a in s.world.sim.adventurers:
		a.online = false
		a.path = PackedVector2Array()
	return s


func _walker(s: WorldSession, i: int, p: Vector2, lane: float) -> Adventurer:
	var a: Adventurer = s.world.sim.adventurers[i]
	a.online = true
	a.pos = p
	a.lane = lane
	a.lane_phase = 0.0
	return a


func _trace(s: WorldSession, type_id: String, a: Vector2, b: Vector2) -> int:
	var id := s.new_trace(type_id, a)
	s.add_trace_point(id, b)
	var t := s.active_layer().traces.get_trace(id).copy()
	for p in t.points:
		p.set_handle(Vector2.ZERO)
	s.active_layer().replace_trace(t)
	return id


func _walk_all(s: WorldSession, walkers: Array, record: Callable, max_steps := 400) -> void:
	for i in max_steps:
		s.simulation._move(0.5)
		record.call()
		if walkers.all(func(a): return not a.moving):
			return


func test_deux_aventuriers_sur_le_meme_trajet_ne_se_superposent_pas():
	var s := _session()
	var a := _walker(s, 0, Vector2(7000, 7000), 0.0)
	var b := _walker(s, 1, Vector2(7000, 7000), 0.0)
	s.simulation._walk_to(a, Vector2(9000, 7400))
	s.simulation._walk_to(b, Vector2(9000, 7400))
	var d := []
	for i in 200:
		s.simulation._move(0.5)
		if a.moving and b.moving:
			d.append(a.pos.distance_to(b.pos))
	d.sort()
	assert_true(d.size() > 20)
	assert_true(d[d.size() / 2] >= 6.0, "médiane %s" % d[d.size() / 2])


func test_ecart_reste_sur_le_chemin():
	var s := _session()
	_trace(s, "route", Vector2(6600, 7000), Vector2(9000, 7000))
	var a := _walker(s, 0, Vector2(6700, 7000), 1.0)
	s.simulation._walk_to(a, Vector2(8900, 7000))
	var worst := [0.0]
	_walk_all(s, [a], func(): worst[0] = maxf(worst[0], absf(a.pos.y - 7000.0)))
	assert_false(a.moving)
	assert_true(worst[0] > 4.0, "un écart visible : %s" % worst[0])
	assert_true(worst[0] < 18.0, "écart %s" % worst[0])


func test_ecart_jamais_dans_une_case_pleine():
	var s := _session()
	for x in range(7100, 8900, 40):
		var it := DecorItem.new()
		it.type_id = "rocher"
		it.taille = 1.0
		s.place_decor(it, Vector2(x, 7040))
	var a := _walker(s, 0, Vector2(7000, 7000), 1.0)
	var b := _walker(s, 1, Vector2(7000, 7004), -1.0)
	s.simulation._walk_to(a, Vector2(9000, 7000))
	s.simulation._walk_to(b, Vector2(9000, 7000))
	var nav := s.simulation.nav()
	var bad := []
	_walk_all(s, [a, b], func():
		for w in [a, b]:
			if not nav.is_free(w.pos):
				bad.append(w.pos))
	assert_eq(bad, [])


func test_personne_ne_reste_dans_l_eau_tracee_sous_ses_pieds():
	var s := _session()
	var a := _walker(s, 0, Vector2(7000, 7300), 0.0)
	_trace(s, "riviere", Vector2(7000, 6200), Vector2(7000, 8200))
	s.simulation._move(0.5)
	assert_true(s.simulation.nav().is_free(a.pos), "pieds en %s" % a.pos)
	assert_false(s.trace_space.water_at(a.pos))


func test_marcher_depose_de_l_usure_mais_pas_sur_une_route_ni_un_pont():
	var s := _session()
	var wear := s.world.sim.wear
	var now := s.world.sim.clock.minutes
	var a := _walker(s, 0, Vector2(7000, 8000), 0.0)
	s.simulation._walk_to(a, Vector2(7400, 8000))
	_walk_all(s, [a], func(): pass)
	assert_true(wear.value_at(Vector2(7200, 8000), now) > 0.0)
	wear.clear()
	# A road over a river: the walker stays on the road and the bridge.
	_trace(s, "riviere", Vector2(7600, 6200), Vector2(7600, 7800))
	_trace(s, "route", Vector2(7200, 7000), Vector2(8000, 7000))
	assert_eq(s.trace_space.bridges().size(), 1)
	var b := _walker(s, 1, Vector2(7220, 7000), 0.0)
	s.simulation._walk_to(b, Vector2(7980, 7000))
	_walk_all(s, [b], func(): pass)
	assert_true(b.pos.distance_to(Vector2(7980, 7000)) < 1.0)
	assert_eq(wear.worn_cells(now).size(), 0)


## Mid-trip wear: the highest within 24 units of the middle (the walker keeps to its lane).
func _mid_wear(wear: WearMap, mid: Vector2, now: float) -> float:
	var best := 0.0
	for dy in range(-24, 25, 4):
		best = maxf(best, wear.value_at(mid + Vector2(0, dy), now))
	return best


func test_un_sentier_net_en_trois_a_cinq_jours():
	var s := _session()
	var st := s.world.sim
	var p1 := Vector2(7000, 8000)
	var p2 := Vector2(7600, 8000)
	var a := _walker(s, 0, p1, 0.3)
	var base := st.clock.minutes
	var first := -1
	var last_day := 0
	for day in range(1, 8):
		st.clock.minutes = base + (day - 1) * 1440.0
		for to in [p2, p1]:
			s.simulation._walk_to(a, to)
			_walk_all(s, [a], func(): pass)
		last_day = day
		if _mid_wear(st.wear, (p1 + p2) / 2.0, st.clock.minutes) >= 0.7:
			first = day
			break
	assert_true(first >= 3 and first <= 5, "sentier net au jour %d" % first)
	var later := base + (last_day - 1 + 14) * 1440.0
	assert_true(_mid_wear(st.wear, (p1 + p2) / 2.0, later) < 0.1)
