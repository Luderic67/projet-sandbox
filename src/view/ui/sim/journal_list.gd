class_name JournalList
extends VBoxContainer
## An adventurer's journal as a vertical timeline (maquette aventuriers-fiche.html), session by session from the most
## recent (JournalFormat), or only the last few lines. Names of other adventurers are links.

signal name_clicked(id: int)

const META_SIZE := 11
const TEXT_SIZE := 13
const RAIL_WIDTH := 26.0
const RAIL_COLOR := Color(233 / 255.0, 238 / 255.0, 243 / 255.0, 0.18)
const DOT_BACK := Color("#141a21")

var _a: Adventurer
var _now := 0.0
var _names := Callable()
var _filter := ""
var _limit := 0
var _shown: Array = []


func _init() -> void:
	add_theme_constant_override("separation", 0)


## The journal of a, read at game minute now; names(id) gives another adventurer's name. With limit > 0, only the
## last `limit` lines, without the session titles.
func set_journal(a: Adventurer, now: float, names: Callable, limit := 0) -> void:
	_a = a
	_now = now
	_names = names
	_limit = limit
	_rebuild()


## A key of JournalEntry.FILTERS, or "" for everything.
func set_filter(key: String) -> void:
	_filter = key if JournalEntry.FILTERS.has(key) else ""
	_rebuild()


func shown_kinds() -> Array:
	return _shown.duplicate()


func count() -> int:
	return _shown.size()


func _keep(e: JournalEntry) -> bool:
	return _filter == "" or e.k in JournalEntry.FILTERS[_filter]


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		if is_inside_tree():
			c.queue_free() # a click on a name may still be running
		else:
			c.free()
	_shown.clear()
	if _a == null:
		return
	if _limit > 0:
		var rows: Array = []
		for i in range(_a.journal.size() - 1, -1, -1):
			if rows.size() >= _limit:
				break
			if _keep(_a.journal[i]):
				rows.append(_a.journal[i])
		_add_rows(rows)
		return
	for s in JournalFormat.sessions(_a.journal, _now):
		var rows: Array = (s["entries"] as Array).filter(_keep)
		if rows.is_empty():
			continue
		add_child(_session_title(s["title"], s["range"]))
		_add_rows(rows)
	if _shown.is_empty():
		var l := HudBar._label("Rien pour l'instant.", 12, SimTheme.FROST_3)
		add_child(l)


func _session_title(title: String, range_text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("normal_font", SimTheme.font())
	l.add_theme_font_override("bold_font", SimTheme.font(true))
	l.add_theme_font_size_override("normal_font_size", META_SIZE)
	l.add_theme_font_size_override("bold_font_size", META_SIZE)
	l.add_theme_color_override("default_color", SimTheme.FROST_3)
	l.text = "[color=#a9b4bf][b]%s[/b][/color] · %s" % [_esc(title), _esc(range_text)]
	row.add_child(l)
	var line := ColorRect.new()
	line.color = SimTheme.LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_top", 12)
	box.add_theme_constant_override("margin_bottom", 6)
	box.add_child(row)
	return box


func _add_rows(rows: Array) -> void:
	for i in rows.size():
		var e: JournalEntry = rows[i]
		_shown.append(e.k)
		add_child(_row(e, i == 0, i == rows.size() - 1))


func _row(e: JournalEntry, first: bool, last: bool) -> Control:
	var info := JournalFormat.line(e, _names)
	var style := _style(e.k)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var rail := _Rail.new()
	rail.style = style
	rail.first = first
	rail.last = last
	rail.custom_minimum_size = Vector2(RAIL_WIDTH, 0)
	row.add_child(rail)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_override("normal_font", SimTheme.font())
	t.add_theme_font_override("italics_font", SimTheme.font(false, true))
	t.add_theme_font_override("bold_font", SimTheme.font(true))
	t.add_theme_font_size_override("normal_font_size", TEXT_SIZE)
	t.add_theme_font_size_override("italics_font_size", TEXT_SIZE)
	t.add_theme_font_size_override("bold_font_size", TEXT_SIZE)
	t.add_theme_constant_override("line_separation", 2)
	t.meta_underlined = false
	t.meta_clicked.connect(func(meta): name_clicked.emit(int(str(meta))))
	var who: String = info["who_name"]
	var meta := GameClock.fmt_hm(e.t)
	if info["verb"] != "":
		meta += " · " + info["verb"]
		if who != "" and (e.k == "dit" or e.k == "repond"):
			meta += " à " + _link(e.who, who)
	var text := _esc(info["text"])
	if who != "" and e.k != "dit" and e.k != "repond":
		text = text.replace(_esc(who), _link(e.who, who))
	var colour: Color = {"think": Color.WHITE, "say": Color.WHITE, "angry": SimTheme.ALERT, "log": SimTheme.FROST_2}.get(style, SimTheme.FROST)
	if style == "think":
		text = "[i]%s[/i]" % text
	t.text = "[font_size=%d][color=#7d8893]%s[/color][/font_size]\n[color=#%s]%s[/color]" % [META_SIZE, meta,
			colour.to_html(false), text]
	row.add_child(t)
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_bottom", 6)
	box.add_child(row)
	return box


func _link(id: int, name: String) -> String:
	return "[url=%d][b][color=#ffffff]%s[/color][/b][/url]" % [id, _esc(name)]


static func _style(kind: String) -> String:
	match kind:
		"pense": return "think"
		"dit", "repond": return "say"
		"renonce", "depart": return "angry"
		"connexion", "deconnexion", "retour": return "log"
	return "plain"


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


## The timeline beside a line: the vertical rule and the dot of its kind.
class _Rail:
	extends Control

	var style := "plain"
	var first := false
	var last := false

	func _draw() -> void:
		var x := 9.0
		var y := 13.0
		draw_line(Vector2(x, 0.0 if not first else y), Vector2(x, size.y if not last else y), RAIL_COLOR, 1.5)
		match style:
			"think":
				draw_circle(Vector2(x, y), 5.0, DOT_BACK, true, -1.0, true)
				draw_arc(Vector2(x, y), 4.25, 0.0, TAU, 24, Color.WHITE, 1.5, true)
			"say":
				draw_circle(Vector2(x, y), 5.0, Color.WHITE, true, -1.0, true)
			"angry":
				draw_circle(Vector2(x, y), 5.0, DOT_BACK, true, -1.0, true)
				draw_arc(Vector2(x, y), 4.25, 0.0, TAU, 24, SimTheme.ALERT, 1.5, true)
			"log":
				draw_circle(Vector2(x, y), 5.0, DOT_BACK, true, -1.0, true)
				draw_arc(Vector2(x, y), 4.25, 0.0, TAU, 24, SimTheme.FROST_3, 1.5, true)
			_:
				draw_circle(Vector2(x, y), 4.0, SimTheme.FROST_2, true, -1.0, true)
