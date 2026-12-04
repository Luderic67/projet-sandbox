class_name UnlockChunkCommand
extends EditCommand
## Unlocks a chunk; undo locks it again (ADR-0008). Layers are not touched (ADR-0013).

var _world: WorldData
var _coord: Vector2i


func _init(world: WorldData, coord: Vector2i) -> void:
	_world = world
	_coord = coord


func apply() -> void:
	_world.unlock_chunk(_coord)


func revert() -> void:
	_world.lock_chunk(_coord)


func label() -> String:
	return "Débloquer le bloc (%d, %d)" % [_coord.x, _coord.y]
