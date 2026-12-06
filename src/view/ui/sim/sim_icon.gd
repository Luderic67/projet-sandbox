class_name SimIcon
extends Control
## One LineIcons icon as a control, for rows of the adventurers' interface.

var id := "":
	set(v):
		id = v
		queue_redraw()
var color := SimTheme.FROST:
	set(v):
		color = v
		queue_redraw()
var line_width := 1.6


static func make(icon_id: String, col: Color, side := 16.0) -> SimIcon:
	var i := SimIcon.new()
	i.id = icon_id
	i.color = col
	i.custom_minimum_size = Vector2(side, side)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


func _draw() -> void:
	LineIcons.draw(self, id, Rect2(Vector2.ZERO, size), color, line_width)
