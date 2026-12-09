class_name Segments
extends PanelContainer
## One choice among two to four (spec « segments »): toggle buttons in one group inside a faint rail, the chosen one
## frosted (the maquette's segments: 12 px, the rail rounded at 11 px, each choice at 8 px).

## Emitted when the player picks a segment (not when `selected` is set by code).
signal changed(index: int)

var selected: int:
	get:
		for i in _row.get_child_count():
			if get_button(i).button_pressed:
				return i
		return -1
	set(i):
		if i >= 0 and i < _row.get_child_count():
			get_button(i).button_pressed = true

var _group := ButtonGroup.new()
var _row := HBoxContainer.new()


## expand: the choices share the whole width (otherwise each takes its text's width).
func _init(labels: PackedStringArray, expand := false) -> void:
	theme_type_variation = "SegmentsPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_SHRINK_END
	_row.add_theme_constant_override("separation", 0)
	add_child(_row)
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.toggle_mode = true
		b.button_group = _group
		b.focus_mode = Control.FOCUS_NONE
		b.theme_type_variation = "SegmentButton"
		if expand:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = i == 0
		b.pressed.connect(func(): changed.emit(i))
		_row.add_child(b)


func get_button(i: int) -> Button:
	return _row.get_child(i) as Button


func count() -> int:
	return _row.get_child_count()


## Picks a segment by code (no signal), like OptionButton.select().
func select(i: int) -> void:
	selected = i
