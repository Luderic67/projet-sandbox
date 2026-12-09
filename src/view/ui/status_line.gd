class_name StatusLine
extends Label
## The status line, bottom right (spec « Ce qui est toujours là »): bare text on the map with a shadow, the
## coordinates under the mouse, the block, the zoom and the frames per second. Figures keep a fixed width (tabular
## digits) so the line does not shake. A passing notice of the session is written in front of it.

const MARGIN := 14.0


func _init() -> void:
	var f := FontVariation.new()
	f.base_font = SimTheme.font()
	f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	add_theme_font_override("font", f)
	add_theme_font_size_override("font_size", 12)
	add_theme_color_override("font_color", SimTheme.FROST)
	add_theme_color_override("font_shadow_color", Color(SimTheme.NIGHT, 0.85))
	add_theme_constant_override("shadow_offset_x", 0)
	add_theme_constant_override("shadow_offset_y", 1)
	add_theme_constant_override("shadow_outline_size", 4)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_right = -MARGIN
	offset_bottom = -10.0


## « x 1 204 · y 836   Bloc 3, 2   Zoom 100 %   60 i/s ».
static func text_for(mouse: Vector2, chunk: Vector2i, zoom: float, fps: int) -> String:
	return "x %s · y %s   Bloc %d, %d   Zoom %d %%   %d i/s" % [_thousands(int(mouse.x)), _thousands(int(mouse.y)),
			chunk.x, chunk.y, roundi(zoom * 100.0), fps]


## 1204 -> « 1 204 » (a space between thousands, as in French).
static func _thousands(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = " " + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out
