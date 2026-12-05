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


func test_fermer_avec_des_modifications_demande_confirmation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	assert_false((Engine.get_main_loop() as SceneTree).auto_accept_quit)
	ui.request_quit()
	assert_true(ui._confirm_dialog.visible)


func test_vue_rafraichit_le_bloc_peint_et_ses_voisins():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	root.add_child(view)
	_nodes.append(view)
	view.bind_world(s.world, s.registry)
	view._process(0.0)
	var before := view.refresh_count
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	s.stroke_to(Vector2(7 * 1024, 6 * 1024 + 512)) # on the border of (6,6) and (7,6)
	s.end_stroke()
	view._process(0.0)
	view._compositor._process(0.0)
	# the layer slice of (6, 6), then (7, 6) and the other neighbours on this layer whose edge changed
	assert_true(view.refresh_count - before >= 2)
	var l := s.active_layer()
	assert_true(view._compositor._chunks[Vector2i(6, 6)].ids.has(l.id))
	assert_true(view._compositor._chunks[Vector2i(7, 6)].ids.has(l.id))
	var v: ChunkView = view._views[Vector2i(6, 6)]
	assert_eq(v.material.get_shader_parameter("vierge_slot"), 0)
	assert_true(view._compositor.result_palette(Vector2i(6, 6)).has("herbe"))
	assert_true(v.material.get_shader_parameter("result") is Texture2D)
	view.set_grid_everywhere(true)
	assert_true(v.material.get_shader_parameter("grid_everywhere"))


func test_le_remplissage_desactive_la_sauvegarde():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	ui._refresh()
	assert_true(ui._save_btn.disabled)
	assert_true(ui._undo_btn.disabled)
	s.cancel_fill()
	ui._refresh()
	assert_false(ui._save_btn.disabled)


func test_g_bascule_la_grille():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._toggle_grid()
	assert_true(ui._world_view.grid_everywhere)
	ui._toggle_grid()
	assert_false(ui._world_view.grid_everywhere)


func test_outils_et_reglages():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	assert_eq(ui._tool_names(), ["Navigation", "Débloquer un bloc", "Pinceau", "Gomme", "Remplissage", "Adoucir", "Générer un bloc",
		"Poser un décor", "Pinceau de décor", "Sélection", "Mannequin"])
	assert_eq(ui._ground_ids, PackedStringArray(["herbe", "terre_battue", "terre_craquelee", "roche", "sable_ride", "sable_fin", "boue_retournee", "boue_argileuse", "neige_poudreuse", "neige_soufflee", "neige_tassee"]))
	assert_eq(ui._size_slider.value, 96.0)
	assert_eq(ui._hardness_slider.value, 30.0)
	assert_eq(ui._strength_slider.value, 45.0)
	assert_eq(ui._threshold_slider.value, 50.0)
	ui._set_tool(EditorUI.Tool.FILL)
	assert_true(ui._threshold_box.visible)
	assert_false(ui._size_box.visible)
	ui._set_tool(EditorUI.Tool.PAINT)
	assert_true(ui._size_box.visible and ui._ground_box.visible)
	assert_false(ui._threshold_box.visible)


func test_notice_saffiche_dans_la_barre_detat():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	s.notice.emit("Bonjour")
	ui._process(0.0)
	assert_true(ui._status.text.begins_with("Bonjour"))


func test_avertissements_des_types_de_sol_affiches():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.registry.warnings = PackedStringArray(["Type de sol « a » : motif inconnu « spirales », affiché en aplat."])
	var ui := _make_ui(s)
	assert_true(ui._message_dialog.visible)
	assert_true(ui._message_dialog.dialog_text.contains("spirales"))


func test_uniformes_de_details_chargees():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	root.add_child(view)
	_nodes.append(view)
	view.bind_world(s.world, s.registry, s.detail_registry)
	var v: ChunkView = view._views[Vector2i(6, 6)]
	var none := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1])
	assert_eq(v.material.get_shader_parameter("detail_motif"), none) # blank world: no details anywhere
	assert_eq(v.material.get_shader_parameter("detail_order"), none)
	assert_eq((v.material.get_shader_parameter("tex_marks") as Array).size(), 8)
	v._set_detail_uniforms(PackedStringArray(["cailloux", "flaques", "inconnu"]))
	assert_eq(v.material.get_shader_parameter("detail_motif"), PackedInt32Array([7, 20, -1, -1, -1, -1, -1, -1]))
	assert_eq(v.material.get_shader_parameter("detail_order"), PackedInt32Array([1, 0, -1, -1, -1, -1, -1, -1]))
	assert_true(v.material.get_shader_parameter("result") is Texture2D)


