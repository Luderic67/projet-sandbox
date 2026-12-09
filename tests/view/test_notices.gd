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


func _ui() -> EditorUI:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return _make_ui(s)


func _keep(n: Node) -> Node:
	(Engine.get_main_loop() as SceneTree).root.add_child(n)
	_nodes.append(n)
	return n


func test_sauvegarde_reussie_donne_un_succes():
	var ui := _ui()
	ui._save()
	var it: Dictionary = ui.notices.items()[0]
	assert_eq(it.kind, Notices.Kind.SUCCESS)
	assert_eq(it.text, "Monde sauvegardé")
	assert_eq(Notices.color(it.kind), SimTheme.OK)


func test_echec_de_sauvegarde_donne_une_erreur():
	var blocker := tmp_dir().path_join("pas_un_dossier")
	var f := FileAccess.open(blocker, FileAccess.WRITE)
	f.store_string("x")
	f.close()
	var s := WorldSession.new(blocker)
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._save()
	var it: Dictionary = ui.notices.items()[0]
	assert_eq(it.kind, Notices.Kind.ERROR)
	assert_true(it.text.begins_with("Échec de la sauvegarde"), it.text)


func test_chargement_avec_avertissements_un_seul_message_avec_details():
	var ui := _ui()
	var r := WorldLoadResult.new()
	for i in 30:
		r.warnings.append("avertissement %d" % i)
	ui._report_load(r)
	assert_eq(ui.notices.items().size(), 1)
	var it: Dictionary = ui.notices.items()[0]
	assert_eq(it.kind, Notices.Kind.WARNING)
	assert_eq(it.details.size(), 30)


func test_chargement_reussi_et_chargement_impossible():
	var ui := _ui()
	ui._report_load(WorldLoadResult.new())
	assert_eq(ui.notices.items()[0].kind, Notices.Kind.SUCCESS)
	ui._report_load(WorldLoadResult.failed("Fichier illisible"))
	assert_eq(ui.notices.items()[0].kind, Notices.Kind.ERROR)
	assert_eq(ui.notices.items()[0].text, "Fichier illisible")


func test_vingt_messages_au_plus():
	var n := Notices.new()
	for i in 25:
		n.push(Notices.Kind.SUCCESS, "m%d" % i)
	assert_eq(n.items().size(), 20)
	assert_eq(n.items()[0].text, "m24")
	assert_eq(n.items()[19].text, "m5")


func test_cloche_compte_les_non_vus():
	var n := Notices.new()
	var bell: BellChip = _keep(BellChip.new(n))
	assert_false(bell.count_label().visible)
	n.push(Notices.Kind.SUCCESS, "a")
	n.push(Notices.Kind.WARNING, "b")
	assert_eq(n.unseen_count(), 2)
	assert_true(bell.count_label().visible)
	assert_eq(bell.count_label().text, "2")
	n.mark_all_seen()
	assert_false(bell.count_label().visible)


func test_nombre_rouge_si_une_erreur():
	var n := Notices.new()
	var bell: BellChip = _keep(BellChip.new(n))
	n.push(Notices.Kind.SUCCESS, "a")
	assert_false(n.has_unseen_error())
	assert_eq(bell.count_label().get_theme_color("font_color"), SimTheme.FROST)
	n.push(Notices.Kind.ERROR, "b")
	assert_true(n.has_unseen_error())
	assert_eq(bell.count_label().get_theme_color("font_color"), SimTheme.ALERT)


func test_pile_montre_le_dernier_et_deux_bords_au_plus():
	var n := Notices.new()
	var st: NoticeStack = _keep(NoticeStack.new(n))
	assert_false(st.visible)
	n.push(Notices.Kind.SUCCESS, "premier")
	assert_true(st.visible)
	assert_eq(st.edge_count(), 0)
	for i in 4:
		n.push(Notices.Kind.SUCCESS, "m%d" % i)
	assert_eq(st.front_text(), "m3")
	assert_eq(st.edge_count(), 2)


func test_clic_sur_la_pile_etale_et_marque_vus():
	var n := Notices.new()
	var st: NoticeStack = _keep(NoticeStack.new(n))
	n.push(Notices.Kind.SUCCESS, "a")
	n.push(Notices.Kind.ERROR, "b")
	st.expanded = true
	assert_eq(n.unseen_count(), 0)
	assert_eq(st.row_count(), 2)
	st.expanded = false
	assert_false(st.visible) # all seen: the stack does not come back


func test_message_a_details_s_ouvre_dans_la_liste():
	var n := Notices.new()
	var st: NoticeStack = _keep(NoticeStack.new(n))
	n.push(Notices.Kind.WARNING, "Monde chargé avec 2 avertissements", PackedStringArray(["x", "y"]))
	st.expanded = true
	assert_false(st.details_shown(0))
	st.toggle_details(0)
	assert_true(st.details_shown(0))


func test_tout_effacer_vide_la_liste():
	var n := Notices.new()
	var st: NoticeStack = _keep(NoticeStack.new(n))
	n.push(Notices.Kind.SUCCESS, "a")
	st.expanded = true
	st.clear_button().pressed.emit()
	assert_eq(n.items().size(), 0)
	assert_false(st.visible)


func test_plus_de_fenetre_information():
	var ui := _ui()
	var found := ui.find_children("*", "AcceptDialog", true, false).filter(
			func(d): return not (d is ConfirmationDialog) and not (d is FileDialog))
	assert_eq(found.size(), 0)
	assert_false("_message_dialog" in ui)


func test_mesures_de_la_maquette():
	assert_eq(NoticeStack.WIDTH, 330.0)
	assert_eq(NoticeStack.CARD_HEIGHT, 44.0)
