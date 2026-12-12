extends TestCase


const C := Vector2i(8, 8)


func _registry() -> DecorTypeRegistry:
	var r := DecorTypeRegistry.new()
	r.load_from_file(DecorTypeRegistry.DEFAULT_PATH)
	return r


func _layer(ground: String, c := C) -> LayerData:
	var w := WorldData.create_new("m", 1)
	var l := LayerData.new(w, w.new_layer_id(), "T")
	l.set_chunk(ChunkData.create_blank(c, ground))
	return l


func _gen(world_seed := 42) -> DecorGenerator:
	return DecorGenerator.new(world_seed, GenerationRules.load_from_file(), _registry())


func _describe(items: Array[DecorItem]) -> Array:
	var out := []
	for it in items:
		out.append([it.type_id, it.pos, it.forme, it.taille, it.angle, it.ecart])
	return out


func test_regles_lues_depuis_generation_json():
	var rules := GenerationRules.load_from_file()
	assert_eq(rules.errors.size(), 0, str(rules.errors))
	assert_almost_eq(float(rules.decor["foret_echelle"]), 900.0, "échelle")
	assert_almost_eq(float(rules.decor["foret_seuil"]), 0.5, "seuil")
	var sols: Dictionary = rules.decor["sols"]
	assert_eq(sols.keys().size(), 5)
	assert_true(sols["herbe"]["groupes"])
	assert_false(sols["roche"]["groupes"])
	assert_almost_eq(float(sols["boue_retournee"]["densite"]), 0.35, "densité de la boue")
	assert_almost_eq(float(sols["herbe"]["types"]["chene"]), 4.0, "poids du chêne")
	assert_false(sols.has("sable_fin"))


func test_regles_par_defaut_sans_section_decor():
	var rules := GenerationRules.new()
	rules.load_from_string('{"base": "herbe", "layers": []}')
	assert_eq(rules.errors.size(), 0)
	assert_true((rules.decor["sols"] as Dictionary).is_empty())


func test_section_decor_invalide_signalee():
	var rules := GenerationRules.new()
	rules.load_from_string('{"base": "herbe", "layers": [], "decor": {"sols": {"herbe": {"densite": "x"}}}}')
	assert_true(rules.errors.size() > 0)
	assert_true((rules.decor["sols"] as Dictionary).is_empty())
	assert_eq(rules.base, "herbe", "le sol reste généré")


func test_meme_graine_memes_elements():
	var a := _gen(42).items_for(_layer("roche"), C)
	var b := _gen(42).items_for(_layer("roche"), C)
	assert_true(a.size() > 20, "un bloc de roche reçoit des éléments : %d" % a.size())
	assert_eq(_describe(a), _describe(b))
	var other := _gen(43).items_for(_layer("roche"), C)
	assert_true(_describe(a) != _describe(other), "une autre graine change le décor")
	for it in a:
		assert_eq(it.id, -1, "sans id")


func test_sable_ne_recoit_rien():
	assert_eq(_gen().items_for(_layer("sable_fin"), C).size(), 0)


func test_roche_ne_recoit_aucun_chene():
	var types := {}
	for it in _gen().items_for(_layer("roche"), C):
		types[it.type_id] = true
		assert_true(it.type_id != "chene")
	assert_true(types.has("rocher"), str(types.keys()))


func test_decor_reste_dans_le_bloc_et_espace():
	var items := _gen().items_for(_layer("boue_retournee"), C)
	assert_true(items.size() > 0)
	for it in items:
		assert_eq(WorldData.chunk_coord_at(it.pos), C, str(it.pos))


func test_generate_at_remplace_le_decor_du_bloc_et_s_annule_en_une_etape():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	s.add_layer("A")
	var coords := s.world.unlocked_coords()
	var a: Vector2i = coords[0]
	var b: Vector2i = coords[1]
	var inside := DecorItem.new()
	inside.type_id = "rocher"
	assert_true(s.place_decor(inside, (Vector2(a) + Vector2(0.5, 0.5)) * 1024.0))
	var neighbour := DecorItem.new()
	neighbour.type_id = "rocher"
	assert_true(s.place_decor(neighbour, (Vector2(b) + Vector2(0.5, 0.5)) * 1024.0))
	var l := s.active_layer()
	var ids := l.decor.ids()
	var steps := s.history._undo.size()
	assert_true(s.generate_at((Vector2(a) + Vector2(0.5, 0.5)) * 1024.0))
	assert_eq(s.history._undo.size(), steps + 1)
	assert_false(l.decor.has(ids[0]), "le décor du bloc est remplacé")
	assert_true(l.decor.has(ids[1]), "le bloc voisin garde le sien")
	var expected := s.decor_generator.items_for(l, a).filter(func(it: DecorItem):
		return not s.trace_space.blocks_decor(it.pos, s.decor_registry.get_def(it.type_id).pied * it.taille))
	assert_eq(l.decor.in_chunk(a).size(), expected.size())
	for it in l.decor.in_chunk(a):
		assert_true(it.id > ids[1], "nouveaux ids")
	assert_true(s.undo())
	assert_eq(l.decor.ids(), ids)


func test_herbe_en_groupes_forets_et_clairieres():
	# Squares of 256 units (about 41 cells, 22 elements at most): a forest fills some, a clearing leaves others empty.
	var gen := _gen(42)
	var squares := {}
	var t0 := Time.get_ticks_usec()
	for cy in range(7, 9):
		for cx in range(7, 9):
			var c := Vector2i(cx, cy)
			for it in gen.items_for(_layer("herbe", c), c):
				var k := Vector2i((it.pos / 256.0).floor())
				squares[k] = squares.get(k, 0) + 1
	print("décor généré : %.1f ms par bloc d'herbe" % ((Time.get_ticks_usec() - t0) / 4000.0))
	var counts := []
	for y in range(28, 36):
		for x in range(28, 36):
			counts.append(squares.get(Vector2i(x, y), 0))
	assert_true(counts.max() >= 15, "une forêt dense : %s" % str(counts))
	assert_true(counts.min() <= 2, "une clairière : %s" % str(counts))