func test_reglages_de_details_et_gomme():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.PAINT)
	assert_eq(ui._ground_list.get_item_text(0), "Aucun sol")
	assert_eq(ui.brush_settings().ground_id, "herbe") # first ground selected by default
	ui._ground_list.select(0)
	assert_eq(ui.brush_settings().ground_id, "")
	assert_eq(ui.brush_settings().detail_ids, PackedStringArray())
	assert_eq(ui._detail_checks.size(), 22)
	assert_eq(ui._detail_checks.slice(0, 3).map(func(c): return c.text), ["Petites herbes", "Fleurs", "Herbes sèches"])
	assert_eq(ui._detail_ids[14], "pas") # « Traces au sol » after the plants and the objects
	ui._detail_checks[1].button_pressed = true
	assert_eq(ui.brush_settings().detail_ids, PackedStringArray(["fleurs"]))
	assert_false(ui.brush_settings().regular)
	ui._distribution.select(1)
	assert_true(ui.brush_settings().regular)
	ui._set_tool(EditorUI.Tool.FILL)
	assert_true(ui._strength_box.visible)
	assert_true(ui._details_box.visible)
	assert_true(ui._ground_list.is_item_disabled(0))
	assert_eq(ui.brush_settings().ground_id, "herbe") # « Aucun sol » is for the brush only
	ui._set_tool(EditorUI.Tool.ERASE)
	var g: BrushSettings = ui.brush_settings()
	assert_eq(g.ground_id, ChunkData.TRANSPARENT)
	assert_true(g.erase_ground)
	assert_eq(g.erase_ids.size(), 22)
	assert_true(ui._erase_box.visible)
	assert_false(ui._details_box.visible)


func test_choix_du_modele_dans_nouveau_monde():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._open_new_dialog()
	assert_eq(ui._new_template.get_item_text(0), "Exemple (quelques calques et une petite carte)")
	assert_eq(ui._new_template.get_item_text(1), "Vierge (aucun calque)")
	assert_eq(ui._new_template.selected, 0)
	ui._new_template.select(1)
	ui._new_dialog.confirmed.emit()
	assert_eq(s.world.layers.size(), 0)
	ui._new_dialog.hide()


func test_mannequin_place_puis_retire_au_meme_endroit():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.MANNEQUIN)
	var v: WorldView = ui._world_view
	assert_true(v.toggle_mannequin_at(Vector2(7000, 7000))) # placed
	assert_true(v.toggle_mannequin_at(Vector2(7300, 7000))) # a second one
	assert_eq(v.mannequins(), [Vector2(7000, 7000), Vector2(7300, 7000)])
	assert_false(v.toggle_mannequin_at(Vector2(7004, 6994))) # click on it: removed
	assert_eq(v.mannequins(), [Vector2(7300, 7000)])
	s.new_world("n", "2", WorldSession.Template.VIERGE) # an editing aid: not kept with the world
	assert_eq(v.mannequins(), [])
	assert_eq(WorldView.MANNEQUIN_HEIGHT, 22.0) # ~20 units, ADR-0003


func test_details_groupes_par_famille():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.PAINT)
	var titles := []
	for n in ui._details_box.find_children("*", "Label", true, false):
		titles.append(n.text)
	for t in ["Plantes", "Objets posés", "Traces au sol", "Eau et glace"]:
		assert_true(titles.has(t), t)
	assert_true(ui._detail_checks[0].get_parent().get_parent() is ScrollContainer)
	ui._detail_checks[ui._detail_ids.find("ornieres")].button_pressed = true
	ui._detail_checks[ui._detail_ids.find("flaques")].button_pressed = true
	assert_eq(ui.brush_settings().detail_ids, PackedStringArray(["ornieres", "flaques"]))


func test_panneau_doutils_tient_entre_les_barres():
	assert_almost_eq(EditorUI.tool_panel_height(1500.0, 900.0), 900.0 - 56.0 - 44.0 - 16.0) # scrolls
	assert_almost_eq(EditorUI.tool_panel_height(382.0, 1080.0), 382.0) # fits: its own height
	assert_almost_eq(EditorUI.tool_panel_height(1500.0, 100.0), 120.0)
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.PAINT)
	ui._fit_tool_panel()
	assert_almost_eq(ui._tool_scroll.custom_minimum_size.y,
		EditorUI.tool_panel_height(ui._tool_col.get_combined_minimum_size().y, ui.get_viewport_rect().size.y))


# --- Décor (ADR-0015 §2) ---

