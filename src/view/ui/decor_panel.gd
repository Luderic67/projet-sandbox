class_name DecorPanel
extends VBoxContainer
## Settings of the decor tools (ADR-0015 §2, the maquette « Réglages »): one tile per type, five a row, with the
## name of the chosen one; several can be on at once, each with its colour and its proportion. The last tile turned
## on is the chosen one: its colour (a round swatch and « Couleur naturelle ») and its proportion are shown. Then
## Taille and Variation, and for the brush the size, density and spacing (brush_box).

signal changed

const DEFAULT_TYPE := "chene"
const DEFAULT_PROPORTION := 50.0
const COLUMNS := 5
const GAP := 6

var brush_box: VBoxContainer

## Each: {"id": String, "name": String, "check": CheckBox (the tile), "picker": ColorPickerButton, "natural": Color,
## "naturelle": bool, "slider": HSlider (its proportion)}.
var _rows: Array[Dictionary] = []
var _chosen := Label.new()
var _focus := -1 # index in _rows of the chosen type
var _colors: Control # the swatch of the chosen type sits here
var _natural: Button
var _proportions: VBoxContainer
var _size_slider: HSlider
var _variation_slider: HSlider
var _diameter_slider: HSlider
var _density_slider: HSlider
var _spacing_slider: HSlider


## slider_row: (parent, text, min, max, value, suffix) -> HSlider, the editor's slider builder.
func setup(registry: DecorTypeRegistry, slider_row: Callable) -> void:
	add_theme_constant_override("separation", 16)
	var tiles_box := VBoxContainer.new()
	tiles_box.add_theme_constant_override("separation", 8)
	tiles_box.add_child(EditorUI.section_head("Décor", _chosen))
	_chosen.add_theme_color_override("font_color", SimTheme.FROST)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	tiles_box.add_child(grid)
	add_child(tiles_box)
	var sliders := EditorUI._slider_group()
	add_child(sliders)
	_size_slider = slider_row.call(sliders, "Taille", 50.0, 200.0, 100.0, " %")
	_variation_slider = slider_row.call(sliders, "Variation", 0.0, 100.0, 25.0, " %")
	brush_box = EditorUI._slider_group()
	add_child(brush_box)
	_diameter_slider = slider_row.call(brush_box, "Taille du pinceau", GroundBrush.MIN_DIAMETER, GroundBrush.MAX_DIAMETER, 192.0, "")
	_density_slider = slider_row.call(brush_box, "Densité", DecorSettings.MIN_DENSITE * 100.0, 100.0, 50.0, " %")
	_spacing_slider = slider_row.call(brush_box, "Espacement", DecorSettings.MIN_ESPACEMENT, DecorSettings.MAX_ESPACEMENT, 40.0, "")
	for s in [_size_slider, _variation_slider, _diameter_slider, _density_slider, _spacing_slider]:
		s.value_changed.connect(func(_v): changed.emit())
	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 10)
	_colors = CenterContainer.new()
	_colors.custom_minimum_size = Vector2(28, 28)
	_colors.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	color_row.add_child(_colors)
	_natural = Button.new()
	_natural.text = "Couleur naturelle"
	_natural.theme_type_variation = "OutlineButton"
	_natural.focus_mode = Control.FOCUS_NONE
	_natural.custom_minimum_size.y = 28
	_natural.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_natural.pressed.connect(func(): if _focus >= 0: _reset_color(_rows[_focus]))
	color_row.add_child(_natural)
	add_child(color_row)
	_proportions = VBoxContainer.new()
	add_child(_proportions)
	for f in DecorTypeDef.FAMILIES.size():
		for d in registry.by_family(DecorTypeDef.FAMILIES[f]):
			_add_type(grid, d, slider_row)
	_refresh_focus()


func _add_type(grid: GridContainer, d: DecorTypeDef, slider_row: Callable) -> void:
	var i := _rows.size()
	var row := {"id": d.id, "name": d.name, "natural": d.couleur, "naturelle": true}
	var tile := CheckBox.new()
	tile.tooltip_text = d.name
	tile.focus_mode = Control.FOCUS_NONE
	tile.icon = _shape(d.couleur, d.famille)
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.custom_minimum_size = Vector2(0, 48)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_tile(tile)
	tile.button_pressed = d.id == DEFAULT_TYPE
	grid.add_child(tile)
	var picker := ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(28, 28)
	picker.edit_alpha = false
	picker.color = d.couleur
	picker.tooltip_text = "Couleur : " + d.name
	SimTheme.style_round_swatch(picker)
	picker.visible = false
	_colors.add_child(picker)
	var slider: HSlider = slider_row.call(_proportions, "Proportion · " + d.name, 1.0, 100.0, DEFAULT_PROPORTION, " %")
	slider.tooltip_text = "Proportion"
	row["check"] = tile
	row["picker"] = picker
	row["slider"] = slider
	_rows.append(row)
	tile.toggled.connect(func(on: bool):
		if on:
			_focus = i
		elif _focus == i:
			_focus = -1
		_refresh_focus()
		changed.emit())
	picker.color_changed.connect(func(_c: Color):
		row["naturelle"] = false
		changed.emit())
	slider.value_changed.connect(func(_v): changed.emit())


