class_name SimSettingsPanel
extends PanelContainer
## The players' settings, under the clock: how many players sign up when the server opens (1–12, frozen once it is
## open) and the general patience (five steps, from « Très patients » to « Très exigeants »).

var _session: WorldSession
var _opening := HSlider.new()
var _opening_value := Label.new()
var _opening_hint := Label.new()
var _patience := HSlider.new()
var _patience_value := Label.new()
var _updating := false


func _init() -> void:
	add_theme_stylebox_override("panel", SimTheme.glass_box(12))
	custom_minimum_size = Vector2(280, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	col.add_child(HudBar._label("RÉGLAGES DES JOUEURS", 10, SimTheme.FROST_3, true))
	_opening.min_value = SimSettings.MIN_OPENING
	_opening.max_value = SimSettings.MAX_OPENING
	_opening.step = 1
	_opening.value_changed.connect(func(v): if not _updating: set_opening(int(v)))
	_row(col, "Joueurs à l'ouverture", _opening, _opening_value)
	_opening_hint.text = "Le serveur est ouvert : plus personne n'arrive."
	_opening_hint.add_theme_font_override("font", SimTheme.font())
	_opening_hint.add_theme_font_size_override("font_size", 11)
	_opening_hint.add_theme_color_override("font_color", SimTheme.FROST_3)
	col.add_child(_opening_hint)
	_patience.min_value = 0
	_patience.max_value = SimSettings.PATIENCE_FACTORS.size() - 1
	_patience.step = 1
	_patience.tick_count = SimSettings.PATIENCE_FACTORS.size()
	_patience.ticks_on_borders = true
	_patience.value_changed.connect(func(v): if not _updating: set_patience(int(v)))
	_row(col, "Patience générale", _patience, _patience_value)


func _row(col: VBoxContainer, caption: String, slider: HSlider, value: Label) -> void:
	var head := HBoxContainer.new()
	var name := HudBar._label(caption, 13, SimTheme.FROST)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	value.add_theme_font_override("font", SimTheme.font(true))
	value.add_theme_font_size_override("font_size", 13)
	value.add_theme_color_override("font_color", SimTheme.PAPER)
	head.add_child(value)
	col.add_child(head)
	slider.focus_mode = Control.FOCUS_NONE
	col.add_child(slider)


func bind(session: WorldSession) -> void:
	_session = session
	refresh()


func refresh() -> void:
	if _session == null or _session.world == null:
		return
	var st := _session.world.sim.settings
	_updating = true
	_opening.value = st.opening_count
	_patience.value = st.patience_index
	_updating = false
	_opening_value.text = str(st.opening_count)
	_patience_value.text = patience_label()
	var editable := opening_editable()
	_opening.editable = editable
	_opening.modulate.a = 1.0 if editable else 0.4
	_opening_hint.visible = not editable


func opening_editable() -> bool:
	return _session != null and not _session.world.sim.opened


func set_opening(n: int) -> void:
	if not opening_editable():
		return
	_session.world.sim.settings.opening_count = n
	_session.mark_dirty()
	refresh()


func set_patience(i: int) -> void:
	_session.world.sim.settings.patience_index = i
	_session.mark_dirty()
	refresh()


func patience_label() -> String:
	return SimSettings.PATIENCE_LABELS[_session.world.sim.settings.patience_index]
