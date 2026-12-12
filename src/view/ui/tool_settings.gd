class_name ToolSettings
extends PanelContainer
## The settings panel, right of the rail (spec « Le panneau des réglages »): the chosen tool's name and a sentence
## saying how to use it, then its settings (placed in `content` by the editor). A small button folds it away;
## choosing a tool, or the tool in use again, opens it. It scrolls when taller than the screen.

signal collapse_requested

const T := EditorUI.Tool
const WIDTH := 300.0
const CONTENT_WIDTH := WIDTH - 26.0 # inside the margins (16 left, 10 right: room for the scrollbar)
## The help sentence of each tool, word for word from the spec.
const HELP := {
	T.NAVIGATE: "Faites glisser la carte pour vous déplacer, molette pour zoomer.",
	T.UNLOCK: "Cliquez un bloc verrouillé au bord du monde pour l'ouvrir.",
	T.GENERATE: "Cliquez un bloc débloqué pour y générer un terrain. Cet outil n'a pas de réglage.",
	T.PAINT: "Peint le sol et ses détails. Sur l'eau, la terre monte tant que vous maintenez le clic.",
	T.ERASE: "Retire ce qui est choisi sous le pinceau.",
	T.FILL: "Remplit une étendue de même sol.",
	T.SMOOTH: "Fond les bords entre deux sols.",
	T.DECOR_PLACE: "Cliquez pour poser un décor.",
	T.DECOR_BRUSH: "Peint une étendue de décors.",
	T.SELECT: "Glissez pour choisir des décors, Maj pour en ajouter.",
	T.MANNEQUIN: "Cliquez sur la carte pour poser un mannequin de la race choisie.",
	T.RIVER: "Cliquez sur la carte pour poser des points. Glissez les points et leurs poignées pour dessiner le cours.",
	T.WATER: "Maintenez le clic pour creuser. Plus vous restez appuyé, plus l'eau est profonde.",
	T.PATH: "Cliquez pour poser des points, comme pour une rivière. Un pont apparaît là où le chemin croise une rivière.",
}
## The gestures of the tool (spec « Tracer une rivière ou un chemin »), under its help.
const TRACE_GESTURES := "Clic : poser un point · Glisser : déplacer · Suppr : retirer le point · Ctrl+Z : annuler"
const GESTURES := {
	T.RIVER: TRACE_GESTURES,
	T.PATH: TRACE_GESTURES,
	T.WATER: "Maintenir : creuser · Ctrl+Z : annuler",
	T.PAINT: "Maintenir : faire monter la terre · Ctrl+Z : annuler",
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
var _gestures := Label.new()
var _collapse := Button.new()
var _scroll := ScrollContainer.new()
var _shown := true


func _init() -> void:
	var box := SimTheme.glass_box(20)
	box.bg_color = Color(SimTheme.GLASS, 0.84)
	box.set_content_margin_all(16)
	box.content_margin_top = 14
	box.content_margin_right = 10
	box.content_margin_bottom = 18
	add_theme_stylebox_override("panel", box)
	custom_minimum_size.x = WIDTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_title.add_theme_font_override("font", SimTheme.font(true))
	_title.add_theme_font_size_override("font_size", 15)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_collapse.icon = Icons.texture("chevron-left", 15.0)
	_collapse.tooltip_text = "Replier"
	_collapse.focus_mode = Control.FOCUS_NONE
	_collapse.flat = true
	_collapse.custom_minimum_size = Vector2(26, 26)
	_collapse.add_theme_color_override("icon_normal_color", SimTheme.FROST_2)
	_collapse.pressed.connect(func(): collapsed = true; collapse_requested.emit())
	head.add_child(_collapse)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_color_override("font_color", SimTheme.FROST_2)
	_help.add_theme_font_size_override("font_size", 12)
	_help.custom_minimum_size.x = WIDTH - 42.0
	col.add_child(_help)
	_gestures.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gestures.add_theme_color_override("font_color", SimTheme.LABEL)
	_gestures.add_theme_font_size_override("font_size", 11)
	_gestures.custom_minimum_size.x = WIDTH - 42.0
	_gestures.visible = false
	col.add_child(_gestures)
	var gap := Control.new() # 16 px between the help and the first setting
	gap.custom_minimum_size.y = 13
	col.add_child(gap)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	content.add_theme_constant_override("separation", 16)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)


## Shows the tool's name and help, and opens the panel.
func show_tool(t: int, tool_name: String) -> void:
	_title.text = tool_name
	_help.text = HELP.get(t, "")
	_gestures.text = GESTURES.get(t, "")
	_gestures.visible = not _gestures.text.is_empty()
	collapsed = false


## Hidden with the Carte view (not the same as folded away).
func set_shown(on: bool) -> void:
	_shown = on
	visible = on and not collapsed


## The sentence and the gestures of the mode in use, when a tool has several.
func set_texts(help: String, gestures: String) -> void:
	_help.text = help
	_gestures.text = gestures
	_gestures.visible = not gestures.is_empty()


func title_text() -> String:
	return _title.text


func gestures_text() -> String:
	return _gestures.text


func help_text() -> String:
	return _help.text


func collapse_button() -> Button:
	return _collapse


func scroll() -> ScrollContainer:
	return _scroll
