class_name ToolSettings
extends PanelContainer
## The settings panel, right of the rail (spec « Le panneau des réglages »): the chosen tool's name and a sentence
## saying how to use it, then its settings (placed in `content` by the editor). A small button folds it away;
## choosing a tool, or the tool in use again, opens it. It scrolls when taller than the screen.

signal collapse_requested

const T := EditorUI.Tool
const WIDTH := 264.0
## The help sentence of each tool, word for word from the spec.
const HELP := {
	T.NAVIGATE: "Faites glisser la carte pour vous déplacer, molette pour zoomer.",
	T.UNLOCK: "Cliquez un bloc verrouillé au bord du monde pour l'ouvrir.",
	T.GENERATE: "Cliquez un bloc débloqué pour y générer un terrain. Cet outil n'a pas de réglage.",
	T.PAINT: "Peint le sol et ses détails.",
	T.ERASE: "Retire ce qui est choisi sous le pinceau.",
	T.FILL: "Remplit une étendue de même sol.",
	T.SMOOTH: "Fond les bords entre deux sols.",
	T.DECOR_PLACE: "Cliquez pour poser un décor.",
	T.DECOR_BRUSH: "Peint une étendue de décors.",
	T.SELECT: "Glissez pour choisir des décors, Maj pour en ajouter.",
	T.MANNEQUIN: "Cliquez sur la carte pour poser un mannequin de la race choisie.",
}

## Folded away by its button; reopened by choosing a tool.
var collapsed := false:
	set(v):
		collapsed = v
		visible = not v and _shown

## The tool's own settings go here.
var content := VBoxContainer.new()

var _title := Label.new()
var _help := Label.new()
var _collapse := Button.new()
var _scroll := ScrollContainer.new()
var _shown := true


func _init() -> void:
	var box := SimTheme.glass_box(16)
	box.set_content_margin_all(14)
	add_theme_stylebox_override("panel", box)
	custom_minimum_size.x = WIDTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_title.add_theme_font_override("font", SimTheme.font(true))
	_title.add_theme_font_size_override("font_size", 15)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_collapse.icon = Icons.texture("chevron-left", 16.0)
	_collapse.tooltip_text = "Replier"
	_collapse.focus_mode = Control.FOCUS_NONE
	_collapse.flat = true
	_collapse.pressed.connect(func(): collapsed = true; collapse_requested.emit())
	head.add_child(_collapse)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_color_override("font_color", SimTheme.FROST_2)
	_help.add_theme_font_size_override("font_size", 13)
	_help.custom_minimum_size.x = WIDTH - 28.0
	col.add_child(_help)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	content.add_theme_constant_override("separation", 10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)


## Shows the tool's name and help, and opens the panel.
func show_tool(t: int, tool_name: String) -> void:
	_title.text = tool_name
	_help.text = HELP.get(t, "")
	collapsed = false


## Hidden with the Carte view (not the same as folded away).
func set_shown(on: bool) -> void:
	_shown = on
	visible = on and not collapsed


func title_text() -> String:
	return _title.text


func help_text() -> String:
	return _help.text


func collapse_button() -> Button:
	return _collapse


func scroll() -> ScrollContainer:
	return _scroll
