class_name TracePanel
extends VBoxContainer
## Settings of the River, Lake and Path tools (interface spec « Le panneau des réglages », maquette eau-chemins):
## the sort of path (Route or Sentier, and a sentence), the lake brush (Peindre or Retirer, Taille), the chosen point
## (« Point 2 sur 4 », its width, « Retirer ce point »), « Dégager le décor », and « Nouvelle rivière » with the bin.
## The panel only shows and asks; EditorUI does the edits through these signals.

signal kind_changed(type_id: String)
signal width_drag_started
signal width_changed(width: float)
signal width_drag_ended
signal remove_point_pressed
signal new_pressed
signal delete_pressed

const T := EditorUI.Tool
const KINDS := ["route", "sentier"]
const KIND_HINTS := {
	"route": "Large, en terre, avec deux ornières. Pont de pierre sur les rivières.",
	"sentier": "Étroit et tassé, sans ornières. Passerelle de bois sur les rivières.",
}
const LAKE_MIN := 32.0
const LAKE_MAX := 480.0
const NO_POINT_NEW := "Le prochain clic sur la carte commence un nouveau tracé."
const NO_POINT_CHOSEN := "Cliquez sur un point du tracé pour régler sa largeur, ou sur la carte pour en ajouter un au bout."

var kind_box: VBoxContainer
var kind_segments: Segments
var kind_hint: Label
var lake_box: VBoxContainer
var lake_segments: Segments
var lake_size: HSlider
var point_box: VBoxContainer
var point_title: Label
var width_slider: HSlider
var no_point_label: Label
var clear_switch: CheckButton
var new_button: Button
var delete_button: Button
## The chosen point of the chosen trace, -1 when none.
var point_index := -1

var _tool := T.RIVER
var _setting := false # the panel sets its own widgets: no signal back


## make_slider: EditorUI._slider_row (parent, text, min, max, value, suffix) -> HSlider.
func setup(session: WorldSession, make_slider: Callable) -> void:
	add_theme_constant_override("separation", 16)
	# Sort of path.
	kind_box = EditorUI._section("Sorte de chemin")
	kind_segments = Segments.new(PackedStringArray(["Route", "Sentier"]), true)
	kind_segments.changed.connect(func(i):
		kind_hint.text = KIND_HINTS[KINDS[i]]
		kind_changed.emit(KINDS[i]))
	kind_box.add_child(kind_segments)
	kind_hint = _hint(KIND_HINTS["route"])
	kind_box.add_child(kind_hint)
	add_child(kind_box)
	# Lake brush.
	lake_box = EditorUI._section("Pinceau")
	lake_segments = Segments.new(PackedStringArray(["Peindre", "Retirer"]), true)
	lake_box.add_child(lake_segments)
	lake_size = make_slider.call(lake_box, "Taille", LAKE_MIN, LAKE_MAX, 160.0, "")
	add_child(lake_box)
	# The chosen point.
	point_box = VBoxContainer.new()
	point_box.add_theme_constant_override("separation", 10)
	point_title = Label.new()
	point_title.add_theme_font_override("font", SimTheme.font(true))
	point_title.add_theme_font_size_override("font_size", 13)
	point_box.add_child(point_title)
	width_slider = make_slider.call(point_box, "Largeur ici", 0.0, 100.0, 0.0, "")
	width_slider.drag_started.connect(func(): width_drag_started.emit())
	width_slider.drag_ended.connect(func(_changed): width_drag_ended.emit())
	width_slider.value_changed.connect(func(v):
		if not _setting:
			width_changed.emit(v))
	var remove := Button.new()
	remove.text = "Retirer ce point"
	remove.tooltip_text = "Retirer ce point (Suppr)"
	remove.theme_type_variation = "OutlineButton"
	remove.custom_minimum_size.y = 32
	remove.focus_mode = Control.FOCUS_NONE
	remove.pressed.connect(func(): remove_point_pressed.emit())
	point_box.add_child(remove)
	add_child(point_box)
	no_point_label = _hint(NO_POINT_NEW)
	add_child(no_point_label)
	# Clearing the decor.
	clear_switch = CheckButton.new()
	clear_switch.text = "Dégager le décor"
	clear_switch.tooltip_text = "Retire arbres et rochers dessous"
	clear_switch.focus_mode = Control.FOCUS_NONE
	clear_switch.add_theme_font_size_override("font_size", 13)
	clear_switch.button_pressed = session.clear_decor
	clear_switch.toggled.connect(func(on): session.clear_decor = on)
	add_child(clear_switch)
	# New, delete.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	new_button = Button.new()
	new_button.custom_minimum_size.y = 34
	new_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_button.focus_mode = Control.FOCUS_NONE
	new_button.pressed.connect(func(): new_pressed.emit())
	_style_primary(new_button)
	row.add_child(new_button)
	delete_button = Button.new()
	delete_button.icon = Icons.texture("bin", 16.0)
	delete_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	delete_button.theme_type_variation = "DangerButton"
	delete_button.custom_minimum_size = Vector2(40, 34)
	delete_button.focus_mode = Control.FOCUS_NONE
	delete_button.pressed.connect(func(): delete_pressed.emit())
	row.add_child(delete_button)
	add_child(row)
	show_tool(T.RIVER)


## Filled frost, dark text (the maquette's « Nouvelle rivière »).
static func _style_primary(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = SimTheme.FROST.darkened(0.06 if state == "hover" else 0.0)
		s.set_corner_radius_all(10)
		s.content_margin_left = 10
		s.content_margin_right = 10
		b.add_theme_stylebox_override(state, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, SimTheme.NIGHT)
	b.add_theme_font_override("font", SimTheme.font(true))
	b.add_theme_font_size_override("font_size", 13)


static func _hint(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", SimTheme.FROST_2)
	l.custom_minimum_size.x = 200
	return l


## Which of the three tools the panel is for.
func show_tool(t: int) -> void:
	_tool = t
	var lake := t == T.LAKE
	kind_box.visible = t == T.PATH
	lake_box.visible = lake
	new_button.get_parent().visible = not lake
	new_button.visible = not lake
	new_button.text = "Nouveau chemin" if t == T.PATH else "Nouvelle rivière"
	delete_button.tooltip_text = "Supprimer le chemin" if t == T.PATH else "Supprimer la rivière"
	show_trace(null, -1, null)


## The sort of the next path (Route or Sentier).
func path_kind() -> String:
	return KINDS[maxi(kind_segments.selected, 0)]


## The chosen trace (null: none) and its chosen point (-1: none); def bounds the width.
func show_trace(t: Trace, index: int, def: TraceTypeDef) -> void:
	point_index = index
	var lake := _tool == T.LAKE
	var has_point := t != null and index >= 0 and index < t.points.size()
	point_box.visible = not lake and has_point
	no_point_label.visible = not lake and not has_point
	no_point_label.text = NO_POINT_CHOSEN if t != null else NO_POINT_NEW
	delete_button.visible = not lake and t != null
	if t != null and _tool == T.PATH:
		var k := KINDS.find(t.type_id)
		if k >= 0 and kind_segments.selected != k:
			kind_segments.select(k)
			kind_hint.text = KIND_HINTS[t.type_id]
	if has_point and def != null:
		_setting = true
		point_title.text = "Point %d sur %d" % [index + 1, t.points.size()]
		width_slider.min_value = def.largeur_min
		width_slider.max_value = def.largeur_max
		width_slider.value = t.points[index].width
		_setting = false
