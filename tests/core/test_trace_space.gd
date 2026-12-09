extends TestCase

# The world from layer_world(): 4 × 4 unlocked chunks at the centre, i.e. world units 6144..10240.

var _registry: TraceTypeRegistry


func before_each() -> void:
	_registry = TraceTypeRegistry.new()
	_registry.load_from_file(TraceTypeRegistry.DEFAULT_PATH)


func _space(l: LayerData) -> TraceSpace:
	var s := TraceSpace.new()
	s.bind(l.world(), _registry)
	return s


func _add(l: LayerData, type_id: String, pts: Array) -> Trace:
	var t := Trace.from_array(l.world().new_trace_id(), type_id, pts)
	l.add_trace(t)
	return t


# A river along x = 7000 (vertical), 48 wide.
func _river(l: LayerData, w := 48.0) -> Trace:
	return _add(l, "riviere", [[7000, 6300, 0, 0, w], [7000, 7800, 0, 0, w]])


func test_route_sur_riviere_un_pont_de_pierre_dans_le_sens_de_la_route():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	_add(l, "route", [[6600, 7000, 0, 0, 36], [7400, 7000, 0, 0, 36]])
	var b := s.bridges()
	assert_eq(b.size(), 1)
	assert_true(b[0].pos.distance_to(Vector2(7000, 7000)) < 1.0)
	assert_almost_eq(absf(cos(b[0].angle)), 1.0)
	assert_eq(b[0].style, "pierre")
	assert_almost_eq(b[0].length, 48.0 + 30.0, "", 0.5)
	assert_almost_eq(b[0].width, 46.0, "", 0.5)


func test_pont_en_biais_plus_long_mais_plafonne():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	# 30° from the river: |sin| = 0.5, (48 + 30) / 0.5 = 156, capped at 3 × 48 = 144.
	var d := Vector2(sin(deg_to_rad(30)), cos(deg_to_rad(30))) * 400
	_add(l, "route", [[7000 - d.x, 7000 - d.y, 0, 0, 36], [7000 + d.x, 7000 + d.y, 0, 0, 36]])
	assert_almost_eq(s.bridges()[0].length, 144.0, "", 0.5)


func test_sentier_passerelle_de_planches():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	_add(l, "sentier", [[6600, 7000, 0, 0, 14], [7400, 7000, 0, 0, 14]])
	assert_eq(s.bridges()[0].style, "planches")


func test_deux_croisements_deux_ponts():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	# Goes right across the river, turns, and comes back across it lower down.
	_add(l, "route", [[6600, 6800, 0, 0, 36], [7400, 6800, 0, 0, 36], [7400, 7300, 0, 0, 36], [6600, 7300, 0, 0, 36]])
	var b := s.bridges()
	assert_eq(b.size(), 2)


func test_pas_de_pont_entre_deux_chemins_ni_deux_rivieres_ni_sous_un_lac():
	var l := layer_world()
	var s := _space(l)
	_add(l, "route", [[6600, 7000, 0, 0, 36], [7400, 7000, 0, 0, 36]])
	_add(l, "sentier", [[7000, 6600, 0, 0, 14], [7000, 7400, 0, 0, 14]])
	_add(l, "riviere", [[6600, 7600, 0, 0, 48], [7400, 7600, 0, 0, 48]])
	_add(l, "riviere", [[7300, 7500, 0, 0, 48], [7300, 7900, 0, 0, 48]])
	assert_eq(s.bridges().size(), 0)


func test_riviere_et_chemin_sur_deux_calques_un_pont():
	var l := layer_world()
	var w := l.world()
	var l2 := LayerData.new(w, w.new_layer_id(), "B")
	w.set_stack([l, l2] as Array[LayerData], [] as Array[LayerFolder])
	var s := _space(l)
	_river(l)
	_add(l2, "route", [[6600, 7000, 0, 0, 36], [7400, 7000, 0, 0, 36]])
	assert_eq(s.bridges().size(), 1)


func test_eau_et_chemin_sous_un_point():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	_add(l, "route", [[6600, 7000, 0, 0, 36], [7400, 7000, 0, 0, 36]])
	assert_true(s.water_at(Vector2(7020, 6600)))
	assert_false(s.water_at(Vector2(7030, 6600)))
	assert_null(s.path_at(Vector2(7020, 6600)))
	assert_eq(s.path_at(Vector2(6700, 7010)).id, "route")
	assert_null(s.path_at(Vector2(6700, 7020)))
	assert_not_null(s.on_bridge(Vector2(7000, 7000)))
	assert_not_null(s.on_bridge(Vector2(7035, 7010)))
	assert_null(s.on_bridge(Vector2(7000, 7030)))


func test_calque_cache_compte_toujours():
	var l := layer_world()
	var s := _space(l)
	l.visible = false
	_river(l)
	assert_true(s.water_at(Vector2(7000, 6600)))


func test_rien_sur_un_bloc_verrouille():
	var l := layer_world()
	var s := _space(l)
	# Chunk (5, 6) (x 5120..6144) is locked in layer_world().
	_add(l, "riviere", [[5500, 6500, 0, 0, 48], [6500, 6500, 0, 0, 48]])
	assert_false(s.water_at(Vector2(5800, 6500)))
	assert_true(s.water_at(Vector2(6300, 6500)))
	l.world().unlock_chunk(Vector2i(5, 6))
	assert_true(s.water_at(Vector2(5800, 6500)))


func test_blocks_decor_sur_l_eau_un_chemin_un_pont_mais_pas_a_cote():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	_add(l, "sentier", [[6600, 7000, 0, 0, 14], [7400, 7000, 0, 0, 14]])
	assert_true(s.blocks_decor(Vector2(7000, 6600), 0.0))
	assert_true(s.blocks_decor(Vector2(7030, 6600), 8.0)) # the foot reaches the water
	assert_false(s.blocks_decor(Vector2(7040, 6600), 8.0))
	assert_true(s.blocks_decor(Vector2(6700, 7000), 2.0))
	assert_false(s.blocks_decor(Vector2(6700, 7020), 2.0))
	assert_true(s.blocks_decor(Vector2(7036, 7000), 0.0)) # bridge deck, past the river bank
	assert_false(s.blocks_decor(Vector2(6500, 6500), 30.0))


func test_changed_emis_avec_l_ancienne_et_la_nouvelle_boite():
	var l := layer_world()
	var s := _space(l)
	var t := _add(l, "route", [[6600, 7000, 0, 0, 36], [7400, 7000, 0, 0, 36]])
	var rects: Array[Rect2] = []
	s.changed.connect(func(r: Rect2): rects.append(r))
	var moved := t.copy()
	moved.points[0].pos = Vector2(6600, 8000)
	moved.points[1].pos = Vector2(7400, 8000)
	l.replace_trace(moved)
	var all: Rect2 = rects.reduce(func(a: Rect2, r: Rect2): return a.merge(r), rects[0])
	assert_true(all.has_point(Vector2(7000, 7000)))
	assert_true(all.has_point(Vector2(7000, 8000)))
	rects.clear()
	l.remove_trace(t.id)
	assert_eq(rects.size(), 1)
	assert_true(rects[0].has_point(Vector2(7000, 8000)))


func test_supprimer_le_calque_retire_son_eau():
	var l := layer_world()
	var s := _space(l)
	_river(l)
	var rects: Array[Rect2] = []
	s.changed.connect(func(r: Rect2): rects.append(r))
	l.world().set_stack([] as Array[LayerData], [] as Array[LayerFolder])
	assert_false(s.water_at(Vector2(7000, 6600)))
	assert_eq(rects.size(), 1)
