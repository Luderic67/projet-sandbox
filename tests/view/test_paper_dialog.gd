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


func _key(code: int) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	return k


func _dialog(log: Array) -> PaperDialog:
	var d: PaperDialog = _keep(PaperDialog.new("Titre"))
	d.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): log.append("annuler"))
	d.add_button("Valider", PaperDialog.ButtonKind.PRIMARY, func(): log.append("valider"))
	d.canceled.connect(func(): log.append("annulé"))
	d.open()
	return d


func test_entree_valide_l_action_principale():
	var log := []
	var d := _dialog(log)
	d._input(_key(KEY_ENTER))
	assert_eq(log, ["valider"])
	assert_false(d.is_open())


func test_echap_annule():
	var log := []
	var d := _dialog(log)
	d._input(_key(KEY_ESCAPE))
	assert_eq(log, ["annulé"])
	assert_false(d.is_open())


func test_croix_ferme():
	var log := []
	var d := _dialog(log)
	d.close_button().pressed.emit()
	assert_eq(log, ["annulé"])
	assert_false(d.is_open())


func test_bouton_annuler_annule():
	var log := []
	var d := _dialog(log)
	d.buttons()[0].pressed.emit()
	assert_eq(log, ["annuler", "annulé"])
	assert_false(d.is_open())


