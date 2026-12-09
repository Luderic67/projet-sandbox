extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _ui(s: WorldSession) -> EditorUI:
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		root.add_child(n)
		_nodes.append(n)
	view.bind_world(s.world, s.registry, null, null, s.race_parts)
	ui.setup(s, view, cam)
	return ui


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _editor(s: WorldSession) -> RaceEditor:
	var ui := _ui(s)
	ui.set_view(EditorUI.View.RACES)
	return ui._race_editor


func test_onglet_races_cache_la_carte():
	var s := _session()
	var ui := _ui(s)
	assert_false(ui._race_editor.visible)
	ui.set_view(EditorUI.View.RACES)
	assert_true(ui._race_editor.visible)
	assert_false(ui._tool_panel.visible)
	assert_false(ui._layers_panel.visible)
	assert_false(ui._world_view.visible)
	assert_false(ui._camera.is_processing_unhandled_input())
	ui.set_view(EditorUI.View.CARTE)
	assert_false(ui._race_editor.visible)
	assert_true(ui._tool_panel.visible)
	assert_true(ui._layers_panel.visible)
	assert_true(ui._world_view.visible)
	assert_true(ui._camera.is_processing_unhandled_input())


func test_la_liste_a_les_quatre_races_et_choisit_la_premiere():
	var e := _editor(_session())
	assert_eq(e.race_list().item_count, 4)
	assert_eq(e.race_list().get_item_text(2), "Orcs")
	assert_eq(e.selected_id, 1)
	assert_eq(e.name_edit().text, "Humains")


func test_ajouter_une_race_la_choisit():
	var s := _session()
	var e := _editor(s)
	e.add_button().pressed.emit()
	assert_eq(e.race_list().item_count, 5)
	assert_eq(s.world.race_by_id(e.selected_id).name, "Nouvelle race")
	assert_eq(e.name_edit().text, "Nouvelle race")
	assert_eq(e.race_list().get_selected_items(), PackedInt32Array([4]))


func test_dupliquer_et_aleatoire():
	var s := _session()
	var e := _editor(s)
	e.select(2)
	e.duplicate_button().pressed.emit()
	assert_eq(s.world.race_by_id(e.selected_id).name, "Elfes sylvains (copie)")
	e.surprise_button().pressed.emit()
	assert_eq(s.world.race_by_id(e.selected_id).name, "Race surprise")
	assert_eq(e.race_list().item_count, 6)


func test_supprimer_jusqu_a_la_derniere():
	var s := _session()
	var e := _editor(s)
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	for i in 4:
		e.delete_selected()
	assert_eq(s.world.races.size(), 1)
	assert_eq(notices, [WorldSession.MSG_LAST_RACE])
	assert_eq(e.race_list().item_count, 1)
	assert_eq(e.selected_id, s.world.races[0].id)


func test_la_derniere_variante_reste_cochee():
	var s := _session()
	var e := _editor(s)
	var chip := e.chip("oreilles", "rondes")
	assert_true(chip.button_pressed)
	chip.button_pressed = false
	assert_true(e.chip("oreilles", "rondes").button_pressed)
	assert_eq(Array(s.world.race_by_id(1).permis["oreilles"]), ["rondes"])
	e.chip("oreilles", "elfe").button_pressed = true
	assert_eq(Array(s.world.race_by_id(1).permis["oreilles"]), ["rondes", "elfe"])
	assert_eq(e.part_count("oreilles"), "2 / 7")


func test_curseur_taille_a_140():
	var s := _session()
	var e := _editor(s)
	e.slider("taille").value = 140
	assert_eq(s.world.race_by_id(1).taille, 1.4)
	e.slider("ecart").value = 15
	assert_eq(s.world.race_by_id(1).ecart, 0.15)


func test_palettes():
	var s := _session()
	var e := _editor(s)
	var n := s.world.race_by_id(1).tenues.size()
	e.add_color("tenues")
	assert_eq(s.world.race_by_id(1).tenues.size(), n + 1)
	assert_eq(e.palette_buttons("tenues").size(), n + 1)
	e.remove_color("tenues", 0)
	assert_eq(s.world.race_by_id(1).tenues.size(), n)
	s.set_race_colors(1, "peaux", PackedColorArray([Color.RED]))
	e.remove_color("peaux", 0) # the last colour stays
	assert_eq(s.world.race_by_id(1).peaux, PackedColorArray([Color.RED]))
	assert_eq(e.palette_buttons("peaux").size(), 1)


