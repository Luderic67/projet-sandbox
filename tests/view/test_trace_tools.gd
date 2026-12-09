extends TestCase
## The River, Lake and Path tools in the interface (spec « Les trois outils », interface « Le panneau des réglages »).

var _nodes: Array[Node] = []

const T := EditorUI.Tool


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
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		_keep(n)
	view.bind_world(s.world, s.registry)
	view.bind_session(s)
	ui.setup(s, view, cam)
	return ui


func _key(code: int) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	return k


func _trace(ui: EditorUI) -> Trace:
	var s := ui._session
	return s.active_layer().traces.get_trace(s.selected_trace_id)


func test_rail_range_riviere_lac_chemin_entre_sols_et_decor():
	var r: ToolRail = _keep(ToolRail.new())
	assert_eq(r.families(), [[T.NAVIGATE], [T.UNLOCK, T.GENERATE], [T.PAINT, T.ERASE, T.FILL, T.SMOOTH],
			[T.RIVER, T.LAKE, T.PATH], [T.DECOR_PLACE, T.DECOR_BRUSH, T.SELECT], [T.MANNEQUIN], ["layers"]])
	for t in [T.RIVER, T.LAKE, T.PATH]:
		assert_not_null(r.tool_button(t).icon)
	assert_eq(r.tool_button(T.RIVER).tooltip_text, "Rivière")
	assert_eq(r.tool_button(T.LAKE).tooltip_text, "Lac")
	assert_eq(r.tool_button(T.PATH).tooltip_text, "Chemin")


func test_reglages_de_chaque_outil():
	var ui := _ui()
	var p := ui.trace_panel()
	ui._set_tool(T.RIVER)
	assert_eq(ui._tool_panel.help_text(),
			"Cliquez sur la carte pour poser des points. Glissez les points et leurs poignées pour dessiner le cours.")
	assert_true(p.visible)
	assert_false(p.kind_box.visible)
	assert_false(p.lake_box.visible)
	assert_true(p.clear_switch.visible)
	assert_eq(p.clear_switch.text, "Dégager le décor")
	assert_eq(p.new_button.text, "Nouvelle rivière")
	assert_eq(p.no_point_label.text, "Le prochain clic sur la carte commence un nouveau tracé.")
	ui._trace_press(Vector2(7000, 7000))
	ui._trace_press(Vector2(7400, 7000))
	assert_true(p.point_box.visible)
	assert_eq(p.point_title.text, "Point 2 sur 2")
	assert_eq(p.delete_button.tooltip_text, "Supprimer la rivière")
	ui._set_tool(T.PATH)
	assert_eq(ui._tool_panel.help_text(),
			"Cliquez pour poser des points, comme pour une rivière. Un pont apparaît là où le chemin croise une rivière.")
	assert_true(p.kind_box.visible)
	assert_eq([p.kind_segments.get_button(0).text, p.kind_segments.get_button(1).text], ["Route", "Sentier"])
	assert_eq(p.kind_hint.text, "Large, en terre, avec deux ornières. Pont de pierre sur les rivières.")
	p.kind_segments.selected = 1
	p.kind_segments.changed.emit(1)
	assert_eq(p.kind_hint.text, "Étroit et tassé, sans ornières. Passerelle de bois sur les rivières.")
	assert_eq(p.new_button.text, "Nouveau chemin")
	ui._set_tool(T.LAKE)
	assert_eq(ui._tool_panel.help_text(),
			"Peignez l'eau au pinceau. Le lac se creuse loin de ses rives et se raccorde aux rivières.")
	assert_true(p.lake_box.visible)
	assert_eq([p.lake_segments.get_button(0).text, p.lake_segments.get_button(1).text], ["Peindre", "Retirer"])
	assert_false(p.new_button.visible)
	assert_true(p.clear_switch.visible)
	p.clear_switch.button_pressed = false
	assert_false(ui._session.clear_decor)


