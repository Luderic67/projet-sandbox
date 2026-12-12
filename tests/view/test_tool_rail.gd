extends TestCase
## The tool rail and the settings panel (spec « Le rail d'outils », « Le panneau des réglages »).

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
	s.new_world("m", "1", WorldSession.Template.EXEMPLE)
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		_keep(n)
	view.bind_world(s.world, s.registry)
	ui.setup(s, view, cam)
	return ui


func _key(code: int) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	return k


func test_rail_sept_familles_dans_l_ordre_de_la_spec():
	var r: ToolRail = _keep(ToolRail.new())
	assert_eq(r.families(), [[T.NAVIGATE], [T.UNLOCK, T.GENERATE], [T.PAINT, T.ERASE, T.FILL, T.SMOOTH],
			[T.RIVER, T.WATER, T.PATH], [T.DECOR_PLACE, T.DECOR_BRUSH, T.SELECT], [T.MANNEQUIN], ["layers"]])
	assert_eq(r.separator_count(), 6)


func test_chaque_outil_a_sa_bulle_avec_son_nom():
	var r: ToolRail = _keep(ToolRail.new())
	var names := {T.NAVIGATE: "Navigation", T.UNLOCK: "Débloquer un bloc", T.GENERATE: "Générer un bloc",
			T.PAINT: "Pinceau", T.ERASE: "Gomme", T.FILL: "Remplissage", T.SMOOTH: "Adoucir",
			T.DECOR_PLACE: "Poser un décor", T.DECOR_BRUSH: "Pinceau de décor", T.SELECT: "Sélection",
			T.MANNEQUIN: "Mannequin"}
	for t in names:
		assert_eq(r.tool_button(t).tooltip_text, names[t])
		assert_not_null(r.tool_button(t).icon)
	assert_eq(r.layers_button().tooltip_text, "Calques")
	var picked := []
	r.tool_picked.connect(func(t): picked.append(t))
	r.tool_button(T.FILL).pressed.emit()
	assert_eq(picked, [T.FILL])
	var opened := []
	r.layers_toggled.connect(func(on): opened.append(on))
	r.layers_button().button_pressed = false
	assert_eq(opened, [false])


func test_reglages_nom_et_phrase_d_aide():
	var ui := _ui()
	var help := {
		T.NAVIGATE: "Faites glisser la carte pour vous déplacer, molette pour zoomer.",
		T.UNLOCK: "Cliquez un bloc verrouillé au bord du monde pour l'ouvrir.",
		T.GENERATE: "Cliquez un bloc débloqué pour y générer un terrain. Cet outil n'a pas de réglage.",
		T.PAINT: "Peint le sol et ses détails. Sur l'eau, la terre monte tant que vous maintenez le clic.",
		T.ERASE: "Retire ce qui est choisi sous le pinceau.",
		T.FILL: "Remplit une étendue de même sol.",
		T.SMOOTH: "Fond les bords entre deux sols.",
		T.DECOR_PLACE: "Cliquez pour poser un décor.",
		T.DECOR_BRUSH: "Peint une étendue de décors.",
		T.SELECT: "Glissez pour choisir des décors, Maj pour en ajouter.",
		T.MANNEQUIN: "Cliquez sur la carte pour poser un mannequin de la race choisie.",
		T.RIVER: "Cliquez sur la carte pour poser des points. Glissez les points et leurs poignées pour dessiner le cours.",
		T.WATER: "Maintenez le clic pour creuser. Plus vous restez appuyé, plus l'eau est profonde.",
		T.PATH: "Cliquez pour poser des points, comme pour une rivière. Un pont apparaît là où le chemin croise une rivière.",
	}
	assert_eq(ToolSettings.HELP, help)
	ui._set_tool(T.FILL)
	assert_eq(ui._tool_panel.title_text(), "Remplissage")
	assert_eq(ui._tool_panel.help_text(), help[T.FILL])
	assert_true(ui._tool_rail.tool_button(T.FILL).button_pressed)


func test_replier_puis_reclic_rouvre():
	var ui := _ui()
	ui._set_tool(T.PAINT)
	ui._tool_panel.collapse_button().pressed.emit()
	assert_true(ui._tool_panel.collapsed)
	assert_false(ui._tool_panel.visible)
	ui._tool_rail.tool_button(T.PAINT).pressed.emit() # the tool in use again
	assert_false(ui._tool_panel.collapsed)
	assert_true(ui._tool_panel.visible)
	ui._tool_panel.collapse_button().pressed.emit()
	ui._tool_rail.tool_button(T.ERASE).pressed.emit() # another tool
	assert_true(ui._tool_panel.visible)


func test_reglages_qui_depassent_defilent():
	assert_almost_eq(EditorUI.tool_panel_height(1500.0, 900.0),
			900.0 - EditorUI.TOOL_PANEL_TOP - EditorUI.TOOL_PANEL_BOTTOM_MARGIN - 16.0)
	var ui := _ui()
	ui._set_tool(T.DECOR_BRUSH)
	ui._fit_tool_panel()
	assert_true(ui._tool_panel.scroll() is ScrollContainer)
	assert_almost_eq(ui._tool_panel.scroll().custom_minimum_size.y,
		EditorUI.tool_panel_height(ui._tool_panel.content.get_combined_minimum_size().y, ui.get_viewport_rect().size.y))


