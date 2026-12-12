class_name ToolRail
extends PanelContainer
## The tool rail on the left edge (spec « Le rail d'outils »): one icon per tool with its name in a tooltip, in six
## families separated by a thin line; the last button opens and closes the layers panel and stays frosted while open.

signal tool_picked(tool: int)
signal layers_toggled(open: bool)

const T := EditorUI.Tool
const FAMILIES := [[T.NAVIGATE], [T.UNLOCK, T.GENERATE], [T.PAINT, T.ERASE, T.FILL, T.SMOOTH],
		[T.RIVER, T.WATER, T.PATH], [T.DECOR_PLACE, T.DECOR_BRUSH, T.SELECT], [T.MANNEQUIN]]
const NAMES := {T.NAVIGATE: "Navigation", T.UNLOCK: "Débloquer un bloc", T.GENERATE: "Générer un bloc",
		T.PAINT: "Pinceau", T.ERASE: "Gomme", T.FILL: "Remplissage", T.SMOOTH: "Adoucir",
		T.DECOR_PLACE: "Poser un décor", T.DECOR_BRUSH: "Pinceau de décor", T.SELECT: "Sélection",
		T.MANNEQUIN: "Mannequin", T.RIVER: "Rivière", T.WATER: "Eau", T.PATH: "Chemin"}
const ICONS := {T.NAVIGATE: "move", T.UNLOCK: "grid-2x2-plus", T.GENERATE: "wand-sparkles", T.PAINT: "brush",
		T.ERASE: "eraser", T.FILL: "paint-bucket", T.SMOOTH: "droplet", T.DECOR_PLACE: "tree-deciduous",
		T.DECOR_BRUSH: "paintbrush", T.SELECT: "square-dashed", T.MANNEQUIN: "person-standing",
		T.RIVER: "river", T.WATER: "water", T.PATH: "path"}
const BUTTON := 44.0
const WIDTH := BUTTON + 12.0 # 6 px of glass on each side

var _tools := {}
var _layers: Button
var _separators: Array[Control] = []
var _group := ButtonGroup.new()


func _init() -> void:
	var box := SimTheme.glass_box(18)
	box.set_content_margin_all(6)
	add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	for family in FAMILIES:
		if not _tools.is_empty():
			col.add_child(_separator())
		for t: int in family:
			var b := _icon_button(ICONS[t], NAMES[t])
			b.button_group = _group
			b.pressed.connect(func(): tool_picked.emit(t))
			col.add_child(b)
			_tools[t] = b
	col.add_child(_separator())
	_layers = _icon_button("layers", "Calques")
	_layers.button_pressed = true
	_layers.toggled.connect(func(on): layers_toggled.emit(on))
	col.add_child(_layers)
	_tools[T.NAVIGATE].button_pressed = true


func _icon_button(icon_name: String, tip: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.icon = Icons.texture(icon_name, 20.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(BUTTON, BUTTON)
	b.focus_mode = Control.FOCUS_NONE
	return b


## A thin line between two families, 28 px wide, in an 11 px slot with the gaps (the maquette).
func _separator() -> Control:
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2(0, 7) # 11 px in the maquette, with the 4 px between buttons
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = SimTheme.EDGE
	line.custom_minimum_size = Vector2(28, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(line)
	_separators.append(slot)
	return slot


## The tools by family, then the layers button (as "layers").
func families() -> Array:
	var out: Array = FAMILIES.duplicate(true)
	out.append(["layers"])
	return out


func separator_count() -> int:
	return _separators.size()


func separators() -> Array[Control]:
	return _separators


func tool_button(t: int) -> Button:
	return _tools[t]


func layers_button() -> Button:
	return _layers


func set_tool(t: int) -> void:
	(_tools[t] as Button).set_pressed_no_signal(true)
	for k in _tools:
		if k != t:
			(_tools[k] as Button).set_pressed_no_signal(false)


func set_layers_open(open: bool) -> void:
	_layers.set_pressed_no_signal(open)
