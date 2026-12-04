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


func test_nouveau_monde_sans_calque_et_deblocage_sans_sol():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	assert_eq(s.world.layers.size(), 0)
	assert_eq(s.active_layer_id, -1)
	s.unlock_at(Vector2(0, 0))
	assert_true(s.world.is_unlocked(Vector2i(0, 0)))
	assert_eq(s.world.layers.size(), 0)



func test_generer_a_une_position_et_annuler():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "42")
	assert_true(s.generate_at(Vector2(2 * 1024 + 10, 2 * 1024 + 10)))
	assert_true(s.active_layer().get_chunk(Vector2i(2, 2)).genere_intact)
	assert_eq(s.history._undo[-1].label(), "Générer le bloc (2, 2)")
	assert_true(s.undo())
	assert_false(s.world.is_unlocked(Vector2i(2, 2)))
	assert_true(s.redo())
	assert_true(s.active_layer().get_chunk(Vector2i(2, 2)).genere_intact)
	assert_false(s.generate_at(Vector2(-10, 10)))


func test_mode_genere_au_deblocage():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "42")
	s.unlock_mode = WorldSession.UnlockMode.GENERE
	s.unlock_at(Vector2(10, 10))
	assert_true(s.active_layer().get_chunk(Vector2i(0, 0)).genere_intact)


func test_deblocage_vierge_a_cote_dun_genere_rafraichit_sa_bande():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "42")
	s.generate_at(Vector2(5 * 1024 + 10, 6 * 1024 + 10)) # (5,6), next to blank (6,6)
	s.unlock_at(Vector2(4 * 1024 + 10, 6 * 1024 + 10)) # unlocked, empty on the layer: band stays toward transparent
	var c := s.active_layer().get_chunk(Vector2i(5, 6))
	assert_eq(c.weights_at(0, 128)[c.slot_of(ChunkData.TRANSPARENT)], 1.0)
	assert_true(s.undo())
	assert_false(s.world.is_unlocked(Vector2i(4, 6)))


func test_trait_complet_et_annulation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	s.stroke_to(Vector2(6600, 6600))
	assert_true(s.is_busy())
	s.process_stroke()
	s.end_stroke()
	assert_false(s.is_busy())
	assert_false(s.active_layer().get_chunk(Vector2i(6, 6)).is_blank())
	assert_eq(s.history._undo[-1].label(), "Peindre (herbe)")
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 0) # the implicit "Calque 1" is undone with the stroke


func test_occupe_pendant_un_remplissage():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	s.process_fill(100)
	assert_true(s.is_busy())
	assert_eq(s.save(), ERR_BUSY)
	assert_false(s.undo())
	assert_false(s.unlock_at(Vector2(10, 10)))
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	s.cancel_fill()
	assert_false(s.is_busy())
	assert_eq(s.world.layers.size(), 0) # the implicit layer creation is cancelled too
	assert_false(s.history.can_undo())


func test_remplissage_complet_une_etape():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "sable"), 0.5)
	while not s.process_fill(1000000):
		pass
	assert_false(s.is_busy())
	assert_eq(s.fill_progress(), 1.0)
	assert_eq(s.history._undo[-1].label(), "Remplir (sable)")
	assert_eq(s.active_layer().get_chunk(Vector2i(9, 9)).palette, PackedStringArray(["sable"]))


func test_notice_palette_pleine():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var l := LayerData.new(s.world, s.world.new_layer_id(), "A")
	s.world.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	s.set_active_layer(l.id)
	for id in ["a", "b", "c", "d", "e", "f", "g"]:
		l.ensure_chunk(Vector2i(6, 6)).ensure_slot(id)
	var got := []
	s.notice.connect(func(t): got.append(t))
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	s.stroke_to(Vector2(6600, 6600))
	s.stroke_to(Vector2(6700, 6600))
	s.end_stroke()
	assert_eq(got, [WorldSession.MSG_PALETTE_FULL])


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	return s


func test_premier_trait_cree_calque_1_et_sannule_en_une_fois():
	var s := _session()
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	s.stroke_to(Vector2(6600, 6600))
	s.end_stroke()
	assert_eq(s.world.layers.size(), 1)
	assert_eq(s.world.layers[0].name, "Calque 1")
	assert_eq(s.active_layer_id, s.world.layers[0].id)
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 0)
	assert_eq(s.active_layer_id, -1)
	assert_false(s.history.can_undo())
	assert_true(s.redo())
	assert_eq(s.active_layer().name, "Calque 1")


func test_calque_cache_ou_verrouille_refuse_avec_message():
	var s := _session()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	s.end_stroke()
	s.active_layer().visible = false
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	assert_false(s.is_busy())
	s.active_layer().visible = true
	s.active_layer().locked = true
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	assert_false(s.is_busy())
	assert_false(s.generate_at(Vector2(6600, 6600)))
	assert_eq(notices, ["Ce calque est caché.", "Ce calque est verrouillé.", "Ce calque est verrouillé."])
