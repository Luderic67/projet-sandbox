extends TestCase
## Encounters, conversations and relations (ADR-0017 §4, spec « Se parler » and « Relations »).

const MID := Vector2(8.5, 8.5) * 1024.0


func _session(count: int) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.world.sim.settings.opening_count = count
	return s


## Everyone online for a long session, placed at the given points with the given penchants.
func _all_online(s: WorldSession, spots: Array, penchants: Array) -> Array:
	s.step_simulation(0.016)
	var st := s.world.sim
	for i in 400:
		if st.online().size() == st.adventurers.size():
			break
		s.step_simulation(0.5)
	assert_eq(st.online().size(), st.adventurers.size())
	var nav := s.simulation.nav()
	for i in st.adventurers.size():
		var a: Adventurer = st.adventurers[i]
		a.session_end = 1e9
		a.pos = nav.nearest_free(spots[i])
		a.path = PackedVector2Array()
		a.penchants = PackedFloat32Array(penchants[i])
		a.activity = ""
		a.humeur = 70.0
	return st.adventurers


func _kinds(a: Adventurer, kind: String) -> Array:
	return a.journal.filter(func(e): return e.k == kind)


func test_deux_sociables_se_rejoignent_et_discutent():
	var s := _session(2)
	var ab := _all_online(s, [MID, MID + Vector2(200, 0)], [[0, 0, 0, 1, 0], [0, 0, 0, 1, 0]])
	var a: Adventurer = ab[0]
	var b: Adventurer = ab[1]
	for i in 240:
		s.step_simulation(0.5)
	var said_a := _kinds(a, "dit").size()
	var said_b := _kinds(b, "dit").size()
	assert_true(said_a >= 1 and said_b >= 1, "%d %d" % [said_a, said_b])
	var heard := _kinds(a, "repond")
	assert_false(heard.is_empty())
	assert_eq(heard[0].who, b.id)
	assert_false(_kinds(a, "rencontre").is_empty())
	assert_eq(_kinds(a, "rencontre")[0].who, b.id)
	assert_true(a.relations.has(b.id) and b.relations.has(a.id))


func test_une_conversation_alterne_de_2_a_6_repliques():
	var s := _session(2)
	var ab := _all_online(s, [MID, MID + Vector2(30, 0)], [[1, 0, 0, 0, 0], [1, 0, 0, 0, 0]])
	var a: Adventurer = ab[0]
	var b: Adventurer = ab[1]
	var lines: Array = []
	var on_bubble := func(id, kind, _text):
		if kind == "parole":
			lines.append(id)
	s.simulation.bubble.connect(on_bubble)
	s.simulation.start_talk(a, b)
	assert_eq(a.activity, "talk")
	assert_eq(a.talk_with, b.id)
	for i in 40:
		s.step_simulation(0.5)
	s.simulation.bubble.disconnect(on_bubble)
	var talk: Array = lines.slice(0, lines.size())
	assert_true(talk.size() >= 2 and talk.size() <= 6, str(talk))
	for i in range(1, talk.size()):
		assert_true(talk[i] != talk[i - 1], "en alternance")
	assert_true(a.activity != "talk" and b.activity != "talk")


func test_affinite_des_semblables_enjoues():
	var s := _session(2)
	var ab := _all_online(s, [MID, MID + Vector2(30, 0)], [[0.9, 0.1, 0.1, 0.8, 0.1], [0.9, 0.1, 0.1, 0.8, 0.1]])
	var a: Adventurer = ab[0]
	var b: Adventurer = ab[1]
	a.caractere = Adventurer.Caractere.ENJOUE
	b.caractere = Adventurer.Caractere.ENJOUE
	s.simulation.meet(a, b)
	assert_true(a.relations[b.id].affinite > 0.0)
	assert_true(b.relations[a.id].affinite > 0.0)
	assert_eq(a.relations[b.id].rencontres, 1)
	for i in 6:
		s.simulation.meet(a, b)
	assert_eq(a.relations[b.id].label(), "Ami")


