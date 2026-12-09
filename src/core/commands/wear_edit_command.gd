class_name WearEditCommand
extends EditCommand
## The eraser's change of the natural trails (ADR-0020 §3): raw (value, minute) of each touched cell, before and
## after. The only command that touches SimState.

var _wear: WearMap
var _label: String
var _cells := {} # Vector2i -> [Vector2 before, Vector2 after]


func _init(wear: WearMap, p_label: String, cells: Dictionary) -> void:
	_wear = wear
	_label = p_label
	_cells = cells.duplicate()


func apply() -> void:
	for cell in _cells:
		_wear.set_raw(cell, _cells[cell][1])


func revert() -> void:
	for cell in _cells:
		_wear.set_raw(cell, _cells[cell][0])


func label() -> String:
	return _label


func memory_cost() -> int:
	return 32 * _cells.size()


func is_empty() -> bool:
	return _cells.is_empty()
