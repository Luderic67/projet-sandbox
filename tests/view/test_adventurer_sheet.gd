extends TestCase
## The adventurer's sheet (spec « La fiche d'un aventurier »), its journal, radar and the camera follow.

var _s: WorldSession
var _sheet: AdventurerSheet
var _nodes: Array[Node] = []


func before_each():
	_s = WorldSession.new(tmp_dir())
	_s.new_world("m", "1", WorldSession.Template.VIERGE)
	_s.world.sim.settings.opening_count = 3
	_s.step_simulation(0.016)
	for i in 400:
		if _s.world.sim.online().size() == 3:
			break
		_s.step_simulation(0.5)
	_sheet = AdventurerSheet.new()
	_nodes.append(_sheet)
	_sheet.bind(_s, null)


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _adv(i: int) -> Adventurer:
	return _s.world.sim.online()[i]


func test_ouvrir_un_aventurier_en_ligne():
	var a := _adv(0)
	_sheet.open(a.id)
	assert_eq(_sheet.current(), a.id)
	assert_eq(_sheet.title_text(), a.nom)
	assert_true(_sheet.locate_enabled())
	assert_eq(_sheet.tab(), "apercu")


func test_dernierement_montre_cinq_lignes():
	var a := _adv(0)
	for i in 8:
		a.journal.append(JournalEntry.make(_s.world.sim.clock.minutes, "pense", "Pensée %d" % i))
	_sheet.open(a.id)
	assert_eq(_sheet.recent_count(), 5)


func test_un_nom_des_relations_ouvre_l_autre_fiche_et_revient():
	var a := _adv(0)
	var b := _adv(1)
	var r := Relation.new()
	r.other = b.id
	r.affinite = 0.5
	r.rencontres = 3
	r.derniere = _s.world.sim.clock.minutes
	a.relations[b.id] = r
	_sheet.open(a.id)
	_sheet.set_tab("relations")
	var rows := _sheet.relation_buttons()
	assert_eq(rows.size(), 1)
	rows[0].pressed.emit()
	assert_eq(_sheet.current(), b.id)
	assert_eq(_sheet.back_text(), "← Retour à %s" % a.nom)
	_sheet.go_back()
	assert_eq(_sheet.current(), a.id)
	assert_eq(_sheet.back_text(), "")


func test_un_parti_n_a_pas_de_bouton_localiser():
	var a := _adv(0)
	a.online = false
	a.status = Adventurer.Status.PARTI
	a.depart = {"t": _s.world.sim.clock.minutes, "raison": "recolte", "changes": 0}
	_sheet.open(a.id)
	assert_false(_sheet.locate_enabled())
	assert_eq(_sheet.want_title(), "A quitté le jeu : rien à récolter")


func test_le_filtre_paroles_et_les_filtres_futurs():
	var a := _adv(0)
	var now := _s.world.sim.clock.minutes
	a.journal.clear()
	for k in ["pense", "dit", "rencontre", "repond", "decouvre", "dit"]:
		a.journal.append(JournalEntry.make(now, k, "x", -1, 1))
	var list := JournalList.new()
	_nodes.append(list)
	list.set_journal(a, now, func(_id): return "?")
	list.set_filter("paroles")
	var kinds := list.shown_kinds()
	assert_eq(kinds.size(), 3)
	for k in kinds:
		assert_true(k in ["dit", "repond"], k)
	_sheet.open(a.id)
	_sheet.set_tab("journal")
	var future := _sheet.future_filter_buttons()
	assert_eq(future.size(), JournalEntry.FUTURE_FILTERS.size())
	for b in future:
		assert_true(b.disabled)


func test_radar_premiere_branche_a_62_px():
	var r := RadarChart.new()
	_nodes.append(r)
	r.size = Vector2(230, 200)
	r.set_values(PackedFloat32Array([1, 0, 0, 0, 0]), PackedFloat32Array([0.5, 0.5, 0.5, 0.5, 0.5]), Color.WHITE)
	assert_true(r.point(0, 1.0).distance_to(r.center() + Vector2(0, -62)) < 0.01)
	assert_true(r.point(1, 1.0).distance_to(r.center() + Vector2(cos(deg_to_rad(-18)), sin(deg_to_rad(-18))) * 62) < 0.01)


func test_suivre_puis_supprimer_sa_race():
	var a := _adv(0)
	CameraController._ensure_pan_actions()
	var cam := CameraController.new()
	_nodes.append(cam)
	_sheet.open(a.id)
	cam.follow(_sheet.locate_target())
	cam._process(0.016)
	assert_true(cam.is_following())
	assert_true(cam.position.distance_to(a.pos) < 0.01)
	assert_true(_s.remove_race(a.race_id))
	cam._process(0.016)
	assert_false(cam.is_following(), "le suivi s'arrête")
	_sheet.refresh()
	assert_eq(_sheet.current(), a.id, "la fiche reste ouverte")
	assert_false(_sheet.locate_enabled())
	assert_true(_sheet.want_title().begins_with("A quitté le jeu"))


func test_un_deplacement_a_la_main_arrete_le_suivi():
	CameraController._ensure_pan_actions()
	var cam := CameraController.new()
	_nodes.append(cam)
	cam.follow(func(): return Vector2(5000, 5000))
	cam._process(0.016)
	assert_true(cam.is_following())
	cam.zoom = Vector2(2, 2)
	cam._process(0.016)
	assert_true(cam.is_following(), "le zoom ne l'arrête pas")
	cam.pan_by(Vector2(10, 0))
	assert_false(cam.is_following())
