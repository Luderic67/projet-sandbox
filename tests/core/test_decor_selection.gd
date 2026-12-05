extends TestCase


const MID := Vector2(8.5, 8.5) * 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.decor_seed(7)
	s.add_layer("A")
	return s


## Places an oak (rayon 26) at pos and returns its id.
func _put(s: WorldSession, pos: Vector2, type_id := "chene") -> int:
	var it := DecorItem.new()
	it.type_id = type_id
	assert_true(s.place_decor(it, pos))
	var ids := s.active_layer().decor.ids()
	return ids[ids.size() - 1]


func _item(s: WorldSession, id: int) -> DecorItem:
	return s.active_layer().decor.get_item(id)


func _steps(s: WorldSession) -> int:
	return s.history._undo.size()


func test_clic_prend_celui_de_devant_et_maj_ajoute_ou_retire():
	var s := _session()
	var a := _put(s, MID)
	var b := _put(s, MID + Vector2(10, 10))
	var changes := [0]
	s.selection_changed.connect(func(): changes[0] += 1)
	s.select_at(MID + Vector2(5, 5), false)
	assert_eq(s.selection, PackedInt32Array([b]), "le pied le plus bas passe devant")
	s.select_at(MID + Vector2(-20, -5), true)
	assert_eq(s.selection, PackedInt32Array([b, a]))
	s.select_at(MID + Vector2(-20, -5), true)
	assert_eq(s.selection, PackedInt32Array([b]))
	s.select_at(MID + Vector2(400, 400), false)
	assert_eq(s.selection, PackedInt32Array())
	assert_eq(changes[0], 4)


func test_rectangle_prend_les_pieds_qu_il_contient():
	var s := _session()
	var a := _put(s, MID)
	var b := _put(s, MID + Vector2(100, 0))
	var c := _put(s, MID + Vector2(300, 0))
	s.select_rect(Rect2(MID + Vector2(150, 10), Vector2(-160, -20)), false)
	var sel := Array(s.selection)
	sel.sort()
	assert_eq(sel, [a, b], "rectangle tracé vers le haut à gauche")
	s.select_rect(Rect2(MID + Vector2(290, -10), Vector2(20, 20)), true)
	sel = Array(s.selection)
	sel.sort()
	assert_eq(sel, [a, b, c])
	s.select_rect(Rect2(MID + Vector2(290, -10), Vector2(20, 20)), false)
	assert_eq(s.selection, PackedInt32Array([c]))


func test_deplacer_puis_annuler():
	var s := _session()
	var a := _put(s, MID)
	var b := _put(s, MID + Vector2(100, 0))
	s.select_rect(Rect2(MID - Vector2(10, 10), Vector2(120, 20)), false)
	var steps := _steps(s)
	s.begin_move()
	s.preview_move(Vector2(30, 0))
	assert_eq(_item(s, a).pos, MID + Vector2(30, 0), "montré en direct")
	s.preview_move(Vector2(50, 10))
	assert_true(s.end_move())
	assert_eq(_item(s, a).pos, MID + Vector2(50, 10))
	assert_eq(_item(s, b).pos, MID + Vector2(150, 10))
	assert_eq(_steps(s), steps + 1, "une seule étape")
	assert_eq(s.active_layer().decor.in_rect(Rect2(MID + Vector2(40, 0), Vector2(20, 20))).size(), 1)
	assert_true(s.undo())
	assert_eq(_item(s, a).pos, MID)
	assert_eq(_item(s, b).pos, MID + Vector2(100, 0))


func test_deplacement_nul_ne_fait_pas_d_etape():
	var s := _session()
	_put(s, MID)
	s.select_at(MID, false)
	var steps := _steps(s)
	s.begin_move()
	s.preview_move(Vector2.ZERO)
	assert_false(s.end_move())
	assert_eq(_steps(s), steps)


func test_deplacement_vers_bloc_verrouille_refuse_en_bloc():
	var s := _session()
	var a := _put(s, MID)
	var b := _put(s, MID + Vector2(100, 0))
	s.select_rect(Rect2(MID - Vector2(10, 10), Vector2(120, 20)), false)
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	var steps := _steps(s)
	s.begin_move()
	s.preview_move(Vector2(100, 100) - MID)
	s.preview_move(Vector2(110, 100) - MID)
	assert_false(s.end_move())
	assert_eq(_item(s, a).pos, MID)
	assert_eq(_item(s, b).pos, MID + Vector2(100, 0))
	assert_eq(notices, [WorldSession.MSG_DECOR_LOCKED], "un seul avertissement")
	assert_eq(_steps(s), steps)


