class_name WaterChoiceCommand
extends EditCommand
## The type or the colour the player gave to a water body (ADR-0022 §8): all the choices before and after.

var _world: WorldData
var _label: String
var _before: Array[WaterChoice]
var _after: Array[WaterChoice]


func _init(world: WorldData, p_label: String, before: Array, after: Array) -> void:
	_world = world
	_label = p_label
	_before = WaterChoice.copy_all(before)
	_after = WaterChoice.copy_all(after)


func apply() -> void:
	_world.set_water_choices(WaterChoice.copy_all(_after))


func revert() -> void:
	_world.set_water_choices(WaterChoice.copy_all(_before))


func label() -> String:
	return _label
