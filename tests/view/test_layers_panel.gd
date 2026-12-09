extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _panel() -> Array:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var p := LayersPanel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	_nodes.append(p)
	p.setup(s)
	return [s, p]


func test_boutons_et_ordre_affiche():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	p.press("Nouveau calque")
	p.press("Nouveau calque")
	var top := p.item_for_layer(s.world.layers[1].id)
	var bottom := p.item_for_layer(s.world.layers[0].id)
	assert_true(top.get_index() < bottom.get_index())
	assert_eq(top.get_text(LayersPanel.COL_NAME), "Calque 2")
	assert_true(top.is_selected(LayersPanel.COL_NAME))


func test_glisser_deposer_dans_un_dossier():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer()
	var f := s.add_folder()
	assert_true(p.drop_layer(a, -1, 0, f))
	assert_eq(s.world.layer_by_id(a).folder_id, f)
	assert_eq(p.item_for_layer(a).get_parent(), p.item_for_folder(f))


func test_glisser_deposer_au_dessus_et_en_dessous():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer("A")
	var b := s.add_layer("B")
	var c := s.add_layer("C") # stack bottom to top: A, B, C
	assert_true(p.drop_layer(a, c, -1)) # above C
	assert_eq(s.world.layers.map(func(l): return l.name), ["B", "C", "A"])
	assert_true(p.drop_layer(a, b, 1)) # below B
	assert_eq(s.world.layers.map(func(l): return l.name), ["A", "B", "C"])


func test_dossier_vide_en_haut_et_calques_ranges_dessous():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer()
	var f := s.add_folder()
	var g := s.add_folder()
	s.move_layer(a, 0, f)
	assert_eq(p.item_for_folder(g).get_index(), 0) # empty folder on top
	assert_eq(p.item_for_folder(g).get_child_count(), 0)
	assert_eq(p.item_for_folder(f).get_child_count(), 1)


func test_oeil_cadenas_opacite_et_renommer():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer()
	p.click_cell(p.item_for_layer(a), LayersPanel.COL_EYE)
	assert_false(s.world.layer_by_id(a).visible)
	p.click_cell(p.item_for_layer(a), LayersPanel.COL_LOCK)
	assert_true(s.world.layer_by_id(a).locked)
	p.set_opacity_from_slider(40.0, 100.0)
	assert_eq(s.world.layer_by_id(a).opacity, 0.4)
	p.rename_item(p.item_for_layer(a), "Prairie")
	assert_eq(s.world.layer_by_id(a).name, "Prairie")
	var f := s.add_folder()
	p.rename_item(p.item_for_folder(f), "Décor")
	assert_eq(s.world.folder_by_id(f).name, "Décor")
	p.click_cell(p.item_for_folder(f), LayersPanel.COL_EYE)
	assert_false(s.world.folder_by_id(f).visible)


func test_supprimer_un_calque_verrouille_affiche_le_message():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		root.add_child(n)
		_nodes.append(n)
	view.bind_world(s.world, s.registry)
	ui.setup(s, view, cam)
	var p: LayersPanel = ui._layers_panel
	p.press("Nouveau calque")
	var id := s.active_layer_id
	p.click_cell(p.item_for_layer(id), LayersPanel.COL_LOCK)
	p.press("Supprimer")
	assert_true(s.world.layer_by_id(id) != null)
	ui._process(0.0)
	assert_true(ui._status.text.begins_with("Ce calque est verrouillé."))


func test_dupliquer_pendant_un_remplissage_garde_le_calque_actif():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer()
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe"), 0.5)
	assert_true(s.is_busy())
	p.press("Dupliquer")
	assert_eq(s.active_layer_id, a)
	s.cancel_fill()


