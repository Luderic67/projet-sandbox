class_name ClockChip
extends HBoxContainer
## The game clock at the top of the map: a sun (6:00–20:00) or a moon, « Jour 2 · 21:40 ». A click pauses or resumes
## (paused, the chip turns to paper with a pause sign); the small Réglages button inside it, right of the time, asks
## for the players' settings (spec « La barre du haut »). The bell sits beside it, in the same row (EditorUI).

signal settings_requested

## The height of the clock pill; the bell beside it takes the same.
const HEIGHT := 36.0
const DAY_FROM := 6
const DAY_TO := 20

var _session: WorldSession
var _chip := PanelContainer.new()
var _icon: SimIcon
var _pause: SimIcon
var _label := Label.new()
var _gear := PanelContainer.new()
var _gear_icon: SimIcon
var _paused_look := false
var _glass := SimTheme.glass_box(16)
var _paper := SimTheme.paper_box(16)


func _init() -> void:
	add_theme_constant_override("separation", 6)
	for b in [_glass, _paper]:
		b.content_margin_left = 12
		b.content_margin_right = 6
		b.content_margin_top = 6
		b.content_margin_bottom = 6
	_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_chip.custom_minimum_size.y = HEIGHT
	_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_chip.tooltip_text = "Pause / reprise (Espace)"
	_chip.gui_input.connect(_on_chip_input)
	add_child(_chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.add_child(row)
	_icon = SimIcon.make("sun", SimTheme.FROST, 16.0)
	_pause = SimIcon.make("pause", SimTheme.INK, 14.0)
	_label.add_theme_font_override("font", SimTheme.font(true))
	_label.add_theme_font_size_override("font_size", 14)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	row.add_child(_label)
	row.add_child(_pause)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(SimTheme.FROST, 0.0)
	hover.set_corner_radius_all(10)
	hover.set_content_margin_all(4)
	_gear.add_theme_stylebox_override("panel", hover)
	_gear.mouse_entered.connect(func(): hover.bg_color.a = 0.14)
	_gear.mouse_exited.connect(func(): hover.bg_color.a = 0.0)
	_gear.mouse_filter = Control.MOUSE_FILTER_STOP
	_gear.tooltip_text = "Réglages des joueurs"
	_gear.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gear.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			settings_requested.emit()
			_gear.accept_event())
	_gear_icon = SimIcon.make("sliders-horizontal", SimTheme.FROST, 16.0)
	_gear_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gear.add_child(_gear_icon)
	row.add_child(_gear)


func bind(session: WorldSession) -> void:
	_session = session
	refresh()


func refresh() -> void:
	if _session == null or _session.world == null:
		return
	var c := _session.world.sim.clock
	_label.text = c.label()
	var h := c.hour()
	_icon.id = "sun" if h >= DAY_FROM and h < DAY_TO else "moon"
	_paused_look = c.paused
	_chip.add_theme_stylebox_override("panel", _paper if c.paused else _glass)
	var ink := SimTheme.INK if c.paused else SimTheme.FROST
	_label.add_theme_color_override("font_color", ink)
	_icon.color = ink
	_gear_icon.color = ink
	_pause.visible = c.paused


func chip() -> PanelContainer:
	return _chip


func settings_button() -> Control:
	return _gear


func settings_icon() -> SimIcon:
	return _gear_icon


func pause_icon() -> SimIcon:
	return _pause


func text() -> String:
	return _label.text


func icon() -> String:
	return _icon.id


func paused_look() -> bool:
	return _paused_look


func _on_chip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_session.toggle_pause()
		refresh()
		_chip.accept_event()


func _process(_delta: float) -> void:
	refresh()
