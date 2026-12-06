extends TestCase
## Adventurers on the map, behind the decor (ADR-0017 §5).

const MID := Vector2(8.5, 8.5) * 1024.0
const A := CharacterModel.Anim

var _decor_atlas: DecorAtlas
var _char_atlas: CharacterAtlas
var _decor: DecorView
var _chars: CharacterView
var _advs: AdventurersView
var _s: WorldSession


func before_each():
	_s = WorldSession.new(tmp_dir())
	_s.new_world("m", "1", WorldSession.Template.VIERGE)
	_s.world.sim.settings.opening_count = 3
	_decor_atlas = DecorAtlas.new()
	_decor_atlas.build(_s.decor_registry)
	_decor = DecorView.new()
	_decor.bind(_s.world, _s.decor_registry, _decor_atlas)
	_char_atlas = CharacterAtlas.new()
	_char_atlas.build(_s.race_parts)
	_chars = CharacterView.new()
	_chars.bind(_s.race_parts, _char_atlas)
	_chars.set_races(_s.world.races)
	_chars.set_occlusion(_decor, _s.world)
	_advs = AdventurersView.new()
	_advs.bind(_s, _chars)


func after_each():
	for n in [_advs, _chars, _char_atlas, _decor, _decor_atlas]:
		n.free()


func _all_online() -> Array:
	_s.step_simulation(0.016)
	for i in 400:
		if _s.world.sim.online().size() == 3:
			break
		_s.step_simulation(0.5)
	assert_eq(_s.world.sim.online().size(), 3)
	return _s.world.sim.adventurers


func _oak(at: Vector2) -> DecorItem:
	var it := DecorItem.new()
	it.type_id = "chene"
	it.taille = 1.0
	_s.place_decor(it, at)
	return it


func _one(id: int, foot: Vector2) -> CharacterGroup:
	return CharacterGroup.make(id, foot, CharacterModel.Dir.FACE, [Vector2i(1, id)])


func _kinds() -> Array:
	return _chars.segments().map(func(s): return s["kind"])


func test_un_groupe_par_aventurier_en_ligne():
	var advs := _all_online()
	var groups := _advs.build_groups()
	assert_eq(groups.size(), 3)
	var ids := groups.map(func(g): return g.id)
	for a in advs:
		assert_true(100000 + a.id in ids)
	for g in groups:
		assert_eq(g.members.size(), 1)


func test_juste_au_dessus_d_un_chene():
	_oak(MID)
	_chars.set_groups([_one(1, MID + Vector2(0, -10))] as Array[CharacterGroup])
	assert_eq(_kinds(), ["corps", "decor"])
	assert_eq(_chars.segments()[1]["items"].size(), 1)


func test_sous_le_chene():
	_oak(MID)
	_chars.set_groups([_one(1, MID + Vector2(0, 20))] as Array[CharacterGroup])
	assert_eq(_kinds(), ["corps"])


func test_de_part_et_d_autre_du_chene():
	_oak(MID)
	_chars.set_groups([_one(1, MID + Vector2(4, -10)), _one(2, MID + Vector2(-4, 20))] as Array[CharacterGroup])
	assert_eq(_kinds(), ["corps", "decor", "corps"])
	var segs := _chars.segments()
	assert_eq([segs[0]["from"], segs[0]["to"]], [0, 1])
	assert_eq([segs[2]["from"], segs[2]["to"]], [1, 2])


func test_le_decor_d_un_calque_cache_n_occulte_pas():
	_oak(MID)
	_s.set_layer_visible(_s.world.layers[0].id, false)
	_chars.set_groups([_one(1, MID + Vector2(0, -10))] as Array[CharacterGroup])
	assert_eq(_kinds(), ["corps"])


func test_sans_decor_un_seul_troncon():
	_chars.set_groups([_one(1, MID), _one(2, MID + Vector2(50, 0))] as Array[CharacterGroup])
	assert_eq(_kinds(), ["corps"])
	assert_eq(_chars.body_instances().size() > 0, true)


func test_designer_un_aventurier():
	var advs := _all_online()
	var nav := _s.simulation.nav()
	for i in 3:
		advs[i].pos = nav.nearest_free(MID + Vector2(i * 300, 0))
		advs[i].path = PackedVector2Array()
	var a: Adventurer = advs[0]
	assert_eq(_advs.pick(a.pos, 6.0), a.id)
	assert_eq(_advs.pick(a.pos + Vector2(0, -12), 6.0), a.id)
	assert_eq(_advs.pick(a.pos + Vector2(30, 0), 6.0), -1)


func test_en_pause_tout_le_monde_au_repos():
	var advs := _all_online()
	for a in advs:
		a.moving = true
	assert_true(_advs.build_groups().any(func(g): return g.anim == A.MARCHE))
	_s.toggle_pause()
	for g in _advs.build_groups():
		assert_eq(g.anim, A.REPOS)


func test_le_selectionne_a_un_anneau():
	var advs := _all_online()
	_advs.selected = advs[0].id
	var groups := _advs.build_groups()
	for g in groups:
		assert_eq(g.ring_forced, g.id == 100000 + advs[0].id)
	_chars.set_groups(groups)
	assert_eq(_chars.mark_instances().filter(func(i): return i["dessin"] == "sol_anneau").size(), 1)
