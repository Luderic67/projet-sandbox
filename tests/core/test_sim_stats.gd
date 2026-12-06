extends TestCase
## The figures of the HUD (spec « Ce que voit le joueur »): online, mood, the main complaint, today's departures.

const DAY := 1440.0


func _state(n: int, now: float) -> SimState:
	var st := SimState.new()
	st.clock.minutes = now
	for i in n:
		var a := Adventurer.new()
		a.id = i + 1
		a.online = true
		a.status = Adventurer.Status.EN_LIGNE
		st.adventurers.append(a)
	return st


func test_la_plainte_principale_en_part_des_joueurs_en_ligne():
	var st := _state(3, 2 * DAY + 600.0)
	st.adventurers[0].plaintes = {"recolte": [2 * DAY + 500.0]}
	st.adventurers[1].plaintes = {"recolte": [2 * DAY + 590.0], "monstres": [2 * DAY + 595.0]}
	var top := SimStats.top_complaint(st)
	assert_eq(top["key"], "recolte")
	assert_eq(top["text"], "rien à récolter")
	assert_eq(top["share"], 67)


func test_une_plainte_de_plus_de_trois_heures_ne_compte_pas():
	var st := _state(2, 2 * DAY + 600.0)
	st.adventurers[0].plaintes = {"recolte": [2 * DAY + 600.0 - 240.0]}
	assert_eq(SimStats.top_complaint(st), {})


func test_un_joueur_hors_ligne_ne_compte_pas_dans_les_plaintes():
	var st := _state(2, 2 * DAY + 600.0)
	st.adventurers[0].online = false
	st.adventurers[0].plaintes = {"recolte": [2 * DAY + 590.0]}
	assert_eq(SimStats.top_complaint(st), {})


func test_humeur_moyenne_arrondie():
	var st := _state(3, DAY)
	st.adventurers[0].humeur = 60.0
	st.adventurers[1].humeur = 61.0
	st.adventurers[2].humeur = 62.6
	assert_eq(SimStats.mood_avg(st), 61) # 61.2
	st.adventurers[2].humeur = 64.0
	assert_eq(SimStats.mood_avg(st), 62) # 61.67
	assert_eq(SimStats.online_count(st), 3)


func test_les_ecarts_avec_il_y_a_une_heure():
	var st := _state(3, DAY + 600.0)
	assert_eq(SimStats.online_delta(st), 0, "sans relevé, l'écart vaut 0")
	assert_eq(SimStats.mood_delta(st), 0)
	for a in st.adventurers:
		a.humeur = 70.0
	st.hourly = [{"t": DAY + 480.0, "online": 5, "mood": 50}, {"t": DAY + 540.0, "online": 1, "mood": 73}]
	assert_eq(SimStats.online_delta(st), 2)
	assert_eq(SimStats.mood_delta(st), -3)


func test_aujourd_hui_compte_les_departs_et_retours_du_jour():
	var st := _state(3, 3 * DAY + 600.0)
	var today := st.adventurers[0]
	today.status = Adventurer.Status.PARTI
	today.depart = {"t": 3 * DAY + 100.0, "raison": "recolte", "changes": 0}
	var yesterday := st.adventurers[1]
	yesterday.status = Adventurer.Status.PARTI
	yesterday.depart = {"t": 3 * DAY - 100.0, "raison": "recolte", "changes": 0}
	var back := st.adventurers[2]
	back.status = Adventurer.Status.REVENU
	back.journal.append(JournalEntry.make(3 * DAY + 720.0 - 120.0, "retour", "Revient"))
	assert_eq(SimStats.today(st), {"partis": 1, "revenus": 1})


func test_la_simulation_releve_chaque_heure():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = 2
	s.step_simulation(0.016)
	for i in 130:
		s.step_simulation(1.0)
	var h := s.world.sim.hourly
	assert_eq(h.size(), 2, "18:00 → 20:10 : relevés de 19:00 et 20:00")
	assert_eq(int(h[0]["t"]) % 60, 0)
