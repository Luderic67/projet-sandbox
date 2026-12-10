class_name BorderMask
extends RefCounted
## Which chunks are unlocked, as a MAX_CHUNKS × MAX_CHUNKS R8 texture (255 unlocked, 0 locked) that the border
## shaders read with texelFetch (ADR-0021 §1). Follows the world's unlock and lock signals.

signal changed

var _world: WorldData
var _image: Image
var _texture: ImageTexture


func _init() -> void:
	_image = Image.create_empty(WorldData.MAX_CHUNKS, WorldData.MAX_CHUNKS, false, Image.FORMAT_R8)
	_texture = ImageTexture.create_from_image(_image)


func bind(world: WorldData) -> void:
	if _world != null:
		_world.chunk_unlocked.disconnect(_on_unlocked)
		_world.chunk_locked.disconnect(_on_locked)
	_world = world
	_image.fill(Color.BLACK)
	if world != null:
		for c in world.unlocked_coords():
			_image.set_pixelv(c, Color.WHITE)
		world.chunk_unlocked.connect(_on_unlocked)
		world.chunk_locked.connect(_on_locked)
	_refresh()


func texture() -> ImageTexture:
	return _texture


func value_at(c: Vector2i) -> int:
	return _image.get_pixelv(c).r8


func _on_unlocked(c: Vector2i) -> void:
	_image.set_pixelv(c, Color.WHITE)
	_refresh()


func _on_locked(c: Vector2i) -> void:
	_image.set_pixelv(c, Color.BLACK)
	_refresh()


func _refresh() -> void:
	_texture.update(_image)
	changed.emit()