func test_recolorer_garde_l_ecart():
	var s := _session()
	var it := DecorItem.new()
	it.type_id = "chene"
	it.ecart = Vector3(0.01, 0.1, -0.05)
	s.place_decor(it, MID)
	var id := s.active_layer().decor.ids()[0]
	s.select_at(MID, false)
	assert_true(s.recolor_selection(Color.RED, false))
	assert_eq(_item(s, id).couleur, Color.RED)
	assert_false(_item(s, id).naturelle)
	assert_eq(_item(s, id).ecart, Vector3(0.01, 0.1, -0.05))
	assert_true(s.recolor_selection(Color.WHITE, true))
	assert_true(_item(s, id).naturelle)
	var natural := s.decor_registry.get_def("chene").couleur
	assert_eq(_item(s, id).final_color(natural), it.final_color(natural), "rend la couleur du type, écart compris")
	assert_eq(_item(s, id).ecart, Vector3(0.01, 0.1, -0.05))
	assert_true(s.undo())
	assert_false(_item(s, id).naturelle)


func test_rotation_garde_les_positions():
	var s := _session()
	var a := _put(s, MID)
	var b := _put(s, MID + Vector2(100, 0))
	s.select_rect(Rect2(MID - Vector2(10, 10), Vector2(120, 20)), false)
	var angle_b := _item(s, b).angle
	assert_true(s.rotate_selection(15.0))
	assert_almost_eq(_item(s, a).angle, deg_to_rad(15.0), "angle de a")
	assert_almost_eq(_item(s, b).angle, angle_b + deg_to_rad(15.0), "angle de b")
	assert_eq(_item(s, a).pos, MID)
	assert_eq(_item(s, b).pos, MID + Vector2(100, 0))
	assert_true(s.rotate_selection(-30.0))
	assert_almost_eq(_item(s, a).angle, TAU - deg_to_rad(15.0), "angle ramené sur un tour")


func test_taille_bornee_a_4():
	var s := _session()
	var it := DecorItem.new()
	it.type_id = "rocher"
	it.taille = 3.8
	s.place_decor(it, MID)
	var id := s.active_layer().decor.ids()[0]
	s.select_at(MID, false)
	assert_true(s.scale_selection(1.1))
	assert_almost_eq(_item(s, id).taille, 4.0, "bornée")
	var steps := _steps(s)
	assert_false(s.scale_selection(1.1), "déjà au maximum")
	assert_eq(_steps(s), steps)
	assert_true(s.scale_selection(1.0 / 1.1))
	assert_almost_eq(_item(s, id).taille, 4.0 / 1.1, "réduite")


func test_supprimer_puis_annuler():
	var s := _session()
	var a := _put(s, MID)
	var b := _put(s, MID + Vector2(100, 0))
	s.select_at(MID, false)
	assert_true(s.delete_selection())
	assert_false(s.active_layer().decor.has(a))
	assert_true(s.active_layer().decor.has(b))
	assert_eq(s.selection, PackedInt32Array())
	assert_false(s.delete_selection(), "rien de sélectionné")
	assert_true(s.undo())
	assert_true(s.active_layer().decor.has(a))


func test_selection_videe_par_calque_verrou_et_annulation():
	var s := _session()
	var first := s.active_layer_id
	_put(s, MID)
	s.select_at(MID, false)
	assert_eq(s.selection.size(), 1)
	var other := s.add_layer("B")
	assert_eq(s.selection, PackedInt32Array(), "changement de calque actif")
	s.set_active_layer(first)
	s.select_at(MID, false)
	s.set_layer_locked(first, true)
	assert_eq(s.selection, PackedInt32Array(), "calque verrouillé")
	s.select_at(MID, false)
	assert_eq(s.selection, PackedInt32Array(), "rien ne se sélectionne sur un calque verrouillé")
	s.set_layer_locked(first, false)
	s.select_at(MID, false)
	s.set_layer_visible(first, false)
	assert_eq(s.selection, PackedInt32Array(), "calque caché")
	s.set_layer_visible(first, true)
	s.select_at(MID, false)
	assert_true(s.undo())
	assert_eq(s.selection, PackedInt32Array(), "annulation")
	s.select_at(MID, false)
	assert_true(s.redo())
	assert_eq(s.selection, PackedInt32Array(), "rétablissement")
	assert_true(other >= 0)
