class_name DecorPanel
extends VBoxContainer
## Settings of the decor tools (ADR-0015 §2): the 20 types by family, each with a check, a colour swatch, a
## « ↺ » button back to the natural colour and, when checked, a proportion slider; then Taille and Variation, and
## for the brush the size, density and spacing (brush_box).

signal changed

const DEFAULT_TYPE := "chene"
const DEFAULT_PROPORTION := 50.0

var brush_box: VBoxContainer

## Each: {"id": String, "check": CheckBox, "picker": ColorPickerButton, "natural": Color, "naturelle": bool,
## "slider": HSlider}.
var _rows: Array[Dictionary] = []
var _size_slider: HSlider
var _variation_slider: HSlider
var _diameter_slider: HSlider
var _density_slider: HSlider
var _spacing_slider: HSlider


## slider_row: (parent, text, min, max, value, suffix) -> HSlider, the editor's slider builder.
func setup(registry: DecorTypeRegistry, slider_row: Callable) -> void:
	add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Décors"
	add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for f in DecorTypeDef.FAMILIES.size():
		var defs := registry.by_family(DecorTypeDef.FAMILIES[f])
		if defs.is_empty():
			continue
		var fam := Label.new()
		fam.text = DecorTypeDef.FAMILY_TITLES[f]
		fam.add_theme_color_override("font_color", SimTheme.FROST)
		list.add_child(fam)
		for d in defs:
			_add_row(list, d)
	_size_slider = slider_row.call(self, "Taille", 50.0, 200.0, 100.0, " %")
	_variation_slider = slider_row.call(self, "Variation", 0.0, 100.0, 25.0, " %")
	brush_box = VBoxContainer.new()
	add_child(brush_box)
	_diameter_slider = slider_row.call(brush_box, "Taille du pinceau", GroundBrush.MIN_DIAMETER, GroundBrush.MAX_DIAMETER, 192.0, "")
	_density_slider = slider_row.call(brush_box, "Densité", DecorSettings.MIN_DENSITE * 100.0, 100.0, 50.0, " %")
	_spacing_slider = slider_row.call(brush_box, "Espacement", DecorSettings.MIN_ESPACEMENT, DecorSettings.MAX_ESPACEMENT, 40.0, "")
	for s in [_size_slider, _variation_slider, _diameter_slider, _density_slider, _spacing_slider]:
		s.value_changed.connect(func(_v): changed.emit())


func _add_row(list: VBoxContainer, d: DecorTypeDef) -> void:
	var row := {"id": d.id, "natural": d.couleur, "naturelle": true}
	var line := HBoxContainer.new()
	var check := CheckBox.new()
	check.text = d.name
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check.button_pressed = d.id == DEFAULT_TYPE
	line.add_child(check)
	var picker := ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(26, 22)
	SimTheme.style_swatch(picker)
	picker.edit_alpha = false
	picker.color = d.couleur
	picker.tooltip_text = "Couleur"
	line.add_child(picker)
	var reset := Button.new()
	reset.text = "↺"
	reset.flat = true
	reset.tooltip_text = "Couleur naturelle"
	line.add_child(reset)
	list.add_child(line)
	var slider := HSlider.new()
	slider.min_value = 1.0
	slider.max_value = 100.0
	slider.value = DEFAULT_PROPORTION
	slider.focus_mode = Control.FOCUS_NONE
	slider.tooltip_text = "Proportion"
	slider.visible = check.button_pressed
	list.add_child(slider)
	row["check"] = check
	row["picker"] = picker
	row["slider"] = slider
	_rows.append(row)
	check.toggled.connect(func(on: bool):
		slider.visible = on
		changed.emit())
	picker.color_changed.connect(func(_c: Color):
		row["naturelle"] = false
		changed.emit())
	reset.pressed.connect(func():
		picker.color = row["natural"]
		row["naturelle"] = true
		changed.emit())
	slider.value_changed.connect(func(_v): changed.emit())


## The current settings: the checked types with their proportion and colour.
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
