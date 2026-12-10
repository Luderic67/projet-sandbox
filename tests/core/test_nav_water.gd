extends TestCase
## Water stops the adventurers, paths draw them (ADR-0020 §5).


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	return s


func _nav(s: WorldSession) -> NavGrid:
	var n := NavGrid.new()
	n.bind(s.world, s.decor_registry, s.trace_space, s.simulation.state.wear)
	return n


func _trace(s: WorldSession, type_id: String, a: Vector2, b: Vector2) -> int:
	var id := s.new_trace(type_id, a)
	s.add_trace_point(id, b)
	# Straight: no curvature.
	var t := s.active_layer().traces.get_trace(id).copy()
	for p in t.points:
		p.set_handle(Vector2.ZERO)
	s.active_layer().replace_trace(t)
	return id


# A river along x = 7000, from top to bottom of the unlocked area.
func _river(s: WorldSession) -> int:
	return _trace(s, "riviere", Vector2(7000, 6150), Vector2(7000, 10230))


func _crosses(path: PackedVector2Array, from: Vector2, x: float) -> Array:
	var out := []
	var a := from
	for p in path:
		if (a.x - x) * (p.x - x) <= 0.0 and a.x != p.x:
			out.append(a.lerp(p, (x - a.x) / (p.x - a.x)))
		a = p
	return out


func test_l_eau_d_une_riviere_est_pleine():
	var s := _session()
	_river(s)
	var n := _nav(s)
	assert_false(n.is_free(Vector2(7000, 7000)))
	assert_false(n.is_free(Vector2(7016, 7000)))
	assert_true(n.is_free(Vector2(7040, 7000)))


func test_un_lac_est_plein_au_dessus_de_la_moitie():
	var s := _session()
	s.begin_water_stroke(200, false)
	s.water_stroke_to(Vector2(8000, 8000))
	s.end_water_stroke()
	var n := _nav(s)
	assert_false(n.is_free(Vector2(8000, 8000)))
	assert_true(n.is_free(Vector2(8120, 8000)))


func test_sans_pont_la_riviere_est_infranchissable():
	var s := _session()
	_river(s)
	var n := _nav(s)
	assert_eq(n.find_path(Vector2(6800, 7000), Vector2(7200, 7000)).size(), 0)


func test_le_chemin_passe_par_le_pont():
	var s := _session()
	_river(s)
	_trace(s, "route", Vector2(6700, 8000), Vector2(7300, 8000))
	var n := _nav(s)
	assert_true(n.is_free(Vector2(7000, 8000)))
	var from := Vector2(6800, 7000)
	var path := n.find_path(from, Vector2(7200, 7000))
	assert_true(path.size() > 0)
	var cross := _crosses(path, from, 7000.0)
	assert_eq(cross.size(), 1)
	assert_true(absf(cross[0].y - 8000.0) < 24.0, "traverse en %s" % cross[0])


func test_calque_cache_bloque_toujours():
	var s := _session()
	_river(s)
	s.active_layer().visible = false
	var n := _nav(s)
	assert_false(n.is_free(Vector2(7000, 7000)))


func test_route_moins_chere_que_l_herbe():
	var s := _session()
	_trace(s, "route", Vector2(6600, 7000), Vector2(8000, 7000))
	_trace(s, "sentier", Vector2(6600, 7600), Vector2(8000, 7600))
	var n := _nav(s)
	assert_almost_eq(n.weight_at(Vector2(7000, 7000)), 0.45)
	assert_almost_eq(n.weight_at(Vector2(7000, 7600)), 0.6)
	assert_eq(n.weight_at(Vector2(7000, 7300)), 1.0)


