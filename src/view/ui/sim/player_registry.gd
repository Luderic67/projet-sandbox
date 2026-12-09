class_name PlayerRegistry
extends PanelContainer
## The players' registry (spec « Le registre des joueurs », mockup aventuriers-registre.html): a large glass panel
## on the left with every player of the world. A search, the status segment, and a « Trier » button that unfolds
## the sort keys and the multi-choice filters (race, main wish, mood). A click on a row asks for the sheet.

signal row_clicked(id: int)

const MAX_WIDTH := 980.0
const SIDE_ROOM := 460.0 ## the sheet's column on the right, and the margins
const REFRESH_EVERY := 0.5 ## real seconds: at most twice a second
const ROW_HEIGHT := 50.0
const FACE := 32.0
const HEAD_FILL := Color("#151b22")
const SOFT_LINE := Color(226 / 255.0, 234 / 255.0, 242 / 255.0, 0.06)
const SILVER := Color("#c9d2db")
const BRONZE := Color("#c79a72")
const MIDDLING := Color("#cfa24a")
## [key, name, dot colour]
const STATUSES := [["all", "Tous", Color(0, 0, 0, 0)], ["on", "En ligne", SimTheme.OK],
	["off", "Hors ligne", SimTheme.FROST_2], ["left", "Partis", SimTheme.ALERT], ["back", "Revenus", SimTheme.RETURN]]
const STATUS_KEYS := {Adventurer.Status.EN_LIGNE: "on", Adventurer.Status.HORS_LIGNE: "off",
	Adventurer.Status.PARTI: "left", Adventurer.Status.REVENU: "back"}
## [key, icon, name]
const SORTS := [["time", "clock", "Temps de jeu"], ["mood", "face-smile", "Humeur"], ["since", "calendar", "Ancienneté"],
	["friends", "messages", "Amis"]]
## [icon, name, what brings it]
const FUTURE_SORTS := [["star", "Niveau", "la progression"], ["coins", "Argent", "l'économie"],
	["swords", "Monstres tués", "les monstres"], ["sprout", "Récoltes", "les métiers"], ["flag", "Quêtes finies", "les quêtes"]]
const WISH_ICONS := {"metiers": "sprout", "exploration": "map-pin", "quetes": "flag", "social": "messages", "combat": "swords"}
const MOODS := [["good", "Contents"], ["mid", "Mitigés"], ["bad", "Mécontents"]]
## [caption, width, right aligned]; the player's column takes the rest
const COLUMNS := [["#", 36.0, true], ["Joueur", 0.0, false], ["Statut", 132.0, false], ["Envie principale", 132.0, false],
	["Humeur", 112.0, false], ["Temps de jeu", 92.0, true], ["Vu", 96.0, false]]

var _session: WorldSession
var _atlas: CharacterAtlas
var _portraits := PortraitCache.new()
var _search := ""
var _status := "all"
var _sort := "time"
var _order := -1
var _choices := {"race": {}, "wish": {}, "mood": {}} # group -> {value: true}; empty is « Toutes »
var _highlight := -1
var _more_open := false
var _since := 0.0
var _signature := ""

var _total: Label
var _left_today: Label
var _back_today: Label
var _search_edit := LineEdit.new()
var _seg_buttons := {} # status key -> Button
var _sort_btn := Button.new()
var _sort_caption: Label
var _sort_name: Label
var _sort_icon: SimIcon
var _sort_chev: SimIcon
var _badge := PanelContainer.new()
var _badge_label: Label
var _more := VBoxContainer.new()
var _grid := GridContainer.new()
var _head_labels: Array[Label] = []
var _rows := VBoxContainer.new()
var _row_buttons := {} # adventurer id -> Button
var _count: Label


