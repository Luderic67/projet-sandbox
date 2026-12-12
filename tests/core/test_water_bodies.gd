extends TestCase
## The bodies of water and what the player chooses for them (ADR-0022 §4).

const P := Vector2(7600, 7600)


func _session(template := WorldSession.Template.TERRE) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", template)
	return s


func _raise(s: WorldSession, points: Array, size: float) -> void:
	if s.active_layer() == null:
		s.add_layer("A")
	var st := BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", size, 1.0, 1.0)
	st.rise_speed = 2
	s.begin_stroke(st)
	for p in points:
		s.stroke_to(p)
		for i in 15:
			s.hold_stroke(0.1)
	s.end_stroke()


func test_ocean_de_depart_une_seule_etendue_mer():
	var s := _session(WorldSession.Template.VIERGE)
	assert_eq(s.water_bodies.body_count(), 1)
	var id := s.water_body_at(Vector2(6200, 6200))
	assert_eq(s.water_bodies.type_of(id), "mer")
	assert_eq(s.water_bodies.colour_of(id), s.water_catalog.default_colour("mer"))
	assert_eq(s.water_body_at(Island.centre()), -1)
	assert_eq(s.water_body_at(Vector2(100, 100)), -1) # locked


func test_lac_creuse_puis_relie_a_la_mer():
	var s := _session()
	dig(s, [P], 300)
	var id := s.water_body_at(P)
	assert_eq(s.water_bodies.type_of(id), "lac")
	dig(s, [P, Vector2(7600, 6150)], 300)
	assert_eq(s.water_bodies.type_of(s.water_body_at(P)), "mer")


func test_lac_a_cheval_sur_quatre_blocs_une_seule_etendue():
	var s := _session()
	dig(s, [Vector2(7168, 7168)], 400)
	assert_eq(s.water_bodies.body_count(), 1)
	for d in [Vector2(-40, -40), Vector2(40, -40), Vector2(-40, 40), Vector2(40, 40)]:
		assert_eq(s.water_body_at(Vector2(7168, 7168) + d), 0)


func test_deux_lacs_separes_deux_etendues():
	var s := _session()
	dig(s, [P], 250)
	dig(s, [P + Vector2(600, 0)], 250)
	assert_eq(s.water_bodies.body_count(), 2)
	assert_true(s.water_body_at(P) != s.water_body_at(P + Vector2(600, 0)))


func test_choisir_marais_change_toute_l_etendue_et_s_annule():
	var s := _session()
	dig(s, [P, P + Vector2(300, 0)], 250)
	assert_true(s.set_water_type(P, "marais"))
	var id := s.water_body_at(P + Vector2(300, 0))
	assert_eq(s.water_bodies.type_of(id), "marais")
	assert_eq(s.water_bodies.colour_of(id), s.water_catalog.default_colour("marais"))
	assert_false(s.set_water_type(P, "marais")) # nothing to do
	assert_false(s.set_water_type(P + Vector2(0, 900), "marais")) # on the land
	assert_true(s.undo())
	assert_eq(s.water_bodies.type_of(id), "lac")
	assert_true(s.redo())
	assert_eq(s.water_bodies.type_of(id), "marais")


func test_couleur_choisie_reste_en_changeant_de_type():
	var s := _session()
	dig(s, [P], 250)
	s.set_water_colour(P, "eau_sale")
	s.set_water_type(P, "marais")
	assert_eq(s.water_bodies.colour_of(s.water_body_at(P)), "eau_sale")
	assert_eq(s.world.water_choices.size(), 1)


func test_retoucher_les_rives_garde_le_marais():
	var s := _session()
	dig(s, [P], 300)
	s.set_water_type(P, "marais")
	dig(s, [P + Vector2(130, 0)], 250)
	assert_eq(s.water_bodies.type_of(s.water_body_at(P + Vector2(130, 0))), "marais")
	_raise(s, [P], 120) # the anchor is now on the land
	assert_eq(s.water_body_at(P), -1)
	assert_eq(s.water_bodies.type_of(s.water_body_at(P + Vector2(150, 0))), "marais")


func test_deux_eaux_qui_se_rejoignent_prennent_le_choix_de_la_plus_grande():
	var s := _session()
	dig(s, [P], 450)
	var small := P + Vector2(600, 0)
	dig(s, [small], 200)
	s.set_water_type(P, "lac")
	s.set_water_colour(P, "eau_calme")
	s.set_water_type(small, "marais")
	dig(s, [P, small], 150)
	assert_eq(s.water_bodies.body_count(), 1)
	assert_eq(s.water_bodies.type_of(0), "lac")
	assert_eq(s.water_bodies.colour_of(0), "eau_calme")
	assert_eq(s.world.water_choices.size(), 1)
	assert_true(s.undo())
	assert_eq(s.water_bodies.type_of(s.water_body_at(small)), "marais")
	assert_eq(s.world.water_choices.size(), 2)


func test_eau_coupee_en_deux_garde_son_choix_des_deux_cotes():
	var s := _session()
	var far := P + Vector2(600, 0)
	dig(s, [P, far], 250)
	s.set_water_type(P, "marais")
	_raise(s, [P + Vector2(300, -150), P + Vector2(300, 0), P + Vector2(300, 150)], 260)
	assert_true(s.water_body_at(P) != s.water_body_at(far))
	assert_eq(s.water_bodies.type_of(s.water_body_at(P)), "marais")
	assert_eq(s.water_bodies.type_of(s.water_body_at(far)), "marais")


func test_combler_l_etendue_retire_son_choix():
	var s := _session()
	dig(s, [P], 200)
	s.set_water_type(P, "marais")
	_raise(s, [P], 500)
	assert_eq(s.water_bodies.body_count(), 0)
	assert_true(s.world.water_choices.is_empty())


# A brush step redoes one or two chunks, not the world.
func test_recalcul_apres_un_coup_reste_rapide():
	var s := _session(WorldSession.Template.VIERGE)
	s.water_bodies.refresh()
	dig(s, [Island.centre()], 200)
	var t0 := Time.get_ticks_usec()
	s.world.notify_height(Rect2(P, Vector2.ONE * 100))
	s.water_bodies.refresh()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	assert_true(ms < 12.0, "étendues recalculées en %.1f ms" % ms)
