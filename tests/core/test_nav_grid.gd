extends TestCase
## The hidden navigation grid of the adventurers (ADR-0017 §3).

const MID := Vector2(8.5, 8.5) * 1024.0


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.TERRE)
	return s


func _nav(s: WorldSession) -> NavGrid:
	var n := NavGrid.new()
	n.bind(s.world, s.decor_registry)
	return n


func _item(s: WorldSession, type_id: String, taille := 1.0) -> DecorItem:
	var it := DecorItem.new()
	it.type_id = type_id
	it.taille = taille
	return it


func _path_is_clear(n: NavGrid, from: Vector2, path: PackedVector2Array) -> bool:
	var a := from
	for p in path:
		if not n.segment_clear(a, p):
			return false
		a = p
	return true


func test_ligne_droite_sur_terrain_vide():
	var s := _session()
	var n := _nav(s)
	var path := n.find_path(MID, MID + Vector2(300, 40))
	assert_eq(path.size(), 1)
	assert_true(path[0].distance_to(MID + Vector2(300, 40)) < 1.0)


func test_contourne_un_chene():
	var s := _session()
	s.place_decor(_item(s, "chene"), MID + Vector2(150, 0))
	var n := _nav(s)
	assert_false(n.is_free(MID + Vector2(150, 0)))
	var path := n.find_path(MID, MID + Vector2(300, 0))
	assert_true(path.size() >= 2, "le chemin se plie")
	assert_true(_path_is_clear(n, MID, path))
	assert_false(n.segment_clear(MID, MID + Vector2(300, 0)))


func test_cible_dans_un_bloc_verrouille_ramenee():
	var s := _session()
	var n := _nav(s)
	var locked := Vector2(5.5, 8.5) * 1024.0
	assert_false(n.is_free(locked))
	var path := n.find_path(MID, Vector2(6 * 1024 - 40, MID.y))
	assert_true(path.size() >= 1)
	assert_true(n.is_free(path[path.size() - 1]))
	var far := n.find_path(Vector2(6 * 1024 + 30, MID.y), locked)
	if far.size() > 0:
		assert_true(n.is_free(far[far.size() - 1]))


func test_mur_complet_chemin_vide():
	var s := _session()
	# a full wall of rocks across the 4 unlocked chunks, at x = 8 × 1024
	var y := 6 * 1024.0 + 8.0
	while y < 10 * 1024.0:
		s.place_decor(_item(s, "rocher"), Vector2(8 * 1024.0, y))
		y += 20.0
	var n := _nav(s)
	assert_eq(n.find_path(Vector2(7.5, 8.5) * 1024.0, Vector2(8.5, 8.5) * 1024.0).size(), 0)


func test_fougeres_traversables():
	var s := _session()
	s.place_decor(_item(s, "fougeres"), MID + Vector2(100, 0))
	var n := _nav(s)
	assert_true(n.is_free(MID + Vector2(100, 0)))
	assert_eq(n.find_path(MID, MID + Vector2(200, 0)).size(), 1)


func test_calque_cache_bloque():
	var s := _session()
	s.place_decor(_item(s, "rocher"), MID)
	s.set_layer_visible(s.active_layer().id, false)
	var n := _nav(s)
	assert_false(n.is_free(MID))


func test_poser_puis_annuler():
	var s := _session()
	var n := _nav(s)
	var rev := n.revision
	s.place_decor(_item(s, "chene"), MID)
	assert_false(n.is_free(MID))
	assert_true(n.revision > rev)
	s.undo()
	assert_true(n.is_free(MID), "l'annulation libère les cases")
	s.redo()
	assert_false(n.is_free(MID))


func test_deplacer_un_element():
	var s := _session()
	s.place_decor(_item(s, "rocher"), MID)
	var n := _nav(s)
	s.select_at(MID, false)
	s.begin_move()
	s.preview_move(Vector2(200, 0))
	assert_true(s.end_move())
	assert_true(n.is_free(MID))
	assert_false(n.is_free(MID + Vector2(200, 0)))


func test_plus_proche_case_libre():
	var s := _session()
	s.place_decor(_item(s, "rocher"), MID)
	var n := _nav(s)
	var p := n.nearest_free(MID)
	assert_true(n.is_free(p))
	assert_true(p.distance_to(MID) < 10.0 + 5.0 + 16.0 + 8.0, str(p.distance_to(MID)))


func test_deblocage_garde_les_obstacles():
	var s := _session()
	s.place_decor(_item(s, "chene"), MID)
	var n := _nav(s)
	var west := Vector2(5.5, 8.5) * 1024.0
	assert_false(n.is_free(west))
	assert_true(s.unlock_at(west))
	assert_false(n.is_free(west), "le nouveau bloc est un océan")
	var c := WorldData.chunk_coord_at(west)
	s.world.set_height(c, HeightChunk.create(c, HeightMath.LAND))
	s.world.notify_height(WorldData.chunk_rect(c))
	assert_true(n.is_free(west), "la terre montée est praticable")
	assert_false(n.is_free(MID), "le chêne bloque toujours")
	assert_true(n.find_path(MID + Vector2(0, 100), west).size() >= 1)
