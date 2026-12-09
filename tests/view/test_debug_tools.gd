extends TestCase
## The debug tools (spec « Les outils de debug »): the actions, and the « Debug » button in dev mode only.

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _session(count: int) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = count
	s.step_simulation(0.016)
	for a in s.world.sim.adventurers:
		if a.online:
			s.simulation._disconnect(a, s.world.sim.clock.minutes, "", false)
	return s


func _make_ui(session: WorldSession, dev := true) -> EditorUI:
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		root.add_child(n)
		_nodes.append(n)
	view.bind_world(session.world, session.registry)
	ui.dev_mode = dev
	ui.setup(session, view, cam)
	return ui


func test_les_deux_actions_de_connexion():
	var s := _session(6)
	var p := DebugPanel.new()
	_nodes.append(p)
	DebugActions.register(p, s)
	assert_eq(p.action_titles(), ["Connecter un joueur au hasard", "Connecter plusieurs joueurs"])
	assert_eq(int(p.action_count(1).value), 5)
	p.action_button(0).pressed.emit()
	var a: Adventurer = s.world.sim.online()[0]
	assert_eq(p.result_text(), "%s s'est connecté." % a.nom)
	p.action_count(1).value = 3
	p.action_button(1).pressed.emit()
	assert_eq(p.result_text(), "3 joueurs se sont connectés.")
	assert_eq(s.world.sim.online().size(), 4)
	p.action_count(1).value = 10
	p.action_button(1).pressed.emit()
	assert_eq(p.result_text(), "2 joueurs se sont connectés.")
	p.action_button(0).pressed.emit()
	assert_eq(p.result_text(), "Personne à connecter : tous les joueurs sont en ligne ou partis.")


func test_le_bouton_debug_ouvre_et_ferme_le_panneau():
	var ui := _make_ui(_session(3))
	assert_not_null(ui.debug_button())
	assert_false(ui.debug_panel().visible)
	ui.debug_button().pressed.emit()
	assert_true(ui.debug_panel().visible)
	assert_true(ui.debug_button().button_pressed)
	ui.debug_button().pressed.emit()
	assert_false(ui.debug_panel().visible)
	assert_false(ui.debug_button().button_pressed)


func test_les_races_cachent_le_panneau_et_debug_ramene_a_la_carte():
	var ui := _make_ui(_session(3))
	ui.toggle_debug()
	ui.set_view(EditorUI.View.RACES)
	assert_false(ui.debug_panel().visible)
	assert_false(ui.debug_button().button_pressed)
	ui.toggle_debug()
	assert_eq(ui.current_view(), EditorUI.View.CARTE)
	assert_true(ui.debug_panel().visible)


func test_hors_mode_dev_ni_bouton_ni_panneau():
	var ui := _make_ui(_session(3), false)
	assert_null(ui.debug_button())
	assert_null(ui.debug_panel())
