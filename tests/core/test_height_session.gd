extends TestCase
## Painting raises the ground, the water tool digs it (ADR-0022 §2 and §8).

const P := Vector2(7000, 7000)


func _ocean() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _land() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.add_layer("A")
	return s


func _paint(s: WorldSession, p: Vector2, seconds: float, size := 300.0) -> void:
	s.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", size, 1.0, 1.0))
	s.stroke_to(p)
	for i in roundi(seconds * 10.0):
		s.hold_stroke(0.1)
	s.end_stroke()


func _rock(s: WorldSession, p: Vector2) -> bool:
	var it := DecorItem.new()
	it.type_id = "rocher"
	return s.place_decor(it, p)


func test_pinceau_de_sol_fait_monter_l_ocean():
	var s := _ocean()
	assert_true(HeightMath.is_water(s.world, P))
	_paint(s, P, 0.5)
	var low := HeightMath.at(s.world, P)
	assert_true(low > HeightMath.OCEAN and low < HeightMath.SEA, "hauteur %f" % low)
	_paint(s, P, 2.0)
	assert_true(HeightMath.at(s.world, P) >= HeightMath.FULL)


func test_vitesse_de_montee():
	var out := []
	for speed in 3:
		var s := _ocean()
		var st := BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 300.0, 1.0, 1.0)
		st.rise_speed = speed
		s.begin_stroke(st)
		s.stroke_to(P)
		for i in 5:
			s.hold_stroke(0.1)
		s.end_stroke()
		out.append(HeightMath.at(s.world, P))
	assert_true(out[0] < out[1] and out[1] < out[2], "hauteurs %s" % [out])


func test_gommer_adoucir_et_details_ne_font_rien_monter():
	for st in [BrushSettings.of(GroundBrush.Mode.PAINT, ChunkData.TRANSPARENT, 300.0, 1.0, 1.0),
			BrushSettings.of(GroundBrush.Mode.SMOOTH, "herbe", 300.0, 1.0, 1.0),
			BrushSettings.of(GroundBrush.Mode.PAINT, "", 300.0, 1.0, 1.0)]:
		var s := _ocean()
		s.begin_stroke(st)
		s.stroke_to(P)
		for i in 5:
			s.hold_stroke(0.1)
		s.end_stroke()
		assert_almost_eq(HeightMath.at(s.world, P), float(HeightMath.OCEAN))


func test_repeindre_la_terre_ferme_ne_touche_pas_la_hauteur():
	var s := _land()
	var before := s.world.get_height(Vector2i(6, 6)).bytes()
	_paint(s, P, 1.0)
	assert_true(s.world.get_height(Vector2i(6, 6)).bytes() == before)


func test_creuser_fait_descendre_sans_calque():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	dig(s, [P], 300)
	assert_true(HeightMath.is_water(s.world, P))
	assert_true(s.world.layers.is_empty())


func test_decor_noye_retire_au_lacher_et_rendu_par_annuler():
	var s := _land()
	assert_true(_rock(s, P))
	assert_true(_rock(s, P + Vector2(400, 0)))
	dig(s, [P], 300)
	assert_eq(s.active_layer().decor.count(), 1)
	assert_true(s.undo())
	assert_eq(s.active_layer().decor.count(), 2)
	assert_false(HeightMath.is_water(s.world, P))


func test_un_coup_de_sol_une_etape_d_annulation():
	var s := _ocean()
	var sol := s.active_layer()
	_paint(s, P, 2.0)
	assert_not_null(sol.get_chunk(Vector2i(6, 6)))
	assert_true(s.undo())
	assert_false(s.history.can_undo())
	assert_almost_eq(HeightMath.at(s.world, P), float(HeightMath.OCEAN))
	assert_true(s.redo())
	assert_true(HeightMath.at(s.world, P) >= HeightMath.FULL)


func test_creuser_sur_un_bloc_verrouille_ne_fait_rien():
	var s := _land()
	dig(s, [Vector2(5600, 7000)], 200)
	assert_false(s.history.undo_label() == "Creuser l'eau")


func test_pendant_un_coup_rien_d_autre_ne_commence():
	var s := _land()
	s.begin_dig(200, 1)
	assert_true(s.is_busy())
	s.end_dig()
	assert_false(s.is_busy())
