class_name CompositeCommand
extends EditCommand
## Several commands that form one undo step: applied in order, reverted in reverse order.

var _parts: Array[EditCommand]
var _label: String


func _init(parts: Array[EditCommand], p_label: String) -> void:
	_parts = parts
	_label = p_label


func apply() -> void:
	for p in _parts:
		p.apply()


func revert() -> void:
	for i in range(_parts.size() - 1, -1, -1):
		_parts[i].revert()


func label() -> String:
	return _label


func memory_cost() -> int:
	var total := 0
	for p in _parts:
		total += p.memory_cost()
	return total
