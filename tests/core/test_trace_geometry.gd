extends TestCase


func _trace(pts: Array) -> Trace:
	# pts: [[x, y, hx, hy, w], ...]
	return Trace.from_array(1, "route", pts)


func test_deux_points_droits_donnent_un_segment():
	var s := TraceGeometry.sample(_trace([[0, 0, 0, 0, 30], [100, 0, 0, 0, 30]]))
	assert_true(s.pos.size() >= 13)
	assert_eq(s.pos[0], Vector2(0, 0))
	assert_eq(s.pos[s.pos.size() - 1], Vector2(100, 0))
	for i in range(1, s.pos.size()):
		assert_almost_eq(s.pos[i].y, 0.0)
		assert_true(s.pos[i].x - s.pos[i - 1].x <= 8.0001, "pas de %f" % (s.pos[i].x - s.pos[i - 1].x))
		assert_true(s.pos[i].x > s.pos[i - 1].x)
	assert_almost_eq(absf(s.normal[3].y), 1.0)
	assert_almost_eq(s.length_at[s.length_at.size() - 1], 100.0, "", 0.5)


func test_largeur_varie_en_douceur():
	var s := TraceGeometry.sample(_trace([[0, 0, 0, 0, 20], [160, 0, 0, 0, 60]]))
	for i in range(1, s.width.size()):
		assert_true(s.width[i] >= s.width[i - 1])
	var mid := s.pos.size() / 2
	assert_almost_eq(s.pos[mid].x, 80.0, "", 0.5)
	assert_almost_eq(s.width[mid], 40.0, "", 0.5)
	assert_eq(s.width[0], 20.0)
	assert_eq(s.width[s.width.size() - 1], 60.0)


func test_distance_et_largeur_locale():
	var s := TraceGeometry.sample(_trace([[0, 0, 0, 0, 30], [200, 0, 0, 0, 30]]))
	var d := TraceGeometry.distance(s, Vector2(100, 12))
	assert_almost_eq(d.x, 12.0, "", 0.01)
	assert_almost_eq(d.y, 30.0)
	assert_almost_eq(TraceGeometry.distance(s, Vector2(-10, 0)).x, 10.0, "", 0.01)
	assert_eq(TraceGeometry.nearest_index(s, Vector2(104, 50)), 13)


func test_un_seul_point_n_a_pas_de_geometrie():
	var t := _trace([[10, 10, 0, 0, 30]])
	assert_eq(TraceGeometry.sample(t).pos.size(), 0)
	assert_eq(TraceGeometry.bounds(t), Rect2())
	assert_eq(TraceGeometry.distance(TraceGeometry.sample(t), Vector2.ZERO).x, INF)


func test_bornes_elargies_de_la_demi_largeur():
	var b := TraceGeometry.bounds(_trace([[0, 0, 0, 0, 20], [100, 50, 0, 0, 40]]))
	assert_eq(b.position, Vector2(-20, -20))
	assert_eq(b.end, Vector2(120, 70))


func test_inserer_un_point_ne_change_pas_la_courbe():
	var t := _trace([[0, 0, 40, 60, 30], [200, 0, 40, -60, 50]])
	var before := TraceGeometry.sample(t)
	var t2 := TraceGeometry.split_at(t, 0, 0.4)
	assert_eq(t.points.size(), 2)
	assert_eq(t2.points.size(), 3)
	var after := TraceGeometry.sample(t2)
	for p in after.pos:
		assert_true(TraceGeometry.distance(before, p).x < 0.5, "écart en %s" % p)
	for p in before.pos:
		assert_true(TraceGeometry.distance(after, p).x < 0.5, "écart en %s" % p)


func test_aller_retour_tableau():
	var a := [[1.0, 2.0, 3.0, 4.0, 30.0], [10.0, 20.0, -3.0, 0.5, 40.0]]
	var t := Trace.from_array(7, "sentier", a)
	assert_eq(t.id, 7)
	assert_eq(t.type_id, "sentier")
	assert_eq(t.points[1].handle, Vector2(-3, 0.5))
	assert_eq(t.to_array(), a)
	var c := t.copy()
	assert_true(c.is_equal(t))
	c.points[0].width = 31.0
	assert_false(c.is_equal(t))
	assert_eq(t.points[0].width, 30.0)


func test_poignee_entrante_asymetrique_gardee_dans_le_tableau():
	var t := _trace([[0, 0, 40, 60, 30], [200, 0, 40, -60, 50]])
	var t2 := TraceGeometry.split_at(t, 0, 0.4)
	assert_true(t2.points[1].handle_in.is_equal_approx(-t2.points[1].handle * (0.4 / 0.6)))
	var back := Trace.from_array(1, "route", t2.to_array())
	assert_true(back.is_equal(t2))
	assert_eq(t.to_array()[0].size(), 5)