func test_petit_detour_par_la_route_mais_pas_un_grand():
	var s := _session()
	_trace(s, "route", Vector2(6600, 7040), Vector2(8400, 7040))
	_trace(s, "route", Vector2(6600, 8600), Vector2(8400, 8600))
	var n := _nav(s)
	# 40 units away: the walker takes the road.
	var near := n.find_path(Vector2(6700, 7000), Vector2(8300, 7000))
	var on_road := 0
	for p in near:
		if absf(p.y - 7040.0) <= 26.0: # half the road plus half a cell
			on_road += 1
	assert_true(on_road >= 1, "chemin %s" % near)
	# The other road is 600 units away (more than (1 − 0.45) × 1600 / 2 = 440): ignored.
	var far := n.find_path(Vector2(6700, 8000), Vector2(8300, 8000))
	for p in far:
		assert_true(absf(p.y - 8000.0) < 100.0, "détour en %s" % p)


func test_tirer_au_cordeau_ne_coupe_pas_a_travers_l_herbe():
	var s := _session()
	# An L-shaped road; going from one end to the other follows it rather than the diagonal through the grass.
	_trace(s, "route", Vector2(6800, 7000), Vector2(7800, 7000))
	_trace(s, "route", Vector2(7800, 7000), Vector2(7800, 7600))
	var n := _nav(s)
	var from := Vector2(6810, 7000)
	var path := n.find_path(from, Vector2(7800, 7590))
	var a := from
	for p in path:
		var mid := a.lerp(p, 0.5)
		assert_true(n.weight_at(mid) < 1.0, "coupe par l'herbe en %s" % mid)
		a = p


func test_usure_rend_moins_cher_et_repousse():
	var s := _session()
	var wear := s.simulation.state.wear
	var n := _nav(s)
	var p := Vector2(7004, 7004)
	assert_eq(n.weight_at(p), 1.0)
	wear.deposit(p, 1.0, 0.0)
	n.wear_stepped(p, 0.0)
	assert_almost_eq(n.weight_at(p), 0.5)
	n.refresh_wear(SimTuning.WEAR_TAU * 10)
	assert_eq(n.weight_at(p), 1.0)


func test_trace_sur_bloc_verrouille_ne_bloque_rien_puis_bloque_au_deblocage():
	var s := _session()
	_trace(s, "riviere", Vector2(6600, 6500), Vector2(5600, 6500))
	var n := _nav(s)
	assert_false(n.is_free(Vector2(6300, 6500)))
	s.world.unlock_chunk(Vector2i(5, 6))
	assert_false(n.is_free(Vector2(5800, 6500)))


func test_supprimer_le_calque_libere_l_eau():
	var s := _session()
	_river(s)
	var n := _nav(s)
	assert_false(n.is_free(Vector2(7000, 7000)))
	s.delete_layer(s.active_layer_id)
	assert_true(n.is_free(Vector2(7000, 7000)))


