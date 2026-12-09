class_name SimIcon
extends Control
## One Keyline icon (Icons) as a control, tinted with `color`, for rows and buttons of the interface.

var id := "":
	set(v):
		id = v
		queue_redraw()
var color := SimTheme.FROST:
	set(v):
		color = v
		queue_redraw()


static func make(icon_name: String, col: Color, side := 16.0) -> SimIcon:
	var i := SimIcon.new()
	i.id = icon_name
	i.color = col
	i.custom_minimum_size = Vector2(side, side)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


## True when `id` names a Keyline icon.
func has_icon() -> bool:
	return id in Icons.NAMES


func _draw() -> void:
	var side := minf(size.x, size.y)
	if side <= 0.0:
		return
	var scale := get_tree().root.content_scale_factor if is_inside_tree() else 1.0
	var tex := Icons.texture(id, side, scale)
	if tex != null:
		draw_texture_rect(tex, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)), false, color)
