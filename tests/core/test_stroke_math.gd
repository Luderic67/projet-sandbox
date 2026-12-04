extends TestCase


func test_trait_droit():
	var m := StrokeMath.new()
	m.add_point(Vector2(0, 0))
	m.add_point(Vector2(100, 0))
	var r := m.nearest(Vector2(50, 3))
	assert_almost_eq(r["angle"], 0.0)
	assert_almost_eq(r["across"], 3.0)
	assert_almost_eq(r["along"], 50.0)
	assert_almost_eq(m.nearest(Vector2(50, -3))["across"], -3.0)


func test_encodage():
	var c := StrokeMath.encode(0.0, 3.0, 50.0)
	assert_eq(c.r8, 0)
	assert_eq(c.g8, 140)
	assert_eq(c.b8, 200)
	assert_eq(c.a8, 255)
	var d := StrokeMath.encode(PI, -40.0, 70.25) # across clamped to -31.75, along mod 64
	assert_eq(d.r8, 128)
	assert_eq(d.g8, 1)
	assert_eq(d.b8, 25)


func test_trait_en_l_prend_le_segment_le_plus_proche():
	var m := StrokeMath.new()
	m.add_point(Vector2(0, 0))
	m.add_point(Vector2(100, 0))
	m.add_point(Vector2(100, 100))
	var r := m.nearest(Vector2(95, 10)) # 10 from the first segment, 5 from the second
	assert_almost_eq(r["angle"], PI / 2)
	assert_almost_eq(r["across"], 5.0) # N = (-T.y, T.x) = (-1, 0)
	assert_almost_eq(r["along"], 110.0)
	assert_almost_eq(m.nearest(Vector2(40, 4))["along"], 40.0)


func test_point_seul_ou_repete():
	var m := StrokeMath.new()
	assert_true(m.nearest(Vector2(1, 1)).is_empty())
	m.add_point(Vector2(5, 5))
	m.add_point(Vector2(5, 5)) # ignored: no segment of zero length
	assert_eq(m.segment_count(), 0)
	assert_true(m.nearest(Vector2(1, 1)).is_empty())
