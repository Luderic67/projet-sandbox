extends TestCase
## The Carte view against the maquette (disposition B, « Réglages », « Calques », « Écran »): places, sizes and the
## kind of control of each setting.

var _nodes: Array[Node] = []

const T := EditorUI.Tool


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _ui() -> EditorUI:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.EXEMPLE)
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		(Engine.get_main_loop() as SceneTree).root.add_child(n)
		_nodes.append(n)
	view.bind_world(s.world, s.registry)
	ui.setup(s, view, cam)
	ui.size = Vector2(1600, 900)
	ui._layout_for_test()
	return ui


func test_marges_de_20_px_et_colonnes_a_86():
	assert_eq(EditorUI.MARGIN, 20.0)
	assert_eq(EditorUI.UNDER_HUD, 86.0)
	assert_eq(EditorUI.UNDER_WORLD, 86.0)
	var ui := _ui()
	assert_eq(ui._tool_rail.position, Vector2(20, 86))
	assert_eq(ui._tool_panel.position, Vector2(92, 86), "réglages à 16 px du rail")
	assert_eq(ui._layers_panel.offset_right, -20.0)
	assert_eq(ui._layers_panel.offset_top, 86.0)
	assert_eq(ui._world_menu.offset_right, -20.0)
	assert_eq(ui._world_menu.offset_top, 20.0)
	assert_eq(ui.dock().offset_bottom, -20.0)


func test_rail_boutons_44_et_separateurs_visibles():
	var r := ToolRail.new()
	_nodes.append(r)
	assert_eq(ToolRail.BUTTON, 44.0)
	assert_eq(r.tool_button(T.PAINT).custom_minimum_size, Vector2(44, 44))
	var seps := r.separators()
	assert_eq(seps.size(), 5)
	for s: Control in seps:
		assert_eq(s.custom_minimum_size.y + 4.0, 11.0, "une fente de 11 px, l'écart entre boutons compris")
		var line := s.get_child(0) as ColorRect
		assert_eq(line.custom_minimum_size, Vector2(28, 1))
		assert_eq(line.color, SimTheme.EDGE)


func test_reglages_300_px():
	assert_eq(ToolSettings.WIDTH, 300.0)


func test_pinceau_details_a_plat_et_repartition_en_ligne():
	var ui := _ui()
	ui._set_tool(T.PAINT)
	var flow := ui._detail_checks[0].get_parent()
	for c in ui._detail_checks:
		assert_eq(c.get_parent(), flow, "une seule nappe de puces, sans titres de familles")
	assert_true(flow.get_parent() is VBoxContainer and not (flow.get_parent().get_parent() is ScrollContainer))
	for l in ui._details_box.find_children("*", "Label", true, false):
		assert_false(DetailTypeDef.FAMILY_TITLES.has(l.text), l.text)
	var row := ui._distribution.get_parent()
	assert_true(row is HBoxContainer)
	assert_eq((row.get_child(0) as Label).text, "Répartition")


func test_sols_en_grille_de_6():
	var ui := _ui()
	assert_eq(ui._ground_list.grid().columns, 6)


func test_gomme_trois_puces():
	var ui := _ui()
	ui._set_tool(T.ERASE)
	var row := ui._erase_ground.get_parent()
	assert_eq(ui._erase_details.get_parent(), row)
	assert_eq(ui._erase_decor.get_parent(), row)
	assert_eq([ui._erase_ground.text, ui._erase_details.text, ui._erase_decor.text], ["Sol", "Détails", "Décors"])
	ui._erase_details.button_pressed = false
	assert_eq(ui.brush_settings().erase_ids.size(), 0, "« Détails » éteint : aucun détail effacé")


func test_decor_en_tuiles_de_5():
	var ui := _ui()
	ui._set_tool(T.DECOR_PLACE)
	var tile: CheckBox = ui._decor_panel.type_row("chene")["check"]
	assert_true(tile.get_parent() is GridContainer)
	assert_eq((tile.get_parent() as GridContainer).columns, 5)
	assert_not_null(tile.icon, "la forme du décor dans la tuile")
	assert_eq(tile.text, "")
	assert_eq(ui._decor_panel.chosen_label().text, "Chêne")


func test_selection_grille_de_4_et_supprimer_teinte():
	var ui := _ui()
	ui._set_tool(T.SELECT)
	var grid := ui._selection_actions
	assert_eq(grid.columns, 4)
	assert_eq(grid.get_child_count(), 4)
	for b: Button in grid.get_children():
		assert_eq(b.theme_type_variation, &"ActionTile")
	assert_eq(ui._delete_selection_btn.theme_type_variation, &"DangerButton")


func test_mannequin_puces_et_interrupteur_foule():
	var ui := _ui()
	ui._set_tool(T.MANNEQUIN)
	var p := ui._mannequin_panel
	assert_true(p.race_list() is TileChoice)
	assert_true(p.crowd_button() is CheckButton)
	assert_eq(p.clear_button().theme_type_variation, &"OutlineButton")


func test_haut_d_ecran():
	var ui := _ui()
	assert_eq(ui._hud.position, Vector2(20, 20))
	assert_eq(ui._hud.caption_text("online"), "En ligne", "pas de capitales")


func test_dock_separateur_avant_les_menus_a_venir():
	var d := MenuDock.new(true)
	_nodes.append(d)
	assert_eq(MenuDock.BUTTON_SIZE.x, 58.0)
	assert_eq(d.separators().size(), 2, "avant Économie, avant Debug")
	for s: Control in d.separators():
		assert_eq((s.get_child(0) as ColorRect).custom_minimum_size, Vector2(1, 30))


func test_la_fiche_garde_sa_marge_a_droite():
	var ui := _ui()
	assert_eq(ui._sheet.grow_horizontal, Control.GROW_DIRECTION_BEGIN, "une fiche trop large déborde vers la gauche, pas hors de l'écran")
