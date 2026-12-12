class_name WaterPanel
extends VBoxContainer
## Settings of the Eau tool (spec « L'outil Eau », maquette TypeEtendue): digging (size and speed), or choosing a whole
## water with a click, then its type and its colour. The panel only shows and asks; EditorUI does the edits.

signal mode_changed
signal type_picked(type_id: String)
signal colour_picked(colour_id: String)

const TYPES := ["mer", "lac", "marais"]
const CHOSEN := {"mer": "Mer choisie", "lac": "Lac choisi", "marais": "Marais choisi", "riviere": "Eau choisie"}
const TYPE_HINTS := {
	"mer": "Houle, vagues qui roulent vers la plage, écume, éclats de soleil au large.",
	"lac": "Eau lisse : les rives s'y reflètent, le vent y pousse des risées, ronds dans l'eau.",
	"marais": "Eau trouble et presque immobile, algues qui dérivent, nénuphars et roseaux.",
}
const HELP := ["Maintenez le clic pour creuser. Plus vous restez appuyé, plus l'eau est profonde.",
	"Un clic sur une eau la choisit en entière : le lac, le marais ou toute la mer."]
const GESTURES := ["Maintenir : creuser · Ctrl+Z : annuler", "Clic : choisir une eau entière · Échap : ne plus rien choisir"]
const DIG_HINT := "Une eau creusée prend le type de l'eau qu'elle rejoint ; fermée, elle devient un lac."
const PICK_HINT := "Cliquez sur le lac, le marais ou la mer. Pour un marais au bord de la mer, il faut d'abord le séparer par une bande de terre."
const SPEEDS := ["Lente", "Moyenne", "Rapide"]
const MIN_SIZE := 32.0

var modes: Segments
var dig_box: VBoxContainer
var size_slider: HSlider
var speed: Segments
var clear_switch: CheckButton
var body_box: VBoxContainer
var body_title: Label
var types: Segments
var type_hint: Label
var colours: WaterColourList
var hint: Label


## make_slider: EditorUI._slider_row (parent, text, min, max, value, suffix) -> HSlider.
func setup(session: WorldSession, make_slider: Callable) -> void:
	add_theme_constant_override("separation", 16)
	modes = Segments.new(PackedStringArray(["Creuser", "Choisir le type"]), true)
	modes.changed.connect(func(_i): _show_mode(); mode_changed.emit())
	add_child(modes)
	# Digging.
	dig_box = VBoxContainer.new()
	dig_box.add_theme_constant_override("separation", 12)
	size_slider = make_slider.call(dig_box, "Taille", MIN_SIZE, GroundBrush.MAX_DIAMETER, 160.0, "")
	speed = speed_segments(dig_box, "Vitesse de creusement")
	clear_switch = CheckButton.new()
	clear_switch.text = "Dégager le décor"
	clear_switch.tooltip_text = "Retire arbres et rochers dessous"
	clear_switch.focus_mode = Control.FOCUS_NONE
	clear_switch.add_theme_font_size_override("font_size", 13)
	clear_switch.button_pressed = session.clear_decor
	clear_switch.toggled.connect(func(on): session.clear_decor = on)
	visibility_changed.connect(func(): clear_switch.set_pressed_no_signal(session.clear_decor))
	dig_box.add_child(clear_switch)
	add_child(dig_box)
	# The chosen water.
	body_box = VBoxContainer.new()
	body_box.add_theme_constant_override("separation", 14)
	var card := _card(0.08, 0.16)
	var line := HBoxContainer.new()
	body_title = Label.new()
	body_title.add_theme_font_override("font", SimTheme.font(true))
	body_title.add_theme_font_size_override("font_size", 13)
	body_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(body_title)
	var whole := Label.new()
	whole.text = "toute l'étendue"
	whole.add_theme_font_size_override("font_size", 12)
	whole.add_theme_color_override("font_color", SimTheme.FROST_2)
	line.add_child(whole)
	card.add_child(line)
	body_box.add_child(card)
	var type_box := EditorUI._section("Type")
	var names := PackedStringArray()
	for id in TYPES:
		names.append(session.water_catalog.type_name(id))
	types = Segments.new(names, true)
	types.changed.connect(func(i): type_picked.emit(TYPES[i]))
	type_box.add_child(types)
	type_hint = TracePanel._hint("")
	type_box.add_child(type_hint)
	body_box.add_child(type_box)
	var colour_box := EditorUI._section("Couleur")
	colours = WaterColourList.new(session.water_catalog)
	colours.picked.connect(func(id): colour_picked.emit(id))
	colour_box.add_child(colours)
	body_box.add_child(colour_box)
	add_child(body_box)
	var note := _card(0.06, 0.10)
	hint = TracePanel._hint("")
	note.add_child(hint)
	add_child(note)
	show_body("", "")


## True when a click chooses a water instead of digging.
func picking() -> bool:
	return modes.selected == 1


## The water under the player's choice: its type and colour ("" for none).
func show_body(type_id: String, colour_id: String) -> void:
	body_box.set_meta("chosen", not type_id.is_empty())
	if not type_id.is_empty():
		body_title.text = CHOSEN.get(type_id, "Eau choisie")
		var i := TYPES.find(type_id)
		if i >= 0:
			types.select(i)
		type_hint.text = TYPE_HINTS.get(type_id, "")
		colours.choose(colour_id)
	_show_mode()


func _show_mode() -> void:
	var chosen: bool = picking() and body_box.get_meta("chosen")
	dig_box.visible = not picking()
	body_box.visible = chosen
	hint.text = PICK_HINT if picking() else DIG_HINT
	(hint.get_parent() as Control).visible = not chosen


## « Lente, Moyenne, Rapide » under its name: 0, 1 or 2.
static func speed_segments(parent: Control, title: String) -> Segments:
	var box := EditorUI._section(title)
	var s := Segments.new(PackedStringArray(SPEEDS), true)
	s.select(1)
	box.add_child(s)
	parent.add_child(box)
	return s


static func _card(fill: float, line: float) -> PanelContainer:
	var p := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(SimTheme.FROST, fill)
	box.border_color = Color(SimTheme.FROST, line)
	box.set_border_width_all(1)
	box.set_corner_radius_all(12)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	p.add_theme_stylebox_override("panel", box)
	return p
