class_name PaperDialog
extends Control
## A window of the game (spec « Les fenêtres »): an off-white card centred on the darkened map, a title, a cross,
## the content, then the buttons aligned right. It covers the whole screen and takes every click while open; Enter
## runs the main action, Échap cancels (ADR-0019 §5).

signal canceled

enum ButtonKind { CANCEL, PRIMARY, DANGER }

const WIDTH := 420.0

var title: String:
	get:
		return _title.text
	set(v):
		_title.text = v

## A paragraph under the title (created on first use).
var text: String:
	get:
		return _text.text if _text != null else ""
	set(v):
		text_label().text = v

## The dialog's own widgets go here.
var content := VBoxContainer.new()

var _card := PanelContainer.new()
var _title := Label.new()
var _close := Button.new()
var _text: Label
var _buttons := HBoxContainer.new()
var _list: Array[Button] = []


func _init(dialog_title := "") -> void:
	top_level = true # covers the whole screen, wherever it is in the tree
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = paper_theme()
	var dim := ColorRect.new()
	dim.color = Color(SimTheme.NIGHT, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := SimTheme.paper_box(16)
	box.set_content_margin_all(20)
	box.shadow_size = 24
	box.shadow_offset = Vector2(0, 8)
	_card.add_theme_stylebox_override("panel", box)
	_card.custom_minimum_size.x = WIDTH
	center.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_card.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_title.text = dialog_title
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_override("font", SimTheme.font(true))
	_title.add_theme_font_size_override("font_size", 17)
	head.add_child(_title)
	_close.flat = true
	_close.focus_mode = Control.FOCUS_NONE
	_close.tooltip_text = "Fermer (Échap)"
	_close.icon = Icons.texture("x", 16.0)
	_close.add_theme_color_override("icon_normal_color", SimTheme.FROST_3)
	_close.add_theme_color_override("icon_hover_color", SimTheme.INK)
	_close.pressed.connect(cancel)
	head.add_child(_close)
	content.add_theme_constant_override("separation", 8)
	col.add_child(content)
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	_buttons.add_theme_constant_override("separation", 8)
	col.add_child(_buttons)


## Adds a button at the right end. CANCEL closes and cancels; the others run `run`, then close.
func add_button(label: String, kind: int, run: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = 96
	var bg := Color(0, 0, 0, 0)
	var fg := SimTheme.INK
	if kind == ButtonKind.PRIMARY:
		bg = SimTheme.INK
		fg = SimTheme.PAPER
	elif kind == ButtonKind.DANGER:
		bg = SimTheme.BRICK
		fg = SimTheme.PAPER
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		if kind == ButtonKind.CANCEL:
			s.set_border_width_all(1)
			s.border_color = Color(SimTheme.INK, 0.28 if state != "hover" else 0.5)
		elif state == "hover":
			s.bg_color = bg.lightened(0.12)
		s.set_corner_radius_all(10)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		s.anti_aliasing = true
		b.add_theme_stylebox_override(state, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.4))
	b.set_meta("kind", kind)
	if kind == ButtonKind.CANCEL:
		b.pressed.connect(func(): run.call(); cancel())
	else:
		b.pressed.connect(func(): close(); run.call())
	_buttons.add_child(b)
	_list.append(b)
	return b


func buttons() -> Array[Button]:
	return _list


## The action Enter runs: the first filled button.
func primary() -> Button:
	for b in _list:
		if b.get_meta("kind") != ButtonKind.CANCEL:
			return b
	return null


func close_button() -> Button:
	return _close


func text_label() -> Label:
	if _text == null:
		_text = Label.new()
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text.custom_minimum_size.x = WIDTH - 40.0
		content.add_child(_text)
		content.move_child(_text, 0)
	return _text


func open() -> void:
	visible = true
	move_to_front()


func close() -> void:
	visible = false


func cancel() -> void:
	close()
	canceled.emit()


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	if k.keycode == KEY_ESCAPE:
		cancel()
		_handled()
	elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		var p := primary()
		if p != null and not p.disabled:
			p.pressed.emit()
		_handled()


## While open, no shortcut of the map reaches the editor behind.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey:
		_handled()


func _handled() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


## Ink on paper: the theme inside the card.
static func paper_theme() -> Theme:
	var t := SimTheme.build()
	t.set_color("font_color", "Label", SimTheme.INK)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(SimTheme.INK, 0.05)
	field.set_border_width_all(1)
	field.border_color = Color(SimTheme.INK, 0.16)
	field.set_corner_radius_all(10)
	field.content_margin_left = 10
	field.content_margin_right = 10
	field.content_margin_top = 7
	field.content_margin_bottom = 7
	var focus := field.duplicate() as StyleBoxFlat
	focus.border_color = Color(SimTheme.INK, 0.55)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", SimTheme.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(SimTheme.INK, 0.45))
	t.set_color("caret_color", "LineEdit", SimTheme.INK)
	t.set_color("selection_color", "LineEdit", Color(SimTheme.INK, 0.18))
	t.set_stylebox("panel", "ItemList", field)
	t.set_color("font_color", "ItemList", SimTheme.INK)
	t.set_color("font_hovered_color", "ItemList", SimTheme.INK)
	t.set_color("font_selected_color", "ItemList", SimTheme.PAPER)
	var sel := field.duplicate() as StyleBoxFlat
	sel.bg_color = SimTheme.INK
	sel.set_border_width_all(0)
	sel.set_corner_radius_all(8)
	t.set_stylebox("selected", "ItemList", sel)
	t.set_stylebox("selected_focus", "ItemList", sel)
	var hov := sel.duplicate() as StyleBoxFlat
	hov.bg_color = Color(SimTheme.INK, 0.07)
	t.set_stylebox("hovered", "ItemList", hov)
	t.set_constant("v_separation", "ItemList", 6)
	return t