func _init() -> void:
	var box := SimTheme.glass_box(20)
	box.set_content_margin_all(0)
	add_theme_stylebox_override("panel", box)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	clip_contents = true
	add_child(_portraits)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_build_head(col)
	_build_tools(col)
	_build_more(col)
	col.add_child(AdventurerSheet._hline())
	_build_table(col)
	col.add_child(AdventurerSheet._hline())
	var foot := _margins(20, 10, 20, 10)
	var frow := HBoxContainer.new()
	foot.add_child(frow)
	_count = HudBar._label("", 12, SimTheme.FROST_3)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frow.add_child(_count)
	frow.add_child(HudBar._label("Un clic ouvre la fiche", 12, SimTheme.FROST_3))
	col.add_child(foot)


func bind(session: WorldSession, atlas: CharacterAtlas) -> void:
	_session = session
	_atlas = atlas
	if not _session.world_replaced.is_connected(_on_world_replaced):
		_session.world_replaced.connect(_on_world_replaced)
	_on_world_replaced(null)


func _on_world_replaced(_w: WorldData) -> void:
	for g in _choices:
		_choices[g] = {}
	_highlight = -1
	_rebuild_more()
	refresh(true)


## Opens or closes the registry.
func toggle() -> void:
	visible = not visible
	if visible:
		refresh(true)


# --- Controls (also used by the tests) ------------------------------------------------------------------------

func set_search(text: String) -> void:
	_search = text.strip_edges().to_lower()
	if _search_edit.text != text:
		_search_edit.text = text
	refresh(true)


func set_status(key: String) -> void:
	_status = key
	refresh(true)


func set_sort(key: String) -> void:
	_sort = key
	_rebuild_more()
	refresh(true)


## -1: from the largest, 1: from the smallest.
func set_order(dir: int) -> void:
	_order = -1 if dir < 0 else 1
	_rebuild_more()
	refresh(true)


## « Toutes » ("") clears the group; another choice switches itself on or off; an empty group is « Toutes » again.
func toggle_choice(group: String, value: String) -> void:
	var chosen: Dictionary = _choices[group]
	if value == "":
		chosen.clear()
	elif chosen.has(value):
		chosen.erase(value)
	else:
		chosen[value] = true
	_rebuild_more()
	refresh(true)


func choice_on(group: String, value: String) -> bool:
	var chosen: Dictionary = _choices[group]
	return chosen.is_empty() if value == "" else chosen.has(value)


## The number of filter choices checked (the badge on « Trier »).
func badge_count() -> int:
	var n := 0
	for g in _choices:
		n += (_choices[g] as Dictionary).size()
	return n


func reset_filters() -> void:
	for g in _choices:
		_choices[g] = {}
	_sort = "time"
	_order = -1
	_rebuild_more()
	refresh(true)


func sort_key() -> String:
	return _sort


func sort_text() -> String:
	return "Trier : %s %s" % [_sort_name_of(_sort), "↓" if _order < 0 else "↑"]


func status_count(key: String) -> int:
	if _session == null:
		return 0
	if key == "all":
		return _session.world.sim.adventurers.size()
	return _session.world.sim.adventurers.filter(func(a): return STATUS_KEYS[a.status] == key).size()


## The rows shown, in order: {id, rank, name, reason}.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list := _list()
	for i in list.size():
		var a: Adventurer = list[i]
		out.append({"id": a.id, "rank": i + 1, "name": a.nom, "reason": _reason(a)})
	return out


func row_button(id: int) -> Button:
	return _row_buttons.get(id)


func highlighted() -> int:
	return _highlight


## The row of the sheet open on the right (-1: none). The rows are painted again, not rebuilt.
func set_highlight(id: int) -> void:
	_highlight = id
	for rid in _row_buttons:
		_paint_row(_row_buttons[rid], rid == id)


# --- What is shown ---------------------------------------------------------------------------------------------