func test_clic_ajoute_un_point_echap_deselectionne():
	var ui := _ui()
	ui._set_tool(T.RIVER)
	ui._trace_press(Vector2(7000, 7000))
	var id := ui._session.selected_trace_id
	assert_true(id > 0)
	ui._trace_press(Vector2(7400, 7000))
	assert_eq(_trace(ui).points.size(), 2)
	assert_eq(_trace(ui).type_id, "riviere")
	ui._unhandled_input(_key(KEY_ESCAPE))
	assert_eq(ui._session.selected_trace_id, -1)
	ui._trace_press(Vector2(7000, 8000))
	assert_true(ui._session.selected_trace_id != id)
	# a click on the first river chooses it again
	ui._unhandled_input(_key(KEY_ESCAPE))
	ui._trace_press(Vector2(7200, 7004))
	assert_eq(ui._session.selected_trace_id, id)


func test_suppr_retire_le_point_choisi():
	var ui := _ui()
	ui._set_tool(T.PATH)
	for p in [Vector2(7000, 7000), Vector2(7300, 7000), Vector2(7600, 7100)]:
		ui._trace_press(p)
	assert_eq(_trace(ui).type_id, "route")
	assert_eq(ui.trace_panel().point_index, 2)
	ui._unhandled_input(_key(KEY_DELETE))
	assert_eq(_trace(ui).points.size(), 2)
	ui._unhandled_input(_key(KEY_DELETE))
	assert_eq(_trace(ui).points.size(), 2) # a trace keeps two points


func test_glisser_une_poignee_appelle_la_session():
	var ui := _ui()
	ui._set_tool(T.RIVER)
	ui._trace_press(Vector2(7000, 7000))
	ui._trace_press(Vector2(7400, 7000))
	# the chosen point (the last one): drag it
	ui._trace_press(Vector2(7400, 7000))
	assert_true(ui._session.is_busy())
	ui._trace_motion(Vector2(7450, 7100))
	assert_true(_trace(ui).points[1].pos.is_equal_approx(Vector2(7450, 7100)))
	ui._trace_release(Vector2(7450, 7100))
	assert_false(ui._session.is_busy())
	assert_eq(ui._session.history.undo_label(), "Modifier un tracé")
	# its width handle, on the side of the trace
	var tp: TracePoint = _trace(ui).points[1]
	var n := ui._world_view.trace_handles.width_handle(tp, 1.0)
	ui._trace_press(n)
	ui._trace_motion(tp.pos + (n - tp.pos).normalized() * 50.0)
	ui._trace_release(tp.pos + (n - tp.pos).normalized() * 50.0)
	assert_almost_eq(_trace(ui).points[1].width, 100.0)


func test_clic_sur_le_trace_insere_un_point():
	var ui := _ui()
	ui._set_tool(T.RIVER)
	ui._trace_press(Vector2(7000, 7000))
	ui._trace_press(Vector2(7400, 7000))
	ui._trace_press(Vector2(7200, 7010))
	assert_eq(_trace(ui).points.size(), 3)
	assert_eq(ui.trace_panel().point_index, 1)


func test_barre_des_gestes_selon_l_outil():
	var ui := _ui()
	ui._set_tool(T.RIVER)
	assert_eq(ui._tool_panel.gestures_text(),
			"Clic : poser un point · Glisser : déplacer · Suppr : retirer le point · Ctrl+Z : annuler")
	ui._set_tool(T.LAKE)
	assert_eq(ui._tool_panel.gestures_text(), "Glisser : peindre · Ctrl+Z : annuler")
	ui._set_tool(T.PAINT)
	assert_eq(ui._tool_panel.gestures_text(), "")


func test_gomme_a_la_puce_sentiers_naturels():
	var ui := _ui()
	ui._set_tool(T.ERASE)
	assert_eq(ui._erase_wear.text, "Sentiers naturels")
	assert_false(ui.brush_settings().erase_wear)
	ui._erase_wear.button_pressed = true
	assert_true(ui.brush_settings().erase_wear)


func test_lac_peint_au_glisser():
	var ui := _ui()
	ui._set_tool(T.LAKE)
	ui._trace_press(Vector2(7000, 7000))
	ui._trace_motion(Vector2(7100, 7000))
	ui._trace_release(Vector2(7100, 7000))
	assert_true(ui._session.trace_space.water_at(Vector2(7050, 7000)))
	assert_eq(ui._session.history.undo_label(), "Peindre un lac")
