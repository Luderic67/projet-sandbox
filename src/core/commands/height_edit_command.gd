class_name HeightEditCommand
extends EditCommand
## A change of the ground height (ADR-0022 §8): the bytes of each touched chunk before and after, and the player's
## water choices, whose anchors may move with the shores.

var _world: WorldData
var _label: String
var _bytes := {} # Vector2i -> [before, after]
var _choices_before: Array[WaterChoice]
var _choices_after: Array[WaterChoice]


func _init(world: WorldData, p_label: String, bytes: Dictionary, choices_before: Array, choices_after: Array) -> void:
	_world = world
	_label = p_label
	_bytes = bytes
	_choices_before = WaterChoice.copy_all(choices_before)
	_choices_after = WaterChoice.copy_all(choices_after)


func apply() -> void:
	_restore(1, _choices_after)


func revert() -> void:
	_restore(0, _choices_before)


func label() -> String:
	return _label


func memory_cost() -> int:
	return _bytes.size() * 2 * HeightChunk.N * HeightChunk.N


func _restore(side: int, choices: Array[WaterChoice]) -> void:
	var area := Rect2()
	for c in _bytes:
		_world.set_height(c, HeightChunk.from_bytes(c, _bytes[c][side]))
		var r := WorldData.chunk_rect(c)
		area = r if area.size == Vector2.ZERO else area.merge(r)
	_world.set_water_choices(WaterChoice.copy_all(choices))
	if area.size != Vector2.ZERO:
		_world.notify_height(area)
