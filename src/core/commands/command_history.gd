class_name CommandHistory
extends RefCounted
## Undo/redo stacks of EditCommand (ADR-0007), capped in steps and in memory (ADR-0011).

signal changed

const MAX_STEPS := 100
const MAX_MEMORY := 268435456 # 256 MB of compressed snapshots

var _undo: Array[EditCommand] = []
var _redo: Array[EditCommand] = []


func execute(cmd: EditCommand) -> void:
	cmd.apply()
	push_applied(cmd)


## Stacks a command whose effect is already applied (strokes, fills): apply() is not called.
func push_applied(cmd: EditCommand) -> void:
	_undo.append(cmd)
	_redo.clear()
	while _undo.size() > MAX_STEPS:
		_undo.pop_front()
	while _undo.size() > 1 and _memory_total() > MAX_MEMORY:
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


## Label of the command undo() would revert, "" when none.
func undo_label() -> String:
	return "" if _undo.is_empty() else _undo[_undo.size() - 1].label()


func can_redo() -> bool:
	return not _redo.is_empty()


func clear() -> void:
	_undo.clear()
	_redo.clear()
	changed.emit()


func _memory_total() -> int:
	var total := 0
	for cmd in _undo:
		total += cmd.memory_cost()
	for cmd in _redo:
		total += cmd.memory_cost()
	return total
