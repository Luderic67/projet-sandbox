class_name WorldView
extends Node2D
## Draws the void around the world (dots and fog, ADR-0021) and one ChunkView per unlocked chunk.
## A layer chunk that changed has its GPU slice re-sent once per frame, then the same layer's neighbours when its
## edges changed; the ChunkCompositor then re-renders the combined chunks (ADR-0013).

## A short message for the player (relayed by EditorUI to the status bar).
signal notice(text: String)

const VOID_SHADER := preload("res://src/view/shaders/border_void.gdshader")
const GRID_CELLS_PER_CHUNK := 8
const BRUSH_COLOR := Color("#f0f4f8") # the brush ring, with the cold glow of the void (ADR-0021 §5)
const BRUSH_GLOW := Color(0.745, 0.843, 0.941, 0.16)
## Individuals in a crowd of mannequins (spec « Le mannequin sur la carte »).
const CROWD_SIZE := 50
const GHOST_ALPHA := 0.55

var grid_everywhere := false
var refresh_count := 0 ## number of layer slices re-sent (tests, debugging)

var _world: WorldData
var _registry: GroundTypeRegistry
var _details: DetailTypeRegistry
var _views: Dictionary = {} # Vector2i -> ChunkView
var _queue: Dictionary = {} # Vector3i(layer id, x, y) -> true: layer slices to re-send
var _compositor: ChunkCompositor
var heights: HeightTextures
var _unlock_hover: UnlockHover
var _background: LockedBackground
var _mask := BorderMask.new()
var _clouds: CloudShadows
var _edge_fog: EdgeFog
var _cursor: BrushCursor
var _mannequins := Mannequins.new()
var _race_parts: RacePartRegistry
var _character_atlas: CharacterAtlas
var _characters: CharacterView
var _ghost_characters: CharacterView
var _decor: DecorView
var _decor_atlas: DecorAtlas
## The adventurers of the simulation (ADR-0017 §5), drawn with the mannequins by the same CharacterView.
var adventurers: AdventurersView
var _adventurer_groups: Array[CharacterGroup] = []
## Water, paths, bridges and worn ground (ADR-0020 §4): above the chunks, under the decor.
var _traces_root: Node2D
## The handles of the chosen river or path (the River and Path tools).
var trace_handles: TraceHandles
var _space: TraceSpace
var _bodies: WaterBodies
var water: WaterView
var wear: WearView
var paths: PathsView
var bridges: BridgesView


## decor: the decor catalogue (ADR-0015); without it no decor is shown. race_parts: the catalogue of the race parts
## (ADR-0016); without it no mannequin is shown.
func bind_world(world: WorldData, registry: GroundTypeRegistry, details: DetailTypeRegistry = null,
		decor: DecorTypeRegistry = null, race_parts: RacePartRegistry = null) -> void:
	if _world != null:
		_world.chunk_unlocked.disconnect(_on_chunk_unlocked)
		_world.chunk_locked.disconnect(_on_chunk_locked)
		_world.layer_chunk_changed.disconnect(_on_layer_chunk_changed)
		_world.layers_changed.disconnect(_on_layers_changed)
		if _world.races_changed.is_connected(_on_races_changed):
			_world.races_changed.disconnect(_on_races_changed)
	for v in _views.values():
		v.queue_free()
	_views.clear()
	_queue.clear()
	_world = world
	_registry = registry
	_details = details
	_ensure_compositor()
	_compositor.directional = details.directional_ids() if details != null else PackedStringArray()
	_compositor.bind(world)
	if heights == null:
		heights = HeightTextures.new()
		heights.name = "Heights"
		add_child(heights)
	heights.bind(world)
	_mask.bind(world)
	_ensure_background()
	_background.rect = _world.world_rect()
	_background.queue_redraw()
	_clouds.bind(_mask, _world.world_rect())
	_edge_fog.bind(_mask, _world.world_rect())
	_world.chunk_unlocked.connect(_on_chunk_unlocked)
	_world.chunk_locked.connect(_on_chunk_locked)
	_world.layer_chunk_changed.connect(_on_layer_chunk_changed)
	_world.layers_changed.connect(_on_layers_changed)
	for c in _world.unlocked_coords():
		_add_view(c)
	if decor != null:
		_ensure_decor(decor)
		_decor.bind(world, decor, _decor_atlas)
	if race_parts != null:
		_ensure_characters(race_parts)
		_world.races_changed.connect(_on_races_changed)
	if _characters != null:
		_characters.set_occlusion(_decor, world)
	_adventurer_groups.clear()
	clear_mannequins()
	_on_races_changed()
	_bind_traces()
	_ensure_background()
	_unlock_hover.hide_chunk()


