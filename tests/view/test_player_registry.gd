extends TestCase
## The players' registry (spec « Le registre des joueurs »): sorting, multi-choice filters, status, search, clicks.

var _s: WorldSession
var _reg: PlayerRegistry
var _nodes: Array[Node] = []


func before_each():
	_s = WorldSession.new(tmp_dir())
	_s.new_world("m", "1", WorldSession.Template.VIERGE)
	_s.world.sim.settings.opening_count = 4
	_s.step_simulation(0.016)
	var now := _s.world.sim.clock.minutes
	var rows := [["Aldric", "Humains", 31, 48, Adventurer.Status.EN_LIGNE],
		["Brakka", "Orcs", 58, 71, Adventurer.Status.EN_LIGNE],
		["Gundra", "Lapinins", 9, 12, Adventurer.Status.PARTI],
		["Liora", "Elfes sylvains", 22, 66, Adventurer.Status.HORS_LIGNE]]
	for i in 4:
		var a: Adventurer = _s.world.sim.adventurers[i]
		a.nom = rows[i][0]
		a.race_id = _race(rows[i][1])
		a.temps_de_jeu = rows[i][2] * 60.0
		a.humeur = rows[i][3]
		a.status = rows[i][4]
		a.online = a.status == Adventurer.Status.EN_LIGNE
		a.derniere_presence = now
	_s.world.sim.adventurers[2].depart = {"t": now, "raison": "recolte", "changes": 0}
	_reg = PlayerRegistry.new()
	_nodes.append(_reg)
	_reg.bind(_s, null)
	_reg.toggle()


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _race(name: String) -> int:
	for r in _s.world.races:
		if r.name == name:
			return r.id
	return -1


func _names() -> Array:
	return _reg.rows().map(func(r): return r["name"])


func test_le_tri_par_defaut_suit_le_temps_de_jeu():
	assert_eq(_reg.sort_key(), "time")
	assert_eq(_names(), ["Brakka", "Aldric", "Liora", "Gundra"])
	assert_eq(_reg.rows().map(func(r): return r["rank"]), [1, 2, 3, 4])
	assert_eq(_reg.sort_text(), "Trier : Temps de jeu ↓")


func test_humeur_croissante_met_le_plus_mecontent_premier():
	_reg.set_sort("mood")
	_reg.set_order(1)
	assert_eq(_names()[0], "Gundra")
	assert_eq(_reg.sort_text(), "Trier : Humeur ↑")


func test_filtres_de_race_multiples_et_pastille():
	_reg.toggle_choice("race", str(_race("Orcs")))
	_reg.toggle_choice("race", str(_race("Lapinins")))
	assert_eq(_names(), ["Brakka", "Gundra"])
	assert_eq(_reg.badge_count(), 2)
	assert_false(_reg.choice_on("race", ""))
	_reg.toggle_choice("race", str(_race("Orcs")))
	_reg.toggle_choice("race", str(_race("Lapinins")))
	assert_eq(_names().size(), 4)
	assert_eq(_reg.badge_count(), 0)
	assert_true(_reg.choice_on("race", ""))


func test_toutes_decoche_les_autres_et_humeur():
	_reg.toggle_choice("mood", "bad")
	assert_eq(_names(), ["Gundra"])
	_reg.toggle_choice("mood", "good")
	assert_eq(_names(), ["Brakka", "Liora", "Gundra"])
	_reg.toggle_choice("mood", "")
	assert_eq(_names().size(), 4)
	assert_eq(_reg.badge_count(), 0)


func test_le_statut_partis_montre_la_raison():
	assert_eq(_reg.status_count("left"), 1)
	assert_eq(_reg.status_count("all"), 4)
	_reg.set_status("left")
	assert_eq(_names(), ["Gundra"])
	assert_eq(_reg.rows()[0]["reason"], "rien à récolter")


func test_la_recherche_ignore_la_casse():
	_reg.set_search("bra")
	assert_eq(_names(), ["Brakka"])
	_reg.set_search("LIO")
	assert_eq(_names(), ["Liora"])


func test_tout_reinitialiser():
	_reg.set_sort("mood")
	_reg.toggle_choice("wish", "combat")
	_reg.reset_filters()
	assert_eq(_reg.sort_key(), "time")
	assert_eq(_reg.badge_count(), 0)
	assert_eq(_names().size(), 4)


func test_un_clic_sur_une_ligne_emet_row_clicked_et_la_surligne():
	var got := []
	_reg.row_clicked.connect(func(id): got.append(id))
	var brakka: Adventurer = _s.world.sim.adventurers[1]
	_reg.row_button(brakka.id).pressed.emit()
	assert_eq(got, [brakka.id])
	assert_eq(_reg.highlighted(), brakka.id)


func test_la_touche_j_ouvre_puis_ferme_le_registre():
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		root.add_child(n)
		_nodes.append(n)
	view.bind_world(_s.world, _s.registry, null, null, _s.race_parts)
	ui.setup(_s, view, cam)
	assert_false(ui.registry().visible)
	var k := InputEventKey.new()
	k.keycode = KEY_J
	k.pressed = true
	ui._unhandled_input(k)
	assert_true(ui.registry().visible)
	ui._unhandled_input(k)
	assert_false(ui.registry().visible)
	ui.registry().toggle()
	var brakka: Adventurer = _s.world.sim.adventurers[1]
	ui.registry().row_button(brakka.id).pressed.emit()
	assert_eq(ui.sheet().current(), brakka.id)
