class_name Notices
extends RefCounted
## The messages of the interface (ADR-0019 §4): success, warning or error, with optional details and the real time
## they came; unseen until the player opens the list. Keeps the last MAX.

signal changed

enum Kind { SUCCESS, WARNING, ERROR }

const MAX := 20

var _items: Array[Dictionary] = []


static func color(kind: int) -> Color:
	match kind:
		Kind.SUCCESS:
			return SimTheme.OK
		Kind.WARNING:
			return SimTheme.GOLD
	return SimTheme.ALERT


func push(kind: int, text: String, details := PackedStringArray()) -> void:
	var t := Time.get_time_dict_from_system()
	_items.push_front({"kind": kind, "text": text, "details": details, "seen": false,
			"time": "%02d:%02d" % [t.hour, t.minute]})
	if _items.size() > MAX:
		_items.resize(MAX)
	changed.emit()


## Newest first.
func items() -> Array[Dictionary]:
	return _items


func unseen() -> Array[Dictionary]:
	return _items.filter(func(it): return not it.seen)


func unseen_count() -> int:
	return unseen().size()


func has_unseen_error() -> bool:
	return unseen().any(func(it): return it.kind == Kind.ERROR)


func mark_all_seen() -> void:
	if unseen_count() == 0:
		return
	for it in _items:
		it.seen = true
	changed.emit()


func clear() -> void:
	_items.clear()
	changed.emit()
