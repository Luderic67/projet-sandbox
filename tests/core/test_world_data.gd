extends TestCase


func test_nouveau_monde_debloque_4x4_au_centre_sans_calque():
	var w := WorldData.create_new("Brumeval", 42)
	assert_eq(w.world_name, "Brumeval")
	assert_eq(w.world_seed, 42)
	assert_eq(w.unlocked_coords().size(), 16)
	assert_eq(w.layers.size(), 0)
	assert_true(w.is_unlocked(Vector2i(6, 6)))
	assert_true(w.is_unlocked(Vector2i(9, 9)))
	assert_false(w.is_unlocked(Vector2i(5, 6)))
	assert_false(w.is_unlocked(Vector2i(10, 9)))
	assert_eq(w.world_rect(), Rect2(0, 0, 16384, 16384))


func test_coordonnees_debloquees_sont_triees():
	var w := WorldData.create_new("m", 1)
	var coords := w.unlocked_coords()
	assert_eq(coords[0], Vector2i(6, 6))
	assert_eq(coords[1], Vector2i(7, 6))
	assert_eq(coords[15], Vector2i(9, 9))


func test_debloquer_hors_limites_ou_deja_debloque_ne_fait_rien():
	var w := WorldData.create_new("m", 1)
	assert_false(w.unlock_chunk(Vector2i(16, 0)))
	assert_false(w.unlock_chunk(Vector2i(-1, 3)))
	assert_false(w.unlock_chunk(Vector2i(6, 6)))
	assert_eq(w.unlocked_coords().size(), 16)
	assert_false(w.can_unlock(Vector2i(6, 6)))
	assert_true(w.can_unlock(Vector2i(0, 0)))


func test_debloquer_puis_verrouiller_emet_les_signaux():
	var w := WorldData.create_new("m", 1)
	var events := []
	w.chunk_unlocked.connect(func(c): events.append(["u", c]))
	w.chunk_locked.connect(func(c): events.append(["l", c]))
	assert_true(w.unlock_chunk(Vector2i(0, 0)))
	w.lock_chunk(Vector2i(0, 0))
	w.lock_chunk(Vector2i(0, 0))
	assert_false(w.is_unlocked(Vector2i(0, 0)))
	assert_eq(events, [["u", Vector2i(0, 0)], ["l", Vector2i(0, 0)]])


func test_coordonnees_de_bloc_depuis_une_position():
	assert_eq(WorldData.chunk_coord_at(Vector2(0, 0)), Vector2i(0, 0))
	assert_eq(WorldData.chunk_coord_at(Vector2(1023.9, 1024)), Vector2i(0, 1))
	assert_eq(WorldData.chunk_coord_at(Vector2(-1, -1)), Vector2i(-1, -1))


func test_analyse_de_la_graine():
	assert_eq(WorldData.parse_seed(" 12345 "), 12345)
	assert_eq(WorldData.parse_seed("9007199254740993"), 9007199254740993)
	assert_eq(WorldData.parse_seed("Brumeval"), "Brumeval".hash())
	assert_true(WorldData.parse_seed("") is int)


func test_voisins_dans_les_limites():
	var w := WorldData.create_new("m", 1)
	assert_eq(w.neighbors4(Vector2i(6, 6)), [Vector2i(5, 6), Vector2i(7, 6), Vector2i(6, 5), Vector2i(6, 7)])
	assert_eq(w.neighbors4(Vector2i(0, 0)), [Vector2i(1, 0), Vector2i(0, 1)])


func test_visibilite_et_verrou_herites_du_dossier():
	var w := WorldData.create_new("m", 1)
	var f := LayerFolder.new()
	f.id = w.new_folder_id()
	var l := LayerData.new(w, w.new_layer_id(), "A")
	l.folder_id = f.id
	w.set_stack([l] as Array[LayerData], [f] as Array[LayerFolder])
	assert_true(w.layer_visible(l))
	assert_false(w.layer_locked(l))
	f.visible = false
	assert_false(w.layer_visible(l))
	f.locked = true
	assert_true(w.layer_locked(l))


func test_relais_layer_chunk_changed():
	var w := WorldData.create_new("m", 1)
	var l := LayerData.new(w, w.new_layer_id(), "A")
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	var got := []
	w.layer_chunk_changed.connect(func(id, c): got.append([id, c]))
	l.chunk_ground_changed.emit(Vector2i(6, 6))
	w.set_stack([] as Array[LayerData], [] as Array[LayerFolder])
	l.chunk_ground_changed.emit(Vector2i(7, 6)) # plus relayé : le calque n'est plus dans la pile
	assert_eq(got, [[l.id, Vector2i(6, 6)]])


func test_noms_par_defaut():
	var w := WorldData.create_new("m", 1)
	var a := LayerData.new(w, w.new_layer_id(), "Calque 1")
	var b := LayerData.new(w, w.new_layer_id(), "Calque 3")
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(w.default_layer_name(), "Calque 2")
	assert_eq(w.default_folder_name(), "Dossier 1")


func test_identifiants_jamais_reutilises():
	var w := WorldData.create_new("m", 1)
	var a := w.new_layer_id()
	var b := w.new_layer_id()
	assert_true(b > a)
	w.reserve_ids(10, 4)
	assert_eq(w.new_layer_id(), 11)
	assert_eq(w.new_folder_id(), 5)
