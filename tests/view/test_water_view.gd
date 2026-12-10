extends TestCase
## The water on the map (ADR-0020 §4.4).

var _view: WaterView


func after_each():
	if _view != null:
		_view.free()
		_view = null


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	return s


func _river(s: WorldSession, a: Vector2, b: Vector2) -> int:
	var id := s.new_trace("riviere", a)
	s.add_trace_point(id, b)
	var t := s.active_layer().traces.get_trace(id).copy()
	for p in t.points:
		p.set_handle(Vector2.ZERO)
	s.active_layer().replace_trace(t)
	return id


func _texel(c: Vector2i, p: Vector2) -> Vector2i:
	var local := (p - Vector2(c) * WorldData.CHUNK_SIZE) / WorldData.TEXEL_SIZE
	return Vector2i(local.floor()) + Vector2i.ONE * WaterRaster.BORDER


func _at(img: Image, c: Vector2i, p: Vector2) -> int:
	return roundi(img.get_pixelv(_texel(c, p)).r * 255.0)


func test_riviere_rasterisee_couvre_sa_largeur():
	var s := _session()
	_river(s, Vector2(6300, 7000), Vector2(7000, 7000))
	var c := Vector2i(6, 6)
	var img := WaterRaster.coverage(s.world, s.trace_space, c)
	assert_eq(img.get_size(), Vector2i(280, 280))
	assert_eq(img.get_format(), Image.FORMAT_L8)
	assert_eq(_at(img, c, Vector2(6600, 7000)), 255)
	assert_eq(_at(img, c, Vector2(6600, 7000 + 24 + 8)), 0)
	assert_eq(_at(img, c, Vector2(6600, 7000 - 24 - 8)), 0)


func test_bordure_prise_au_bloc_voisin():
	var s := _session()
	s.begin_water_stroke(120, false)
	s.water_stroke_to(Vector2(7200, 6600))
	s.end_water_stroke()
	var c := Vector2i(6, 6)
	var img := WaterRaster.coverage(s.world, s.trace_space, c)
	assert_true(_at(img, c, Vector2(7172, 6600)) > 200)


func test_calque_cache_non_dessine():
	var s := _session()
	_river(s, Vector2(6300, 7000), Vector2(7000, 7000))
	s.active_layer().visible = false
	var c := Vector2i(6, 6)
	var img := WaterRaster.coverage(s.world, s.trace_space, c)
	var d := img.get_data()
	assert_eq(d.count(0), d.size())


func test_bloc_verrouille_rien():
	var s := _session()
	_river(s, Vector2(6600, 6500), Vector2(5600, 6500))
	var img := WaterRaster.coverage(s.world, s.trace_space, Vector2i(5, 6))
	var d := img.get_data()
	assert_eq(d.count(0), d.size())
	# the border of chunk (6, 6) that lies over the locked chunk stays dry
	var img2 := WaterRaster.coverage(s.world, s.trace_space, Vector2i(6, 6))
	assert_eq(_at(img2, Vector2i(6, 6), Vector2(6140, 6500)), 0)
	assert_eq(_at(img2, Vector2i(6, 6), Vector2(6150, 6500)), 255)


func test_seuls_les_blocs_de_la_zone_changee_sont_recalcules():
	var s := _session()
	_river(s, Vector2(6300, 6400), Vector2(6800, 6400))
	var far := _river(s, Vector2(9300, 9600), Vector2(9800, 9600))
	_view = WaterView.new()
	_view.bind(s.world, s.trace_space)
	assert_not_null(_view.sprite_of(Vector2i(6, 6)))
	assert_not_null(_view.sprite_of(Vector2i(9, 9)))
	assert_null(_view.sprite_of(Vector2i(7, 7)))
	var before := _view.raster_count
	var t := s.active_layer().traces.get_trace(far).copy()
	t.points[1].pos = Vector2(9700, 9500)
	s.active_layer().replace_trace(t)
	_view.flush()
	assert_true(_view.raster_count > before)
	assert_true(_view.last_rastered.has(Vector2i(9, 9)))
	assert_false(_view.last_rastered.has(Vector2i(6, 6)))
	# a removed river leaves its chunk dry
	s.delete_trace(far)
	_view.flush()
	assert_null(_view.sprite_of(Vector2i(9, 9)))


func test_cacher_le_calque_retire_l_eau():
	var s := _session()
	_river(s, Vector2(6300, 6400), Vector2(6800, 6400))
	_view = WaterView.new()
	_view.bind(s.world, s.trace_space)
	assert_not_null(_view.sprite_of(Vector2i(6, 6)))
	s.set_layer_visible(s.active_layer_id, false)
	_view.flush()
	assert_null(_view.sprite_of(Vector2i(6, 6)))


# A lake over a chunk corner: re-rastering one of its chunks stays quick (feedback: painting a lake lagged).
func test_lac_sur_quatre_blocs_rasterise_vite():
	var s := _session()
	s.begin_water_stroke(400, false)
	s.water_stroke_to(Vector2(7168, 7168))
	s.end_water_stroke()
	var c := Vector2i(7, 7)
	var t0 := Time.get_ticks_usec()
	var img := WaterRaster.coverage(s.world, s.trace_space, c)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	assert_true(ms < 4.0, "rastérisé en %.1f ms" % ms)
	assert_eq(_at(img, c, Vector2(7180, 7180)), 255)
	assert_eq(_at(img, c, Vector2(7160, 7160)), 255) # the border, from the corner neighbour