func test_outils_de_decor_et_leurs_reglages():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.DECOR_PLACE)
	assert_true(ui._decor_panel.visible)
	assert_false(ui._decor_panel.brush_box.visible)
	assert_false(ui._selection_box.visible)
	ui._set_tool(EditorUI.Tool.DECOR_BRUSH)
	assert_true(ui._decor_panel.visible)
	assert_true(ui._decor_panel.brush_box.visible)
	ui._set_tool(EditorUI.Tool.SELECT)
	assert_false(ui._decor_panel.visible)
	assert_true(ui._selection_box.visible)
	ui._set_tool(EditorUI.Tool.PAINT)
	assert_false(ui._decor_panel.visible)
	assert_false(ui._selection_box.visible)
	var titles := []
	for n in ui._decor_panel.find_children("*", "Label", true, false):
		titles.append(n.text)
	for t in DecorTypeDef.FAMILY_TITLES:
		assert_true(titles.has(t), t)


func test_decor_settings_rend_les_types_coches():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	var panel: DecorPanel = ui._decor_panel
	var d := ui.decor_settings()
	assert_eq(d.choices.size(), 1, "le chêne est coché par défaut")
	assert_eq(d.choices[0]["type"], "chene")
	assert_true(d.choices[0]["naturelle"])
	(panel.type_row("chene")["check"] as CheckBox).button_pressed = false
	(panel.type_row("bouleau")["check"] as CheckBox).button_pressed = true
	(panel.type_row("rocher")["check"] as CheckBox).button_pressed = true
	assert_true((panel.type_row("rocher")["slider"] as HSlider).visible, "curseur de proportion sous un type coché")
	(panel.type_row("rocher")["slider"] as HSlider).value = 20
	panel.choose_color("bouleau", Color("#c8a040"))
	d = ui.decor_settings()
	assert_eq(d.choices.size(), 2)
	assert_eq(d.choices[0]["type"], "bouleau")
	assert_false(d.choices[0]["naturelle"])
	assert_eq((d.choices[0]["couleur"] as Color).to_html(false), "c8a040")
	assert_almost_eq(d.choices[0]["proportion"], 50.0, "proportions égales par défaut")
	assert_eq(d.choices[1]["type"], "rocher")
	assert_almost_eq(d.choices[1]["proportion"], 20.0, "proportion")
	assert_true(d.choices[1]["naturelle"])
	assert_almost_eq(d.taille, 1.0, "taille 100 %")
	assert_almost_eq(d.variation, 0.25, "variation 25 %")


func test_gomme_rend_le_decor_a_retirer():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.ERASE)
	var b := ui.brush_settings()
	assert_true(b.erase_decor, "« Décors » coché par défaut")
	assert_eq(b.erase_decor_ids.size(), 20, "tous les types")
	ui._erase_decor_checks[ui._erase_decor_ids.find("rocher")].button_pressed = false
	assert_false(ui.brush_settings().erase_decor_ids.has("rocher"))
	ui._erase_decor.button_pressed = false
	assert_false(ui.brush_settings().erase_decor)


func test_pose_au_clic_puis_nouveau_fantome():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.DECOR_PLACE)
	ui._process(0.0)
	var ghost: DecorItem = ui._ghost
	assert_not_null(ghost)
	assert_true(ui._place_decor(Vector2(7000, 7000)))
	assert_eq(s.active_layer().decor.count(), 1)
	assert_eq(s.active_layer().decor.all()[0].forme, ghost.forme, "l'élément posé est le fantôme")
	assert_null(ui._ghost, "un nouvel élément sera tiré")


func test_suppr_supprime_la_selection():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	var it := DecorItem.new()
	it.type_id = "chene"
	s.place_decor(it, Vector2(7000, 7000))
	var ui := _make_ui(s)
	ui._set_tool(EditorUI.Tool.SELECT)
	s.select_at(Vector2(7000, 7000), false)
	assert_eq(ui._selection_label.text, "1 sélectionné")
	var key := InputEventKey.new()
	key.keycode = KEY_DELETE
	key.pressed = true
	ui._unhandled_input(key)
	assert_eq(s.active_layer().decor.count(), 0)
	assert_eq(ui._selection_label.text, "Aucune sélection")
	s.undo()
	s.select_at(Vector2(7000, 7000), false)
	key.keycode = KEY_R
	ui._unhandled_input(key)
	assert_almost_eq(s.active_layer().decor.all()[0].angle, deg_to_rad(15.0), "R pivote de 15°", 1e-3)
	key.keycode = KEY_ESCAPE
	ui._unhandled_input(key)
	assert_eq(s.selection.size(), 0)
