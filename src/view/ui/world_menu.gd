class_name WorldMenu
extends HBoxContainer
## The world, top right (spec « La barre du haut »): Annuler and Rétablir (faded when there is nothing to undo or
## redo), then the world's name with a gold dot while changes are unsaved. A click on the name opens the world menu,
## an off-white card: Nouveau monde, Charger un monde, Sauvegarder with their shortcuts, and a line saying where the
## save stands. A click elsewhere or Échap closes it.

signal new_requested
signal load_requested
signal save_requested

const NAME_MAX := 220.0
const ENTRIES := [["Nouveau monde", "Ctrl+N"], ["Charger un monde", "Ctrl+O"], ["Sauvegarder", "Ctrl+S"]]

var menu_open := false:
	set(v):
		menu_open = v
		_catcher.visible = v
		if v:
			_status.text = status_line()
			_place_card()

var _session: WorldSession
var _undo := Button.new()
var _redo := Button.new()
var _name_btn := Button.new()
var _name := Label.new()
var _dot := _Dot.new()
var _catcher := Control.new()
var _card := PanelContainer.new()
var _entries: Array[Button] = []
var _status := Label.new()
var _dirty_since := 0
var _saved_at := -1
var _busy := false


func _init(session: WorldSession) -> void:
	_session = session
	_dirty_since = int(Time.get_unix_time_from_system())
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := PanelContainer.new()
	var box := SimTheme.glass_box(16)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", box)
	pill.custom_minimum_size.y = ClockChip.HEIGHT
	add_child(pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	pill.add_child(row)
	for pair in [[_undo, "undo", "Annuler (Ctrl+Z)"], [_redo, "redo", "Rétablir (Ctrl+Y)"]]:
		var b: Button = pair[0]
		b.icon = Icons.texture(pair[1], 16.0)
		b.tooltip_text = pair[2]
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
	_undo.pressed.connect(func(): _session.undo())
	_redo.pressed.connect(func(): _session.redo())
	var sep := VSeparator.new()
	row.add_child(sep)
	_name_btn.focus_mode = Control.FOCUS_NONE
	_name_btn.tooltip_text = "Menu du monde"
	_name_btn.pressed.connect(func(): menu_open = not menu_open)
	row.add_child(_name_btn)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 10
	inner.offset_right = -10
	_name_btn.add_child(inner)
	_dot.color = SimTheme.GOLD
	_dot.custom_minimum_size = Vector2(7, 7)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_dot)
	_name.add_theme_font_override("font", SimTheme.font(true))
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.clip_text = true
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_name)
	var chev := SimIcon.make("chevron-down", SimTheme.FROST_2, 14.0)
	inner.add_child(chev)
	_build_menu()
	_session.history.changed.connect(refresh)
	_session.dirty_changed.connect(_on_dirty)
	_session.world_replaced.connect(func(_w): _saved_at = -1; refresh())
	refresh()


func _build_menu() -> void:
	_catcher.top_level = true
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.visible = false
	_catcher.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			menu_open = false)
	add_child(_catcher, false, Node.INTERNAL_MODE_BACK)
	var box := SimTheme.paper_box(14)
	box.set_content_margin_all(8)
	_card.add_theme_stylebox_override("panel", box)
	_card.custom_minimum_size.x = 280
	_catcher.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_card.add_child(col)
	var actions := [func(): new_requested.emit(), func(): load_requested.emit(), func(): save_requested.emit()]
	for i in ENTRIES.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 36
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(SimTheme.INK, 0.07 if state.begins_with("hover") else 0.0)
			s.set_corner_radius_all(8)
			b.add_theme_stylebox_override(state, s)
		var line := HBoxContainer.new()
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 12
		line.offset_right = -12
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		var what := Label.new()
		what.text = ENTRIES[i][0]
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.add_theme_color_override("font_color", SimTheme.INK)
		line.add_child(what)
		var key := Label.new()
		key.text = ENTRIES[i][1]
		key.add_theme_color_override("font_color", Color(SimTheme.INK, 0.45))
		key.add_theme_font_size_override("font_size", 12)
		line.add_child(key)
		var run: Callable = actions[i]
		b.pressed.connect(func(): menu_open = false; run.call())
		col.add_child(b)
		_entries.append(b)
	var sep := HSeparator.new()
	var line_box := StyleBoxLine.new()
	line_box.color = Color(SimTheme.INK, 0.1)
	sep.add_theme_stylebox_override("separator", line_box)
	col.add_child(sep)
	_status.add_theme_color_override("font_color", Color(SimTheme.INK, 0.6))
	_status.add_theme_font_size_override("font_size", 12)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_bottom", 4)
	m.add_child(_status)
	col.add_child(m)


func session() -> WorldSession:
	return _session


func undo_button() -> Button:
	return _undo


func redo_button() -> Button:
	return _redo


func name_button() -> Button:
	return _name_btn


func name_label() -> Label:
	return _name


func dirty_dot() -> Control:
	return _dot


func entry_button(i: int) -> Button:
	return _entries[i]


func entries() -> Array:
	return ENTRIES.duplicate(true)


func dirty_since() -> int:
	return _dirty_since


## Called after a successful save, with its time (unix seconds).
func mark_saved(at := int(Time.get_unix_time_from_system())) -> void:
	_saved_at = at
	refresh()


## While a fill or a load runs, nothing in the world block can be used.
func set_busy(busy: bool) -> void:
	_busy = busy
	refresh()


## « Modifié il y a 4 min, pas encore sauvegardé », « Sauvegardé à 21:12 », or « Aucune modification ».
func status_line(now := int(Time.get_unix_time_from_system())) -> String:
	if _session.is_dirty:
		var mins := (now - _dirty_since) / 60
		if mins < 1:
			return "Modifié à l'instant, pas encore sauvegardé"
		return "Modifié il y a %d min, pas encore sauvegardé" % mins
	if _saved_at >= 0:
		var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var t := Time.get_datetime_dict_from_unix_time(_saved_at + bias)
		return "Sauvegardé à %02d:%02d" % [t.hour, t.minute]
	return "Aucune modification"


func refresh() -> void:
	if _session.world == null:
		return
	_name.text = _session.world.world_name
	_name.tooltip_text = _session.world.world_name
	var font := _name.get_theme_font("font")
	var w := font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size("font_size")).x
	_name.custom_minimum_size.x = minf(w + 2.0, NAME_MAX)
	_dot.visible = _session.is_dirty
	# the button holds a free row (dot, name, chevron): its width is set here, margins 10 + 10, gaps 8
	_name_btn.custom_minimum_size = Vector2(20.0 + _name.custom_minimum_size.x + 8.0 + 14.0 + (15.0 if _dot.visible else 0.0), 32.0)
	_undo.disabled = _busy or not _session.history.can_undo()
	_redo.disabled = _busy or not _session.history.can_redo()
	_name_btn.disabled = _busy
	for b in _entries:
		b.disabled = _busy
	if menu_open:
		_status.text = status_line()


func _on_dirty(d: bool) -> void:
	if d:
		_dirty_since = int(Time.get_unix_time_from_system())
	refresh()


func _input(event: InputEvent) -> void:
	if menu_open and event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		menu_open = false
		if is_inside_tree():
			get_viewport().set_input_as_handled()


## The card under the name, its right edge on the block's.
func _place_card() -> void:
	if not is_inside_tree():
		return
	var r := get_global_rect()
	_card.reset_size()
	_card.position = Vector2(r.end.x - _card.get_combined_minimum_size().x, r.end.y + 8.0)


class _Dot extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(size / 2.0, minf(size.x, size.y) / 2.0, color, true, -1.0, true)
