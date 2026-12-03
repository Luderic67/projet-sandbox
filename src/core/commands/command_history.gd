class_name CommandHistory
extends RefCounted
## Undo/redo stacks of EditCommand (ADR-0007).

signal changed

const MAX_STEPS := 100

var _undo: Array[EditCommand] = []
var _redo: Array[EditCommand] = []


func execute(cmd: EditCommand) -> void:
	cmd.apply()
	_undo.append(cmd)
	_redo.clear()
	while _undo.size() > MAX_STEPS:
		_undo.pop_front()
	changed.emit()


func undo() -> bool:
	if _undo.is_empty():
		return false
	var cmd: EditCommand = _undo.pop_back()
	cmd.revert()
	_redo.append(cmd)
	changed.emit()
	return true


func redo() -> bool:
	if _redo.is_empty():
		return false
	var cmd: EditCommand = _redo.pop_back()
	cmd.apply()
	_undo.append(cmd)
	changed.emit()
	return true


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func clear() -> void:
	_undo.clear()
	_redo.clear()
	changed.emit()