## The chosen type: the last one turned on, else the first one on. Only its swatch and proportion are shown.
func _refresh_focus() -> void:
	if _focus < 0 or not (_rows[_focus]["check"] as CheckBox).button_pressed:
		_focus = -1
		for k in _rows.size():
			if (_rows[k]["check"] as CheckBox).button_pressed:
				_focus = k
				break
	_chosen.text = _rows[_focus]["name"] if _focus >= 0 else "aucun"
	var several := 0
	for r in _rows:
		if (r["check"] as CheckBox).button_pressed:
			several += 1
	for k in _rows.size():
		var shown := k == _focus
		(_rows[k]["picker"] as Control).visible = shown
		var slider: HSlider = _rows[k]["slider"]
		slider.visible = shown
		slider.get_parent().visible = shown and several > 1 # one type alone takes all the room
	_natural.disabled = _focus < 0


func _reset_color(row: Dictionary) -> void:
	(row["picker"] as ColorPickerButton).color = row["natural"]
	row["naturelle"] = true
	changed.emit()


## A tile: faint glass, rounded at 11 px; the chosen ones ringed in frost.
static func _style_tile(tile: CheckBox) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(SimTheme.FROST, 0.10 if state == "hover" else 0.05)
		s.set_corner_radius_all(11)
		s.anti_aliasing = true
		s.set_content_margin_all(4)
		if state.contains("pressed"):
			s.set_border_width_all(2)
			s.border_color = SimTheme.FROST
		tile.add_theme_stylebox_override(state, s)
	tile.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		tile.add_theme_color_override(c, Color.WHITE)


static var _shapes := {}


## The look of a decor type in its tile: a round crown or stone of its colour, lit from the top left; trees larger
## than bushes, bushes larger than stones.
static func _shape(c: Color, family: String) -> ImageTexture:
	var key := "%s/%s" % [c.to_html(), family]
	if _shapes.has(key):
		return _shapes[key]
	var d := 30 if family == "arbres" else (22 if family == "vegetation" else (20 if family == "roches" else 18))
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var center := Vector2(d, d) / 2.0
	var light := center + Vector2(-d * 0.18, -d * 0.2)
	for y in d:
		for x in d:
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var a := clampf(d / 2.0 - p.distance_to(center), 0.0, 1.0)
			var shade := clampf(1.45 - 0.9 * p.distance_to(light) / d, 0.8, 1.45)
			var col := Color(c.r * shade, c.g * shade, c.b * shade, a)
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_shapes[key] = t
	return t


static func release() -> void:
	_shapes.clear()


func chosen_label() -> Label:
	return _chosen


## The current settings: the types on, with their proportion and colour.
func settings() -> DecorSettings:
	var s := DecorSettings.new()
	for row in _rows:
		if (row["check"] as CheckBox).button_pressed:
			s.choices.append({"type": row["id"], "proportion": (row["slider"] as HSlider).value,
				"couleur": (row["picker"] as ColorPickerButton).color, "naturelle": row["naturelle"]})
	s.taille = _size_slider.value / 100.0
	s.variation = _variation_slider.value / 100.0
	s.diametre = _diameter_slider.value
	s.densite = _density_slider.value / 100.0
	s.espacement = _spacing_slider.value
	return s


func has_checked_type() -> bool:
	for row in _rows:
		if (row["check"] as CheckBox).button_pressed:
			return true
	return false


func brush_diameter() -> float:
	return _diameter_slider.value


## The row of type id (tests): {"check", "picker", "slider", ...}; empty when unknown.
func type_row(id: String) -> Dictionary:
	for r in _rows:
		if r["id"] == id:
			return r
	return {}


## Picks a colour for type id as the swatch would (tests, and the colour popup).
func choose_color(id: String, c: Color) -> void:
	var r := type_row(id)
	if r.is_empty():
		return
	(r["picker"] as ColorPickerButton).color = c
	(r["picker"] as ColorPickerButton).color_changed.emit(c)
