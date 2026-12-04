class_name UnlockAllCommand
extends EditCommand
## Debug: unlocks every locked chunk in one undoable step (used to measure performance).

var _parts: Array[UnlockChunkCommand] = []


func _init(world: WorldData, ground_id: String) -> void:
	for y in WorldData.MAX_CHUNKS:
		for x in WorldData.MAX_CHUNKS:
			var c := Vector2i(x, y)
			if world.can_unlock(c):
				_parts.append(UnlockChunkCommand.new(world, c, ground_id))


func apply() -> void:
	for p in _parts:
		p.apply()


func revert() -> void:
	for i in range(_parts.size() - 1, -1, -1):
		_parts[i].revert()


func label() -> String:
	return "Débloquer tous les blocs"