## Outline of the locked chunk under the cursor (unlock tool), if it can be unlocked.
func set_hover_chunk(c: Vector2i, visible_flag: bool) -> void:
	_ensure_background()
	var show := visible_flag and _world != null and _world.can_unlock(c)
	if not show:
		_unlock_hover.hide_chunk()
	elif not _unlock_hover.visible or _unlock_hover.chunk != c:
		_unlock_hover.show_chunk(c)


func unlock_hover() -> UnlockHover:
	_ensure_background()
	return _unlock_hover


func brush_cursor() -> BrushCursor:
	return _cursor


## Where the mouse is, for the halo of lit dots in the void (on: false hides it).
func set_pointer(world_pos: Vector2, on: bool) -> void:
	_ensure_background()
	var mat := _background.material as ShaderMaterial
	mat.set_shader_parameter("pointer_world", world_pos)
	mat.set_shader_parameter("pointer_on", on)


func background_material() -> ShaderMaterial:
	_ensure_background()
	return _background.material as ShaderMaterial


## Measures only (--bench-brume): turns the dots' animation, the fog, the halo and the clouds on or off.
func set_border_enabled(on: bool) -> void:
	background_material().set_shader_parameter("enabled", on)
	_edge_fog.shader_material().set_shader_parameter("enabled", on)
	_clouds.shader_material().set_shader_parameter("enabled", on)


func border_mask() -> BorderMask:
	return _mask


func edge_fog() -> EdgeFog:
	return _edge_fog


func cloud_shadows() -> CloudShadows:
	return _clouds


func decor_z() -> int:
	return _decor.z_index if _decor != null else 1


## Shows the reference grid over all the terrain (G key), not only on blank play space (ADR-0012).
func set_grid_everywhere(on: bool) -> void:
	grid_everywhere = on
	for v in _views.values():
		v.set_grid_everywhere(on)
	if water != null:
		water.set_grid(on)


## 1-pixel circle showing the brush size under the cursor.
func set_brush_cursor(world_pos: Vector2, diameter: float, visible_flag: bool) -> void:
	if _cursor == null:
		_cursor = BrushCursor.new()
		_cursor.z_index = 12 # above the front fog (10)
		add_child(_cursor)
	_cursor.visible = visible_flag
	_cursor.position = world_pos
	var zoom := get_viewport().get_canvas_transform().get_scale().x if is_inside_tree() else 1.0
	if _cursor.radius != diameter * 0.5 or _cursor.zoom != zoom:
		_cursor.radius = diameter * 0.5
		_cursor.zoom = zoom
		_cursor.queue_redraw()


## Places mannequins of race race_id at world_pos: one individual, or a crowd of CROWD_SIZE in groups of 1 to 3 on
## unlocked chunks. A click on a group (its ring, or the shadow of a lone individual, at least 10 pixels on screen)
## removes it instead. Returns the number of individuals placed.
func place_mannequin(world_pos: Vector2, race_id: int, crowd: bool) -> int:
	if _characters == null or _world == null or _world.race_by_id(race_id) == null:
		return 0
	var zoom := get_viewport().get_canvas_transform().get_scale().x if is_inside_tree() else 1.0
	var hit := _mannequins.index_at(world_pos, _races_by_id(), 10.0 / maxf(zoom, 0.001))
	if hit >= 0:
		_mannequins.groups.remove_at(hit)
		_refresh_groups()
		return 0
	var placed := 0
	if crowd:
		var w := _world
		var can_stand := func(p: Vector2) -> bool: return w.is_unlocked(WorldData.chunk_coord_at(p))
		for entry in CrowdPlacer.place(world_pos, CROWD_SIZE, _mannequins.next_seed, can_stand):
			_mannequins.add(entry["foot"], race_id, entry["n"], entry["dir"])
			placed += entry["n"]
	else:
		_mannequins.add(world_pos, race_id, 1, Mannequins.dir_of(_mannequins.next_seed))
		placed = 1
	_refresh_groups()
	_update_ghost_seed()
	return placed


func mannequin_groups() -> Array[CharacterGroup]:
	return _mannequins.groups.duplicate()


func clear_mannequins() -> void:
	_mannequins.clear()
	if _characters != null:
		_refresh_groups()


