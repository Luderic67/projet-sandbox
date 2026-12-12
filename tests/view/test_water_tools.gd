extends TestCase
## The Eau tool and the settings of the palier « eau et îles » (ADR-0022, spec « L'outil Eau »).

var _nodes: Array[Node] = []

const T := EditorUI.Tool
const LAKE := Vector2(7600, 7600)


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _keep(n: Node) -> Node:
	(Engine.get_main_loop() as SceneTree).root.add_child(n)
	_nodes.append(n)
	return n


func _ui() -> EditorUI:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.add_layer("A")
	dig(s, [LAKE], 200)
	s.history.clear()
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		_keep(n)
	view.bind_world(s.world, s.registry)
	view.bind_session(s)
	ui.setup(s, view, cam)
	return ui


func _picking(ui: EditorUI) -> WaterPanel:
	ui._set_tool(T.WATER)
	var p := ui.water_panel()
	p.modes.get_button(1).button_pressed = true
	p.modes.get_button(1).pressed.emit()
	return p


func test_pinceau_vitesse_de_montee_et_etapes():
	var ui := _ui()
	ui._set_tool(T.PAINT)
	assert_true(ui._rise_box.visible)
	assert_eq(range(3).map(func(i): return ui._rise_speed.get_button(i).text), ["Lente", "Moyenne", "Rapide"])
	assert_eq(ui.brush_settings().rise_speed, 1)
	ui._rise_speed.select(2)
	assert_eq(ui.brush_settings().rise_speed, 2)
	assert_eq(RiseSteps.STEPS, ["Océan", "Haut-fond", "Sable", "Plage", "Sol"])
	ui._set_tool(T.ERASE)
	assert_false(ui._rise_box.visible)


func test_outil_eau_creuser_et_choisir():
	var ui := _ui()
	ui._set_tool(T.WATER)
	var p := ui.water_panel()
	assert_true(p.visible)
	assert_eq([p.modes.get_button(0).text, p.modes.get_button(1).text], ["Creuser", "Choisir le type"])
	assert_true(p.dig_box.visible)
	assert_false(p.body_box.visible)
	assert_eq(p.hint.text, "Une eau creusée prend le type de l'eau qu'elle rejoint ; fermée, elle devient un lac.")
	_picking(ui)
	assert_false(p.dig_box.visible)
	assert_eq(ui._tool_panel.help_text(), "Un clic sur une eau la choisit en entière : le lac, le marais ou toute la mer.")
	assert_eq(ui._tool_panel.gestures_text(), "Clic : choisir une eau entière · Échap : ne plus rien choisir")
	ui._set_tool(T.PAINT)
	assert_false(p.visible)


func test_un_clic_choisit_l_eau_entiere_puis_son_type_et_sa_couleur():
	var ui := _ui()
	var s := ui._session
	var p := _picking(ui)
	ui._water_press(LAKE)
	assert_true(p.body_box.visible)
	assert_eq(p.body_title.text, "Lac choisi")
	assert_eq(p.types.selected, 1)
	assert_true(p.colours.button("eau_calme").button_pressed)
	p.types.get_button(2).button_pressed = true
	p.types.get_button(2).pressed.emit()
	assert_eq(s.water_bodies.type_of(s.water_body_at(LAKE)), "marais")
	assert_eq(p.body_title.text, "Marais choisi")
	assert_true(p.colours.button("eau_marecageuse").button_pressed)
	p.colours.button("eau_sale").pressed.emit()
	assert_eq(s.water_bodies.colour_of(s.water_body_at(LAKE)), "eau_sale")
	assert_eq(p.colours.get_child_count(), 5)
	s.undo()
	s.undo()
	assert_eq(s.water_bodies.type_of(s.water_body_at(LAKE)), "lac")
	assert_false(ui._water_shown == ui._water_state()) # the panel follows at the next frame


func test_clic_sur_la_terre_et_echap_ne_choisissent_rien():
	var ui := _ui()
	var p := _picking(ui)
	ui._water_press(Vector2(8600, 8600))
	assert_false(p.body_box.visible)
	assert_eq(ui._session.history.can_undo(), false) # nothing dug
	ui._water_press(LAKE)
	assert_true(p.body_box.visible)
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.pressed = true
	ui._unhandled_input(k)
	assert_false(p.body_box.visible)
	assert_eq(p.hint.text, "Cliquez sur le lac, le marais ou la mer. Pour un marais au bord de la mer, il faut d'abord le séparer par une bande de terre.")


func test_couleur_de_la_riviere():
	var ui := _ui()
	ui._set_tool(T.RIVER)
	ui._trace_press(Vector2(8600, 8600))
	ui._trace_press(Vector2(8900, 8600))
	var p := ui.trace_panel()
	assert_true(p.colour_box.visible)
	assert_true(p.colours.button("eau_claire").button_pressed)
	p.colours.button("eau_sale").pressed.emit()
	assert_eq(ui._chosen_trace().colour_id, "eau_sale")
	assert_eq(ui._session.history.undo_label(), "Couleur de la rivière")