func test_le_ronchon_apprecie_moins_l_enjoue():
	var s := _session(2)
	var ab := _all_online(s, [MID, MID + Vector2(30, 0)], [[1, 0, 0, 0.5, 0], [0, 1, 0, 0.5, 0]])
	var grump: Adventurer = ab[0]
	var cheer: Adventurer = ab[1]
	grump.caractere = Adventurer.Caractere.RONCHON
	cheer.caractere = Adventurer.Caractere.ENJOUE
	for i in 10:
		s.simulation.meet(grump, cheer)
	assert_true(grump.relations[cheer.id].affinite < cheer.relations[grump.id].affinite)
	assert_true(grump.relations[cheer.id].affinite < 0.0)


func test_un_ami_est_rejoint_en_courant():
	var s := _session(3)
	var abc := _all_online(s, [MID, MID + Vector2(500, 0), MID + Vector2(-200, 0)],
		[[0, 0, 0, 1, 0], [1, 0, 0, 0, 0], [1, 0, 0, 0, 0]])
	var a: Adventurer = abc[0]
	var friend: Adventurer = abc[1]
	var rel := Relation.new()
	rel.other = friend.id
	rel.affinite = 0.6
	a.relations[friend.id] = rel
	a.next_think = 1e9
	s.simulation.force_think(a.id)
	assert_eq(a.activity, "social")
	assert_true(a.run, "court")
	assert_true(a.target.distance_to(friend.pos) < 40.0)


func test_seul_en_ligne_il_se_plaint_sans_reflechir_sans_arret():
	var s := _session(1)
	var only := _all_online(s, [MID], [[0, 0, 0, 1, 0]])
	var a: Adventurer = only[0]
	var before := s.simulation.thinks
	for i in 1200:
		s.step_simulation(0.5)
	assert_true(s.simulation.thinks - before <= 601, str(s.simulation.thinks - before))
	assert_true(a.plaintes.has("personne"))


func test_on_ne_cible_jamais_celui_qui_froisse():
	var s := _session(2)
	var ab := _all_online(s, [MID, MID + Vector2(300, 0)], [[0, 0, 0, 1, 0], [1, 0, 0, 0, 0]])
	var a: Adventurer = ab[0]
	var b: Adventurer = ab[1]
	var rel := Relation.new()
	rel.other = b.id
	rel.affinite = -0.5
	a.relations[b.id] = rel
	for i in 400:
		s.step_simulation(0.5)
		if a.activity == "social" and not a.path.is_empty():
			assert_true(a.target.distance_to(b.pos) > 60.0 or a.target.distance_to(b.pos) > a.pos.distance_to(b.pos) + 1.0, "cible B")
		assert_false(a.talk_with == b.id and a.activity == "talk" and s.simulation.talk_starter(a.id) == a.id, "lance une conversation avec B")


func test_une_soiree_a_huit():
	var s := _session(8)
	var seqs := {}
	var said: Array = [] # [minute, position, text]
	var st := s.world.sim
	var on_bubble := func(id, kind, text):
		if kind != "emote":
			said.append([st.clock.minutes, st.by_id(id).pos, text])
	s.simulation.bubble.connect(on_bubble)
	s.step_simulation(0.016)
	while st.clock.minutes < 23.0 * 60.0:
		s.step_simulation(0.5)
		for a in st.adventurers:
			var seq: Array = seqs.get(a.id, [])
			var act := a.activity.split(":")[0] if a.online else "off"
			if seq.is_empty() or seq[seq.size() - 1] != act:
				seq.append(act)
			seqs[a.id] = seq
	s.simulation.bubble.disconnect(on_bubble)
	var ids := seqs.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			assert_true(seqs[ids[i]] != seqs[ids[j]], "suites identiques %d %d" % [ids[i], ids[j]])
	for i in said.size():
		for j in range(i + 1, said.size()):
			if said[j][0] - said[i][0] >= 2.0:
				break
			if said[i][2] == said[j][2]:
				assert_true(said[i][1].distance_to(said[j][1]) >= 300.0, "répété : %s" % said[i][2])
