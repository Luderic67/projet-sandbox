extends TestCase


const D := CharacterModel.Dir
const A := CharacterModel.Anim

var _parts: RacePartRegistry
var _atlas: CharacterAtlas
var _view: CharacterView


func before_each():
	_parts = RacePartRegistry.new()
	_parts.load_from_file(RacePartRegistry.DEFAULT_PATH)
	_atlas = CharacterAtlas.new()
	_atlas.build(_parts)
	_view = CharacterView.new()
	_view.bind(_parts, _atlas)
	_view.set_races(RaceDef.examples())


func after_each():
	_view.free()
	_atlas.free()


func _group(id: int, foot: Vector2, dir: int, members: Array, anim := A.REPOS) -> CharacterGroup:
	var g := CharacterGroup.new()
	g.id = id
	g.foot = foot
	g.dir = dir
	g.anim = anim
	for m in members:
		g.members.append(m)
	return g


func _dessins(list: Array[Dictionary]) -> Array:
	return list.map(func(i: Dictionary): return i["dessin"])


func _decode(custom: Color) -> Array:
	var x := int(custom.r + 0.5)
	var y := int(custom.g + 0.5)
	assert_true(custom.r < 2048.0 and custom.g < 2048.0, "demi-flottants : %s" % custom)
	return [x % 128, (x / 128) % 8, (y / 256) % 4, (x / 1024) % 2]


func test_humain_de_face_dans_l_ordre_de_la_maquette():
	_view.set_groups([_group(1, Vector2(100, 100), D.FACE, [Vector2i(1, 7)])])
	var body := _view.body_instances()
	var names := _dessins(body)
	assert_eq(names.slice(0, 5), ["corps_jambe", "corps_jambe", "corps_torse", "oreilles_rondes", "corps_tete"])
	assert_true("corps_joues" in names)
	assert_true(names.any(func(n): return n.begins_with("yeux_")))
	assert_true(names.any(func(n): return n.begins_with("coiffure_")))
	for n in names:
		assert_false(n.begins_with("cornes_") or n.begins_with("ailes_") or n.begins_with("queue_"), n)
	assert_eq(body.map(func(i): return i["segment"]).slice(0, 5), [1, 2, 3, 4, 4])


func test_de_dos_aucune_piece_du_visage():
	_view.set_groups([_group(1, Vector2.ZERO, D.DOS, [Vector2i(1, 7)])])
	var names := _dessins(_view.body_instances())
	assert_true("corps_torse_dos" in names)
	assert_true("corps_tete_dos" in names)
	for n in names:
		for face in ["yeux_", "bouche_", "nez_", "motifs_", "pilosite_", "corps_joues"]:
			assert_false(n.begins_with(face), n)
	assert_false("corps_torse" in names)
	assert_false("corps_tete" in names)


func test_le_groupe_le_plus_haut_est_dessine_en_premier():
	_view.set_groups([_group(1, Vector2(0, 100), D.FACE, [Vector2i(1, 1)]), _group(2, Vector2(0, 50), D.FACE, [Vector2i(2, 1)])])
	var body := _view.body_instances()
	assert_true(body[0]["transform"].origin.y < 60.0, str(body[0]["transform"].origin))
	assert_true(body[-1]["transform"].origin.y > 60.0, str(body[-1]["transform"].origin))


func test_profil_gauche_en_miroir():
	_view.set_groups([_group(1, Vector2.ZERO, D.PROFIL_G, [Vector2i(1, 3)])])
	for i in _view.body_instances():
		assert_true(i["transform"].x.x < 0.0, i["dessin"])
		assert_eq(_decode(i["custom"])[3], 1, i["dessin"])
	_view.set_groups([_group(1, Vector2.ZERO, D.PROFIL, [Vector2i(1, 3)])])
	for i in _view.body_instances():
		assert_true(i["transform"].x.x > 0.0, i["dessin"])
		assert_eq(_decode(i["custom"])[3], 0, i["dessin"])


func test_ombres_et_anneau():
	_view.set_groups([_group(1, Vector2.ZERO, D.FACE, [Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)])])
	var marks := _dessins(_view.mark_instances())
	assert_eq(marks.count("sol_ombre"), 3)
	assert_eq(marks.count("sol_anneau"), 1)
	assert_eq(marks[0], "sol_anneau")
	_view.set_groups([_group(1, Vector2.ZERO, D.FACE, [Vector2i(1, 1)])])
	marks = _dessins(_view.mark_instances())
	assert_eq(marks, ["sol_ombre"])


func test_custom_x_donne_case_segment_et_animation():
	_view.set_groups([_group(1, Vector2.ZERO, D.FACE, [Vector2i(1, 1)], A.COURSE)])
	for i in _view.body_instances():
		var d := _decode(i["custom"])
		assert_eq(d[0], _atlas.cell(i["dessin"]), i["dessin"])
		assert_eq(d[1], i["segment"], i["dessin"])
		assert_eq(d[2], A.COURSE, i["dessin"])
	for i in _view.mark_instances():
		assert_eq(_decode(i["custom"])[1], 0)


func test_une_race_modifiee_change_la_couleur_de_tenue():
	_view.set_groups([_group(1, Vector2.ZERO, D.FACE, [Vector2i(1, 1)])])
	var races := RaceDef.examples()
	races[0].tenues = PackedColorArray([Color.RED])
	_view.set_races(races)
	var torso: Array = _view.body_instances().filter(func(i): return i["dessin"] == "corps_torse")
	assert_eq(torso.size(), 1)
	assert_eq(torso[0]["color"], Color.RED)


func test_race_inconnue_ne_produit_rien():
	_view.set_groups([_group(1, Vector2.ZERO, D.FACE, [Vector2i(99, 1)])])
	assert_eq(_view.body_instances().size(), 0)
	assert_eq(_view.mark_instances().size(), 0)


func test_clignement_selon_le_zoom():
	assert_false(CharacterView.blink_for_zoom(0.4))
	assert_true(CharacterView.blink_for_zoom(0.5))


func test_repere_au_dessus_de_la_tete():
	var g := _group(1, Vector2(10, 20), D.FACE, [Vector2i(1, 5)])
	g.display_scale = 2.0
	_view.set_groups([g])
	var race := RaceDef.examples()[0]
	var expected := Vector2(10, 20) + RaceRoller.head_anchor(race, RaceRoller.look(race, 5, _parts)) * 2.0
	assert_true(_view.head_anchor(g, 0).is_equal_approx(expected), str(_view.head_anchor(g, 0)))


func test_les_pieces_de_tete_suivent_la_tete():
	var races := RaceDef.examples()
	races[0].tete = 1.2
	races[0].ecart = 0.0
	_view.set_races(races)
	_view.set_groups([_group(1, Vector2.ZERO, D.FACE, [Vector2i(1, 1)])])
	var head: Array = _view.body_instances().filter(func(i): return i["dessin"] == "corps_tete")
	var t: Transform2D = head[0]["transform"]
	var k := races[0].taille
	assert_true(is_equal_approx(t.y.y, 1.2 * k), str(t))
	assert_true(t.origin.is_equal_approx(Vector2(0, CharacterModel.HEAD_Y * races[0].taille)), str(t.origin))
