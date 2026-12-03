class_name WorldView
extends Node2D
## Draws the locked background (neutral grey, ADR-0008) and one ChunkView per unlocked chunk.

const LOCKED_COLOR := Color("#3a3936")
const HOVER_COLOR := Color(0.85, 0.82, 0.75, 0.6)

var _world: WorldData
var _registry: GroundTypeRegistry
var _views: Dictionary = {} # Vector2i -> ChunkView
var _hover := Vector2i.ZERO
var _hover_visible := false


func bind_world(world: WorldData, registry: GroundTypeRegistry) -> void:
	if _world != null:
		_world.chunk_unlocked.disconnect(_on_chunk_unlocked)
		_world.chunk_locked.disconnect(_on_chunk_locked)
	for v in _views.values():
		v.queue_free()
	_views.clear()
	_world = world
	_registry = registry
	_world.chunk_unlocked.connect(_on_chunk_unlocked)
	_world.chunk_locked.connect(_on_chunk_locked)
	for c in _world.unlocked_coords():
		_on_chunk_unlocked(c)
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


func _draw() -> void:
	if _world == null:
		return
	draw_rect(_world.world_rect(), LOCKED_COLOR)
	if _hover_visible:
		var size := float(WorldData.CHUNK_SIZE)
		draw_rect(Rect2(Vector2(_hover) * size, Vector2(size, size)), HOVER_COLOR, false, 2.0 / maxf(get_viewport().get_camera_2d().zoom.x, 0.001) if get_viewport().get_camera_2d() else 2.0)


func _on_chunk_unlocked(c: Vector2i) -> void:
	var view := ChunkView.new()
	view.setup(_world.get_chunk(c), _registry)
	add_child(view)
	_views[c] = view
	if c == _hover:
		_hover_visible = false
		queue_redraw()


func _on_chunk_locked(c: Vector2i) -> void:
	var view: ChunkView = _views.get(c)
	if view != null:
		view.queue_free()
		_views.erase(c)
