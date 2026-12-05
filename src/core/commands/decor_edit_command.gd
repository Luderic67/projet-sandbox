class_name DecorEditCommand
extends EditCommand
## A change of the decor of one layer (ADR-0015 §1): copies of the touched elements before and after. An id only
## in `after` was added, only in `before` removed, in both changed.

const ITEM_COST := 160

var _layer: LayerData
var _label: String
var _before: Array[DecorItem] = []
var _after: Array[DecorItem] = []


func _init(layer: LayerData, p_label: String, before: Array[DecorItem], after: Array[DecorItem]) -> void:
	_layer = layer
	_label = p_label
	for it in before:
		_before.append(it.copy())
	for it in after:
		_after.append(it.copy())


func apply() -> void:
	_restore(_before, _after)


func revert() -> void:
	_restore(_after, _before)


func label() -> String:
	return _label


func memory_cost() -> int:
	return ITEM_COST * (_before.size() + _after.size())


## True when the command changes nothing.
func is_empty() -> bool:
	return _before.is_empty() and _after.is_empty()


## Removes the elements of `from` that `to` does not hold, then puts copies of `to`.
func _restore(from: Array[DecorItem], to: Array[DecorItem]) -> void:
	var keep := {}
	for it in to:
		keep[it.id] = true
	for it in from:
		if not keep.has(it.id):
			_layer.remove_decor(it.id)
	for it in to:
		_layer.add_decor(it.copy())
