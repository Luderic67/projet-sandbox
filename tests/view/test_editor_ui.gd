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