func test_genres_de_boutons():
	var d: PaperDialog = _keep(PaperDialog.new("Titre"))
	var c := d.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	var p := d.add_button("Créer", PaperDialog.ButtonKind.PRIMARY, func(): pass)
	var x := d.add_button("Supprimer", PaperDialog.ButtonKind.DANGER, func(): pass)
	var cs := c.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(cs.bg_color.a, 0.0)
	assert_true(cs.border_width_top >= 1) # outlined
	assert_eq((p.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, SimTheme.NIGHT)
	assert_eq(p.get_theme_color("font_color"), Color.WHITE)
	assert_eq((x.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, SimTheme.BRICK)
	assert_eq(d.primary(), p)


func test_la_fenetre_capture_les_clics():
	var d: PaperDialog = _keep(PaperDialog.new("Titre"))
	assert_false(d.visible)
	d.open()
	assert_true(d.visible)
	assert_eq(d.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(d.anchor_right, 1.0)
	assert_eq(d.anchor_bottom, 1.0)
	d.close()
	assert_false(d.visible)


func test_texte_a_l_encre():
	var d: PaperDialog = _keep(PaperDialog.new("Titre"))
	d.text = "Bonjour"
	assert_eq(d.text, "Bonjour")
	assert_eq(d.text_label().get_theme_color("font_color"), PaperDialog.BODY, "encre adoucie, comme la maquette")


# --- The game's windows -------------------------------------------------------------------------------------

func _make_ui(session: WorldSession) -> EditorUI:
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		_keep(n)
	view.bind_world(session.world, session.registry)
	ui.setup(session, view, cam)
	return ui


func test_nouveau_monde_nom_graine_modele():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	var ui := _make_ui(s)
	ui._open_new_dialog()
	assert_true(ui._new_dialog.is_open())
	assert_eq(ui._new_template_cards.size(), 2)
	assert_true(ui._new_template_cards[0].tooltip_text.begins_with("Exemple"))
	assert_true(ui._new_template_cards[1].tooltip_text.begins_with("Vierge"))
	assert_true(ui._new_template_cards[0].button_pressed)
	assert_eq(ui._new_dialog.primary().text, "Créer le monde")
	ui._new_template_cards[1].button_pressed = true
	ui._new_dialog.primary().pressed.emit()
	assert_eq(s.world.layers.size(), 1)
	assert_true(HeightMath.is_water(s.world, Vector2(6300, 6300)))
	assert_false(ui._new_dialog.is_open())


func test_charger_liste_du_plus_recent():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("Ancien", "1", WorldSession.Template.TERRE)
	s.save()
	var old := root.path_join("Ancien").path_join(WorldSerializer.WORLD_FILE)
	s.new_world("Récent", "1", WorldSession.Template.TERRE)
	s.save()
	var ui := _make_ui(s)
	ui._world_dates = {"Ancien": 1000, "Récent": 2000} # file times have a one-second grain
	ui._open_load_dialog()
	assert_true(FileAccess.file_exists(old))
	assert_eq(ui._load_list.item_count, 2)
	assert_true(ui._load_list.get_item_text(0).begins_with("Récent"))
	assert_eq(ui._load_list.get_item_metadata(1), "Ancien")
	ui._load_list.item_activated.emit(1)
	assert_eq(s.world.world_name, "Ancien")
	assert_false(ui._load_dialog.is_open())


func test_modifications_non_sauvegardees_continuer():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	var ui := _make_ui(s)
	s.execute(UnlockChunkCommand.new(s.world, Vector2i(9, 8)))
	var ran := []
	ui._guard_unsaved(func(): ran.append(true))
	assert_true(ui._confirm_dialog.is_open())
	assert_eq(ui._confirm_dialog.text, "Des modifications ne sont pas sauvegardées. Continuer quand même ?")
	assert_eq(ui._confirm_dialog.primary().text, "Continuer")
	ui._confirm_dialog.primary().pressed.emit()
	assert_eq(ran, [true])


func test_supprimer_race_jouee_bouton_rouge():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.EXEMPLE)
	var ui := _make_ui(s)
	var e: RaceEditor = ui._race_editor
	var d := e.confirm_dialog()
	assert_true(d is PaperDialog)
	assert_eq(d.primary().text, "Supprimer")
	assert_eq((d.primary().get_theme_stylebox("normal") as StyleBoxFlat).bg_color, SimTheme.BRICK)


func test_travail_en_cours_sur_verre_avec_pourcentage():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	var ui := _make_ui(s)
	assert_true(ui._progress_panel is GlassPanel)
	ui._show_progress(0.42)
	assert_almost_eq(ui._progress_bar.value, 0.42)
	assert_eq(ui._progress_pct.text, "42 %")


func test_mesures_de_la_maquette():
	var d: PaperDialog = _keep(PaperDialog.new("Titre"))
	var c := d.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	var p := d.add_button("Créer", PaperDialog.ButtonKind.PRIMARY, func(): pass)
	var box := d.card().get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(box.content_margin_left, 22.0)
	assert_eq(box.corner_radius_top_left, 20)
	assert_eq(d.title_label().get_theme_font_size("font_size"), 18)
	for b in [c, p]:
		assert_eq(b.custom_minimum_size.y, 38.0)
		assert_eq((b.get_theme_stylebox("normal") as StyleBoxFlat).corner_radius_top_left, 11)
	assert_eq((c.get_theme_stylebox("normal") as StyleBoxFlat).border_color, PaperDialog.LINE)
	assert_eq((p.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, SimTheme.NIGHT, "noir comme la maquette")
	var field := d.theme.get_stylebox("normal", "LineEdit") as StyleBoxFlat
	assert_eq(field.bg_color, Color.WHITE)
	assert_eq(field.border_color, PaperDialog.LINE)
	assert_eq(field.corner_radius_top_left, 11)


func test_fenetres_nouveau_et_charger_comme_la_maquette():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.save()
	var ui := _make_ui(s)
	assert_eq(ui._new_seed.placeholder_text, "Vide : une graine au hasard")
	assert_eq(ui._new_name.custom_minimum_size.y, 40.0)
	assert_true(ui._new_template_cards[1].tooltip_text.contains("Aucun calque"))
	assert_eq(ui._new_template_cards[0].find_children("*", "TextureRect", true, false).size(), 1, "une vignette au-dessus du nom")
	ui._open_load_dialog()
	assert_eq(ui._load_list.get_item_text(0).get_slice("\n", 0), "m")
	assert_true(ui._load_list.get_item_text(0).get_slice("\n", 1).begins_with("Sauvegardé le "))
	assert_not_null(ui._load_list.get_item_icon(0))
	var hint := false
	for l in ui._load_dialog.find_children("*", "Label", true, false):
		hint = hint or l.text == "Double-clic pour charger tout de suite."
	assert_true(hint)
