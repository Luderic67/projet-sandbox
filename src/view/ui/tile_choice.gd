class_name TileChoice
extends VBoxContainer
## One choice among many, as tiles (spec « Le panneau des réglages »): colour tiles when the items have a colour (the
## grounds), chips otherwise (the races); the chosen one's name is written above. Keeps the part of OptionButton's
## interface the editor uses (add_item, select, selected, item texts and ids, disabled items).

signal item_selected(index: int)

const TILE := 30.0

var selected: int:
	get:
		return _selected

var item_count: int:
	get:
		return _buttons.size()

var _title := Label.new()
var _chosen := Label.new()
var _flow := HFlowContainer.new()
var _group := ButtonGroup.new()
var _buttons: Array[Button] = []
var _ids: Array[int] = []
var _texts: PackedStringArray = []
var _selected := -1


func _init(title := "") -> void:
	add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	add_child(head)
	_title.text = title
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.visible = not title.is_empty()
	head.add_child(_title)
	_chosen.add_theme_color_override("font_color", SimTheme.FROST_2)
	head.add_child(_chosen)
	_flow.add_theme_constant_override("h_separation", 6)
	_flow.add_theme_constant_override("v_separation", 6)
	add_child(_flow)


## A colour tile when `color` is given (an « empty » tile for a transparent colour), a chip otherwise.
func add_item(text: String, id := -1, color: Variant = null) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _group
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = text
	var i := _buttons.size()
	if color is Color:
		b.custom_minimum_size = Vector2(TILE, TILE)
		_style_tile(b, color)
	else:
		b.text = text
		b.theme_type_variation = "CheckBox" # the chips' look
	b.pressed.connect(func(): _pick(i, true))
	_flow.add_child(b)
	_buttons.append(b)
	_ids.append(id if id >= 0 else i)
	_texts.append(text)


func clear() -> void:
	for b in _buttons:
		b.free()
	_buttons.clear()
	_ids.clear()
	_texts.clear()
	_selected = -1
	_chosen.text = ""


func select(i: int) -> void:
	_pick(i, false)


func get_item_text(i: int) -> String:
	return _texts[i]


func get_item_id(i: int) -> int:
	return _ids[i]


func get_selected_id() -> int:
	return _ids[_selected] if _selected >= 0 else -1


func get_item_index(id: int) -> int:
	return _ids.find(id)


func set_item_disabled(i: int, disabled: bool) -> void:
	_buttons[i].disabled = disabled
	_buttons[i].visible = not disabled # a choice that does not apply is not shown


func is_item_disabled(i: int) -> bool:
	return _buttons[i].disabled


func chosen_label() -> Label:
	return _chosen


func button(i: int) -> Button:
	return _buttons[i]


func _pick(i: int, by_player: bool) -> void:
	if i < 0 or i >= _buttons.size():
		_selected = -1
		_chosen.text = ""
		return
	_selected = i
	for k in _buttons.size():
		_buttons[k].set_pressed_no_signal(k == i)
	_chosen.text = _texts[i]
	if by_player:
		item_selected.emit(i)


func _style_tile(b: Button, color: Color) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = color if color.a > 0.0 else Color(SimTheme.FROST, 0.06)
		s.set_corner_radius_all(8)
		s.anti_aliasing = true
		if state.contains("pressed"):
			s.set_border_width_all(2)
			s.border_color = Color.WHITE
		elif state == "hover":
			s.set_border_width_all(1)
			s.border_color = Color(1, 1, 1, 0.5)
		elif color.a == 0.0:
			s.set_border_width_all(1)
			s.border_color = Color(SimTheme.FROST, 0.3) # « Aucun sol »: an empty tile
		b.add_theme_stylebox_override(state, s)