func test_oeil_et_cadenas_sont_des_boutons_avec_icones():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer()
	var it := p.item_for_layer(a)
	assert_eq(it.get_button_count(LayersPanel.COL_EYE), 1)
	assert_eq(it.get_button_count(LayersPanel.COL_LOCK), 1)
	assert_eq(it.get_button(LayersPanel.COL_EYE, 0), Icons.texture("eye", LayersPanel.ICON_SIDE))
	assert_eq(it.get_button(LayersPanel.COL_LOCK, 0), Icons.texture("unlock", LayersPanel.ICON_SIDE))
	assert_eq(it.get_button_tooltip_text(LayersPanel.COL_EYE, 0), "Cacher le calque")
	p._on_tree_button(it, LayersPanel.COL_EYE, 0, MOUSE_BUTTON_LEFT) # handled after the click, never while the tree handles it
	assert_true(s.world.layer_by_id(a).visible)
	p._apply_pending_clicks()
	assert_false(s.world.layer_by_id(a).visible)
	it = p.item_for_layer(a)
	assert_eq(it.get_button(LayersPanel.COL_EYE, 0), Icons.texture("eye-off", LayersPanel.ICON_SIDE))
	assert_eq(it.get_button_tooltip_text(LayersPanel.COL_EYE, 0), "Afficher le calque")
	p._on_tree_button(it, LayersPanel.COL_LOCK, 0, MOUSE_BUTTON_LEFT)
	p._apply_pending_clicks()
	assert_eq(p.item_for_layer(a).get_button(LayersPanel.COL_LOCK, 0), Icons.texture("lock", LayersPanel.ICON_SIDE))


func _order(p: LayersPanel, n: Control) -> int:
	# Index of n's branch among the panel's column children.
	var col := p.column()
	while n.get_parent() != col:
		n = n.get_parent()
	return n.get_index()


func test_nouveau_calque_et_groupe_en_tete():
	var sp := _panel()
	var p: LayersPanel = sp[1]
	var add_layer := p.button("Nouveau calque")
	var add_group := p.button("Nouveau groupe")
	assert_not_null(add_layer)
	assert_not_null(add_group)
	assert_not_null(add_layer.icon)
	assert_true(_order(p, add_layer) < _order(p, p.tree()))
	assert_true(_order(p, add_group) < _order(p, p.tree()))
	p.press("Nouveau groupe")
	assert_eq((sp[0] as WorldSession).world.folders.size(), 1)


func test_oeil_et_cadenas_au_trait():
	var sp := _panel()
	var p: LayersPanel = sp[1]
	var it := p.item_for_layer((sp[0] as WorldSession).add_layer())
	assert_eq(it.get_button(LayersPanel.COL_EYE, 0), Icons.texture("eye", LayersPanel.ICON_SIDE))
	assert_eq(it.get_button(LayersPanel.COL_LOCK, 0), Icons.texture("unlock", LayersPanel.ICON_SIDE))


func test_opacite_en_curseur():
	var sp := _panel()
	var p: LayersPanel = sp[1]
	assert_true(p.opacity_slider() is HSlider)
	assert_eq(p.opacity_slider().value, 100.0)
	assert_true(_order(p, p.tree()) < _order(p, p.opacity_slider()))


func test_dupliquer_fusionner_supprimer_en_bas():
	var sp := _panel()
	var p: LayersPanel = sp[1]
	for t in ["Dupliquer", "Fusionner vers le bas", "Supprimer"]:
		assert_true(_order(p, p.button(t)) > _order(p, p.tree()), t)
		assert_true(p.button(t).get_parent().get_index() > p.opacity_slider().get_parent().get_index(), t)
	var del := p.button("Supprimer")
	assert_eq(del.theme_type_variation, &"DangerButton", "rouge teinté, comme la maquette")
	for t in ["Dupliquer", "Fusionner vers le bas", "Supprimer"]:
		assert_eq(p.button(t).theme_type_variation, &"ActionTile" if t != "Supprimer" else &"DangerButton")
		assert_eq(p.button(t).text, t, "une icône sur son nom")
		assert_true(p.button(t).get_parent() is GridContainer)


func test_mesures_de_la_maquette():
	var sp := _panel()
	var p: LayersPanel = sp[1]
	assert_eq(LayersPanel.WIDTH, 300.0)
	assert_eq(p.button("Nouveau calque").text, "", "en tête : icônes seules")
	assert_eq(p.button("Nouveau groupe").text, "")
	assert_eq(LayersPanel.COL_NAME, 0, "le nom d'abord, l'œil et le cadenas à droite")
	assert_eq(LayersPanel.COL_EYE, 1)
	assert_eq(LayersPanel.COL_LOCK, 2)
