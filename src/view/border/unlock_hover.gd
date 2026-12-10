class_name UnlockHover
extends Node2D
## The outline of the chunk the Unlock tool would open: a thin glowing rounded rectangle, with a glass chip
## « Débloquer ce bloc » above it (ADR-0021 §5). Line widths and the chip keep their size on screen at any zoom.

const LABEL := "Débloquer ce bloc"
const LINE := Color(0.941, 0.957, 0.973, 0.9) # #f0f4f8
const GLOW := Color(0.745, 0.843, 0.941, 0.18)
const CORNER := 90.0 # world units

var chunk := Vector2i.ZERO
var _zoom := 1.0


func _init() -> void:
	z_index = 12 # above the front fog (10) and the names of the adventurers (11)
	visible = false


func show_chunk(c: Vector2i) -> void:
	chunk = c
	visible = true
	queue_redraw()


func hide_chunk() -> void:
	visible = false


func label_text() -> String:
	return LABEL


func _process(_delta: float) -> void:
	if visible and is_inside_tree():
		var z := get_viewport().get_canvas_transform().get_scale().x
		if not is_equal_approx(z, _zoom):
			_zoom = z
			queue_redraw()


func _draw() -> void:
	var z := maxf(_zoom, 0.001)
	var size := float(WorldData.CHUNK_SIZE)
	var r := Rect2(Vector2(chunk) * size, Vector2(size, size))
	var glow := StyleBoxFlat.new()
	glow.draw_center = false
	glow.set_corner_radius_all(int(CORNER))
	glow.set_border_width_all(maxi(1, int(round(6.0 / z))))
	glow.border_color = GLOW
	glow.anti_aliasing = true
	draw_style_box(glow, r.grow(2.0 / z))
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_corner_radius_all(int(CORNER))
	line.set_border_width_all(maxi(1, int(round(1.5 / z))))
	line.border_color = LINE
	line.anti_aliasing = true
	draw_style_box(line, r)
	# The chip, drawn in screen pixels above the top edge.
	var font := SimTheme.font()
	var fs := 13
	var text_w := font.get_string_size(LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var chip := Vector2(text_w + 16 + 8 + 24, 30)
	var anchor := Vector2(r.get_center().x, r.position.y)
	draw_set_transform(anchor, 0.0, Vector2.ONE / z)
	var box := Rect2(Vector2(-chip.x * 0.5, -chip.y - 12), chip)
	var glass := StyleBoxFlat.new()
	glass.bg_color = SimTheme.GLASS_TIP
	glass.set_corner_radius_all(15)
	glass.border_color = SimTheme.EDGE
	glass.set_border_width_all(1)
	glass.anti_aliasing = true
	draw_style_box(glass, box)
	var icon := Icons.texture("unlock", 16)
	draw_texture_rect(icon, Rect2(box.position + Vector2(12, 7), Vector2(16, 16)), false, SimTheme.FROST)
	draw_string(font, box.position + Vector2(12 + 16 + 8, 20), LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, SimTheme.FROST)
	draw_set_transform(Vector2.ZERO)