func _list() -> Array[Adventurer]:
	var out: Array[Adventurer] = []
	if _session == null or _session.world == null:
		return out
	var now := _now()
	for a in _session.world.sim.adventurers:
		if _status != "all" and STATUS_KEYS[a.status] != _status:
			continue
		if not _passes("race", str(a.race_id)) or not _passes("wish", a.main_wish()) \
				or not _passes("mood", mood_band(roundi(a.humeur))):
			continue
		if _search != "" and not a.nom.to_lower().contains(_search):
			continue
		out.append(a)
	out.sort_custom(func(x: Adventurer, y: Adventurer) -> bool:
		var vx := _value(x, now)
		var vy := _value(y, now)
		if vx != vy:
			return vx > vy if _order < 0 else vx < vy
		if x.nom != y.nom:
			return x.nom.naturalnocasecmp_to(y.nom) < 0
		return x.id < y.id)
	return out


func _passes(group: String, value: String) -> bool:
	var chosen: Dictionary = _choices[group]
	return chosen.is_empty() or chosen.has(value)


func _value(a: Adventurer, now: float) -> float:
	match _sort:
		"mood": return roundf(a.humeur)
		"since": return now - a.inscrit
		"friends": return float(friend_count(a))
	return a.temps_de_jeu


static func friend_count(a: Adventurer) -> int:
	var n := 0
	for r in a.relations.values():
		if r.label() == "Ami":
			n += 1
	return n


## Contents from 55, Mitigés from 30, Mécontents below.
static func mood_band(mood: int) -> String:
	if mood >= 55:
		return "good"
	return "mid" if mood >= 30 else "bad"


func _reason(a: Adventurer) -> String:
	if a.status != Adventurer.Status.PARTI:
		return ""
	var r := str(a.depart.get("raison", ""))
	return Activities.COMPLAINT_TEXTS.get(r, r)


func _sort_name_of(key: String) -> String:
	for s in SORTS:
		if s[0] == key:
			return s[2]
	return key


# --- Refresh --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	_since += delta
	if _since >= REFRESH_EVERY:
		_since = 0.0
		refresh()


## Redraws the figures; the rows are rebuilt only when what they show changed (or when forced).
func refresh(force := false) -> void:
	if _session == null or _session.world == null:
		return
	var sim := _session.world.sim
	var now := _now()
	_total.text = "%d inscrits depuis l'ouverture" % sim.adventurers.size()
	var today := SimStats.today(sim)
	_left_today.text = "%s%d" % [HudBar.MINUS, int(today["partis"])]
	_back_today.text = "+%d" % int(today["revenus"])
	for s in STATUSES:
		var b: Button = _seg_buttons[s[0]]
		b.get_meta("count").text = str(status_count(s[0]))
		_paint_seg(b, s[0] == _status)
	_paint_sort_button()
	for i in _head_labels.size():
		var sorted := (i == 5 and _sort == "time") or (i == 4 and _sort == "mood")
		_head_labels[i].add_theme_color_override("font_color", Color.WHITE if sorted else SimTheme.FROST_3)
	var list := _list()
	_count.text = "%d joueur%s affiché%s" % [list.size(), "s" if list.size() > 1 else "", "s" if list.size() > 1 else ""]
	var sig := PackedStringArray()
	for a in list:
		sig.append("%d|%s|%d|%d|%s|%d|%d|%s|%s|%d" % [a.id, a.nom, a.status, a.race_id, a.main_wish(), roundi(a.humeur),
			int(a.temps_de_jeu / 60.0), JournalFormat.seen(a, now), _reason(a), int((now - a.inscrit) / JournalFormat.DAY)])
	var signature := "\n".join(sig)
	if not force and signature == _signature:
		return
	_signature = signature
	_rebuild_rows(list, now)


