class_name UnlockChunkCommand
extends EditCommand
## Unlocks a blank chunk; undo locks it again (ADR-0008).

var _world: WorldData
var _coord: Vector2i
var _ground_id: String


func _init(world: WorldData, coord: Vector2i, ground_id: String) -> void:
	_world = world
	_coord = coord
	_ground_id = ground_id


func apply() -> void:
	_world.unlock_chunk(_coord, _ground_id)


func revert() -> void:
	_world.lock_chunk(_coord)


func label() -> String:
	return "Débloquer le bloc (%d, %d)" % [_coord.x, _coord.y]
