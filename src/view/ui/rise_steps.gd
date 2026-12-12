class_name RiseSteps
extends VBoxContainer
## « En restant appuyé » (spec « Faire sortir la terre »): the steps from the ocean to the ground, as the brush is held.

const STEPS := ["Océan", "Haut-fond", "Sable", "Plage", "Sol"]
const COLOURS := {0.0: "#12283a", 0.26: "#36646a", 0.46: "#7e7a5c", 0.64: "#b09d74", 0.74: "#b09d74", 0.88: "#607043", 1.0: "#6a7a46"}


func _init() -> void:
	add_theme_constant_override("separation", 7)
	add_child(EditorUI.section_head("En restant appuyé"))
	var band := Control.new()
	band.custom_minimum_size.y = 10
	band.draw.connect(func():
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(COLOURS.keys())
		g.colors = PackedColorArray(COLOURS.values().map(func(c): return Color.html(c)))
		var w := band.size.x
		var x := 0.0
		while x < w: # one column per pixel, rounded at both ends
			var d := maxf(5.0 - x - 0.5, 5.0 - (w - x - 0.5))
			var cut := 5.0 - sqrt(maxf(25.0 - d * d, 0.0)) if d > 0.0 else 0.0
			band.draw_rect(Rect2(x, cut, 1.0, 10.0 - 2.0 * cut), g.sample(x / w))
			x += 1.0)
	add_child(band)
	var row := HBoxContainer.new()
	for i in STEPS.size():
		var l := Label.new()
		l.text = STEPS[i]
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", SimTheme.FROST_2)
		row.add_child(l)
		if i < STEPS.size() - 1:
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(gap)
	add_child(row)


## The words of the steps, in order.
func labels() -> Array:
	return STEPS
