extends TestCase


func _s() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _paint(s: WorldSession, id: String, x: float, y := 6600.0) -> void:
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, id, 128.0, 1.0, 1.0))
	s.stroke_to(Vector2(x, y))
	s.end_stroke()


func _names(s: WorldSession) -> Array:
	return s.world.layers.map(func(l): return l.name)


func test_ajout_au_dessus_de_lactif_et_noms():
	var s := _s()
	var a := s.add_layer()
	var b := s.add_layer()
	assert_eq(_names(s), ["Calque 1", "Calque 2"])
	assert_eq(s.active_layer_id, b)
	s.set_active_layer(a)
	var c := s.add_layer()
	assert_eq(s.world.layer_index(c), 1)
	assert_eq(s.history._undo[-1].label(), "Nouveau calque")
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 2)


func test_supprimer_lactif_puis_annuler_restaure_tout():
	var s := _s()
	s.add_layer()
	_paint(s, "herbe", 6600)
	var l := s.active_layer()
	l.opacity = 0.4
	var avant := l.get_chunk(Vector2i(6, 6)).read_bytes()
	assert_true(s.delete_layer(l.id))
	assert_eq(s.active_layer_id, -1)
	assert_eq(s.history._undo[-1].label(), "Supprimer « Calque 1 »")
	assert_true(s.undo())
	assert_eq(s.world.layers[0], l)
	assert_eq(l.opacity, 0.4)
	assert_eq(l.get_chunk(Vector2i(6, 6)).read_bytes(), avant)


func test_supprimer_lactif_choisit_celui_du_dessous():
	var s := _s()
	var a := s.add_layer()
	var b := s.add_layer()
	var c := s.add_layer()
	s.set_active_layer(b)
	assert_true(s.delete_layer(b))
	assert_eq(s.active_layer_id, a)
	s.set_active_layer(a)
	assert_true(s.delete_layer(a))
	assert_eq(s.active_layer_id, c)


func test_dupliquer_place_la_copie_au_dessus():
	var s := _s()
	var a := s.add_layer("Sol")
	_paint(s, "herbe", 6600)
	s.add_layer()
	var d := s.duplicate_layer(a)
	assert_eq(s.world.layer_index(d), 1)
	assert_eq(s.world.layer_by_id(d).name, "Sol (copie)")
	assert_eq(s.active_layer_id, d)
	assert_true(s.world.layer_by_id(d).get_chunk(Vector2i(6, 6)).is_equal(s.world.layer_by_id(a).get_chunk(Vector2i(6, 6))))


func test_fusion_vers_le_bas_et_annulation():
	var s := _s()
	var bas := s.add_layer()
	_paint(s, "herbe", 6600)
	var haut := s.add_layer()
	_paint(s, "terre", 6650)
	s.preview_layer_opacity(bas, 0.8)
	var octets_bas := s.world.layer_by_id(bas).get_chunk(Vector2i(6, 6)).read_bytes()
	var avant := LayerMath.composite(s.world, Vector2i(6, 6))
	assert_true(s.merge_layer_down(haut))
	assert_eq(s.world.layers.size(), 1)
	assert_eq(s.history._undo[-1].label(), "Fusionner « Calque 2 » vers le bas")
	var fusion := s.world.layer_by_id(bas)
	assert_eq(fusion.opacity, 1.0)
	assert_true(fusion.get_chunk(Vector2i(6, 6)).slot_of("terre") >= 0)
	var apres := LayerMath.composite(s.world, Vector2i(6, 6))
	for id in ["vierge", "herbe", "terre"]:
		var i: int = avant.palette.find(id)
		var j: int = apres.palette.find(id)
		assert_true(absi(avant.bytes[0][i] - apres.bytes[0][j]) <= 2, id)
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 2)
	assert_eq(s.world.layer_by_id(bas).opacity, 0.8)
	assert_eq(s.world.layer_by_id(bas).get_chunk(Vector2i(6, 6)).read_bytes(), octets_bas)
	assert_eq(s.active_layer_id, bas) # still exists: the active layer does not change


func test_verrou_bloque_suppression_et_fusion_mais_pas_le_deplacement():
	var s := _s()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	var a := s.add_layer()
	var b := s.add_layer()
	s.set_layer_locked(a, true)
	assert_false(s.delete_layer(a))
	assert_false(s.merge_layer_down(b))
	assert_true(s.move_layer(a, 1))
	assert_eq(s.world.layer_index(a), 1)
	assert_eq(notices, ["Ce calque est verrouillé.", "Ce calque est verrouillé."])


