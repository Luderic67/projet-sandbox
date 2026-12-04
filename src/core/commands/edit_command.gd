class_name EditCommand
extends RefCounted
## An undoable edit (ADR-0007). Subclasses override apply(), revert() and label().


func apply() -> void:
	push_error("EditCommand.apply() non implémenté : %s" % get_script().resource_path)


func revert() -> void:
	push_error("EditCommand.revert() non implémenté : %s" % get_script().resource_path)


func label() -> String:
	return ""


## Bytes kept in memory by this command, counted against CommandHistory.MAX_MEMORY (ADR-0011).
func memory_cost() -> int:
	return 0
