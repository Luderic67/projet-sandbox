extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _keep(n: Node) -> Node:
	(Engine.get_main_loop() as SceneTree).root.add_child(n)
	_nodes.append(n)
	return n


func _key(code: int, shift := false) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	k.shift_pressed = shift
	return k


func _session(players := 0) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.EXEMPLE)
	if players > 0:
		s.world.sim.settings.opening_count = players
		s.step_simulation(0.016)
		s.simulation.debug_connect_all()
	return s


func _make_ui(session: WorldSession) -> EditorUI:
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		_keep(n)
	view.bind_world(session.world, session.registry)
	ui.setup(session, view, cam)
	return ui


func test_trois_vues_avec_icone_nom_et_touche():
	var d: MenuDock = _keep(MenuDock.new(false))
	var expect := [[EditorUI.View.CARTE, "Carte", "C"], [EditorUI.View.RACES, "Races", "R"],
			[EditorUI.View.JOUEURS, "Joueurs", "J"]]
	for e in expect:
		var b := d.view_button(e[0])
		assert_eq(b.text, e[1])
		assert_not_null(b.icon)
		assert_eq(d.key_label(e[0]).text, e[2])
	var asked := []
	d.view_requested.connect(func(v): asked.append(v))
	d.view_button(EditorUI.View.RACES).pressed.emit()
	assert_eq(asked, [EditorUI.View.RACES])


func test_vue_ouverte_givree():
	var d: MenuDock = _keep(MenuDock.new(false))
	d.set_current(EditorUI.View.JOUEURS)
	assert_true(d.view_button(EditorUI.View.JOUEURS).button_pressed)
	assert_false(d.view_button(EditorUI.View.CARTE).button_pressed)


func test_economie_et_quetes_grises_avec_leur_bulle():
	var d: MenuDock = _keep(MenuDock.new(false))
	var f := d.future_buttons()
	assert_eq(f.size(), 2)
	assert_eq(f[0].text, "Économie")
	assert_eq(f[0].tooltip_text, "Arrive avec l'économie")
	assert_eq(f[1].text, "Quêtes")
	assert_eq(f[1].tooltip_text, "Arrive avec les quêtes")
	assert_true(f[0].disabled and f[1].disabled)
	assert_true(f[0].get_index() > 0 and f[0].get_parent().get_child(f[0].get_index() - 1) in d.separators())


func test_debug_en_dernier_en_mode_dev_seulement():
	assert_null((_keep(MenuDock.new(false)) as MenuDock).debug_button())
	var d: MenuDock = _keep(MenuDock.new(true))
	var b := d.debug_button()
	var row := b.get_parent()
	assert_eq(b.get_index(), row.get_child_count() - 1)
	assert_true(row.get_child(b.get_index() - 1) in d.separators())
	var ui := _make_ui(_session(3))
	ui.dock().debug_button().pressed.emit()
	assert_true(ui.debug_panel().visible)
	assert_true(ui.dock().debug_button().button_pressed)


func test_touche_c_vue_carte():
	var ui := _make_ui(_session())
	ui.set_view(EditorUI.View.RACES)
	ui._unhandled_input(_key(KEY_C))
	assert_eq(ui.current_view(), EditorUI.View.CARTE)
	assert_true(ui.dock().view_button(EditorUI.View.CARTE).button_pressed)


func test_touche_r_vue_races_sans_selection():
	var ui := _make_ui(_session())
	ui._unhandled_input(_key(KEY_R))
	assert_eq(ui.current_view(), EditorUI.View.RACES)


func test_touche_r_tourne_la_selection():
	var s := _session()
	var ui := _make_ui(s)
	var it := DecorItem.new()
	it.type_id = "chene"
	assert_true(s.place_decor(it, Vector2(8200, 8200)))
	var ids := s.active_layer().decor.ids()
	var id: int = ids[ids.size() - 1]
	ui._set_tool(EditorUI.Tool.SELECT)
	s.select_rect(Rect2(Vector2(8190, 8190), Vector2(20, 20)), false)
	assert_false(s.selection.is_empty())
	var before := s.active_layer().decor.get_item(id).angle
	ui._unhandled_input(_key(KEY_R))
	assert_eq(ui.current_view(), EditorUI.View.CARTE)
	assert_true(absf(s.active_layer().decor.get_item(id).angle - before) > 0.01)
	ui._unhandled_input(_key(KEY_R, true))
	assert_almost_eq(s.active_layer().decor.get_item(id).angle, before)


func test_vue_joueurs_efface_rail_reglages_calques():
	var ui := _make_ui(_session())
	ui.set_view(EditorUI.View.JOUEURS)
	assert_true(ui.registry().visible)
	assert_true(ui._registry_dim.visible)
	assert_false(ui._tool_panel.visible)
	assert_false(ui._layers_panel.visible)
	assert_true(ui._hud.visible)


func test_j_ramene_a_la_vue_precedente():
	var ui := _make_ui(_session())
	ui.set_view(EditorUI.View.RACES)
	ui._unhandled_input(_key(KEY_J))
	assert_eq(ui.current_view(), EditorUI.View.JOUEURS)
	ui._unhandled_input(_key(KEY_J))
	assert_eq(ui.current_view(), EditorUI.View.RACES)


func test_croix_du_registre_ramene_a_la_vue_precedente():
	var ui := _make_ui(_session())
	ui.set_view(EditorUI.View.JOUEURS)
	ui.registry().toggle()
	assert_eq(ui.current_view(), EditorUI.View.CARTE)
	assert_true(ui._tool_panel.visible)


func test_clic_sur_un_aventurier_ouvre_sa_fiche_vue_joueurs():
	var s := _session(3)
	var ui := _make_ui(s)
	var a: Adventurer = s.world.sim.online()[0]
	ui.set_view(EditorUI.View.JOUEURS)
	ui._pick_override = a.id
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	ui._unhandled_input(m)
	assert_true(ui.sheet().visible)
	assert_eq(ui.sheet().current(), a.id)


func test_vue_carte_n_ouvre_pas_de_fiche():
	var s := _session(3)
	var ui := _make_ui(s)
	var a: Adventurer = s.world.sim.online()[0]
	ui._pick_override = a.id
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	ui._unhandled_input(m)
	assert_false(ui.sheet().visible)


func test_ouvrir_une_fiche_passe_en_vue_joueurs():
	var s := _session(3)
	var ui := _make_ui(s)
	ui.open_sheet(s.world.sim.online()[0].id)
	assert_eq(ui.current_view(), EditorUI.View.JOUEURS)
	assert_true(ui.sheet().visible)