func test_dossier_contigu_et_suppression_du_dossier_garde_les_calques():
	var s := _s()
	var a := s.add_layer()
	var b := s.add_layer()
	var c := s.add_layer()
	var f := s.add_folder()
	assert_eq(s.world.folder_by_id(f).name, "Dossier 1")
	assert_true(s.move_layer(a, 0, f))
	assert_true(s.move_layer(c, 0, f))
	var idx := [s.world.layer_index(a), s.world.layer_index(c)]
	idx.sort()
	assert_eq(idx[1] - idx[0], 1)
	assert_true(s.world.layer_index(b) > idx[1] or s.world.layer_index(b) < idx[0])
	assert_true(s.delete_folder(f))
	assert_eq(s.world.layers.size(), 3)
	assert_eq(s.world.layer_by_id(a).folder_id, -1)
	assert_true(s.undo())
	assert_eq(s.world.layer_by_id(a).folder_id, f)


func test_reglages_de_calque_et_libelles():
	var s := _s()
	var a := s.add_layer()
	assert_true(s.rename_layer(a, "Prairie"))
	assert_true(s.set_layer_visible(a, false))
	assert_eq(s.history._undo[-1].label(), "Cacher « Prairie »")
	assert_true(s.set_layer_locked(a, true))
	assert_eq(s.history._undo[-1].label(), "Verrouiller « Prairie »")
	assert_true(s.undo())
	assert_true(s.undo())
	assert_true(s.world.layer_by_id(a).visible)
	assert_true(s.undo())
	assert_eq(s.world.layer_by_id(a).name, "Calque 1")


func test_dossier_cache_et_verrouille():
	var s := _s()
	var a := s.add_layer()
	var f := s.add_folder()
	s.move_layer(a, 0, f)
	assert_true(s.set_folder_visible(f, false))
	assert_false(s.world.layer_visible(s.world.layer_by_id(a)))
	assert_eq(s.history._undo[-1].label(), "Cacher le dossier « Dossier 1 »")
	s.set_folder_collapsed(f, true)
	assert_true(s.undo())
	assert_true(s.world.folder_by_id(f).visible)
	assert_true(s.world.folder_by_id(f).collapsed) # display state, not undone
	assert_true(s.set_folder_locked(f, true))
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	s.set_active_layer(a)
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0))
	assert_false(s.is_busy())
	assert_eq(notices, ["Ce calque est verrouillé."])


func test_opacite_apercu_puis_une_seule_etape():
	var s := _s()
	var a := s.add_layer()
	s.preview_layer_opacity(a, 0.7)
	s.preview_layer_opacity(a, 0.3)
	assert_true(s.set_layer_opacity(a, 0.3, 1.0))
	assert_eq(s.history._undo[-1].label(), "Opacité de « Calque 1 »")
	assert_true(s.undo())
	assert_eq(s.world.layer_by_id(a).opacity, 1.0)
	assert_true(s.undo()) # undoes the layer creation
	assert_eq(s.world.layers.size(), 0)


func test_fusion_refusee_au_dela_de_8_types():
	var s := _s()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	s.add_layer()
	var xs := [6200.0, 6350.0, 6500.0, 6650.0, 6800.0]
	for i in 5:
		_paint(s, "t%d" % (i + 1), xs[i])
	var haut := s.add_layer()
	for i in 4:
		_paint(s, "t%d" % (i + 6), xs[i], 6900.0)
	var steps := s.history._undo.size()
	assert_false(s.merge_layer_down(haut))
	assert_eq(notices, [WorldSession.MSG_MERGE_TOO_MANY])
	assert_eq(s.history._undo.size(), steps)
	assert_eq(s.world.layers.size(), 2)


func test_fusion_refusee_si_un_calque_est_cache():
	var s := _s()
	var bas := s.add_layer()
	_paint(s, "herbe", 6600)
	var haut := s.add_layer()
	_paint(s, "terre", 6650)
	var notices: Array[String] = []
	s.notice.connect(func(t): notices.append(t))
	s.set_layer_visible(haut, false)
	assert_false(s.merge_layer_down(haut)) # its hidden paint would appear
	s.set_layer_visible(haut, true)
	s.set_layer_visible(bas, false)
	assert_false(s.merge_layer_down(haut)) # its visible paint would disappear
	assert_eq(s.world.layers.size(), 2)
	assert_eq(notices, [WorldSession.MSG_MERGE_HIDDEN, WorldSession.MSG_MERGE_HIDDEN])