# Moving a long curvy river among 30 traces refreshes the grid fast enough to follow a drag (ADR-0020 §7).
func test_glisser_une_riviere_parmi_30_traces_reste_rapide():
	var s := _session() # its simulation keeps its own grid up to date: that is what is timed
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids: Array[int] = []
	for i in 30:
		var type := "riviere" if i % 2 == 0 else "route"
		var p := Vector2(rng.randf_range(6300, 9900), rng.randf_range(6300, 9900))
		var id := s.new_trace(type, p)
		for k in 4:
			p = (p + Vector2.from_angle(rng.randf() * TAU) * 400.0).clamp(Vector2(6200, 6200), Vector2(10000, 10000))
			s.add_trace_point(id, p)
		ids.append(id)
	var start: Vector2 = s.active_layer().traces.get_trace(ids[0]).points[2].pos
	s.begin_trace_drag(ids[0], 2, TraceDrag.POINT)
	var t0 := Time.get_ticks_usec()
	for i in 5:
		s.trace_drag_to(start + Vector2(cos(i * 0.4), sin(i * 0.4)) * 160.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 5.0
	s.end_trace_drag()
	assert_true(ms < 60.0, "un pas de glisser en %.0f ms" % ms)
	# Still right: the river's water is solid where it now runs.
	var n := _nav(s)
	var t := s.active_layer().traces.get_trace(ids[0])
	var mid := TraceGeometry.sample(t)
	var p := mid.pos[mid.pos.size() / 2]
	assert_false(n.is_free(p))


func _thirty_traces(s: WorldSession) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ids: Array[int] = []
	for i in 30:
		var type := "riviere" if i % 2 == 0 else ("route" if i % 4 == 1 else "sentier")
		var p := Vector2(rng.randf_range(6300, 9900), rng.randf_range(6300, 9900))
		var id := s.new_trace(type, p)
		for k in 4:
			p = (p + Vector2.from_angle(rng.randf() * TAU) * 400.0).clamp(Vector2(6200, 6200), Vector2(10000, 10000))
			s.add_trace_point(id, p)
		ids.append(id)
	return ids


# The regrowth, once per game hour, does not read the traces again (review: a 0.46 s hitch per hour).
func test_repousse_horaire_rapide_avec_beaucoup_de_chemins():
	var s := _session()
	_thirty_traces(s)
	var n := _nav(s)
	var t0 := Time.get_ticks_usec()
	n.refresh_wear(s.world.sim.clock.minutes + 60.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	assert_true(ms < 40.0, "repousse en %.0f ms" % ms)


# The grid kept up to date edit by edit, and after an hour of regrowth, is the grid a full rebuild gives.
func test_grille_mise_a_jour_egale_grille_reconstruite():
	var s := _session()
	var ids := _thirty_traces(s)
	var live := _nav(s)
	for i in 3:
		var t := s.active_layer().traces.get_trace(ids[i])
		s.begin_trace_drag(ids[i], 1, TraceDrag.POINT)
		s.trace_drag_to(t.points[1].pos + Vector2(90, -60))
		s.end_trace_drag()
		t = s.active_layer().traces.get_trace(ids[i + 3])
		s.begin_trace_drag(ids[i + 3], 2, TraceDrag.WIDTH)
		s.trace_drag_to(t.points[2].pos + Vector2(40, 0))
		s.end_trace_drag()
	live.refresh_wear(s.world.sim.clock.minutes + 60.0)
	var fresh := _nav(s)
	var diff := 0
	var r := live.region()
	for cy in range(r.position.y, r.end.y):
		for cx in range(r.position.x, r.end.x):
			var p := live.cell_center(Vector2i(cx, cy))
			if live.is_free(p) != fresh.is_free(p) or not is_equal_approx(live.weight_at(p), fresh.weight_at(p)):
				diff += 1
	assert_eq(diff, 0)


# Someone in the middle of a big lake is taken to its shore (review: the spiral search was too short).
func test_au_milieu_d_un_grand_lac_on_rejoint_la_rive():
	var s := _session()
	s.begin_water_stroke(480, false)
	for y in range(7400, 8700, 120):
		s.water_stroke_to(Vector2(7400, y))
		s.water_stroke_to(Vector2(8700, y))
	s.end_water_stroke()
	var n := _nav(s)
	var mid := Vector2(8050, 8050)
	assert_false(n.is_free(mid))
	var shore := n.nearest_free(mid)
	assert_true(n.is_free(shore))
	assert_true(shore.distance_to(mid) < 1200.0)


# Painting a lake stays smooth: only the brushed area is refreshed, not its whole chunks (feedback: lag).
func test_peindre_un_lac_reste_fluide():
	var s := _session()
	var areas: Array[Rect2] = []
	s.trace_space.changed.connect(func(r: Rect2): areas.append(r))
	s.begin_water_stroke(160, false)
	var t0 := Time.get_ticks_usec()
	for i in 20:
		s.water_stroke_to(Vector2(7100 + i * 20, 7100 + i * 7))
	var ms := (Time.get_ticks_usec() - t0) / 20000.0
	s.end_water_stroke()
	assert_true(ms < 15.0, "un pas de pinceau en %.1f ms" % ms)
	for r in areas:
		assert_true(r.size.x < WorldData.CHUNK_SIZE * 0.5, "zone rafraîchie %s" % r)
	assert_false(_nav(s).is_free(Vector2(7200, 7135)))
