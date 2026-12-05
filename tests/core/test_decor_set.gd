extends TestCase


var _registry: DecorTypeRegistry


func before_each() -> void:
	_registry = DecorTypeRegistry.new()
	_registry.load_from_file(DecorTypeRegistry.DEFAULT_PATH)


func _item(l: LayerData, type_id: String, pos: Vector2, taille := 1.0) -> DecorItem:
	var it := DecorItem.new()
	it.id = l.world().new_decor_id()
	it.type_id = type_id
	it.pos = pos
	it.taille = taille
	return it


func test_recherches_suivent_un_element_deplace():
	var l := layer_world()
	var a := _item(l, "chene", Vector2(6500, 6500))
	l.add_decor(a)
	assert_eq(l.decor.count(), 1)
	assert_eq(l.decor.in_chunk(Vector2i(6, 6)).size(), 1)
	var moved := a.copy()
	moved.pos = Vector2(7300, 6500)
	l.replace_decor(moved)
	assert_eq(l.decor.in_chunk(Vector2i(6, 6)).size(), 0)
	assert_eq(l.decor.in_chunk(Vector2i(7, 6)).size(), 1)
	assert_eq(l.decor.in_rect(Rect2(7200, 6400, 200, 200)).size(), 1)
	assert_eq(l.decor.in_rect(Rect2(6400, 6400, 200, 200)).size(), 0)
	assert_eq(l.decor.get_item(a.id).pos, Vector2(7300, 6500))
	assert_eq(l.decor.in_circle(Vector2(7310, 6500), 20).size(), 1)
	assert_true(l.decor.any_within(Vector2(7330, 6500), 40))
	assert_false(l.decor.any_within(Vector2(7350, 6500), 40))
	var removed := l.remove_decor(a.id)
	assert_eq(removed.id, a.id)
	assert_eq(l.decor.count(), 0)
	assert_eq(l.decor.in_chunk(Vector2i(7, 6)).size(), 0)


func test_pick_prend_l_element_de_devant():
	var l := layer_world()
	var back := _item(l, "chene", Vector2(6500, 6500))
	var front := _item(l, "chene", Vector2(6510, 6520))
	l.add_decor(back)
	l.add_decor(front)
	assert_eq(l.decor.pick(Vector2(6505, 6510), _registry), front.id)
	assert_eq(l.decor.pick(Vector2(6490, 6490), _registry), back.id)
	assert_eq(l.decor.pick(Vector2(6700, 6700), _registry), -1)
	# The pick radius grows with the size.
	var big := _item(l, "rocher", Vector2(7000, 7000), 3.0)
	l.add_decor(big)
	assert_eq(l.decor.pick(Vector2(7025, 7000), _registry), big.id)


func test_ids_tries():
	var l := layer_world()
	for p in [Vector2(6500, 6500), Vector2(6600, 6500), Vector2(6700, 6500)]:
		l.add_decor(_item(l, "buisson", p))
	var ids := l.decor.ids()
	assert_eq(ids.size(), 3)
	assert_true(ids[0] < ids[1] and ids[1] < ids[2])


func test_final_color():
	var it := DecorItem.new()
	it.naturelle = true
	it.couleur = Color.RED
	var natural := Color("#3a4e2d")
	assert_true(it.final_color(natural).is_equal_approx(natural))
	it.naturelle = false
	assert_true(it.final_color(natural).is_equal_approx(Color.RED))
	it.ecart = Vector3(0.0, 0.0, -0.5)
	var c := it.final_color(natural)
	assert_almost_eq(c.v, 0.5, "", 0.01)
	assert_almost_eq(c.h, 0.0, "", 0.01)
	it.ecart = Vector3(0.0, 0.0, 2.0)
	assert_true(it.final_color(natural).v <= 1.0)


func test_copy_independante():
	var it := DecorItem.new()
	it.id = 4
	it.type_id = "pin"
	it.pos = Vector2(1, 2)
	it.forme = 2
	it.taille = 1.3
	it.angle = 0.7
	it.couleur = Color.BLUE
	it.naturelle = false
	it.ecart = Vector3(0.01, 0.1, -0.1)
	it.opacite = 0.5
	var c := it.copy()
	assert_true(c.is_equal(it))
	c.pos = Vector2(9, 9)
	assert_eq(it.pos, Vector2(1, 2))
	assert_false(c.is_equal(it))


func test_taille_bornee():
	var it := DecorItem.new()
	it.taille = 10.0
	assert_eq(it.taille, DecorItem.MAX_TAILLE)
	it.taille = 0.0
	assert_eq(it.taille, DecorItem.MIN_TAILLE)


func test_dupliquer_un_calque_copie_le_decor_sous_de_nouveaux_ids():
	var l := layer_world()
	var a := _item(l, "sapin", Vector2(6500, 6500))
	l.add_decor(a)
	var copy := l.duplicate_as(l.world().new_layer_id(), "B")
	assert_eq(copy.decor.count(), 1)
	var c: DecorItem = copy.decor.in_chunk(Vector2i(6, 6))[0]
	assert_true(c.id != a.id)
	assert_eq(c.type_id, "sapin")
	c.pos = Vector2(1, 1)
	assert_eq(l.decor.get_item(a.id).pos, Vector2(6500, 6500))


func test_signal_relaye_par_le_monde():
	var l := layer_world()
	var w := l.world()
	var seen := []
	w.layer_decor_changed.connect(func(lid: int, id: int): seen.append([lid, id]))
	var a := _item(l, "souche", Vector2(6500, 6500))
	l.add_decor(a)
	l.remove_decor(a.id)
	assert_eq(seen, [[l.id, a.id], [l.id, a.id]])


func test_compteur_d_ids_reserve():
	var w := WorldData.create_new("m", 1)
	w.reserve_decor_ids(41)
	assert_eq(w.new_decor_id(), 42)
	assert_eq(w.new_decor_id(), 43)
