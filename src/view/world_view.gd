class_name WorldView
extends Node2D
## Draws the locked background (animated grey grid, ADR-0010) and one ChunkView per unlocked chunk.
## A layer chunk that changed has its GPU slice re-sent once per frame, then the same layer's neighbours when its
## edges changed; the ChunkCompositor then re-renders the combined chunks (ADR-0013).

## A short message for the player (relayed by EditorUI to the status bar).
signal notice(text: String)

const LOCKED_SHADER := preload("res://src/view/shaders/locked_grid.gdshader")
const GRID_CELLS_PER_CHUNK := 8
const HOVER_COLOR := Color(0.85, 0.82, 0.75, 0.6)
const BRUSH_COLOR := Color("#c8a86a")
## Height of a mannequin, head to feet (an average adventurer, ADR-0003).
const MANNEQUIN_HEIGHT := 22.0
## A click this close to a mannequin (world units, or 10 pixels on screen when zoomed out) removes it.
const MANNEQUIN_PICK_RADIUS := 14.0

var grid_everywhere := false
var refresh_count := 0 ## number of layer slices re-sent (tests, debugging)

var _world: WorldData
var _registry: GroundTypeRegistry
var _details: DetailTypeRegistry
var _views: Dictionary = {} # Vector2i -> ChunkView
var _queue: Dictionary = {} # Vector3i(layer id, x, y) -> true: layer slices to re-send
var _compositor: ChunkCompositor
var _hover := Vector2i.ZERO
var _hover_visible := false
var _background: LockedBackground
var _cursor: BrushCursor
var _mannequins: Mannequins
var _decor: DecorView
var _decor_atlas: DecorAtlas


## decor: the decor catalogue (ADR-0015); without it no decor is shown.
func bind_world(world: WorldData, registry: GroundTypeRegistry, details: DetailTypeRegistry = null,
		decor: DecorTypeRegistry = null) -> void:
	if _world != null:
		_world.chunk_unlocked.disconnect(_on_chunk_unlocked)
		_world.chunk_locked.disconnect(_on_chunk_locked)
		_world.layer_chunk_changed.disconnect(_on_layer_chunk_changed)
		_world.layers_changed.disconnect(_on_layers_changed)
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
	_ensure_background()
	_background.rect = _world.world_rect()
	_background.queue_redraw()
	_world.chunk_unlocked.connect(_on_chunk_unlocked)
	_world.chunk_locked.connect(_on_chunk_locked)
	_world.layer_chunk_changed.connect(_on_layer_chunk_changed)
	_world.layers_changed.connect(_on_layers_changed)
	for c in _world.unlocked_coords():
		_add_view(c)
	if decor != null:
		_ensure_decor(decor)
		_decor.bind(world, decor, _decor_atlas)
	clear_mannequins()
	_hover_visible = false
	queue_redraw()


## Outline of the locked chunk under the cursor (unlock tool).
func set_hover_chunk(c: Vector2i, visible_flag: bool) -> void:
	var show := visible_flag and _world != null and _world.can_unlock(c)
	if show == _hover_visible and c == _hover:
		return
	_hover = c
	_hover_visible = show
	queue_redraw()


## Shows the reference grid over all the terrain (G key), not only on blank play space (ADR-0012).
func set_grid_everywhere(on: bool) -> void:
	grid_everywhere = on
	for v in _views.values():
		v.set_grid_everywhere(on)


## 1-pixel circle showing the brush size under the cursor.
func set_brush_cursor(world_pos: Vector2, diameter: float, visible_flag: bool) -> void:
	if _cursor == null:
		_cursor = BrushCursor.new()
		_cursor.z_index = 10
		add_child(_cursor)
	_cursor.visible = visible_flag
	_cursor.position = world_pos
	if _cursor.radius != diameter * 0.5:
		_cursor.radius = diameter * 0.5
		_cursor.queue_redraw()


## Places a mannequin at world_pos, or removes the one under it. True when one was placed.
func toggle_mannequin_at(world_pos: Vector2) -> bool:
	_ensure_mannequins()
	var zoom := get_viewport().get_canvas_transform().get_scale().x if is_inside_tree() else 1.0
	var pick := maxf(MANNEQUIN_PICK_RADIUS, 10.0 / maxf(zoom, 0.001))
	for i in _mannequins.points.size():
		if _mannequins.points[i].distance_to(world_pos) <= pick:
			_mannequins.points.remove_at(i)
			_mannequins.queue_redraw()
			return false
	_mannequins.points.append(world_pos)
	_mannequins.queue_redraw()
	return true


func mannequins() -> Array[Vector2]:
	return _mannequins.points.duplicate() if _mannequins != null else [] as Array[Vector2]


func clear_mannequins() -> void:
	if _mannequins != null:
		_mannequins.points.clear()
		_mannequins.queue_redraw()


## Translucent mannequin under the cursor while the mannequin tool is selected.
func set_mannequin_ghost(world_pos: Vector2, visible_flag: bool) -> void:
	_ensure_mannequins()
	if _mannequins.ghost_visible != visible_flag or (visible_flag and _mannequins.ghost != world_pos):
		_mannequins.ghost = world_pos
		_mannequins.ghost_visible = visible_flag
		_mannequins.queue_redraw()


func _ensure_mannequins() -> void:
	if _mannequins == null:
		_mannequins = Mannequins.new()
		_mannequins.z_index = 9 # above the ground, under the brush cursor
		add_child(_mannequins)

func _process(_delta: float) -> void:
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


func _draw() -> void:
	if _world == null:
		return
	if _hover_visible:
		var size := float(WorldData.CHUNK_SIZE)
		draw_rect(Rect2(Vector2(_hover) * size, Vector2(size, size)), HOVER_COLOR, false, 2.0 / maxf(get_viewport().get_camera_2d().zoom.x, 0.001) if get_viewport().get_camera_2d() else 2.0)


func _add_view(c: Vector2i) -> void:
	var view := ChunkView.new()
	view.setup(_world, c, _compositor, _registry, grid_everywhere, _details)
	add_child(view)
	_views[c] = view


func _on_chunk_unlocked(c: Vector2i) -> void:
	_add_view(c)
	_request_neighbors(c)
	if c == _hover:
		_hover_visible = false
		queue_redraw()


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
	mat.shader = LOCKED_SHADER
	mat.set_shader_parameter("cell_size", float(WorldData.CHUNK_SIZE) / GRID_CELLS_PER_CHUNK)
	_background.material = mat
	add_child(_background)


## The whole world rectangle, shaded by locked_grid.gdshader.
class LockedBackground extends Node2D:
	var rect := Rect2()

	func _draw() -> void:
		draw_rect(rect, Color.WHITE)


## Brush outline, drawn above the chunks.
class BrushCursor extends Node2D:
	var radius := 48.0

	func _draw() -> void:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, BRUSH_COLOR, -1.0)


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
