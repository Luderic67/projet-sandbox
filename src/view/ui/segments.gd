class_name Segments
extends HBoxContainer
## One choice among two to four (spec « segments »): a row of toggle buttons in one group, the chosen one frosted.

## Emitted when the player picks a segment (not when `selected` is set by code).
signal changed(index: int)

var selected: int:
	get:
		for i in get_child_count():
			if get_button(i).button_pressed:
				return i
		return -1
	set(i):
		if i >= 0 and i < get_child_count():
			get_button(i).button_pressed = true

var _group := ButtonGroup.new()


func _init(labels: PackedStringArray) -> void:
	add_theme_constant_override("separation", 2)
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.toggle_mode = true
		b.button_group = _group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = i == 0
		b.pressed.connect(func(): changed.emit(i))
		add_child(b)


func get_button(i: int) -> Button:
	return get_child(i) as Button


## Picks a segment by code (no signal), like OptionButton.select().
func select(i: int) -> void:
	selected = i
