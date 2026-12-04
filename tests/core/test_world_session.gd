extends TestCase


func test_nouveau_monde_est_modifie_et_a_un_dossier_unique():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("Mon monde: été", "42")
	assert_eq(s.world.world_seed, 42)
	assert_eq(s.dir_name, "Mon monde_ été")
	assert_true(s.is_dirty)
	assert_eq(s.save(), OK)
	assert_false(s.is_dirty)
	var s2 := WorldSession.new(root)
	s2.new_world("Mon monde: été", "")
	assert_eq(s2.dir_name, "Mon monde_ été 2")


func test_deblocage_rend_modifie_et_sannule():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.save()
	assert_true(s.unlock_at(Vector2(100, 100)))
	assert_true(s.is_dirty)
	assert_false(s.unlock_at(Vector2(100, 100)))
	assert_false(s.unlock_at(Vector2(-5, 100)))
	assert_true(s.undo())
	assert_false(s.world.is_unlocked(Vector2i(0, 0)))
	assert_true(s.redo())
	assert_true(s.world.is_unlocked(Vector2i(0, 0)))


func test_deblocage_refuse_ne_pousse_pas_de_commande():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	assert_false(s.unlock_at(Vector2(7000, 7000))) # bloc (6, 6), déjà débloqué
	assert_false(s.history.can_undo())


func test_dirty_changed_est_emis():
	var s := WorldSession.new(tmp_dir())
	var states := []
	s.dirty_changed.connect(func(d): states.append(d))
	s.new_world("m", "1")
	s.save()
	s.unlock_at(Vector2(100, 100))
	assert_eq(states, [true, false, true])


func test_chargement_en_echec_garde_le_monde_courant():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("courant", "1")
	s.unlock_at(Vector2(100, 100))
	var before := s.world
	DirAccess.make_dir_recursive_absolute(root.path_join("casse"))
	var r := s.load_world_dir("casse")
	assert_false(r.error.is_empty())
	assert_true(s.world == before)
	assert_eq(s.dir_name, "courant")
	assert_true(s.is_dirty)
	assert_true(s.history.can_undo())


func test_chargement_reussi_remplace_et_nest_pas_modifie():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("a", "7")
	s.save()
	var replaced := [0]
	s.world_replaced.connect(func(_w): replaced[0] += 1)
	s.new_world("b", "8")
	var r := s.load_world_dir("a")
	assert_eq(r.error, "")
	assert_eq(s.world.world_seed, 7)
	assert_eq(s.dir_name, "a")
	assert_false(s.is_dirty)
	assert_false(s.history.can_undo())
	assert_eq(replaced[0], 2)


func test_nouveau_monde_evite_un_dossier_existant_sans_world_json():
	var root := tmp_dir()
	DirAccess.make_dir_recursive_absolute(root.path_join("brumeval"))
	var s := WorldSession.new(root)
	s.new_world("Brumeval", "1")
	assert_eq(s.dir_name, "Brumeval 2")


func test_blocs_de_depart_et_debloques_sont_vierges():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	assert_eq(s.world.get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["vierge"]))
	s.unlock_at(Vector2(0, 0))
	assert_eq(s.world.get_chunk(Vector2i(0, 0)).palette, PackedStringArray(["vierge"]))
