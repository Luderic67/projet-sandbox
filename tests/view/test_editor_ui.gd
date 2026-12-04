extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _make_ui(session: WorldSession) -> EditorUI:
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		root.add_child(n)
		_nodes.append(n)
	view.bind_world(session.world, session.registry)
	ui.setup(session, view, cam)
	return ui


func test_fermer_avec_des_modifications_demande_confirmation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var ui := _make_ui(s)
	assert_false((Engine.get_main_loop() as SceneTree).auto_accept_quit)
	ui.request_quit()
	assert_true(ui._confirm_dialog.visible)


func test_vue_rafraichit_le_bloc_peint_et_ses_voisins():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	root.add_child(view)
	_nodes.append(view)
	view.bind_world(s.world, s.registry)
	view._process(0.0)
	var before := view.refresh_count
	s.begin_stroke(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	s.stroke_to(Vector2(7 * 1024, 6 * 1024 + 512)) # on the border of (6,6) and (7,6)
	s.end_stroke()
	view._process(0.0)
	assert_true(view.refresh_count - before >= 2)
	var v: ChunkView = view._views[Vector2i(6, 6)]
	assert_eq(v.material.get_shader_parameter("vierge_slot"), 0)
	view.set_grid_everywhere(true)
	assert_true(v.material.get_shader_parameter("grid_everywhere"))
