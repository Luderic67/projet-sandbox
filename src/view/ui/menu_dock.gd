class_name MenuDock
extends PanelContainer
## The menus dock, bottom centre (spec « Le dock des menus »): the three views (Carte C, Races R, Joueurs J), each
## with its icon, its name under it and its key in a corner, the open one frosted; then, after a separator, the menus
## of the coming steps, greyed, with a tooltip saying when they come; in dev mode, the Debug button last.

signal view_requested(view: int)
signal debug_toggled

const VIEWS := [[0, "Carte", "map", "C"], [1, "Races", "dna", "R"], [2, "Joueurs", "users", "J"]]
const FUTURE := [["Économie", "coins", "Arrive avec l'économie"], ["Quêtes", "scroll", "Arrive avec les quêtes"]]
const BUTTON_SIZE := Vector2(68, 56)

var _views: Array[Button] = []
var _keys: Array[Label] = []
var _future: Array[Button] = []
var _debug: Button
var _group := ButtonGroup.new()


func _init(dev_mode: bool) -> void:
	var box := SimTheme.glass_box(18)
	box.set_content_margin_all(6)
	add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	for v in VIEWS:
		var b := _dock_button(v[1], v[2])
		b.toggle_mode = true
		b.button_group = _group
		b.tooltip_text = "%s (%s)" % [v[1], v[3]]
		var view: int = v[0]
		b.pressed.connect(func(): view_requested.emit(view))
		var key := Label.new()
		key.text = v[3]
		key.add_theme_font_size_override("font_size", 10)
		key.add_theme_color_override("font_color", SimTheme.FROST_3)
		key.position = Vector2(BUTTON_SIZE.x - 13, 4) # the top right corner
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(key)
		b.toggled.connect(func(on): key.add_theme_color_override("font_color", Color(SimTheme.NIGHT, 0.55) if on \
				else SimTheme.FROST_3))
		row.add_child(b)
		_views.append(b)
		_keys.append(key)
	_views[0].button_pressed = true
	row.add_child(VSeparator.new())
	for f in FUTURE:
		var b := _dock_button(f[0], f[1])
		b.disabled = true
		b.tooltip_text = f[2]
		b.mouse_filter = Control.MOUSE_FILTER_STOP # the tooltip shows on a disabled button too
		row.add_child(b)
		_future.append(b)
	if dev_mode:
		row.add_child(VSeparator.new())
		_debug = _dock_button("Debug", "bug")
		_debug.toggle_mode = true
		_debug.tooltip_text = "Outils de debug (mode dev seulement)"
		_debug.pressed.connect(func(): debug_toggled.emit())
		row.add_child(_debug)


func _dock_button(label: String, icon_name: String) -> Button:
	var b := Button.new()
	b.text = label
	b.icon = Icons.texture(icon_name, 20.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = false
	b.custom_minimum_size = BUTTON_SIZE
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_constant_override("h_separation", 2)
	return b


func view_button(view: int) -> Button:
	return _views[view]


func key_label(view: int) -> Label:
	return _keys[view]


func future_buttons() -> Array[Button]:
	return _future


## The Debug button (dev mode), null otherwise.
func debug_button() -> Button:
	return _debug


func set_current(view: int) -> void:
	for i in _views.size():
		_views[i].set_pressed_no_signal(i == view)
		_views[i].toggled.emit(i == view) # the key's colour follows


func set_debug_on(on: bool) -> void:
	if _debug != null:
		_debug.set_pressed_no_signal(on)