func test_renommer_refuse_vide_ou_pris():
	var s := _session()
	var e := _editor(s)
	e.name_edit().text = "Orcs"
	e.name_edit().text_submitted.emit("Orcs")
	assert_eq(s.world.race_by_id(1).name, "Humains")
	assert_eq(e.name_edit().text, "Humains")
	e.name_edit().text = "  "
	e.name_edit().text_submitted.emit("  ")
	assert_eq(e.name_edit().text, "Humains")
	e.name_edit().text = "Nains"
	e.name_edit().text_submitted.emit("Nains")
	assert_eq(s.world.race_by_id(1).name, "Nains")
	assert_eq(e.race_list().get_item_text(0), "Nains")


func test_changer_de_monde_reprend_la_premiere_race():
	var s := _session()
	var e := _editor(s)
	e.select(3)
	s.add_race()
	s.new_world("n", "2", WorldSession.Template.VIERGE)
	assert_eq(e.race_list().item_count, 4)
	assert_eq(e.selected_id, 1)
	assert_eq(e.name_edit().text, "Humains")


func test_l_apercu_montre_la_race_choisie():
	var s := _session()
	var e := _editor(s)
	e.select(4)
	var groups := e.preview().character_view().groups()
	assert_true(groups.size() >= 73, str(groups.size())) # 1 + 12 + 60
	for g in groups:
		for m in g.members:
			assert_eq(m.x, 4)
	e.preview().set_view_mode(RacePreview.View.GROUPES)
	var sizes := e.preview().character_view().groups().map(func(g): return g.members.size())
	assert_eq(sizes.slice(0, 3), [1, 2, 3])


func test_l_apercu_cache_ne_travaille_pas():
	var s := _session()
	var ui := _ui(s)
	ui.set_view(EditorUI.View.RACES)
	var p := ui._race_editor.preview()
	p.set_view_mode(RacePreview.View.GROUPES)
	var band: CharacterGroup = p.character_view().groups()[3]
	var before := band.foot
	p._process(0.5)
	assert_true(band.foot != before)
	ui.set_view(EditorUI.View.CARTE)
	before = band.foot
	p._process(0.5)
	assert_eq(band.foot, before)


func test_supprimer_une_race_jouee_demande_confirmation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = 4
	s.step_simulation(0.016)
	var e := _editor(s)
	var first := s.world.races[0].id
	var advs := s.world.sim.adventurers
	for i in advs.size():
		advs[i].race_id = first if i < 2 else s.world.races[1].id
	e.select(first)
	e.delete_button().pressed.emit()
	assert_eq(e.confirm_dialog().text, "2 joueurs jouent cette race : ils quitteront le jeu.")
	e.confirm_dialog().cancel()
	assert_eq(s.world.races.size(), 4)
	assert_true(advs[0].status != Adventurer.Status.PARTI)
	e.delete_button().pressed.emit()
	e.confirm_dialog().primary().pressed.emit()
	assert_eq(s.world.races.size(), 3)
	assert_eq(advs[0].status, Adventurer.Status.PARTI)
	assert_eq(advs[1].status, Adventurer.Status.PARTI)
	assert_true(advs[2].status != Adventurer.Status.PARTI)


func test_un_seul_joueur_au_singulier():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = 2
	s.step_simulation(0.016)
	var e := _editor(s)
	var first := s.world.races[0].id
	s.world.sim.adventurers[0].race_id = first
	s.world.sim.adventurers[1].race_id = s.world.races[1].id
	e.select(first)
	e.delete_button().pressed.emit()
	assert_eq(e.confirm_dialog().text, "1 joueur joue cette race : il quittera le jeu.")


func _texts(n: Node) -> Array:
	var out := []
	for b in n.find_children("*", "Button", true, false):
		out.append((b as Button).text)
	return out


