class_name WaterColourList
extends VBoxContainer
## The five water colours (data/water_colours.json), one line each: a round swatch, from shallow to deep, and its name.

signal picked(colour_id: String)

var _buttons := {} # id -> Button


func _init(catalog: WaterCatalog) -> void:
	add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for id in catalog.colour_ids():
		var b := Button.new()
		b.text = catalog.colour_name(id)
		b.icon = _swatch(catalog.colour(id)["peu_profond"], catalog.colour(id)["profond"])
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 32
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_constant_override("h_separation", 10)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := StyleBoxFlat.new()
			box.set_corner_radius_all(10)
			box.content_margin_left = 10
			box.content_margin_right = 10
			box.bg_color = Color(SimTheme.FROST, {"normal": 0.0, "hover": 0.06}.get(state, 0.14))
			if state.ends_with("pressed"):
				box.set_border_width_all(1)
				box.border_color = Color(SimTheme.FROST, 0.30)
			b.add_theme_stylebox_override(state, box)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, SimTheme.FROST)
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			b.add_theme_color_override(state, Color.WHITE)
		b.pressed.connect(func(): picked.emit(id))
		add_child(b)
		_buttons[id] = b


func button(id: String) -> Button:
	return _buttons[id]


## Shows the colour in use, without a signal.
func choose(id: String) -> void:
	for k in _buttons:
		(_buttons[k] as Button).set_pressed_no_signal(k == id)


static func _swatch(shallow: Color, deep: Color) -> ImageTexture:
	var n := 18
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - 8.5, y - 8.5).length()
			var c := shallow.lerp(deep, (x + y) / (2.0 * (n - 1)))
			if d > 7.6:
				c = c.lerp(Color.WHITE, 0.25)
			img.set_pixel(x, y, Color(c, clampf(9.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
