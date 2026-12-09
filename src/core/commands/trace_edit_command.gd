class_name TraceEditCommand
extends EditCommand
## A change of the traces of one layer (ADR-0020 §3): copies of the touched traces before and after. An id only
## in `after` was added, only in `before` removed, in both changed.

const TRACE_COST := 400

var _layer: LayerData
var _label: String
var _before: Array[Trace] = []
var _after: Array[Trace] = []


func _init(layer: LayerData, p_label: String, before: Array[Trace], after: Array[Trace]) -> void:
	_layer = layer
	_label = p_label
	for t in before:
		_before.append(t.copy())
	for t in after:
		_after.append(t.copy())


func apply() -> void:
	_restore(_before, _after)


func revert() -> void:
	_restore(_after, _before)


func label() -> String:
	return _label


func memory_cost() -> int:
	var n := 0
	for t in _before + _after:
		n += 1 + t.points.size()
	return TRACE_COST * n


func is_empty() -> bool:
	return _before.is_empty() and _after.is_empty()


func _restore(from: Array[Trace], to: Array[Trace]) -> void:
	var keep := {}
	for t in to:
		keep[t.id] = true
	for t in from:
		if not keep.has(t.id):
			_layer.remove_trace(t.id)
	for t in to:
		_layer.add_trace(t.copy())
