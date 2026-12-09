class_name NoticeStack
extends VBoxContainer
## The messages under the clock (spec « Les messages »). Folded: the unseen ones stacked, the newest read in full and
## the edges of up to two others behind it. Expanded: the list, newest first, with « Tout effacer »; opening it marks
## everything seen, so the stack does not come back when it folds.

const WIDTH := 330.0
const CARD_HEIGHT := 44.0 # the newest message, one line on glass
const MAX_EDGES := 2

## The list is spread out (a click on the stack or on the bell).
var expanded := false:
	set(v):
		expanded = v
		if v:
			_notices.mark_all_seen()
		_open_details.clear()
		_rebuild()

var _notices: Notices
var _open_details := {}
var _clear := Button.new()
var _front_text := ""
var _edges := 0
var _rows := 0


func _init(notices: Notices) -> void:
	_notices = notices
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear.text = "Tout effacer"
	_clear.focus_mode = Control.FOCUS_NONE
	_clear.pressed.connect(func(): _notices.clear(); expanded = false)
	_notices.changed.connect(_rebuild)
	_rebuild()


func front_text() -> String:
	return _front_text


func edge_count() -> int:
	return _edges


func row_count() -> int:
	return _rows


func clear_button() -> Button:
	return _clear


func details_shown(i: int) -> bool:
	return _open_details.has(i)


func toggle_details(i: int) -> void:
	if _open_details.has(i):
		_open_details.erase(i)
	else:
		_open_details[i] = true
	_rebuild()


func _rebuild() -> void:
	if _clear.get_parent() != null:
		_clear.get_parent().remove_child(_clear)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_front_text = ""
	_edges = 0
	_rows = 0
	if expanded:
		_build_list()
	else:
		_build_stack()


func _build_stack() -> void:
	var unseen := _notices.unseen()
	visible = not unseen.is_empty()
	if unseen.is_empty():
		return
	_front_text = unseen[0].text
	var front := _card(unseen[0], -1)
	front.mouse_filter = Control.MOUSE_FILTER_STOP
	front.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	front.tooltip_text = "Voir les messages"
	front.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			expanded = true)
	add_child(front)
	_edges = mini(unseen.size() - 1, MAX_EDGES)
	for k in _edges:
		var edge := Panel.new()
		var box := SimTheme.glass_box(8)
		box.corner_radius_top_left = 0
		box.corner_radius_top_right = 0
		box.bg_color.a = 0.80 - 0.18 * (k + 1)
		edge.add_theme_stylebox_override("panel", box)
		edge.custom_minimum_size = Vector2(0, 5)
		edge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		edge.custom_minimum_size.x = WIDTH - 20.0 * (k + 1)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(edge)


func _build_list() -> void:
	visible = true
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", SimTheme.glass_box(14))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	var items := _notices.items()
	if items.is_empty():
		var none := Label.new()
		none.text = "Aucun message"
		none.add_theme_color_override("font_color", SimTheme.FROST_3)
		col.add_child(none)
	for i in items.size():
		col.add_child(_row(items[i], i))
		_rows += 1
		if _open_details.has(i):
			for d: String in items[i].details:
				var l := Label.new()
				l.text = d
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.add_theme_color_override("font_color", SimTheme.FROST_2)
				l.add_theme_font_size_override("font_size", 12)
				var m := MarginContainer.new()
				m.add_theme_constant_override("margin_left", 26)
				m.add_child(l)
				col.add_child(m)
	_clear.disabled = items.is_empty()
	_clear.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(_clear)


## The newest unseen message, on glass.
func _card(it: Dictionary, index: int) -> PanelContainer:
	var p := PanelContainer.new()
	var box := SimTheme.glass_box(14)
	box.bg_color = Color(SimTheme.GLASS, 0.92)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", box)
	p.custom_minimum_size.y = CARD_HEIGHT
	p.add_child(_line(it, index))
	return p


## One list row; a message with details opens on click.
func _row(it: Dictionary, index: int) -> Control:
	var line := _line(it, index)
	if not it.details.is_empty():
		line.mouse_filter = Control.MOUSE_FILTER_STOP
		line.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		line.tooltip_text = "Voir les détails"
		line.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				accept_event()
				toggle_details(index))
	return line


## Colour dot, text, real time HH:MM.
func _line(it: Dictionary, _index: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := _Dot.new()
	dot.color = Notices.color(it.kind)
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	var text := Label.new()
	text.text = it.text
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", SimTheme.FROST)
	text.add_theme_font_size_override("font_size", 13)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var time := Label.new()
	time.text = it.time
	time.add_theme_color_override("font_color", SimTheme.LABEL)
	time.add_theme_font_size_override("font_size", 12)
	time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(time)
	return row


class _Dot extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(size / 2.0, minf(size.x, size.y) / 2.0, color, true, -1.0, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_clear) and _clear.get_parent() == null:
		_clear.free() # kept out of the tree while folded