func test_fusion_dun_calque_seul_present_rapide_et_exacte():
	var s := _s()
	var bas := s.add_layer()
	var haut := s.add_layer()
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe"), 0.5)
	while not s.process_fill(1_000_000):
		pass
	_paint(s, "terre", 6650)
	var avant := s.world.layer_by_id(haut).get_chunk(Vector2i(6, 6))
	var poids: Array = [avant.weights_at(10, 10), avant.weights_at(150, 150)]
	var t0 := Time.get_ticks_msec()
	assert_true(s.merge_layer_down(haut))
	assert_true(Time.get_ticks_msec() - t0 < 600) # 16 chunks present on the upper layer only
	var ch := s.world.layer_by_id(bas).get_chunk(Vector2i(6, 6))
	assert_eq(ch.weights_at(10, 10)[ch.slot_of("herbe")], poids[0][avant.slot_of("herbe")])
	assert_eq(ch.weights_at(150, 150)[ch.slot_of("terre")], poids[1][avant.slot_of("terre")])


func test_fusion_garde_les_types_des_bords_voisins():
	var s := _s()
	var bas := s.add_layer()
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "herbe"), 0.5)
	while not s.process_fill(1_000_000):
		pass
	var haut := s.add_layer()
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "terre", 96.0, 1.0, 1.0))
	s.stroke_to(Vector2(7 * 1024 - 48, 6600)) # reaches the right edge of (6, 6), not (7, 6)
	s.end_stroke()
	assert_true(s.world.layer_by_id(haut).get_chunk(Vector2i(7, 6)).slot_of("terre") >= 0) # shared slot
	assert_true(s.merge_layer_down(haut))
	var voisin := s.world.layer_by_id(bas).get_chunk(Vector2i(7, 6))
	assert_true(voisin.slot_of("terre") >= 0) # the merged neighbour still carries the edge type (ADR-0012)


func test_fusion_de_calques_qui_se_recouvrent_sur_16_blocs_en_moins_d_une_seconde():
	var s := _s()
	var bas := s.add_layer()
	var settings := BrushSettings.of(GroundBrush.Mode.PAINT, "herbe")
	s.start_fill(Vector2(6600, 6600), settings, 0.5)
	while not s.process_fill(1_000_000):
		pass
	var haut := s.add_layer()
	s.start_fill(Vector2(6600, 6600), BrushSettings.of(GroundBrush.Mode.PAINT, "terre"), 0.5)
	while not s.process_fill(1_000_000):
		pass
	s.preview_layer_opacity(haut, 0.6) # every texel of both layers takes part
	var avant := LayerMath.composite(s.world, Vector2i(8, 8))
	var t0 := Time.get_ticks_msec()
	assert_true(s.merge_layer_down(haut))
	assert_true(Time.get_ticks_msec() - t0 < 1000)
	var apres := LayerMath.composite(s.world, Vector2i(8, 8))
	for id in ["herbe", "terre"]:
		var i: int = avant.palette.find(id)
		var j: int = apres.palette.find(id)
		assert_true(absi(avant.bytes[0][(77 * 256 + 3) * 4 + i] - apres.bytes[0][(77 * 256 + 3) * 4 + j]) <= 2, id)


func test_fusion_refusee_au_dela_de_8_sortes_de_details():
	var s := _s()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	for kinds in [["petites_herbes", "fleurs", "herbes_seches", "mousse", "racines"], ["cailloux", "galets", "blocs", "feuilles"]]:
		s.add_layer()
		var b := BrushSettings.of(GroundBrush.Mode.PAINT, "", 128.0, 1.0, 1.0)
		b.detail_ids = PackedStringArray(kinds)
		s.begin_stroke(b)
		s.stroke_to(Vector2(6600, 6600))
		s.end_stroke()
	assert_false(s.merge_layer_down(s.active_layer_id))
	assert_eq(notices, [WorldSession.MSG_MERGE_TOO_MANY_DETAILS])
	assert_eq(s.world.layers.size(), 2)
