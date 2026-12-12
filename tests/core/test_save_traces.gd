extends TestCase


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.add_layer("A")
	return s


func _reload(s: WorldSession) -> WorldSession:
	assert_eq(s.save(), OK)
	var s2 := WorldSession.new(tmp_dir())
	var r := s2.load_world_dir(s.dir_name)
	assert_not_null(r.world)
	return s2


func _lake(s: WorldSession, p: Vector2) -> void:
	dig(s, [p], 200)


func test_aller_retour_traces_eau_usure_a_l_identique():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(r, Vector2(7400, 7000))
	s.insert_trace_point(r, Vector2(6800, 7000)) # an asymmetric point
	s.set_trace_colour(r, "eau_sale")
	var p := s.new_trace("route", Vector2(7000, 6600))
	s.add_trace_point(p, Vector2(7000, 7400))
	_lake(s, Vector2(8000, 8000))
	s.set_water_type(Vector2(8000, 8000), "marais")
	s.set_water_colour(Vector2(8000, 8000), "eau_claire")
	var now := s.simulation.state.clock.minutes
	s.simulation.state.wear.deposit(Vector2(7604, 7604), 0.6, now)
	var next_id := s.world.next_trace_id()
	var s2 := _reload(s)
	var l1 := s.active_layer()
	var l2: LayerData = s2.world.layer_by_id(l1.id)
	assert_eq(l2.traces.count(), 2)
	for t in l1.traces.all():
		assert_true(l2.traces.get_trace(t.id).is_equal(t), "tracé %d" % t.id)
	assert_eq(l2.traces.get_trace(r).colour_id, "eau_sale")
	for c in s.world.unlocked_coords():
		assert_true(s2.world.get_height(c).bytes() == s.world.get_height(c).bytes(), "hauteur du bloc %s" % c)
	assert_true(WaterChoice.same(s.world.water_choices, s2.world.water_choices))
	var id := s2.water_body_at(Vector2(8000, 8000))
	assert_eq([s2.water_bodies.type_of(id), s2.water_bodies.colour_of(id)], ["marais", "eau_claire"])
	var now2 := s2.simulation.state.clock.minutes
	assert_almost_eq(s2.simulation.state.wear.value_at(Vector2(7604, 7604), now2), 0.6, "", 1.0 / 255.0)
	assert_almost_eq(s2.simulation.state.wear.value_at(Vector2(7612, 7604), now2), 0.3, "", 1.0 / 255.0)
	assert_eq(s2.world.next_trace_id(), next_id)
	assert_eq(s2.trace_space.bridges().size(), 1)
	assert_true(s2.trace_space.water_at(Vector2(8000, 8000)))


func test_le_json_porte_le_format_8_et_les_traces():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(r, Vector2(7400, 7000))
	assert_eq(s.save(), OK)
	var path := tmp_dir().path_join(s.dir_name).path_join("world.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_eq(int(data["format_version"]), 8)
	var tr: Array = data["layers"][0]["traces"]
	assert_eq(tr.size(), 1)
	assert_eq(tr[0]["type"], "riviere")
	assert_eq(tr[0]["points"][1].map(func(v): return snappedf(v, 0.01)), [7400.0, 7000.0, 240.0, 0.0, 48.0])


func test_monde_format_6_s_ouvre_sans_eau_ni_usure():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(r, Vector2(7400, 7000))
	assert_eq(s.save(), OK)
	var path := tmp_dir().path_join(s.dir_name).path_join("world.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["format_version"] = 6
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var s2 := WorldSession.new(tmp_dir())
	assert_not_null(s2.load_world_dir(s.dir_name).world)
	assert_eq(s2.world.layers[0].traces.count(), 0)


func test_sorte_inconnue_ignoree_avec_un_avertissement():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(r, Vector2(7400, 7000))
	assert_eq(s.save(), OK)
	var path := tmp_dir().path_join(s.dir_name).path_join("world.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["layers"][0]["traces"][0]["type"] = "canal"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var s2 := WorldSession.new(tmp_dir())
	var res := s2.load_world_dir(s.dir_name)
	assert_not_null(res.world)
	assert_eq(s2.world.layers[0].traces.count(), 0)
	assert_eq(res.warnings, PackedStringArray(["Sorte de tracé inconnue : canal"]))


func test_fichiers_d_usure_retires_quand_vides():
	var s := _session()
	var now := s.simulation.state.clock.minutes
	s.simulation.state.wear.deposit(Vector2(7004, 7004), 0.6, now)
	assert_eq(s.save(), OK)
	var root := tmp_dir().path_join(s.dir_name)
	var wear := root.path_join("sim/wear/6_6.png")
	assert_true(FileAccess.file_exists(wear))
	s.simulation.state.wear.clear()
	assert_eq(s.save(), OK)
	assert_false(FileAccess.file_exists(wear))
