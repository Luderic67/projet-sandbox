extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _menu(world_name := "m") -> WorldMenu:
	var s := WorldSession.new(tmp_dir())
	s.new_world(world_name, "1", WorldSession.Template.VIERGE)
	var w := WorldMenu.new(s)
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	_nodes.append(w)
	return w


func test_annuler_retablir_palis_sans_historique():
	var w := _menu()
	assert_true(w.undo_button().disabled)
	assert_true(w.redo_button().disabled)
	w.session().execute(UnlockChunkCommand.new(w.session().world, Vector2i(9, 8)))
	assert_false(w.undo_button().disabled)
	w.undo_button().pressed.emit()
	assert_true(w.undo_button().disabled)
	assert_false(w.redo_button().disabled)


func test_point_or_quand_modifie():
	var w := _menu()
	w.session().save() # a new world starts unsaved
	assert_false(w.dirty_dot().visible)
	w.session().execute(UnlockChunkCommand.new(w.session().world, Vector2i(9, 8)))
	assert_true(w.dirty_dot().visible)
	assert_eq(w.dirty_dot().color, SimTheme.GOLD)


func test_menu_trois_entrees_avec_raccourcis():
	var w := _menu()
	assert_false(w.menu_open)
	w.name_button().pressed.emit()
	assert_true(w.menu_open)
	assert_eq(w.entries(), [["Nouveau monde", "Ctrl+N"], ["Charger un monde", "Ctrl+O"], ["Sauvegarder", "Ctrl+S"]])
	var asked := []
	w.save_requested.connect(func(): asked.append("save"))
	w.entry_button(2).pressed.emit()
	assert_eq(asked, ["save"])
	assert_false(w.menu_open)


func test_echap_ferme_le_menu():
	var w := _menu()
	w.menu_open = true
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.pressed = true
	w._input(k)
	assert_false(w.menu_open)


func test_ligne_d_etat_modifie_il_y_a():
	var w := _menu()
	w.session().execute(UnlockChunkCommand.new(w.session().world, Vector2i(9, 8)))
	var since := w.dirty_since()
	assert_eq(w.status_line(since + 4 * 60 + 10), "Modifié il y a 4 min, pas encore sauvegardé")
	assert_eq(w.status_line(since + 5), "Modifié à l'instant, pas encore sauvegardé")


func test_ligne_d_etat_sauvegarde_a():
	var w := _menu()
	w.session().save()
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := 1_800_000_000 - (1_800_000_000 % 86400) + 21 * 3600 + 12 * 60 - bias # 21:12, local time
	w.mark_saved(t)
	assert_eq(w.status_line(t + 30), "Sauvegardé à 21:12")


func test_nom_tres_long_coupe():
	var w := _menu("Un monde au nom vraiment beaucoup trop long pour tenir en haut")
	assert_eq(w.name_label().text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS)
	assert_true(w.get_combined_minimum_size().x <= 360.0, str(w.get_combined_minimum_size().x))