func test_debloquer_segments_ocean_genere():
	var ui := _ui()
	ui._set_tool(T.UNLOCK)
	assert_true(ui._unlock_box.visible)
	var seg := ui._unlock_segments
	assert_true(seg is Segments)
	assert_eq(seg.get_button(0).text, "Océan")
	assert_eq(seg.get_button(1).text, "Généré")
	seg.get_button(1).pressed.emit()
	assert_eq(ui._session.unlock_mode, WorldSession.UnlockMode.GENERE)


func test_navigation_interrupteur_bords():
	var ui := _ui()
	ui._set_tool(T.NAVIGATE)
	var sw := ui._edge_switch
	assert_true(sw is CheckButton)
	assert_eq(sw.text, "Déplacement par les bords")
	assert_true(sw.is_visible_in_tree())
	sw.button_pressed = true
	assert_true(ui._camera.edge_pan_enabled)
	ui._set_tool(T.PAINT)
	assert_false(sw.is_visible_in_tree())


func test_selection_supprimer_rouge_brique():
	var ui := _ui()
	ui._set_tool(T.SELECT)
	var b := ui._delete_selection_btn
	assert_eq(b.text, "Supprimer la sélection")
	assert_eq(b.theme_type_variation, &"DangerButton", "rouge teinté, comme la maquette")
	assert_eq(ui._selection_label.text, "Aucune sélection")


func test_proportions_du_pinceau_de_decor_gardees():
	var ui := _ui()
	ui._set_tool(T.DECOR_BRUSH)
	var row := ui._decor_panel.type_row("chene")
	assert_not_null(row.get("slider"))
	assert_true(ui._decor_panel.brush_box.visible)
	assert_eq(ui._decor_panel.settings().choices.size(), 1)


func test_sols_en_tuiles_avec_le_nom_du_choisi():
	var ui := _ui()
	ui._set_tool(T.PAINT)
	var g := ui._ground_list
	assert_true(g is TileChoice)
	assert_eq(g.get_item_text(0), "Aucun sol")
	g.select(2)
	assert_eq(g.chosen_label().text, g.get_item_text(2))


func test_details_en_puces_avec_leur_nombre():
	var ui := _ui()
	ui._set_tool(T.PAINT)
	assert_eq(ui._details_count.text, "aucun")
	ui._detail_checks[0].button_pressed = true
	ui._detail_checks[3].button_pressed = true
	assert_eq(ui._details_count.text, "2 choisis")
	assert_true(ui._detail_checks[0].get_parent() is HFlowContainer)


func test_taper_du_texte_ne_declenche_aucun_raccourci():
	var ui := _ui()
	var field := LineEdit.new()
	ui.add_child(field)
	field.grab_focus()
	var grid := ui._world_view.grid_everywhere
	var paused := ui._session.world.sim.clock.paused
	for code in [KEY_C, KEY_R, KEY_J, KEY_G, KEY_DELETE]:
		ui._unhandled_input(_key(code))
	ui._input(_key(KEY_SPACE))
	assert_eq(ui.current_view(), EditorUI.View.CARTE)
	assert_eq(ui._world_view.grid_everywhere, grid)
	assert_eq(ui._session.world.sim.clock.paused, paused)


func _rect(c: Control) -> Rect2:
	return Rect2(c.position, c.size)


func test_fenetre_1280_sans_chevauchement():
	var ui := _ui()
	ui.size = Vector2(1280, 720)
	ui._set_tool(T.PAINT)
	ui._layout_for_test()
	var map_rects := [_rect(ui._tool_rail), _rect(ui._tool_panel), _rect(ui._layers_panel)]
	for i in map_rects.size():
		for j in range(i + 1, map_rects.size()):
			assert_false(map_rects[i].intersects(map_rects[j]), "vue Carte %d / %d" % [i, j])
	ui.set_view(EditorUI.View.JOUEURS)
	ui._layout_for_test()
	assert_false(_rect(ui.registry()).intersects(Rect2(ui.size.x - EditorUI.SHEET_MARGIN - AdventurerSheet.WIDTH, 0,
			AdventurerSheet.WIDTH, ui.size.y)), "registre / fiche")


func test_bouton_calques_du_rail_ouvre_et_ferme():
	var ui := _ui()
	assert_true(ui._layers_panel.visible)
	var b := ui._tool_rail.layers_button()
	b.button_pressed = false
	assert_false(ui._layers_panel.visible)
	b.button_pressed = true
	assert_true(ui._layers_panel.visible)
	ui.set_view(EditorUI.View.JOUEURS)
	ui.set_view(EditorUI.View.CARTE)
	assert_true(ui._layers_panel.visible)
	assert_true(b.button_pressed)


func test_panneau_de_debug_au_dessus_du_dock():
	var ui := _ui()
	ui.size = Vector2(1280, 720)
	ui.dev_mode = true
	if ui.debug_panel() == null:
		ui._build_debug()
	ui.toggle_debug()
	var p := ui.debug_panel()
	p.reset_size()
	assert_true(p.offset_bottom <= -EditorUI.DOCK_ROOM + 1.0)
