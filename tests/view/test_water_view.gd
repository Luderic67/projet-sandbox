extends TestCase
## The water on the map (ADR-0022 §5).

var _view: WaterView
var _heights: HeightTextures


func after_each():
	if _view != null:
		_view.free()
		_heights.free()
		_view = null


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.add_layer("A")
	return s


func _show(s: WorldSession) -> void:
	_heights = HeightTextures.new()
	_heights.bind(s.world)
	_view = WaterView.new()
	_view.bind(s.world, s.trace_space, s.water_bodies, _heights)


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
	return Vector2i(local.floor()) + Vector2i.ONE * RiverRaster.BORDER


func _image(s: WorldSession, c: Vector2i) -> Image:
	return RiverRaster.image(s.world, s.trace_space, s.water_catalog, c)


func test_riviere_distance_aux_rives_et_courant():
	var s := _session()
	_river(s, Vector2(6300, 7000), Vector2(7000, 7000))
	var c := Vector2i(6, 6)
	var img := _image(s, c)
	assert_eq(img.get_size(), Vector2i(280, 280))
	var mid := img.get_pixelv(_texel(c, Vector2(6602, 7002)))
	assert_true(absf(mid.r - 22.0) < 1.5, "au milieu : %.1f" % mid.r) # half of 48, less 2
	assert_true(absf(mid.g - 302.0) < 3.0, "le long : %.1f" % mid.g)
	assert_true(absf(mid.b - 2.0) < 1.0, "en travers : %.1f" % mid.b)
	assert_true(img.get_pixelv(_texel(c, Vector2(6602, 7030))).r < 0.0)
	assert_eq(img.get_pixelv(_texel(c, Vector2(6602, 6800))).r, RiverRaster.OUT)
	assert_eq(int(mid.a), s.water_catalog.colour_index("eau_claire"))


func test_couleur_de_la_riviere():
	var s := _session()
	var id := _river(s, Vector2(6300, 7000), Vector2(7000, 7000))
	s.set_trace_colour(id, "eau_sale")
	var c := Vector2i(6, 6)
	assert_eq(int(_image(s, c).get_pixelv(_texel(c, Vector2(6602, 7002))).a), s.water_catalog.colour_index("eau_sale"))


func test_calque_cache_et_bloc_verrouille_sans_riviere():
	var s := _session()
	_river(s, Vector2(6600, 6500), Vector2(5600, 6500))
	assert_null(_image(s, Vector2i(5, 6)))
	assert_not_null(_image(s, Vector2i(6, 6)))
	s.active_layer().visible = false
	assert_null(_image(s, Vector2i(6, 6)))


func test_un_carre_seulement_la_ou_il_y_a_de_l_eau():
	var s := _session()
	_river(s, Vector2(6300, 6400), Vector2(6800, 6400))
	dig(s, [Vector2(8700, 8700)], 200)
	_show(s)
	assert_not_null(_view.sprite_of(Vector2i(6, 6)))
	assert_not_null(_view.sprite_of(Vector2i(8, 8)))
	assert_null(_view.sprite_of(Vector2i(7, 7)))
	s.set_layer_visible(s.active_layer_id, false)
	_view.flush()
	assert_null(_view.sprite_of(Vector2i(6, 6)))
	assert_not_null(_view.sprite_of(Vector2i(8, 8))) # the ground is under every layer


func test_seule_la_riviere_touchee_est_refaite():
	var s := _session()
	_river(s, Vector2(6300, 6400), Vector2(6800, 6400))
	var far := _river(s, Vector2(9500, 9600), Vector2(9800, 9600))
	_show(s)
	var before := _view.river_count
	var t := s.active_layer().traces.get_trace(far).copy()
	t.points[1].pos = Vector2(9700, 9500)
	s.active_layer().replace_trace(t)
	_view.flush()
	assert_eq(_view.river_count, before + 1)
	s.delete_trace(far)
	_view.flush()
	assert_null(_view.sprite_of(Vector2i(9, 9)))


func test_la_table_suit_le_choix_du_joueur():
	var s := _session()
	dig(s, [Vector2(8700, 8700)], 200)
	_show(s)
	var c := Vector2i(8, 8)
	var cat := s.water_catalog
	assert_eq(_view.table_of(c)[1], Vector4(cat.type_index("lac"), cat.colour_index("eau_calme"), 0, 0))
	var labels := _view.label_count
	s.set_water_type(Vector2(8700, 8700), "marais")
	_view.flush()
	assert_eq(_view.table_of(c)[1], Vector4(cat.type_index("marais"), cat.colour_index("eau_marecageuse"), 0, 0))
	_view.select(Vector2(8700, 8700))
	_view.flush()
	assert_eq(_view.table_of(c)[1].z, 1.0)
	_view.select(Vector2.INF)
	_view.flush()
	assert_eq(_view.table_of(c)[1].z, 0.0)
	assert_eq(_view.label_count, labels) # only the table moved


func test_marais_memes_nenuphars_apres_rechargement():
	var s := _session()
	dig(s, [Vector2(8700, 8700)], 260, 0.5)
	_show(s)
	var c := Vector2i(8, 8)
	assert_eq(_view.dressing_of(c).pads.size() + _view.dressing_of(c).reeds.size(), 0)
	s.set_water_type(Vector2(8700, 8700), "marais")
	_view.flush()
	var pads := _view.dressing_of(c).pads.duplicate(true)
	var reeds := _view.dressing_of(c).reeds.duplicate(true)
	assert_true(pads.size() + reeds.size() > 5, "%d nénuphars, %d roseaux" % [pads.size(), reeds.size()])
	_view.bind(s.world, s.trace_space, s.water_bodies, _heights)
	assert_eq(_view.dressing_of(c).pads, pads)
	assert_eq(_view.dressing_of(c).reeds, reeds)


func test_le_choix_traverse_les_blocs():
	var s := _session()
	dig(s, [Vector2(9216, 8700)], 300) # across the border of (8, 8) and (9, 8)
	_show(s)
	s.set_water_type(Vector2(9300, 8700), "marais")
	_view.flush()
	var marsh := s.water_catalog.type_index("marais")
	assert_eq(int(_view.table_of(Vector2i(8, 8))[1].x), marsh)
	assert_eq(int(_view.table_of(Vector2i(9, 8))[1].x), marsh)


func test_hauteur_bordure_prise_au_voisin_et_renvoyee_si_elle_change():
	var s := _session()
	dig(s, [Vector2(7200, 6600)], 120)
	var c := Vector2i(6, 6)
	var img := HeightTextures.image(s.world, c)
	assert_eq(img.get_size(), Vector2i(280, 280))
	assert_true(img.get_pixelv(_texel(c, Vector2(7190, 6600))).r8 < HeightMath.SEA)
	_show(s)
	var tex := _heights.texture_of(c)
	var before := _heights.sent
	dig(s, [Vector2(7200, 6700)], 120)
	_heights.flush()
	assert_true(_heights.sent > before)
	assert_true(_heights.texture_of(c) == tex) # same object: the materials keep it
	before = _heights.sent
	_heights.flush()
	assert_eq(_heights.sent, before)


func test_eau_sous_les_chemins():
	var s := _session()
	var view := WorldView.new()
	view.bind_world(s.world, s.registry)
	view.bind_session(s)
	assert_true(view.wear.get_index() < view.water.get_index())
	assert_true(view.water.get_index() < view.paths.get_index())
	assert_true(view.paths.get_index() < view.bridges.get_index())
	view.free()
