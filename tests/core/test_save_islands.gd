extends TestCase
## Worlds saved before the ocean (ADR-0022 §9).


func _painted_world(hidden := false) -> Dictionary:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.add_layer("A")
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 500.0, 1.0, 1.0))
	s.stroke_to(Vector2(7300, 7600))
	s.stroke_to(Vector2(8100, 7600))
	s.end_stroke()
	s.active_layer().visible = not hidden
	assert_eq(s.save(), OK)
	return {"dir": s.dir_name, "layer": s.active_layer_id}


## Rewrites the saved world as a format 7 one, with a lake disc on chunk (7, 7).
func _as_format_7(w: Dictionary, lake := true) -> void:
	var root := tmp_dir().path_join(w["dir"])
	var path := root.path_join("world.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["format_version"] = 7
	data.erase("water_choices")
	data["layers"][0]["water"] = [[7, 7]] if lake else []
	if lake:
		var img := Image.create_empty(256, 256, false, Image.FORMAT_L8)
		for y in 256:
			for x in 256:
				var d := Vector2(x, y).distance_to(Vector2(128, 108))
				var v := clampf((30.0 - d) / 8.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v, v))
		img.save_png(root.path_join("layers/%d/7_7_water.png" % w["layer"]))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func _load(dir: String) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	assert_not_null(s.load_world_dir(dir).world)
	return s


func test_terre_la_ou_c_est_peint_ocean_ailleurs():
	var w := _painted_world()
	_as_format_7(w, false)
	var s := _load(w["dir"])
	assert_almost_eq(HeightMath.at(s.world, Vector2(7600, 7600)), float(HeightMath.LAND))
	assert_true(HeightMath.at(s.world, Vector2(7600, 7750)) >= HeightMath.FULL)
	assert_almost_eq(HeightMath.at(s.world, Vector2(9500, 9500)), float(HeightMath.OCEAN))
	assert_eq(s.water_bodies.type_of(s.water_body_at(Vector2(9500, 9500))), "mer")


func test_lac_devient_un_lac_creuse():
	var w := _painted_world()
	_as_format_7(w)
	var s := _load(w["dir"])
	var p := Vector2(7168 + 512, 7168 + 432)
	assert_true(HeightMath.is_water(s.world, p))
	assert_false(HeightMath.is_water(s.world, p + Vector2(130, 0)))
	var id := s.water_body_at(p)
	assert_eq([s.water_bodies.type_of(id), s.water_bodies.colour_of(id)], ["lac", "eau_calme"])
	# saved again, it is a format 8 world, without the old images
	assert_eq(s.save(), OK)
	assert_false(FileAccess.file_exists(tmp_dir().path_join("%s/layers/%d/7_7_water.png" % [w["dir"], w["layer"]])))
	var s2 := _load(w["dir"])
	assert_true(HeightMath.is_water(s2.world, p))


func test_calque_cache_compte_pour_la_terre():
	var w := _painted_world(true)
	_as_format_7(w, false)
	var s := _load(w["dir"])
	assert_true(HeightMath.at(s.world, Vector2(7600, 7600)) >= HeightMath.FULL)


func test_monde_sans_rien_de_peint_recoit_l_ile_de_depart():
	var s0 := WorldSession.new(tmp_dir())
	s0.new_world("m", "1", WorldSession.Template.TERRE)
	s0.add_layer("A")
	s0.save()
	_as_format_7({"dir": s0.dir_name, "layer": s0.active_layer_id}, false)
	var s := _load(s0.dir_name)
	assert_true(HeightMath.at(s.world, Island.centre()) >= HeightMath.FULL)
	assert_true(HeightMath.is_water(s.world, Vector2(6300, 6300)))


func test_hauteur_manquante_monde_refuse():
	var w := _painted_world()
	DirAccess.remove_absolute(tmp_dir().path_join("%s/height/7_7.png" % w["dir"]))
	var s := WorldSession.new(tmp_dir())
	assert_null(s.load_world_dir(w["dir"]).world)
