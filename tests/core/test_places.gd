extends TestCase
## Place names and what an adventurer sees around him (ADR-0017 §4).

const MID := Vector2(8.5, 8.5) * 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _put(s: WorldSession, type_id: String, p: Vector2) -> void:
	var it := DecorItem.new()
	it.type_id = type_id
	it.taille = 1.0
	s.place_decor(it, p)


func _name(s: WorldSession, p: Vector2) -> String:
	return PlaceNamer.name_of(p, MID, s.world, s.decor_registry)


func test_pres_de_l_arrivee():
	var s := _session()
	assert_eq(_name(s, MID + Vector2(200, 0)), "près de l'arrivée")


func test_foret_au_nord():
	var s := _session()
	var at := MID + Vector2(0, -1000)
	for i in 10:
		_put(s, "chene", at + Vector2(i * 30 - 150, (i % 3) * 40))
	assert_eq(_name(s, at), "la forêt au nord")


func test_rochers_a_l_est():
	var s := _session()
	var at := MID + Vector2(900, 0)
	for i in 3:
		_put(s, "rocher", at + Vector2(0, i * 60 - 60))
	assert_eq(_name(s, at), "les rochers à l'est")


func test_plaine_au_sud_ouest():
	var s := _session()
	assert_eq(_name(s, MID + Vector2(-710, 710)), "la plaine au sud-ouest")


func test_huit_secteurs():
	var s := _session()
	var expect := ["à l'est", "au sud-est", "au sud", "au sud-ouest", "à l'ouest", "au nord-ouest", "au nord", "au nord-est"]
	for i in 8:
		var p := MID + Vector2.from_angle(i * PI / 4.0) * 1000.0
		assert_eq(_name(s, p), "la plaine " + expect[i], str(i))


func test_autour():
	var s := _session()
	for i in 10:
		_put(s, "chene", MID + Vector2(i * 20, 0))
	_put(s, "rocher", MID + Vector2(0, 50))
	_put(s, "fougeres", MID + Vector2(0, 2000))
	var d := DecorSense.around(MID, 300.0, s.world, s.decor_registry)
	assert_eq(d["count"], 11)
	assert_eq(d["dominant_type"], "chene")
	assert_eq(d["dominant_family"], "arbres")
	assert_eq(d["by_family"]["roches"], 1)


func test_cases_de_lieu():
	assert_eq(PlaceNamer.cell_of(Vector2(300, -10)), Vector2i(1, -1))
	assert_eq(PlaceNamer.cell_center(Vector2i(1, 0)), Vector2(384, 128))
