class_name WearEraser
extends RefCounted
## The natural-trail part of the eraser (ADR-0020 §3): clears the wear under the brush along the stroke.

var _wear: WearMap
var _label: String
var _radius: float
var _now: float
var _step: float
var _last := Vector2.INF
var _cells := {} # Vector2i -> [before, after]


func _init(wear: WearMap, p_label: String, diameter: float, now: float) -> void:
	_wear = wear
	_label = p_label
	_radius = diameter * 0.5
	_now = now
	_step = maxf(diameter * 0.25, 2.0)


func stroke_to(pos: Vector2) -> void:
	if _last == Vector2.INF:
		_stamp(pos)
		_last = pos
		return
	var d := _last.distance_to(pos)
	if d < _step:
		return
	var dir := (pos - _last) / d
	for i in int(d / _step):
		_last += dir * _step
		_stamp(_last)


## The command of the stroke (already applied), null when nothing was worn there.
func finish() -> WearEditCommand:
	return null if _cells.is_empty() else WearEditCommand.new(_wear, _label, _cells)


func _stamp(center: Vector2) -> void:
	var changed := _wear.erase_disc(center, _radius, _now)
	for cell in changed:
		if _cells.has(cell):
			_cells[cell][1] = changed[cell][1]
		else:
			_cells[cell] = changed[cell]
