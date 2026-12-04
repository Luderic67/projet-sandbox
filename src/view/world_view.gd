class_name WorldView
extends Node2D
## Draws the locked background (animated grey grid, ADR-0010) and one ChunkView per unlocked chunk.
## Chunks whose ground changed are rebuilt once per frame; their neighbours too when their edges changed.

const LOCKED_SHADER := preload("res://src/view/shaders/locked_grid.gdshader")
const GRID_CELLS_PER_CHUNK := 8
const HOVER_COLOR := Color(0.85, 0.82, 0.75, 0.6)
const BRUSH_COLOR := Color("#c8a86a")

var grid_everywhere := false
var refresh_count := 0 ## number of chunk rebuilds (tests, debugging)

var _world: WorldData
var _registry: GroundTypeRegistry
var _views: Dictionary = {} # Vector2i -> ChunkView
var _queue: Dictionary = {} # Vector2i -> true
var _hover := Vector2i.ZERO
var _hover_visible := false
var _background: LockedBackground
var _cursor: BrushCursor


func bind_world(world: WorldData, registry: GroundTypeRegistry) -> void:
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
	_ensure_background()
	_background.rect = _world.world_rect()
	_background.queue_redraw()
	_world.chunk_unlocked.connect(_on_chunk_unlocked)
	_world.chunk_locked.connect(_on_chunk_locked)
	_world.layer_chunk_changed.connect(_on_layer_chunk_changed)
	_world.layers_changed.connect(_on_layers_changed)
	for c in _world.unlocked_coords():
		_add_view(c)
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


func _process(_delta: float) -> void:
	if _queue.is_empty():
		return
	var todo := _queue.keys()
	_queue.clear()
	var done := {}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if done.has(c) or not _views.has(c):
			continue
		done[c] = true
		refresh_count += 1
		if _views[c].refresh(_world, _registry):
			for nc in _neighbors8(c):
				if not done.has(nc):
					todo.append(nc)


func _draw() -> void:
	if _world == null:
		return
	if _hover_visible:
		var size := float(WorldData.CHUNK_SIZE)
		draw_rect(Rect2(Vector2(_hover) * size, Vector2(size, size)), HOVER_COLOR, false, 2.0 / maxf(get_viewport().get_camera_2d().zoom.x, 0.001) if get_viewport().get_camera_2d() else 2.0)


func _add_view(c: Vector2i) -> void:
	var view := ChunkView.new()
	view.setup(_world, c, _registry, grid_everywhere)
	add_child(view)
	_views[c] = view


func _on_chunk_unlocked(c: Vector2i) -> void:
	_add_view(c)
	_queue_neighbors(c)
	if c == _hover:
		_hover_visible = false
		queue_redraw()


func _on_chunk_locked(c: Vector2i) -> void:
	var view: ChunkView = _views.get(c)
	if view != null:
		view.queue_free()
		_views.erase(c)
	_queue_neighbors(c)


func _on_ground_changed(c: Vector2i) -> void:
	_queue[c] = true


func _on_layer_chunk_changed(_layer_id: int, c: Vector2i) -> void:
	_on_ground_changed(c)


func _on_layers_changed() -> void:
	for c in _views:
		_queue[c] = true


func _queue_neighbors(c: Vector2i) -> void:
	for nc in _neighbors8(c):
		_queue[nc] = true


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
