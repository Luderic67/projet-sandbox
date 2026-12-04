extends TestCase


func _world() -> WorldData:
	return WorldData.create_new("m", 1)


func test_calque_creux_cree_un_bloc_transparent_a_la_demande():
	var w := _world()
	var l := LayerData.new(w, w.new_layer_id(), "Calque 1")
	assert_null(l.get_chunk(Vector2i(6, 6)))
	var ch := l.ensure_chunk(Vector2i(6, 6))
	assert_eq(ch.palette, PackedStringArray([ChunkData.TRANSPARENT]))
	assert_true(ch.is_blank())
	assert_null(l.ensure_chunk(Vector2i(0, 0))) # verrouillé
	assert_eq(l.chunk_coords(), [Vector2i(6, 6)] as Array[Vector2i])


func test_dupliquer_copie_en_profondeur():
	var w := _world()
	var l := LayerData.new(w, 1, "A")
	l.ensure_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	l.set_details(Vector2i(6, 6), Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
	var d := l.duplicate_as(2, "A (copie)")
	d.get_chunk(Vector2i(6, 6)).ensure_slot("terre")
	assert_eq(l.get_chunk(Vector2i(6, 6)).palette.size(), 2)
	assert_eq(d.name, "A (copie)")
	assert_not_null(d.get_details(Vector2i(6, 6)))
	assert_true(d.get_details(Vector2i(6, 6)) != l.get_details(Vector2i(6, 6)))


func test_retirer_un_bloc_retire_ses_details():
	var w := _world()
	var l := LayerData.new(w, 1, "A")
	l.ensure_chunk(Vector2i(6, 6))
	l.set_details(Vector2i(6, 6), Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
	l.remove_chunk(Vector2i(6, 6))
	assert_null(l.get_chunk(Vector2i(6, 6)))
	assert_null(l.get_details(Vector2i(6, 6)))
