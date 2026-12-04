class_name GroundEditCommand
extends EditCommand
## A stroke, fill or generation: compressed before/after rectangles of each touched chunk (ADR-0011).

var _world: WorldData
var _label: String
var _before: Array[ChunkSnapshot]
var _after: Array[ChunkSnapshot]


func _init(world: WorldData, p_label: String, before: Array[ChunkSnapshot], after: Array[ChunkSnapshot]) -> void:
	_world = world
	_label = p_label
	_before = before
	_after = after


func apply() -> void:
	_restore(_after)


func revert() -> void:
	_restore(_before)


func label() -> String:
	return _label


func memory_cost() -> int:
	var total := 0
	for s in _before:
		total += s.byte_size()
	for s in _after:
		total += s.byte_size()
	return total


func _restore(snaps: Array[ChunkSnapshot]) -> void:
	for s in snaps:
		var chunk := _world.get_chunk(s.coord)
		if chunk == null:
			continue
		s.restore(chunk)
		_world.chunk_ground_changed.emit(s.coord)
