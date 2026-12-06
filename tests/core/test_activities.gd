extends TestCase
## Activities, mood, patience and thoughts (ADR-0017 §4, spec « La journée type » and « L'humeur et la patience »).

const MID := Vector2(8.5, 8.5) * 1024.0


func _session(count := 1) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = count
	return s


func _put(s: WorldSession, type_id: String, p: Vector2) -> void:
	var it := DecorItem.new()
	it.type_id = type_id
	it.taille = 1.0
	s.place_decor(it, p)


## Opens the server and steps until the adventurer is online, for a long session.
func _online(s: WorldSession, penchants: Array) -> Adventurer:
	s.step_simulation(0.016)
	var a: Adventurer = s.world.sim.adventurers[0]
	a.penchants = PackedFloat32Array(penchants)
	for i in 400:
		if a.online:
			break
		s.step_simulation(0.5)
	assert_true(a.online, "connecté")
	a.session_end = 1e9
	return a


func _visit_all_but(s: WorldSession, a: Adventurer, keep: Array) -> void:
	var per := int(WorldData.CHUNK_SIZE / SimTuning.PLACE_CELL)
	for ch in s.world.unlocked_coords():
		for y in per:
			for x in per:
				var c := ch * per + Vector2i(x, y)
				if not c in keep:
					a.visites[c] = s.world.sim.clock.minutes


func _entries(a: Adventurer, kind: String) -> Array:
	return a.journal.filter(func(e): return e.k == kind)


func test_choisir_selon_les_penchants():
	var a := Adventurer.new()
	a.penchants = PackedFloat32Array([1, 0, 0, 0, 0])
	var rng := RandomNumberGenerator.new()
	var ctx := {"nothing_to_explore": false, "others_online": 3, "recent_failures": {}}
	for i in 50:
		assert_eq(Activities.choose(a, ctx, rng), "seek:metiers")


func test_poids_exploration_et_social():
	var a := Adventurer.new()
	a.penchants = PackedFloat32Array([0, 1, 0, 1, 0])
	var w := Activities.weights(a, {"nothing_to_explore": true, "others_online": 0, "recent_failures": {}})
	assert_almost_eq(w["exploration"], 0.2)
	assert_almost_eq(w["social"], 0.3)
	a.penchants = PackedFloat32Array([1, 0, 0, 0, 0])
	w = Activities.weights(a, {"nothing_to_explore": false, "others_online": 1, "recent_failures": {"metiers": 2}})
	assert_almost_eq(w["seek:metiers"], 0.5)


func test_un_explorateur_decouvre_puis_a_fait_le_tour():
	var s := _session()
	var a := _online(s, [0, 1, 0, 0, 0])
	var here := PlaceNamer.cell_of(a.pos)
	var near := [here + Vector2i(1, 0), here + Vector2i(0, 1)]
	_visit_all_but(s, a, near)
	a.activity = ""
	var done := false
	for i in 3000:
		s.step_simulation(0.5)
		if a.journal.any(func(e): return e.k == "pense" and e.txt == "J'ai fait le tour."):
			done = true
			break
	assert_false(_entries(a, "decouvre").is_empty())
	for c in near:
		assert_true(a.visites.has(c), "case %s visitée" % c)
	assert_true(done, "J'ai fait le tour.")
	assert_true(a.plaintes.has("tour"))


func test_un_chercheur_renonce_au_bout_de_sa_patience():
	var s := _session()
	var a := _online(s, [1, 0, 0, 0, 0])
	_visit_all_but(s, a, [])
	a.activity = ""
	var before := a.humeur
	var renounce_drop := 0.0
	for i in 4000:
		before = a.humeur
		s.step_simulation(0.25)
		if not _entries(a, "renonce").is_empty():
			renounce_drop = before - a.humeur
			break
	var start: float = _entries(a, "cherche")[0].t
	var end: float = _entries(a, "renonce")[0].t
	var expected := SimTuning.patience_minutes(a.patience, s.world.sim.settings, false)
	assert_almost_eq(end - start, expected, "patience", 1.01)
	assert_true(a.plaintes.has("recolte"))
	assert_almost_eq(renounce_drop, 8.0, "humeur −8")
	assert_eq(_entries(a, "renonce")[0].txt, "Renonce à chercher du minerai")


func test_pres_de_trois_chenes_il_parle_des_chenes():
	var s := _session()
	var a := _online(s, [1, 0, 0, 0, 0])
	a.next_think = 1e9
	a.pos = MID
	for v in [Vector2(60, 0), Vector2(-60, 20), Vector2(0, 70)]:
		_put(s, "chene", MID + v)
	a.pos = s.simulation.nav().nearest_free(MID)
	a.activity = ""
	s.simulation.force_think(a.id)
	assert_eq(a.activity, "seek:metiers")
	a.last_complaint = -1e9
	a.path = PackedVector2Array()
	s.simulation.force_think(a.id)
	var said := _entries(a, "dit")
	assert_eq(said.size(), 1)
	assert_true("chênes" in said[0].txt, said[0].txt)


func test_humeur_basse_il_part_fache():
	var s := _session()
	var a := _online(s, [1, 0, 0, 0, 0])
	a.session_end = s.world.sim.clock.minutes + 90.0
	a.humeur = 20.0
	s.step_simulation(1.5)
	assert_false(a.online)
	var last: JournalEntry = a.journal[a.journal.size() - 1]
	assert_eq(last.k, "deconnexion")
	assert_eq(last.txt, "Part fâché, une heure plus tôt que d'habitude")


func test_hors_ligne_l_humeur_remonte():
	var s := _session()
	s.step_simulation(0.016)
	var a: Adventurer = s.world.sim.adventurers[0]
	a.humeur = 40.0
	a.derniere_presence = 1e9 # no slot played: stays offline
	a.status = Adventurer.Status.HORS_LIGNE
	for i in 180:
		s.step_simulation(1.0)
	assert_false(a.online)
	assert_almost_eq(a.humeur, 46.0, "humeur", 0.01)
	a.humeur = 69.0
	for i in 120:
		s.step_simulation(1.0)
	assert_eq(a.humeur, 70.0)
