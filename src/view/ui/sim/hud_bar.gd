class_name HudBar
extends PanelContainer
## The figures bar of the map (spec « Ce que voit le joueur »): glass, three cells — players online, mean mood and
## what they complain about most — each with its delta over the last game hour.

const REFRESH_EVERY := 0.25
const MINUS := "−"

var _session: WorldSession
var _values := {} # cell key -> Label
var _deltas := {} # cell key -> Label
var _since := 0.0


func _init() -> void:
	add_theme_stylebox_override("panel", SimTheme.glass_box(12))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	for cell in [["online", "users", "En ligne"], ["mood", "face-smile", "Humeur"], ["complaint", "flag", "On se plaint"]]:
		if cell[0] != "online":
			var sep := ColorRect.new()
			sep.color = SimTheme.LINE
			sep.custom_minimum_size = Vector2(1, 0)
			row.add_child(sep)
		row.add_child(_cell(cell[0], cell[1], cell[2]))


func _cell(key: String, icon: String, caption: String) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 5)
	head.add_child(SimIcon.make(icon, SimTheme.FROST_3, 12.0))
	head.add_child(_label(caption.to_upper(), 10, SimTheme.FROST_3, true))
	col.add_child(head)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var value := _label("—", 15 if key == "complaint" else 20, SimTheme.FROST, true)
	var delta := _label("", 12, SimTheme.FROST_2, true)
	delta.size_flags_vertical = Control.SIZE_SHRINK_END
	line.add_child(value)
	line.add_child(delta)
	col.add_child(line)
	_values[key] = value
	_deltas[key] = delta
	return col


static func _label(text: String, font_size: int, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", SimTheme.font(bold))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


func bind(session: WorldSession) -> void:
	_session = session
	refresh()


func refresh() -> void:
	if _session == null or _session.world == null:
		return
	var st := _session.world.sim
	var n := SimStats.online_count(st)
	_values["online"].text = str(n)
	_set_delta("online", SimStats.online_delta(st), "")
	_values["mood"].text = "%d %%" % SimStats.mood_avg(st) if n > 0 else "—"
	_set_delta("mood", SimStats.mood_delta(st) if n > 0 else 0, "")
	var top := SimStats.top_complaint(st)
	_values["complaint"].text = top.get("text", "personne")
	_deltas["complaint"].text = "%d %%" % top["share"] if not top.is_empty() else ""
	_deltas["complaint"].add_theme_color_override("font_color", SimTheme.FROST_3)


func _set_delta(key: String, d: int, suffix: String) -> void:
	var l: Label = _deltas[key]
	l.text = "" if d == 0 else ("+%d%s" % [d, suffix] if d > 0 else "%s%d%s" % [MINUS, -d, suffix])
	l.add_theme_color_override("font_color", SimTheme.OK if d > 0 else SimTheme.ALERT)


## The text of a cell's value ("online", "mood" or "complaint").
func value_text(key: String) -> String:
	return _values[key].text


func _process(delta: float) -> void:
	_since += delta
	if _since >= REFRESH_EVERY:
		_since = 0.0
		refresh()
