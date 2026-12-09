class_name BellChip
extends PanelContainer
## The bell right of the clock (spec « Les messages »): same height and glass as the clock, the number of unseen
## messages beside the bell, light red when one is an error.

signal pressed

var _notices: Notices
var _count := Label.new()


func _init(notices: Notices) -> void:
	_notices = notices
	var box := SimTheme.glass_box(16)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	add_theme_stylebox_override("panel", box)
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.y = ClockChip.HEIGHT
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Messages"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var icon := SimIcon.make("bell", SimTheme.FROST, 16.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	_count.add_theme_font_override("font", SimTheme.font(true))
	_count.add_theme_font_size_override("font_size", 13)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_count)
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()
			accept_event())
	_notices.changed.connect(_refresh)
	_refresh()


func count_label() -> Label:
	return _count


func _refresh() -> void:
	var n := _notices.unseen_count()
	_count.visible = n > 0
	_count.text = str(n)
	_count.add_theme_color_override("font_color", SimTheme.ALERT if _notices.has_unseen_error() else SimTheme.FROST)
