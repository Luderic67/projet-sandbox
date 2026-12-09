class_name WaterEditCommand
extends EditCommand
## A change of the lakes of one layer (ADR-0020 §3): the bytes of each touched chunk before and after, null for a
## chunk without water.

var _layer: LayerData
var _label: String
var _before := {}
var _after := {}


func _init(layer: LayerData, p_label: String, before: Dictionary, after: Dictionary) -> void:
	_layer = layer
	_label = p_label
	_before = before.duplicate()
	_after = after.duplicate()


func apply() -> void:
	_restore(_after)


func revert() -> void:
	_restore(_before)


## The chunks the command touches.
func chunks() -> Array:
	var out := _before.keys()
	for c in _after:
		if not _before.has(c):
			out.append(c)
	return out


func label() -> String:
	return _label


func memory_cost() -> int:
	var n := 0
	for d in [_before, _after]:
		for c in d:
			if d[c] != null:
				n += (d[c] as PackedByteArray).size()
	return n


func is_empty() -> bool:
	for c in _before:
		if _before[c] != _after.get(c):
			return false
	for c in _after:
		if not _before.has(c) and _after[c] != null:
			return false
	return true


func _restore(state: Dictionary) -> void:
	for c in state:
		var b = state[c]
		_layer.set_water(c, null if b == null else WaterChunk.from_bytes(c, b))
