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