func _rebuild_rows(list: Array[Adventurer], now: float) -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		_drop(c)
	_row_buttons.clear()
	if list.is_empty():
		var m := _margins(20, 18, 20, 18)
		m.add_child(HudBar._label("Aucun joueur ne correspond.", 13, SimTheme.FROST_3))
		_rows.add_child(m)
		return
	var races := {}
	for r in _session.world.races:
		races[r.id] = r
	for i in list.size():
		var b := _row(list[i], i + 1, now, races)
		_rows.add_child(b)
		_row_buttons[list[i].id] = b


func _row(a: Adventurer, rank: int, now: float, races: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	b.tooltip_text = "Ouvrir la fiche de %s" % a.nom
	_paint_row(b, a.id == _highlight)
	var id := a.id
	b.pressed.connect(func():
		set_highlight(id)
		row_clicked.emit(id))
	var line := _line()
	b.add_child(line)
	var rank_color := SimTheme.FROST_3
	if rank <= 3:
		rank_color = [SimTheme.GOLD, SILVER, BRONZE][rank - 1]
	line.add_child(_cell(HudBar._label(str(rank), 13, rank_color, rank <= 3), 0))
	line.add_child(_cell(_who(a, now, races), 1))
	line.add_child(_cell(_status_cell(a), 2))
	var want := HBoxContainer.new()
	want.add_theme_constant_override("separation", 7)
	want.add_child(_dot(SimTheme.wish_color(a.main_wish()), 8.0))
	want.add_child(HudBar._label(Adventurer.WISH_NAMES.get(a.main_wish(), "?"), 13, SimTheme.FROST_2))
	line.add_child(_cell(want, 3))
	line.add_child(_cell(_mood_cell(roundi(a.humeur)), 4))
	line.add_child(_cell(HudBar._label(_hours(a.temps_de_jeu), 13, SimTheme.FROST), 5))
	line.add_child(_cell(HudBar._label(JournalFormat.seen(a, now), 13, SimTheme.FROST_3), 6))
	return b


## A row's background: a soft line under it, a light veil on hover, a white edge when its sheet is open.
func _paint_row(b: Button, on: bool) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = Color(SimTheme.FROST, 0.09) if on else Color(0, 0, 0, 0)
	n.border_width_bottom = 1
	n.border_color = SOFT_LINE
	if on:
		n.border_width_left = 2
		n.border_width_bottom = 0
		n.border_color = Color.WHITE
	var h: StyleBoxFlat = n.duplicate()
	if not on:
		h.bg_color = Color(SimTheme.FROST, 0.05)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _who(a: Adventurer, now: float, races: Dictionary) -> Control:
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 10)
	var tex := TextureRect.new()
	tex.texture = _portraits.portrait(a, races, _session.race_parts, _atlas)
	who.add_child(_face_frame(tex))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(HudBar._label(a.nom, 13, Color.WHITE, true))
	var r: RaceDef = races.get(a.race_id)
	if r == null and not a.race_snapshot.is_empty():
		r = RaceDef.from_dict(a.race_snapshot)
	var days := int((now - a.inscrit) / JournalFormat.DAY)
	var joined := "inscrit aujourd'hui" if days <= 0 else "inscrit il y a %d j" % days
	text.add_child(HudBar._label("%s · %s" % [r.name if r != null else "?", joined], 12, SimTheme.FROST_3))
	who.add_child(text)
	return who


func _status_cell(a: Adventurer) -> Control:
	var key: String = STATUS_KEYS[a.status]
	var color: Color = SimTheme.FROST_2
	for s in STATUSES:
		if s[0] == key:
			color = s[2]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var pill := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.14) if key != "off" else Color(SimTheme.FROST, 0.07)
	box.set_corner_radius_all(11)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 2
	box.content_margin_bottom = 3
	box.anti_aliasing = true
	pill.add_theme_stylebox_override("panel", box)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_dot(color, 6.0))
	row.add_child(HudBar._label(Adventurer.STATUS_NAMES[a.status], 12, color, true))
	pill.add_child(row)
	v.add_child(pill)
	var why := _reason(a)
	if why != "":
		v.add_child(HudBar._label(why, 12, SimTheme.ALERT))
	return v