func test_liste_a_gauche_portrait_et_nom():
	var s := _session()
	var e := _editor(s)
	e.size = Vector2(1600, 800)
	assert_eq(e.race_list().get_item_text(0), s.world.races[0].name)
	assert_not_null(e.race_list().get_item_icon(0))
	assert_true(e.left_panel().get_index() > e.preview().get_index(), "les panneaux flottent sur la scène")
	assert_true(e.left_panel().get_theme_stylebox("panel") is StyleBoxFlat)


func test_actions_nouvelle_dupliquer_aleatoire_supprimer():
	var s := _session()
	var e := _editor(s)
	assert_eq(e.add_button().text, "Nouvelle race")
	assert_eq(e.duplicate_button().text, "Dupliquer")
	assert_eq(e.surprise_button().text, "Aléatoire")
	assert_eq(e.delete_button().text, "Supprimer")
	for b in [e.add_button(), e.duplicate_button(), e.surprise_button(), e.delete_button()]:
		assert_not_null(b.icon, b.text)
	assert_eq(e.delete_button().theme_type_variation, &"DangerButton", "rouge teinté, comme la maquette")
	assert_false(_texts(e).has("Race surprise"))


func test_barre_sous_la_scene():
	var s := _session()
	var p := _editor(s).preview()
	var bar := p.bar()
	assert_true(bar.get_index() > p.scene().get_index())
	var texts := _texts(bar)
	for t in ["Face", "Profil", "Dos", "Repos", "Marche", "Course", "Interaction", "Individus", "Groupes",
			"Retirer la foule"]:
		assert_true(texts.has(t), t)
	var labels := []
	for l in bar.find_children("*", "Label", true, false):
		labels.append((l as Label).text.strip_edges())
	for t in ["Direction", "Animation", "Vue"]:
		assert_true(labels.has(t), t)


func test_reglages_a_droite_corps_couleurs_pieces():
	var s := _session()
	var e := _editor(s)
	assert_true(e.right_panel().get_index() > e.preview().get_index())
	var labels := []
	for l in e.right_panel().find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	for t in ["Corps", "Couleurs", "Peaux", "Tenues"]:
		assert_true(labels.has(t), t)
	for i in 12:
		e.add_color("tenues")
	assert_eq(s.world.race_by_id(e.selected_id).tenues.size(), RaceDef.MAX_COLORS)
	assert_eq(RaceDef.MAX_COLORS, 8)


func test_haut_et_dock_restent_visibles():
	var ui := _ui(_session())
	ui.set_view(EditorUI.View.RACES)
	assert_true(ui._hud.visible)
	assert_true(ui._clock.visible)
	assert_true(ui._bell.visible)
	assert_true(ui._world_menu.visible)
	assert_true(ui.dock().visible)
	var e: RaceEditor = ui._race_editor
	assert_true(e.get_index() < ui._hud.get_index(), "la scène passe sous le haut de l'écran")
	assert_true(e.get_index() < ui.dock().get_index(), "et sous le dock")


func test_mesures_de_la_maquette():
	var ui := _ui(_session())
	ui.size = Vector2(1600, 900)
	ui.set_view(EditorUI.View.RACES)
	var e: RaceEditor = ui._race_editor
	e.size = ui.size
	assert_eq(RaceEditor.LEFT_WIDTH, 280.0)
	assert_eq(RaceEditor.RIGHT_WIDTH, 360.0)
	assert_eq(e.left_panel().position, Vector2(EditorUI.MARGIN, EditorUI.UNDER_HUD))
	assert_eq(e.right_panel().offset_right, -EditorUI.MARGIN)
	assert_eq(e.right_panel().offset_top, EditorUI.UNDER_HUD)
	assert_true(e.race_list().auto_height, "la liste prend la hauteur de ses races")
	var bar := e.preview().bar()
	assert_eq(bar.offset_bottom, -RaceEditor.BAR_BOTTOM, "la barre d'aperçu flotte au-dessus du dock")
	for b in [e.add_button(), e.duplicate_button(), e.surprise_button()]:
		assert_eq(b.theme_type_variation, &"SoftButton", b.text)
	assert_eq(e.name_edit().get_theme_font_size("font_size"), 15)