## The individual the next click places, translucent under the cursor while the mannequin tool is selected.
func set_mannequin_ghost(world_pos: Vector2, race_id: int, visible_flag: bool) -> void:
	if _ghost_characters == null:
		return
	var shown := visible_flag and _world != null and _world.race_by_id(race_id) != null
	var current := _ghost_characters.groups()
	if not shown:
		if not current.is_empty():
			_ghost_characters.set_groups([] as Array[CharacterGroup])
		return
	var graine := _mannequins.next_seed
	if current.size() == 1 and current[0].members[0] == Vector2i(race_id, graine):
		if current[0].foot != world_pos:
			current[0].foot = world_pos
			_ghost_characters.mark_dirty()
		return
	var g := CharacterGroup.make(0, world_pos, Mannequins.dir_of(graine), [Vector2i(race_id, graine)])
	g.alpha = GHOST_ALPHA
	_ghost_characters.set_groups([g] as Array[CharacterGroup])


## The atlas of the character parts (null until a race catalogue is bound).
func character_atlas() -> CharacterAtlas:
	return _character_atlas


func character_view() -> CharacterView:
	return _characters


func ghost_view() -> CharacterView:
	return _ghost_characters


func _update_ghost_seed() -> void:
	var current := _ghost_characters.groups()
	if current.size() == 1:
		set_mannequin_ghost(current[0].foot, current[0].members[0].x, true)


func _races_by_id() -> Dictionary:
	var out := {}
	if _world != null:
		for r in _world.races:
			out[r.id] = r
	return out


func _on_races_changed() -> void:
	if _characters == null or _world == null:
		return
	_characters.set_races(_world.races)
	_ghost_characters.set_races(_world.races)
	if _mannequins.remove_missing(_races_by_id()):
		_refresh_groups()


func _ensure_characters(race_parts: RacePartRegistry) -> void:
	if _characters != null and _race_parts == race_parts:
		return
	_race_parts = race_parts
	if _character_atlas == null:
		_character_atlas = CharacterAtlas.new()
		add_child(_character_atlas)
		_characters = CharacterView.new()
		_characters.z_index = 9 # above the ground and the decor, under the brush cursor
		add_child(_characters)
		adventurers = AdventurersView.new()
		add_child(adventurers)
		_ghost_characters = CharacterView.new()
		_ghost_characters.z_index = 9
		add_child(_ghost_characters)
	_character_atlas.build(race_parts)
	_characters.bind(race_parts, _character_atlas)
	_ghost_characters.bind(race_parts, _character_atlas)

## The adventurers to show come from this session (main binds it once).
func bind_session(session: WorldSession) -> void:
	if adventurers != null:
		adventurers.bind(session, _characters)
	_space = session.trace_space
	_bodies = session.water_bodies
	_bind_traces()


func _bind_traces() -> void:
	if _space == null or _world == null:
		return
	if _traces_root == null:
		_traces_root = Node2D.new()
		_traces_root.name = "Traces"
		add_child(_traces_root)
		wear = WearView.new()
		wear.name = "Wear"
		_traces_root.add_child(wear)
		water = WaterView.new()
		water.name = "Water"
		_traces_root.add_child(water)
		paths = PathsView.new()
		paths.name = "Paths"
		_traces_root.add_child(paths)
		bridges = BridgesView.new()
		bridges.name = "Bridges"
		_traces_root.add_child(bridges)
		trace_handles = TraceHandles.new()
		trace_handles.name = "TraceHandles"
		trace_handles.visible = false
		_traces_root.add_child(trace_handles)
	_keep_traces_above_chunks()
	wear.bind(_world)
	paths.bind(_world, _space)
	water.bind(_world, _space, _bodies, heights)
	bridges.bind(_world, _space)


## The chunks are drawn first (same z_index, tree order), then the traces.
func _keep_traces_above_chunks() -> void:
	if _traces_root != null:
		move_child(_traces_root, get_child_count() - 1)


## Mannequins and adventurers, together, to the character view.
func _refresh_groups() -> void:
	if _characters == null:
		return
	var all: Array[CharacterGroup] = _mannequins.groups.duplicate()
	all.append_array(_adventurer_groups)
	_characters.set_groups(all)


func _process(_delta: float) -> void:
	if adventurers != null and _characters != null:
		var groups := adventurers.build_groups()
		if not groups.is_empty() or not _adventurer_groups.is_empty():
			_adventurer_groups = groups
			_refresh_groups()
	if _compositor != null and get_viewport() != null:
		var r := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
		_compositor.set_view_rect(r)
	if _queue.is_empty():
		return
	var todo := _queue.keys()
	_queue.clear()
	var done := {}
	while not todo.is_empty():
		var k: Vector3i = todo.pop_back()
		var c := Vector2i(k.y, k.z)
		if done.has(k) or not _views.has(c):
			continue
		done[k] = true
		refresh_count += 1
		if _compositor.refresh_slice(k.x, c):
			for nc in _neighbors8(c):
				var nk := Vector3i(k.x, nc.x, nc.y)
				if _views.has(nc) and not done.has(nk):
					todo.append(nk)