func _mood_cell(mood: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = clampi(mood, 0, 100)
	bar.custom_minimum_size = Vector2(54, 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(SimTheme.FROST, 0.1)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = SimTheme.ALERT if mood < 30 else (MIDDLING if mood < 55 else SimTheme.OK)
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)
	row.add_child(HudBar._label("%d %%" % mood, 13, SimTheme.FROST_2))
	return row


static func _hours(minutes: float) -> String:
	if minutes < 60.0:
		return "%d min" % int(minutes)
	return "%d h" % int(minutes / 60.0)


# --- Building -------------------------------------------------------------------------------------------------

func _build_head(col: VBoxContainer) -> void:
	var m := _margins(20, 18, 16, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	m.add_child(row)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", 2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(HudBar._label("Joueurs", 22, Color.WHITE, true))
	_total = HudBar._label("", 13, SimTheme.FROST_2)
	title.add_child(_total)
	row.add_child(title)
	for f in [["Partis", SimTheme.ALERT, "left"], ["Revenus", SimTheme.RETURN, "back"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.alignment = BoxContainer.ALIGNMENT_END
		var cap := HudBar._label(f[0], 12, SimTheme.FROST_2)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(cap)
		var val := HudBar._label("", 16, f[1], true)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(val)
		if f[2] == "left":
			_left_today = val
		else:
			_back_today = val
		row.add_child(v)
	var close := _round_button("x", "Fermer (J)")
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(toggle)
	row.add_child(close)
	col.add_child(m)


func _build_tools(col: VBoxContainer) -> void:
	var m := _margins(20, 0, 20, 12)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	m.add_child(row)
	# search
	var search := PanelContainer.new()
	search.add_theme_stylebox_override("panel", _field_box(10))
	search.custom_minimum_size = Vector2(210, 34)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	srow.add_child(SimIcon.make("search", SimTheme.FROST_3, 15.0))
	_search_edit.placeholder_text = "Chercher un joueur"
	_search_edit.flat = true
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.add_theme_font_override("font", SimTheme.font())
	_search_edit.add_theme_font_size_override("font_size", 13)
	_search_edit.add_theme_color_override("font_color", SimTheme.FROST)
	_search_edit.add_theme_color_override("font_placeholder_color", SimTheme.FROST_3)
	_search_edit.add_theme_color_override("caret_color", SimTheme.FROST)
	for st in ["normal", "focus", "read_only"]:
		_search_edit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_search_edit.text_changed.connect(set_search)
	srow.add_child(_search_edit)
	search.add_child(srow)
	row.add_child(search)
	# status segment
	var seg := PanelContainer.new()
	var sbox := _field_box(11)
	sbox.bg_color = Color(SimTheme.FROST, 0.06)
	sbox.set_content_margin_all(3)
	seg.add_theme_stylebox_override("panel", sbox)
	var segrow := HBoxContainer.new()
	segrow.add_theme_constant_override("separation", 0)
	seg.add_child(segrow)
	for s in STATUSES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pad := _margins(10, 0, 10, 0)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(inner)
		b.add_child(pad)
		if s[0] != "all":
			inner.add_child(_dot(s[2], 6.0))
		var label_name := HudBar._label(s[1], 12, SimTheme.FROST_2)
		label_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_child(label_name)
		var count := HudBar._label("0", 11, SimTheme.FROST_3)
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_child(count)
		b.set_meta("name", label_name)
		b.set_meta("count", count)
		b.set_meta("inner", inner)
		var key: String = s[0]
		b.pressed.connect(func(): set_status(key))
		b.custom_minimum_size = Vector2(0, 26)
		_fit(b, inner, 20.0)
		segrow.add_child(b)
		_seg_buttons[key] = b
	row.add_child(seg)
	# sort button
	_sort_btn.focus_mode = Control.FOCUS_NONE
	_sort_btn.custom_minimum_size = Vector2(0, 34)
	_sort_btn.tooltip_text = "Trier et filtrer"
	var srow2 := HBoxContainer.new()
	srow2.add_theme_constant_override("separation", 8)
	srow2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spad := _margins(12, 0, 12, 0)
	spad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spad.add_child(srow2)
	_sort_btn.add_child(spad)
	_sort_icon = SimIcon.make("sliders-horizontal", SimTheme.FROST_2, 15.0)
	srow2.add_child(_sort_icon)
	var words := HBoxContainer.new()
	words.add_theme_constant_override("separation", 4)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sort_caption = HudBar._label("Trier :", 13, SimTheme.FROST)
	_sort_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_child(_sort_caption)
	_sort_name = HudBar._label("", 13, SimTheme.FROST, true)
	_sort_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_child(_sort_name)
	srow2.add_child(words)
	var bbox := StyleBoxFlat.new()
	bbox.bg_color = MIDDLING
	bbox.set_corner_radius_all(9)
	bbox.content_margin_left = 5
	bbox.content_margin_right = 5
	bbox.anti_aliasing = true
	_badge.add_theme_stylebox_override("panel", bbox)
	_badge.custom_minimum_size = Vector2(18, 18)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label = HudBar._label("0", 11, SimTheme.NIGHT, true)
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.add_child(_badge_label)
	srow2.add_child(_badge)
	_sort_chev = SimIcon.make("chevron-down", SimTheme.FROST_2, 12.0)
	srow2.add_child(_sort_chev)
	_fit(_sort_btn, srow2, 24.0)
	_sort_btn.pressed.connect(func():
		_more_open = not _more_open
		_more.visible = _more_open
		refresh(true))
	row.add_child(_sort_btn)
	col.add_child(m)


func _build_more(col: VBoxContainer) -> void:
	_more.visible = false
	_more.add_theme_constant_override("separation", 0)
	_more.add_child(AdventurerSheet._hline())
	var tint := PanelContainer.new()
	var tbox := StyleBoxFlat.new()
	tbox.bg_color = Color(SimTheme.FROST, 0.025)
	tint.add_theme_stylebox_override("panel", tbox)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	tint.add_child(v)
	var gm := _margins(20, 14, 20, 12)
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	gm.add_child(_grid)
	v.add_child(gm)
	var fm := _margins(20, 0, 20, 12)
	var reset := Button.new()
	reset.text = "Tout réinitialiser"
	reset.flat = true
	reset.focus_mode = Control.FOCUS_NONE
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.add_theme_font_override("font", SimTheme.font())
	reset.add_theme_font_size_override("font_size", 12)
	reset.add_theme_color_override("font_color", SimTheme.FROST_2)
	reset.add_theme_color_override("font_hover_color", Color.WHITE)
	reset.add_theme_color_override("font_pressed_color", Color.WHITE)
	for st in ["normal", "hover", "pressed", "focus"]:
		reset.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	reset.pressed.connect(reset_filters)
	fm.add_child(reset)
	v.add_child(fm)
	_more.add_child(tint)
	col.add_child(_more)


## The sort keys and the filter chips, drawn again when a choice changes.
func _rebuild_more() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		_drop(c)
	if _session == null or _session.world == null:
		return
	var keys := _chips_row()
	for s in SORTS:
		var k: String = s[0]
		var b := _chip(s[2], s[1], k == _sort)
		b.pressed.connect(func(): set_sort(k))
		keys.add_child(b)
	for f in FUTURE_SORTS:
		var b := _chip(f[1], f[0], false)
		b.disabled = true
		b.tooltip_text = "Arrive avec %s" % f[2]
		b.modulate.a = 0.4
		keys.add_child(b)
	_grid_row("Trier par", keys)
	var order := _chips_row()
	for o in [[-1, "chevron-down", "Du plus grand"], [1, "chevron-up", "Du plus petit"]]:
		var d: int = o[0]
		var b := _chip(o[2], o[1], d == _order)
		b.pressed.connect(func(): set_order(d))
		order.add_child(b)
	_grid_row("Ordre", order)
	var races: Array = [["", "Toutes", ""]]
	for r in _session.world.races:
		races.append([str(r.id), r.name, ""])
	_grid_row("Race", _choice_row("race", races))
	var wishes: Array = [["", "Toutes", ""]]
	for w in Adventurer.WISHES:
		wishes.append([w, Adventurer.WISH_NAMES[w], w])
	_grid_row("Envie principale", _choice_row("wish", wishes))
	var moods: Array = [["", "Toutes", ""]]
	for m in MOODS:
		moods.append([m[0], m[1], ""])
	_grid_row("Humeur", _choice_row("mood", moods))


func _choice_row(group: String, choices: Array) -> HFlowContainer:
	var row := _chips_row()
	for c in choices:
		var value: String = c[0]
		var wish: String = c[2]
		var b := _chip(c[1], WISH_ICONS.get(wish, ""), choice_on(group, value),
				SimTheme.wish_color(wish) if wish != "" else Color(0, 0, 0, 0))
		b.pressed.connect(func(): toggle_choice(group, value))
		row.add_child(b)
	return row


func _grid_row(caption: String, chips: Control) -> void:
	var l := HudBar._label(caption, 12, SimTheme.FROST_3, true)
	l.custom_minimum_size = Vector2(104, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_grid.add_child(l)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(chips)


func _chips_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	return row


func _build_table(col: VBoxContainer) -> void:
	var head := PanelContainer.new()
	var hbox := StyleBoxFlat.new()
	hbox.bg_color = HEAD_FILL
	hbox.border_width_bottom = 1
	hbox.border_color = SimTheme.LINE
	hbox.content_margin_left = 12
	hbox.content_margin_right = 12
	head.add_theme_stylebox_override("panel", hbox)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	head.add_child(line)
	for i in COLUMNS.size():
		var l := HudBar._label(COLUMNS[i][0], 11, SimTheme.FROST_3, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(0, 32)
		_head_labels.append(l)
		line.add_child(_cell(l, i))
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 0)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	col.add_child(scroll)


## A row of the table: the columns side by side, padded like the header.
func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## Puts a cell's content in its column: the column's width, its alignment, the player's column takes the rest.
func _cell(content: Control, column: int) -> Control:
	var w: float = COLUMNS[column][1]
	var right: bool = COLUMNS[column][2]
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
	if w > 0.0:
		box.custom_minimum_size = Vector2(w, 0)
	else:
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if content is Label:
		(content as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(content)
	_ignore_mouse(content)
	return box


func _paint_seg(b: Button, on: bool) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = SimTheme.FROST if on else Color(0, 0, 0, 0)
	n.set_corner_radius_all(8)
	n.anti_aliasing = true
	var h: StyleBoxFlat = n.duplicate()
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var label_name: Label = b.get_meta("name")
	label_name.add_theme_color_override("font_color", SimTheme.NIGHT if on else SimTheme.FROST_2)
	label_name.add_theme_font_override("font", SimTheme.font(on))
	var count: Label = b.get_meta("count")
	count.add_theme_color_override("font_color", Color("#5d6169") if on else SimTheme.FROST_3)


func _paint_sort_button() -> void:
	var n := _field_box(10)
	if _more_open:
		n.bg_color = SimTheme.FROST
		n.border_color = SimTheme.FROST
	var h: StyleBoxFlat = n.duplicate()
	if not _more_open:
		h.bg_color = Color(SimTheme.FROST, 0.12)
	_sort_btn.add_theme_stylebox_override("normal", n)
	_sort_btn.add_theme_stylebox_override("hover", h)
	_sort_btn.add_theme_stylebox_override("pressed", h)
	_sort_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ink := SimTheme.NIGHT if _more_open else SimTheme.FROST
	_sort_caption.add_theme_color_override("font_color", ink)
	_sort_name.add_theme_color_override("font_color", ink)
	_sort_name.text = sort_text().trim_prefix("Trier : ")
	_sort_icon.color = SimTheme.NIGHT if _more_open else SimTheme.FROST_2
	_sort_chev.color = SimTheme.NIGHT if _more_open else SimTheme.FROST_2
	_sort_chev.rotation = PI if _more_open else 0.0
	_sort_chev.pivot_offset = _sort_chev.custom_minimum_size / 2.0
	var n_badge := badge_count()
	_badge.visible = n_badge > 0
	_badge_label.text = str(n_badge)


# --- Small parts ----------------------------------------------------------------------------------------------

func _chip(text: String, icon: String, on: bool, icon_color := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var n := StyleBoxFlat.new()
	n.bg_color = SimTheme.PAPER if on else Color(0, 0, 0, 0)
	n.set_corner_radius_all(13)
	n.set_border_width_all(1)
	n.border_color = SimTheme.PAPER if on else SimTheme.LINE
	n.anti_aliasing = true
	var h: StyleBoxFlat = n.duplicate()
	if not on:
		h.border_color = Color(SimTheme.FROST, 0.3)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("disabled", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := _margins(9, 0, 9, 0)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	b.add_child(pad)
	var ink := SimTheme.INK if on else SimTheme.FROST_2
	if icon != "":
		row.add_child(SimIcon.make(icon, icon_color if icon_color.a > 0.0 else ink, 13.0))
	var l := HudBar._label(text, 12, ink, on)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	b.custom_minimum_size = Vector2(0, 26)
	_fit(b, row, 18.0)
	if not on:
		b.mouse_entered.connect(func(): l.add_theme_color_override("font_color", Color.WHITE))
		b.mouse_exited.connect(func(): l.add_theme_color_override("font_color", ink))
	return b


func _round_button(icon: String, tip: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(32, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0, 0, 0, 0)
	n.set_corner_radius_all(16)
	n.set_border_width_all(2)
	n.border_color = Color(SimTheme.FROST, 0.55)
	n.anti_aliasing = true
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(SimTheme.FROST, 0.12)
	h.border_color = Color.WHITE
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(SimIcon.make(icon, SimTheme.FROST, 15.0))
	b.add_child(c)
	return b


func _face_frame(tex: TextureRect) -> Control:
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#262e37")
	box.set_corner_radius_all(10)
	box.set_content_margin_all(0)
	box.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", box)
	frame.custom_minimum_size = Vector2(FACE, FACE)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(FACE, FACE)
	frame.add_child(tex)
	return frame


func _dot(color: Color, side: float) -> Control:
	var d := AdventurerSheet._Dot.new()
	d.color = color
	d.custom_minimum_size = Vector2(side, side)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


## A button drawn by its children (icons, several labels): as wide as they need.
static func _fit(b: Button, inner: Control, extra: float) -> void:
	var fit := func(): b.custom_minimum_size.x = inner.get_combined_minimum_size().x + extra
	inner.minimum_size_changed.connect(fit)
	fit.call()


static func _field_box(radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(SimTheme.FROST, 0.07)
	b.set_corner_radius_all(radius)
	b.set_border_width_all(1)
	b.border_color = SimTheme.LINE
	b.content_margin_left = 12
	b.content_margin_right = 12
	b.anti_aliasing = true
	return b


static func _margins(l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	return m


static func _ignore_mouse(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse(c)


## Frees a node taken out of the registry: later in the tree (a click on it may still be running), now outside it.
func _drop(n: Node) -> void:
	if is_inside_tree():
		n.queue_free()
	else:
		n.free()


func _now() -> float:
	return _session.world.sim.clock.minutes
