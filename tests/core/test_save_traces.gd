extends TestCase


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	return s


func _reload(s: WorldSession) -> WorldSession:
	assert_eq(s.save(), OK)
	var s2 := WorldSession.new(tmp_dir())
	var r := s2.load_world_dir(s.dir_name)
	assert_not_null(r.world)
	return s2


func _lake(s: WorldSession, p: Vector2) -> void:
	s.begin_water_stroke(200, false)
	s.water_stroke_to(p)
	s.end_water_stroke()


func test_aller_retour_traces_lacs_usure_a_l_identique():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(r, Vector2(7400, 7000))
	s.insert_trace_point(r, Vector2(6800, 7000)) # an asymmetric point
	var p := s.new_trace("route", Vector2(7000, 6600))
	s.add_trace_point(p, Vector2(7000, 7400))
	_lake(s, Vector2(8000, 8000))
	var now := s.simulation.state.clock.minutes
	s.simulation.state.wear.deposit(Vector2(7604, 7604), 0.6, now)
	var next_id := s.world.next_trace_id()
	var s2 := _reload(s)
	var l1 := s.active_layer()
	var l2: LayerData = s2.world.layer_by_id(l1.id)
	assert_eq(l2.traces.count(), 2)
	for t in l1.traces.all():
		assert_true(l2.traces.get_trace(t.id).is_equal(t), "tracé %d" % t.id)
	assert_eq(l2.get_water(Vector2i(7, 7)).bytes(), l1.get_water(Vector2i(7, 7)).bytes())
	var now2 := s2.simulation.state.clock.minutes
	assert_almost_eq(s2.simulation.state.wear.value_at(Vector2(7604, 7604), now2), 0.6, "", 1.0 / 255.0)
	assert_almost_eq(s2.simulation.state.wear.value_at(Vector2(7612, 7604), now2), 0.3, "", 1.0 / 255.0)
	assert_eq(s2.world.next_trace_id(), next_id)
	assert_eq(s2.trace_space.bridges().size(), 1)
	assert_true(s2.trace_space.water_at(Vector2(8000, 8000)))


func test_le_json_porte_le_format_7_et_les_traces():
	var s := _session()
	var r := s.new_trace("riviere", Vector2(6600, 7000))
	s.add_trace_point(r, Vector2(7400, 7000))
	assert_eq(s.save(), OK)
	var path := tmp_dir().path_join(s.dir_name).path_join("world.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_eq(int(data["format_version"]), 7)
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


func test_fichiers_d_eau_et_d_usure_retires_quand_vides():
	var s := _session()
	_lake(s, Vector2(7000, 7000))
	var now := s.simulation.state.clock.minutes
	s.simulation.state.wear.deposit(Vector2(7004, 7004), 0.6, now)
	assert_eq(s.save(), OK)
	var root := tmp_dir().path_join(s.dir_name)
	var water := root.path_join("layers/%d/6_6_water.png" % s.active_layer().id)
	var wear := root.path_join("sim/wear/6_6.png")
	assert_true(FileAccess.file_exists(water))
	assert_true(FileAccess.file_exists(wear))
	s.undo()
	s.simulation.state.wear.clear()
	assert_eq(s.save(), OK)
	assert_false(FileAccess.file_exists(water))
	assert_false(FileAccess.file_exists(wear))