func _add_view(c: Vector2i) -> void:
	var view := ChunkView.new()
	view.setup(_world, c, _compositor, _registry, grid_everywhere, _details, heights)
	add_child(view)
	_views[c] = view
	_keep_traces_above_chunks()


func _on_chunk_unlocked(c: Vector2i) -> void:
	_add_view(c)
	_request_neighbors(c)
	if _unlock_hover != null and c == _unlock_hover.chunk:
		_unlock_hover.hide_chunk()


func _on_chunk_locked(c: Vector2i) -> void:
	var view: ChunkView = _views.get(c)
	if view != null:
		view.queue_free()
		_views.erase(c)
	_compositor.release(c)
	_request_neighbors(c)


func _on_layer_chunk_changed(layer_id: int, c: Vector2i) -> void:
	_queue[Vector3i(layer_id, c.x, c.y)] = true


## Visibility, order, opacity: uniforms only; the compositor rebuilds the arrays of a chunk whose set of
## layers changed (creation, deletion, merge).
func _on_layers_changed() -> void:
	for c in _views:
		_compositor.request(c)


## A neighbour was unlocked or locked: the borders of the chunks around it change.
func _request_neighbors(c: Vector2i) -> void:
	for nc in _neighbors8(c):
		_compositor.request(nc, true)


func _on_composited(c: Vector2i) -> void:
	var view: ChunkView = _views.get(c)
	if view != null:
		view.refresh(_registry)


func _ensure_compositor() -> void:
	if _compositor != null:
		return
	_compositor = ChunkCompositor.new()
	_compositor.composited.connect(_on_composited)
	_compositor.notice.connect(func(text: String): notice.emit(text))
	add_child(_compositor)


static func _neighbors8(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx != 0 or dy != 0:
				out.append(c + Vector2i(dx, dy))
	return out


func _ensure_background() -> void:
	if _background != null:
		return
	_background = LockedBackground.new()
	_background.z_index = -1 # under this node's own drawing (hover) and the chunks
	var mat := ShaderMaterial.new()
	mat.shader = VOID_SHADER
	_set_border_params(mat)
	mat.set_shader_parameter("pointer_on", false)
	mat.set_shader_parameter("cell_size", float(WorldData.CHUNK_SIZE) / GRID_CELLS_PER_CHUNK)
	_background.material = mat
	add_child(_background)
	# Above the decor and the characters (z 10), the clouds first so the front fog covers them (ADR-0021 §3, §4).
	_clouds = CloudShadows.new()
	add_child(_clouds)
	_edge_fog = EdgeFog.new()
	add_child(_edge_fog)
	_unlock_hover = UnlockHover.new()
	add_child(_unlock_hover)


func _set_border_params(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("mask", _mask.texture())
	mat.set_shader_parameter("chunk_size", float(WorldData.CHUNK_SIZE))
	mat.set_shader_parameter("max_chunks", WorldData.MAX_CHUNKS)


## The whole world rectangle, shaded by border_void.gdshader (the fog and the clouds too, with their shaders).
class LockedBackground extends Node2D:
	var rect := Rect2()

	func _draw() -> void:
		draw_rect(rect, Color.WHITE)


## Brush ring, above the chunks and the fog: a wide faint glow, then a 1-pixel white ring (widths on screen).
class BrushCursor extends Node2D:
	var radius := 48.0
	var zoom := 1.0

	func _draw() -> void:
		var z := maxf(zoom, 0.001)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, BRUSH_GLOW, 5.0 / z, true)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, BRUSH_COLOR, -1.0, true)


# --- Decor (ADR-0015 §4) ---------------------------------------------------------------------------------

## Ghost of the element the place tool would put (null hides it).
func set_decor_ghost(item: DecorItem) -> void:
	if _decor != null:
		_decor.set_ghost(item)


func set_decor_selection(layer_id: int, ids: PackedInt32Array) -> void:
	if _decor != null:
		_decor.set_selection(layer_id, ids)


func set_selection_rect(r: Rect2, visible_flag: bool) -> void:
	if _decor != null:
		_decor.set_selection_rect(r, visible_flag)


func decor_view() -> DecorView:
	return _decor


func _ensure_decor(registry: DecorTypeRegistry) -> void:
	if _decor != null:
		return
	_decor_atlas = DecorAtlas.new()
	add_child(_decor_atlas)
	_decor_atlas.build(registry)
	_decor = DecorView.new()
	_decor.z_index = 1 # above the chunks, under the mannequins and the brush cursor
	add_child(_decor)
