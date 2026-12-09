class_name TileChoice
extends VBoxContainer
## One choice among many, as tiles (spec « Le panneau des réglages »): colour tiles when the items have a colour (the
## grounds), chips otherwise (the races); the chosen one's name is written above. Keeps the part of OptionButton's
## interface the editor uses (add_item, select, selected, item texts and ids, disabled items).

signal item_selected(index: int)

const TILE := 38.0 # six tiles 7 px apart fill the settings panel (the maquette)
const COLUMNS := 6
const GAP := 7

var selected: int:
	get:
		return _selected

var item_count: int:
	get:
		return _buttons.size()

var _title: Label
var _chosen := Label.new()
var _flow := HFlowContainer.new() # chips
var _grid := GridContainer.new() # colour tiles
var _group := ButtonGroup.new()
var _buttons: Array[Button] = []
var _ids: Array[int] = []
var _texts: PackedStringArray = []
var _selected := -1


func _init(title := "") -> void:
	add_theme_constant_override("separation", 8)
	var head := EditorUI.section_head(title, _chosen)
	_title = head.get_child(0)
	_chosen.add_theme_color_override("font_color", SimTheme.FROST)
	head.visible = not title.is_empty()
	add_child(head)
	_flow.add_theme_constant_override("h_separation", 6)
	_flow.add_theme_constant_override("v_separation", 6)
	add_child(_flow)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	add_child(_grid)
	_grid.visible = false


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
		_grid.add_child(b)
		_grid.visible = true
	else:
		b.text = text
		b.theme_type_variation = "Chip" # the chips' look
		_flow.add_child(b)
	b.pressed.connect(func(): _pick(i, true))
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


## The grid of the colour tiles.
func grid() -> GridContainer:
	return _grid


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


## A tile painted by hand: the colour rounded at 9 px with a faint inner rim, the « empty » one striped; the chosen
## one ringed by a 2 px dark gap and a 2 px frost ring around it (the maquette), the hovered one lightly lit.
func _style_tile(b: Button, color: Color) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, empty)
	b.draw.connect(func(): _draw_tile(b, color))


static func _draw_tile(b: Button, color: Color) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var ci := b.get_canvas_item()
	if b.button_pressed:
		_rounded(SimTheme.FROST, 13).draw(ci, r.grow(4))
		_rounded(Color("#10151c"), 11).draw(ci, r.grow(2))
	if color.a > 0.0:
		_rounded(color, 9).draw(ci, r)
	else:
		b.draw_texture_rect(_stripes(int(r.size.x)), r, false)
	var rim := _rounded(Color(0, 0, 0, 0), 9)
	rim.set_border_width_all(1)
	rim.border_color = Color(1, 1, 1, 0.30 if b.is_hovered() and not b.button_pressed else 0.10)
	rim.draw(ci, r)


static func _rounded(c: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s


static var _stripes_cache := {}


## « Aucun sol »: faint diagonal stripes in a rounded square.
static func _stripes(side: int) -> ImageTexture:
	if _stripes_cache.has(side):
		return _stripes_cache[side]
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var rad := 9.0
	for y in side:
		for x in side:
			var c := Color(SimTheme.FROST, 0.16 if int(x + y) % 8 < 4 else 0.05)
			var cx := clampf(x + 0.5, rad, side - rad)
			var cy := clampf(y + 0.5, rad, side - rad)
			c.a *= clampf(rad - Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cx, cy)) + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_stripes_cache[side] = t
	return t


## Drops the cached stripes (at exit: static textures would leak their RIDs).
static func release() -> void:
	_stripes_cache.clear()
