extends TestCase
## Paths and bridges on the map (ADR-0020 §4.3 and §4.5).

var _paths: PathsView
var _bridges: BridgesView


func after_each():
	if _paths != null:
		_paths.free()
		_paths = null
	if _bridges != null:
		_bridges.free()
		_bridges = null


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	s.add_layer("A")
	return s


func _trace(s: WorldSession, type_id: String, a: Vector2, b: Vector2) -> int:
	var id := s.new_trace(type_id, a)
	s.add_trace_point(id, b)
	return id


func test_bande_a_deux_sommets_par_echantillon_et_uv_en_travers():
	var s := _session()
	var id := _trace(s, "route", Vector2(6600, 7000), Vector2(7000, 7000))
	var samples := s.trace_space.samples_of(s.active_layer_id, id)
	var mesh := TraceMesh.strip(samples, 4.0)
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_eq(verts.size(), samples.pos.size() * 2)
	assert_eq(uvs[0].x, -1.0)
	assert_eq(uvs[1].x, 1.0)
	assert_almost_eq(uvs[uvs.size() - 1].y, samples.length_at[samples.length_at.size() - 1])
	# half width plus the widening on each side
	assert_almost_eq(verts[0].distance_to(verts[1]), samples.width[0] + 8.0, "", 0.01)


func test_tous_les_bords_sous_tous_les_coeurs():
	var s := _session()
	_trace(s, "route", Vector2(6600, 7000), Vector2(7400, 7000))
	_trace(s, "sentier", Vector2(7000, 6600), Vector2(7000, 7400))
	_paths = PathsView.new()
	_paths.bind(s.world, s.trace_space)
	assert_eq(_paths.edges.get_child_count(), 2)
	assert_eq(_paths.cores.get_child_count(), 2)
	assert_true(_paths.edges.get_index() < _paths.cores.get_index())


func test_riviere_pas_dessinee_en_chemin_et_calque_cache_non_dessine():
	var s := _session()
	_trace(s, "riviere", Vector2(6600, 7000), Vector2(7400, 7000))
	_trace(s, "route", Vector2(6600, 7200), Vector2(7400, 7200))
	_paths = PathsView.new()
	_paths.bind(s.world, s.trace_space)
	assert_eq(_paths.cores.get_child_count(), 1)
	s.set_layer_visible(s.active_layer_id, false)
	_paths.flush()
	assert_eq(_paths.cores.get_child_count(), 0)


func test_un_pont_dessine_par_croisement():
	var s := _session()
	_trace(s, "riviere", Vector2(7000, 6300), Vector2(7000, 7700))
	_trace(s, "route", Vector2(6600, 7000), Vector2(7400, 7000))
	_trace(s, "sentier", Vector2(6600, 7400), Vector2(7400, 7400))
	_bridges = BridgesView.new()
	_bridges.bind(s.world, s.trace_space)
	assert_eq(_bridges.shown.size(), 2)
	var styles := _bridges.shown.map(func(b): return b.style)
	styles.sort()
	assert_eq(styles, ["pierre", "planches"])


func test_trace_modifie_seul_reconstruit():
	var s := _session()
	var a := _trace(s, "route", Vector2(6600, 7000), Vector2(7400, 7000))
	_trace(s, "sentier", Vector2(6600, 7600), Vector2(7400, 7600))
	_paths = PathsView.new()
	_paths.bind(s.world, s.trace_space)
	var before := _paths.build_count
	var t := s.active_layer().traces.get_trace(a).copy()
	t.points[1].pos = Vector2(7500, 7100)
	s.active_layer().replace_trace(t)
	_paths.flush()
	assert_eq(_paths.build_count, before + 1)
	s.delete_trace(a)
	_paths.flush()
	assert_eq(_paths.cores.get_child_count(), 1)


# Spec: a trace's part on a locked chunk is not drawn; it appears when the chunk is unlocked (review).
func test_rien_ne_se_dessine_sur_un_bloc_verrouille():
	var s := _session()
	_trace(s, "riviere", Vector2(9800, 7400), Vector2(10900, 7400))
	_trace(s, "route", Vector2(10000, 7000), Vector2(10600, 7800))
	_paths = PathsView.new()
	_paths.bind(s.world, s.trace_space)
	_bridges = BridgesView.new()
	_bridges.bind(s.world, s.trace_space)
	_bridges.refresh()
	var locked := Vector2i(10, 7)
	assert_false(s.world.is_unlocked(locked))
	assert_eq(_bridges.shown.size(), 0) # the crossing is on the locked chunk
	var mask := _paths.open_image
	assert_eq(mask.get_pixelv(locked).r, 0.0)
	assert_eq(mask.get_pixelv(Vector2i(9, 7)).r, 1.0)
	for m in _paths.edges.get_children() + _paths.cores.get_children():
		assert_eq(((m as MeshInstance2D).material as ShaderMaterial).get_shader_parameter("open_chunks"), _paths.open_mask)
	s.execute(UnlockChunkCommand.new(s.world, locked))
	_paths.flush()
	_bridges.refresh()
	assert_eq(_paths.open_image.get_pixelv(locked).r, 1.0)
	assert_eq(_bridges.shown.size(), 1)
