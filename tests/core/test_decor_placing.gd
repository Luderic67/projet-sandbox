extends TestCase


const MID := Vector2(8.5, 8.5) * 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.decor_seed(7)
	return s


func _registry() -> DecorTypeRegistry:
	var r := DecorTypeRegistry.new()
	r.load_from_file(DecorTypeRegistry.DEFAULT_PATH)
	return r


func test_proportions_respectees():
	var r := _registry()
	var settings := DecorSettings.of(PackedStringArray(["chene", "rocher"]))
	settings.choices[0]["proportion"] = 3.0
	settings.choices[1]["proportion"] = 1.0
	var picker := DecorPicker.new(5)
	var oaks := 0
	for i in 2000:
		if picker.next(settings, r).type_id == "chene":
			oaks += 1
	assert_almost_eq(oaks / 2000.0, 0.75, "proportion de chênes", 0.04)


func test_variation_nulle_et_maximale():
	var r := _registry()
	var settings := DecorSettings.of(PackedStringArray(["chene"]))
	settings.variation = 0.0
	var picker := DecorPicker.new(3)
	for i in 50:
		assert_eq(picker.next(settings, r).ecart, Vector3.ZERO)
	settings.variation = 1.0
	var seen_big := false
	for i in 300:
		var e := picker.next(settings, r).ecart
		assert_true(absf(e.x) <= 0.04 + 1e-6 and absf(e.y) <= 0.25 + 1e-6 and absf(e.z) <= 0.20 + 1e-6, str(e))
		seen_big = seen_big or absf(e.y) > 0.15
	assert_true(seen_big, "la variation 1 donne des écarts marqués")


func test_taille_forme_et_couleur_tirees():
	var r := _registry()
	var settings := DecorSettings.of(PackedStringArray(["sapin"]))
	settings.taille = 1.5
	settings.choices[0]["couleur"] = Color.ORANGE
	settings.choices[0]["naturelle"] = false
	var picker := DecorPicker.new(9)
	var formes := {}
	for i in 200:
		var it := picker.next(settings, r)
		assert_true(it.taille >= 1.5 * 0.88 - 1e-6 and it.taille <= 1.5 * 1.12 + 1e-6, str(it.taille))
		assert_true(it.forme >= 0 and it.forme < 3)
		assert_true(it.angle >= 0.0 and it.angle < TAU)
		assert_false(it.naturelle)
		assert_eq(it.couleur, Color.ORANGE)
		assert_eq(it.id, -1)
		formes[it.forme] = true
	assert_eq(formes.size(), 3)


func test_aucun_type_coche():
	var r := _registry()
	assert_null(DecorPicker.new(1).next(DecorSettings.of(PackedStringArray()), r))
	var s := _session()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	assert_null(s.next_decor(DecorSettings.of(PackedStringArray())))
	assert_eq(notices, [WorldSession.MSG_NO_DECOR_TYPE])


func test_poser_annuler_retablir():
	var s := _session()
	s.add_layer("A")
	var it := s.next_decor(DecorSettings.of(PackedStringArray(["chene"])))
	assert_true(s.place_decor(it, MID))
	var l := s.active_layer()
	assert_eq(l.decor.count(), 1)
	var placed: DecorItem = l.decor.all()[0]
	assert_eq(placed.pos, MID)
	assert_true(placed.id > 0)
	assert_eq(s.history._undo[-1].label(), "Poser (Chêne)")
	assert_true(s.undo())
	assert_eq(l.decor.count(), 0)
	assert_true(s.redo())
	assert_eq(l.decor.count(), 1)
	assert_true(l.decor.get_item(placed.id).is_equal(placed))
	# The template is not kept by the layer: placing it again gives another element.
	assert_true(s.place_decor(it, MID + Vector2(5, 0)))
	assert_eq(l.decor.count(), 2)


func test_sans_calque_cree_calque_1_en_une_etape():
	var s := _session()
	assert_eq(s.world.layers.size(), 0)
	assert_true(s.place_decor(s.next_decor(DecorSettings.of(PackedStringArray(["rocher"]))), MID))
	assert_eq(s.world.layers.size(), 1)
	assert_eq(s.world.layers[0].name, "Calque 1")
	assert_eq(s.world.layers[0].decor.count(), 1)
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 0)
	assert_false(s.history.can_undo())


func test_calque_cache_ou_verrouille_refuse():
	var s := _session()
	var id := s.add_layer("A")
	s.set_layer_visible(id, false)
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	var it := s.next_decor(DecorSettings.of(PackedStringArray(["chene"])))
	assert_false(s.place_decor(it, MID))
	assert_eq(notices, [WorldSession.MSG_LAYER_HIDDEN])
	s.set_layer_visible(id, true)
	s.set_layer_locked(id, true)
	assert_false(s.place_decor(it, MID))
	assert_eq(notices[-1], WorldSession.MSG_LAYER_LOCKED)
	assert_eq(s.active_layer().decor.count(), 0)


func test_bloc_verrouille_refuse():
	var s := _session()
	s.add_layer("A")
	var steps := s.history._undo.size()
	assert_false(s.place_decor(s.next_decor(DecorSettings.of(PackedStringArray(["chene"]))), Vector2(100, 100)))
	assert_eq(s.active_layer().decor.count(), 0)
	assert_eq(s.history._undo.size(), steps)


func test_commande_garde_des_copies():
	var l := layer_world()
	var a := DecorItem.new()
	a.id = 1
	a.type_id = "buisson"
	a.pos = MID
	var cmd := DecorEditCommand.new(l, "Poser", [] as Array[DecorItem], [a.copy()] as Array[DecorItem])
	cmd.apply()
	a.pos = Vector2.ZERO # the command does not share the element
	assert_eq(l.decor.get_item(1).pos, MID)
	var moved := l.decor.get_item(1).copy()
	moved.pos = MID + Vector2(10, 0)
	var move := DecorEditCommand.new(l, "Déplacer", [l.decor.get_item(1).copy()] as Array[DecorItem], [moved] as Array[DecorItem])
	move.apply()
	assert_eq(l.decor.get_item(1).pos, MID + Vector2(10, 0))
	move.revert()
	assert_eq(l.decor.get_item(1).pos, MID)
	cmd.revert()
	assert_eq(l.decor.count(), 0)
	assert_eq(cmd.memory_cost(), 160)
