extends TestCase
## Figures bar, clock chip and simulation settings (spec « Ce que voit le joueur »).

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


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


func _space() -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = KEY_SPACE
	k.pressed = true
	return k


func test_espace_met_en_pause_et_relance():
	var s := _session()
	var ui := _make_ui(s)
	assert_false(s.world.sim.clock.paused)
	ui._input(_space())
	assert_true(s.world.sim.clock.paused)
	ui._input(_space())
	assert_false(s.world.sim.clock.paused)


func test_l_horloge_suit_l_heure():
	var s := _session()
	var chip := ClockChip.new()
	_nodes.append(chip)
	chip.bind(s)
	s.world.sim.clock.minutes = 1440.0 + 21 * 60 + 40
	chip.refresh()
	assert_eq(chip.text(), "Jour 2 · 21:40")
	assert_eq(chip.icon(), "moon")
	s.world.sim.clock.minutes = 1440.0 + 9 * 60
	chip.refresh()
	assert_eq(chip.icon(), "sun")
	s.world.sim.clock.paused = true
	chip.refresh()
	assert_true(chip.paused_look())


func test_le_panneau_de_reglages():
	var s := _session()
	var panel := SimSettingsPanel.new()
	_nodes.append(panel)
	panel.bind(s)
	assert_true(panel.opening_editable(), "avant l'ouverture")
	panel.set_opening(5)
	assert_eq(s.world.sim.settings.opening_count, 5)
	panel.set_patience(4)
	assert_eq(s.world.sim.settings.patience_index, 4)
	assert_eq(panel.patience_label(), "Très exigeants")
	s.step_simulation(0.016) # opens the server
	panel.refresh()
	assert_true(s.world.sim.opened)
	assert_false(panel.opening_editable(), "grisé une fois le serveur ouvert")


func test_la_barre_des_chiffres():
	var s := _session()
	s.world.sim.settings.opening_count = 3
	s.step_simulation(0.016)
	for i in 400:
		if s.world.sim.online().size() == 3:
			break
		s.step_simulation(0.5)
	for a in s.world.sim.adventurers:
		a.plaintes = {}
	var bar := HudBar.new()
	_nodes.append(bar)
	bar.bind(s)
	bar.refresh()
	assert_eq(bar.value_text("online"), str(s.world.sim.online().size()))
	assert_eq(bar.value_text("mood"), "%d %%" % SimStats.mood_avg(s.world.sim))
	assert_eq(bar.value_text("complaint"), "personne")
	s.world.sim.online()[0].plaintes = {"quetes": [s.world.sim.clock.minutes]}
	bar.refresh()
	assert_eq(bar.value_text("complaint"), "aucune quête")


func test_echap_ferme_la_fiche_et_deselectionne():
	var s := _session()
	s.world.sim.settings.opening_count = 2
	s.step_simulation(0.016)
	for i in 400:
		if not s.world.sim.online().is_empty():
			break
		s.step_simulation(0.5)
	var ui := _make_ui(s)
	var a: Adventurer = s.world.sim.online()[0]
	ui.open_sheet(a.id)
	assert_true(ui.sheet().visible)
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.pressed = true
	ui._unhandled_input(k)
	assert_false(ui.sheet().visible)


func _click() -> InputEventMouseButton:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	return m


func test_clic_sur_l_horloge_met_en_pause():
	var s := _session()
	var chip := ClockChip.new()
	_nodes.append(chip)
	chip.bind(s)
	chip.chip().gui_input.emit(_click())
	assert_true(s.world.sim.clock.paused)


func test_bouton_reglages_dans_la_pastille_ouvre_les_reglages():
	var s := _session()
	var chip := ClockChip.new()
	_nodes.append(chip)
	chip.bind(s)
	var asked := []
	chip.settings_requested.connect(func(): asked.append(true))
	assert_true(chip.chip().is_ancestor_of(chip.settings_button()))
	chip.settings_button().gui_input.emit(_click())
	assert_eq(asked, [true])
	assert_false(s.world.sim.clock.paused)


func test_horloge_en_pause_blanc_casse_avec_pause():
	var s := _session()
	var chip := ClockChip.new()
	_nodes.append(chip)
	chip.bind(s)
	s.world.sim.clock.paused = true
	chip.refresh()
	assert_eq((chip.chip().get_theme_stylebox("panel") as StyleBoxFlat).bg_color, SimTheme.PAPER)
	assert_true(chip.pause_icon().visible)
	assert_eq(chip.settings_icon().color, SimTheme.INK)


func test_cloche_a_droite_de_l_horloge_meme_hauteur():
	var ui := _make_ui(_session())
	var row := ui._clock.get_parent() as Container
	assert_eq(ui._bell.get_parent(), row)
	assert_eq(ui._bell.get_index(), ui._clock.get_index() + 1)
	row.notification(Container.NOTIFICATION_SORT_CHILDREN)
	ui._clock.notification(Container.NOTIFICATION_SORT_CHILDREN)
	assert_eq(ui._bell.size.y, ui._clock.chip().size.y)
	assert_true(ui._bell.position.x >= ui._clock.position.x + ui._clock.size.x)


func test_reglages_ouverts_cachent_la_pile():
	var ui := _make_ui(_session())
	ui.notices.push(Notices.Kind.SUCCESS, "Monde sauvegardé")
	assert_true(ui._notice_box.visible)
	ui._clock.settings_requested.emit()
	assert_true(ui._sim_settings.visible)
	assert_false(ui._notice_box.visible)
	ui._clock.settings_requested.emit()
	assert_true(ui._notice_box.visible)
