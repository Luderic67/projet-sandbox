extends TestCase
## Under the painted grounds, the sand (ADR-0022 §3).


func test_le_sable_remplace_l_ardoise_et_la_hauteur_arrive_au_sol():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var view := WorldView.new()
	view.bind_world(s.world, s.registry)
	var v: ChunkView = view._views[Vector2i(6, 6)]
	assert_eq(v.material.get_shader_parameter("palette_colors")[0], s.registry.color_of("sable_fin"))
	assert_true(v.material.get_shader_parameter("height_tex") == view.heights.texture_of(Vector2i(6, 6)))
	assert_false(v.material.get_shader_parameter("grid_everywhere"))
	view.set_grid_everywhere(true)
	assert_true(v.material.get_shader_parameter("grid_everywhere"))
	view.free()
