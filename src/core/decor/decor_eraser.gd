class_name DecorEraser
extends RefCounted
## The decor part of the eraser (ADR-0015 §2): removes the elements of the checked types whose foot is under the
## brush, a stamp every quarter of the diameter along the stroke.

var _layer: LayerData
var _label: String
var _radius: float
var _types := {}
var _removed: Array[DecorItem] = []
var _last := Vector2.INF
var _step := 1.0


func _init(layer: LayerData, p_label: String, diameter: float, type_ids: PackedStringArray) -> void:
	_layer = layer
	_label = p_label
	_radius = diameter * 0.5
	_step = maxf(diameter * 0.25, 2.0)
	for id in type_ids:
		_types[id] = true


func stroke_to(pos: Vector2) -> void:
	if _last == Vector2.INF:
		_stamp(pos)
		_last = pos
		return
	var d := _last.distance_to(pos)
	if d < _step:
		return
	var n := int(d / _step)
	var dir := (pos - _last) / d
	for i in n:
		_last += dir * _step
		_stamp(_last)


## The command of the stroke (already applied), null when nothing was removed.
func finish() -> DecorEditCommand:
	if _removed.is_empty():
		return null
	return DecorEditCommand.new(_layer, _label, _removed, [] as Array[DecorItem])


func _stamp(center: Vector2) -> void:
	for it in _layer.decor.in_circle(center, _radius):
		if _types.has(it.type_id):
			_removed.append(_layer.remove_decor(it.id))
