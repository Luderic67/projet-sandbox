class_name AdventurerSheet
extends PanelContainer
## An adventurer's sheet (spec « La fiche d'un aventurier », maquette aventuriers-fiche.html): a glass column on the
## right with the portrait, the name, the status, a locate-and-follow button, and three panes on a vertical rail —
## overview (what they look for, their wishes, their habits, the last lines), journal and relations. Clicking a name
## opens that sheet and stacks this one (« ← Retour à … »).

signal locate_pressed(id: int)
signal opened(id: int)
signal closed

const WIDTH := 400.0
const REFRESH_EVERY := 0.25
const RECENT := 5
const TABS := [["apercu", "map-pin", "Aperçu", "social"], ["journal", "calendar", "Journal", "quetes"],
		["relations", "messages", "Relations", "metiers"]]
const FUTURE_TABS := [["coins", "Sac", "les objets"], ["swords", "Équipement", "les objets"],
		["sliders-horizontal", "Statistiques", "les statistiques"], ["sprout", "Métiers", "la récolte"]]
const FILTER_NAMES := [["", "Tout"], ["pensees", "Pensées"], ["paroles", "Paroles"], ["rencontres", "Rencontres"],
		["connexions", "Connexions"], ["decouvertes", "Découvertes"]]
const WISH_ICONS := {"metiers": "sprout", "exploration": "map-pin", "quetes": "star", "social": "messages", "combat": "swords"}
const PROFILE_NAMES := {"matin": "le matin", "midi": "le midi", "apres_midi": "l'après-midi", "soir": "le soir",
		"nuit": "la nuit"}
const NBSP := " "
const NIGHT_LINE := Color(233 / 255.0, 238 / 255.0, 243 / 255.0, 0.10)

var _session: WorldSession
var _atlas: CharacterAtlas
var _portraits := PortraitCache.new()
var _id := -1
var _history: Array[int] = []
var _tab := "apercu"
var _filter := ""
var _rel_filter := "tous"
var _following := false
var _since := 0.0
var _signature := ""
var _sim: Simulation

var _back := Button.new()
var _face := TextureRect.new()
var _name := Label.new()
var _live := _Dot.new()
var _sub := Label.new()
var _locate: Button
var _locate_icon: SimIcon
var _close: Button
var _rail_buttons := {} # tab key -> Button
var _scroll := ScrollContainer.new()
var _pane := VBoxContainer.new()
var _want_title: Label # in the overview's card, rebuilt with it
var _recent: JournalList
var _rel_buttons: Array[Button] = []
var _future_buttons: Array[Button] = []


func _init() -> void:
	var box := SimTheme.glass_box(20)
	box.set_content_margin_all(0)
	add_theme_stylebox_override("panel", box)
	custom_minimum_size = Vector2(WIDTH, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_child(_portraits)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_build_back(col)
	_build_head(col)
	col.add_child(_hline())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	_build_rail(body)
	var vline := ColorRect.new()
	vline.color = NIGHT_LINE
	vline.custom_minimum_size = Vector2(1, 0)
	body.add_child(vline)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [["margin_left", 16], ["margin_right", 16], ["margin_top", 14], ["margin_bottom", 18]]:
		pad.add_theme_constant_override(side[0], side[1])
	_scroll.add_child(pad)
	_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pane.add_theme_constant_override("separation", 0)
	pad.add_child(_pane)


func bind(session: WorldSession, atlas: CharacterAtlas) -> void:
	_session = session
	_atlas = atlas
	if not _session.world_replaced.is_connected(_on_world_replaced):
		_session.world_replaced.connect(_on_world_replaced)
	_on_world_replaced(null)


func _on_world_replaced(_w: WorldData) -> void:
	if _sim != null and _sim.status_changed.is_connected(_on_status_changed):
		_sim.status_changed.disconnect(_on_status_changed)
	_sim = _session.simulation
	if _sim != null:
		_sim.status_changed.connect(_on_status_changed)
	if _id >= 0:
		close()


func _on_status_changed(_changed: int) -> void:
	if visible:
		refresh(true)


# --- Opening and navigation -----------------------------------------------------------------------------------

## Opens the sheet of adventurer id (from the map or the registry): the navigation history starts over.
func open(id: int) -> void:
	_history.clear()
	_show(id)


func close() -> void:
	var was := _id
	_id = -1
	_history.clear()
	visible = false
	set_following(false)
	if was >= 0:
		closed.emit()


func current() -> int:
	return _id


## Back to the sheet this one was opened from.
func go_back() -> void:
	if not _history.is_empty():
		_show(_history.pop_back())


## A name clicked in the journal or the relations: that sheet, this one stacked.
func open_linked(id: int) -> void:
	if id == _id or _adv(id) == null:
		return
	_history.append(_id)
	_show(id)


func _show(id: int) -> void:
	if _adv(id) == null:
		return
	if id != _id:
		set_following(false)
		_tab = "apercu"
		_filter = ""
		_rel_filter = "tous"
	_id = id
	visible = true
	_scroll.scroll_vertical = 0
	refresh(true)
	opened.emit(id)


func set_tab(key: String) -> void:
	_tab = key
	_scroll.scroll_vertical = 0
	refresh(true)


func tab() -> String:
	return _tab


## The camera follows this adventurer (the locate button turns white).
func set_following(on: bool) -> void:
	_following = on
	_paint_locate()


## What the camera follows: the adventurer's feet while online, then Vector2.INF.
func locate_target() -> Callable:
	var id := _id
	var s := _session
	return func():
		var a := s.world.sim.by_id(id)
		return a.pos if a != null and a.online else Vector2.INF


# --- What tests and the editor read ---------------------------------------------------------------------------

func title_text() -> String:
	return _name.text


func locate_enabled() -> bool:
	return not _locate.disabled


func back_text() -> String:
	return _back.text if not _history.is_empty() else ""


func want_title() -> String:
	return _want_title.text if _want_title != null and is_instance_valid(_want_title) else ""


func recent_count() -> int:
	return _recent.count() if _recent != null and is_instance_valid(_recent) else 0


func relation_buttons() -> Array[Button]:
	return _rel_buttons


func future_filter_buttons() -> Array[Button]:
	return _future_buttons


# --- Building -------------------------------------------------------------------------------------------------

func _build_back(col: VBoxContainer) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0, 0, 0, 0)
	b.set_corner_radius_all(12)
	b.set_border_width_all(1)
	b.border_color = NIGHT_LINE
	b.content_margin_left = 9
	b.content_margin_right = 11
	b.content_margin_top = 3
	b.content_margin_bottom = 4
	var h: StyleBoxFlat = b.duplicate()
	h.border_color = Color(SimTheme.FROST, 0.4)
	_back.add_theme_stylebox_override("normal", b)
	_back.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_back.add_theme_stylebox_override("hover", h)
	_back.add_theme_stylebox_override("pressed", h)
	_back.add_theme_font_override("font", SimTheme.font())
	_back.add_theme_font_size_override("font_size", 12)
	_back.add_theme_color_override("font_color", SimTheme.FROST_2)
	_back.add_theme_color_override("font_hover_color", Color.WHITE)
	_back.focus_mode = Control.FOCUS_NONE
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(go_back)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_top", 12)
	m.add_child(_back)
	m.visible = false
	col.add_child(m)


func _build_head(col: VBoxContainer) -> void:
	var m := MarginContainer.new()
	for side in [["margin_left", 18], ["margin_right", 16], ["margin_top", 16], ["margin_bottom", 14]]:
		m.add_theme_constant_override(side[0], side[1])
	col.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	m.add_child(row)
	row.add_child(_portrait_frame(_face, 54.0, 16))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", 3)
	row.add_child(who)
	_name.add_theme_font_override("font", SimTheme.font(true))
	_name.add_theme_font_size_override("font_size", 21)
	_name.add_theme_color_override("font_color", Color.WHITE)
	_name.clip_text = true
	who.add_child(_name)
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 6)
	who.add_child(sub)
	_live.color = SimTheme.OK
	_live.custom_minimum_size = Vector2(7, 7)
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(_live)
	_sub.add_theme_font_override("font", SimTheme.font())
	_sub.add_theme_font_size_override("font_size", 12)
	_sub.add_theme_color_override("font_color", SimTheme.FROST_2)
	_sub.clip_text = true
	_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_child(_sub)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	tools.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(tools)
	_locate = _round_button("locate-fixed", "Localiser et suivre avec la caméra")
	_locate_icon = _locate.get_child(0).get_child(0)
	_locate.pressed.connect(func(): if _id >= 0: locate_pressed.emit(_id))
	tools.add_child(_locate)
	_close = _round_button("x", "Fermer (Échap)")
	_close.pressed.connect(close)
	tools.add_child(_close)


func _build_rail(body: HBoxContainer) -> void:
	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(56, 0)
	rail.add_theme_constant_override("separation", 6)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 12)
	m.add_child(rail)
	body.add_child(m)
	for t in TABS:
		var key: String = t[0]
		var b := _rail_button(t[1], t[2], SimTheme.wish_color(t[3]))
		b.pressed.connect(func(): set_tab(key))
		rail.add_child(b)
		_rail_buttons[key] = b
	var sep := ColorRect.new()
	sep.color = NIGHT_LINE
	sep.custom_minimum_size = Vector2(24, 1)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rail.add_child(sep)
	for t in FUTURE_TABS:
		var b := _rail_button(t[0], "%s · arrive avec %s" % [t[1], t[2]], SimTheme.FROST_3)
		b.disabled = true
		b.modulate.a = 0.32
		rail.add_child(b)


func _rail_button(icon: String, tip: String, on_color: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(36, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.toggle_mode = true
	var off := StyleBoxFlat.new()
	off.bg_color = Color(0, 0, 0, 0)
	off.set_corner_radius_all(11)
	var hover: StyleBoxFlat = off.duplicate()
	hover.bg_color = Color(SimTheme.FROST, 0.1)
	var on: StyleBoxFlat = off.duplicate()
	on.bg_color = on_color
	on.set_border_width_all(1)
	on.border_color = Color(1, 1, 1, 0.28)
	on.shadow_color = Color(0, 0, 0, 0.3)
	on.shadow_size = 6
	on.shadow_offset = Vector2(0, 3)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_center_icon(b, icon, SimTheme.FROST_2, 18.0)
	return b


func _round_button(icon: String, tip: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(32, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0, 0, 0, 0)
	n.set_corner_radius_all(15)
	n.set_border_width_all(2)
	n.border_color = Color(SimTheme.FROST, 0.55)
	n.anti_aliasing = true
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(SimTheme.FROST, 0.12)
	h.border_color = Color.WHITE
	var d: StyleBoxFlat = n.duplicate()
	d.border_color = Color(SimTheme.FROST, 0.18)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_center_icon(b, icon, SimTheme.FROST, 15.0)
	return b


func _center_icon(b: Button, icon: String, color: Color, side: float) -> void:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(SimIcon.make(icon, color, side))
	b.add_child(c)


func _portrait_frame(tex: TextureRect, side: float, radius: int) -> Control:
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#262e37")
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.border_color = NIGHT_LINE
	box.set_content_margin_all(0)
	box.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", box)
	frame.custom_minimum_size = Vector2(side, side)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(side, side)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex)
	return frame


static func _hline() -> ColorRect:
	var l := ColorRect.new()
	l.color = NIGHT_LINE
	l.custom_minimum_size = Vector2(0, 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# --- Refresh --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	_since += delta
	if _since >= REFRESH_EVERY:
		_since = 0.0
		refresh()


## Redraws the sheet; the panes are rebuilt only when what they show changed (or when forced).
func refresh(force := false) -> void:
	var a := _adv(_id)
	if a == null:
		if _id >= 0:
			close()
		return
	var now := _now()
	_head(a, now)
	for key in _rail_buttons:
		(_rail_buttons[key] as Button).set_pressed_no_signal(key == _tab)
		var icon: SimIcon = _rail_buttons[key].get_child(0).get_child(0)
		icon.color = Color.WHITE if key == _tab else SimTheme.FROST_2
	_back.get_parent().visible = not _history.is_empty()
	if not _history.is_empty():
		var prev := _adv(_history[_history.size() - 1])
		_back.text = "← Retour à %s" % (prev.nom if prev != null else "…")
	var sig := "%d|%s|%s|%s|%d|%d|%s|%d|%s|%d|%d|%d" % [a.id, _tab, _filter, _rel_filter, a.journal.size(),
			int(a.humeur), a.activity, a.status, a.online, int(now), a.relations.size(), _history.size()]
	if not force and sig == _signature:
		return
	_signature = sig
	_rebuild_pane(a, now)


func _head(a: Adventurer, now: float) -> void:
	_name.text = a.nom
	_face.texture = _portrait(a)
	_live.visible = a.online
	var status := ""
	if a.status == Adventurer.Status.PARTI:
		status = "parti depuis %s" % JournalFormat.since(float(a.depart.get("t", now)), now)
	elif a.online:
		status = ("revenu · " if a.status == Adventurer.Status.REVENU else "") \
				+ "en ligne depuis %s" % JournalFormat.since(a.session_start, now)
	else:
		status = "hors ligne · vu %s" % JournalFormat.seen(a, now)
	_sub.text = "%s · %s" % [_race_name(a), status]
	_locate.disabled = not a.online
	if not a.online and _following:
		set_following(false)
	_paint_locate()


func _paint_locate() -> void:
	if _locate == null:
		return
	var on := _following and not _locate.disabled
	var n: StyleBoxFlat = _locate.get_theme_stylebox("normal")
	n.bg_color = Color.WHITE if on else Color(0, 0, 0, 0)
	n.border_color = Color.WHITE if on else Color(SimTheme.FROST, 0.55)
	_locate_icon.color = SimTheme.NIGHT if on else (SimTheme.FROST_3 if _locate.disabled else SimTheme.FROST)


func _rebuild_pane(a: Adventurer, now: float) -> void:
	for c in _pane.get_children():
		_pane.remove_child(c)
		_drop(c)
	_rel_buttons.clear()
	_future_buttons.clear()
	_recent = null
	match _tab:
		"journal":
			_pane_journal(a, now)
		"relations":
			_pane_relations(a, now)
		_:
			_pane_overview(a, now)


# --- Overview -------------------------------------------------------------------------------------------------

func _pane_overview(a: Adventurer, now: float) -> void:
	_pane.add_child(_want_card(a, now))
	_pane.add_child(_heading("Ses envies"))
	var radar := RadarChart.new()
	radar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	radar.set_values(a.penchants, _race_mean(a), SimTheme.wish_color(a.main_wish()))
	_pane.add_child(radar)
	_pane.add_child(_radar_keys(a))
	_pane.add_child(_heading("Ses habitudes"))
	_pane.add_child(_habits(a))
	_pane.add_child(_heading("Dernièrement"))
	_recent = JournalList.new()
	_recent.name_clicked.connect(open_linked)
	_recent.set_journal(a, now, _name_of, RECENT)
	_pane.add_child(_recent)
	var more := _pill("Tout son journal  →", false)
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	more.pressed.connect(func(): set_tab("journal"))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 8)
	m.add_child(more)
	_pane.add_child(m)


## {icon, color, title, sub, meter}: what the adventurer is doing; meter < 0 when there is no patience to show.
func want(a: Adventurer, now: float) -> Dictionary:
	if a.status == Adventurer.Status.PARTI:
		var why := str(a.depart.get("raison", ""))
		return {"icon": "log-out", "color": SimTheme.FROST_3, "meter": -1.0,
				"title": "A quitté le jeu : %s" % Activities.COMPLAINT_TEXTS.get(why, why),
				"sub": "Sa race n'existe plus : il ne reviendra pas." if why == "race" \
						else "Il pourra revenir voir si le jeu a changé."}
	if not a.online:
		return {"icon": "clock", "color": SimTheme.FROST_3, "meter": -1.0, "title": "Hors ligne",
				"sub": "revient en général vers %d h" % ((a.debut / 60) % 24)}
	var since := JournalFormat.since(a.activity_since, now)
	if a.activity.begins_with("seek:") or a.activity == "social":
		var w := a.seek_wish if a.seek_wish != "" else a.activity.trim_prefix("seek:")
		var full := SimTuning.patience_minutes(a.patience, _session.world.sim.settings,
				a.status == Adventurer.Status.REVENU)
		return {"icon": WISH_ICONS.get(w, "search"), "color": SimTheme.wish_color(w),
				"title": Activities.SEEK_TEXTS.get(w, "Cherche quelque chose"),
				"sub": "depuis %s, sans succès" % since, "meter": clampf(a.patience_left / maxf(full, 1.0), 0.0, 1.0)}
	if a.activity == "exploration":
		return {"icon": "map-pin", "color": SimTheme.wish_color("exploration"), "title": "Explore la carte",
				"sub": "depuis %s" % since, "meter": -1.0}
	if a.activity == "talk":
		return {"icon": "messages", "color": SimTheme.wish_color("social"),
				"title": "Discute avec %s" % _name_of(a.talk_with), "sub": "depuis %s" % since, "meter": -1.0}
	return {"icon": "face-smile", "color": SimTheme.wish_color(a.main_wish()), "title": "Se pose un instant",
			"sub": "en ligne depuis %s" % JournalFormat.since(a.session_start, now), "meter": -1.0}


func _want_card(a: Adventurer, now: float) -> Control:
	var w := want(a, now)
	var card := PanelContainer.new()
	var box := SimTheme.paper_box(14)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 13
	box.content_margin_bottom = 13
	box.shadow_color = Color(0, 0, 0, 0.38)
	box.shadow_size = 14
	box.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var tile := PanelContainer.new()
	var tb := StyleBoxFlat.new()
	tb.bg_color = w["color"]
	tb.set_corner_radius_all(11)
	tb.set_border_width_all(1)
	tb.border_color = Color(1, 1, 1, 0.25)
	tb.set_content_margin_all(9)
	tile.add_theme_stylebox_override("panel", tb)
	tile.custom_minimum_size = Vector2(38, 38)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(SimIcon.make(w["icon"], Color.WHITE, 20.0))
	row.add_child(tile)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	_want_title = HudBar._label(w["title"], 14, SimTheme.INK, true)
	_want_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_want_title)
	var sub := HudBar._label(w["sub"], 12, Color("#5d6169"))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	if w["meter"] >= 0.0:
		col.add_child(_meter(w["meter"]))
	return card


func _meter(v: float) -> Control:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = v
	bar.custom_minimum_size = Vector2(0, 4)
	bar.tooltip_text = "Patience restante"
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#e8e6df")
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = SimTheme.ALERT
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 5)
	m.add_child(bar)
	return m


func _radar_keys(a: Adventurer) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 4)
	for i in Adventurer.WISHES.size():
		var w: String = Adventurer.WISHES[i]
		var key := HBoxContainer.new()
		key.add_theme_constant_override("separation", 6)
		var dot := _Dot.new()
		dot.color = SimTheme.wish_color(w)
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_child(dot)
		key.add_child(HudBar._label(Adventurer.WISH_NAMES[w], 12, SimTheme.FROST_2))
		key.add_child(HudBar._label(str(roundi(a.penchants[i] * 100.0)), 12, SimTheme.FROST, true))
		flow.add_child(key)
	col.add_child(flow)
	var cmp := HBoxContainer.new()
	cmp.alignment = BoxContainer.ALIGNMENT_CENTER
	cmp.add_theme_constant_override("separation", 6)
	var dash := _Dash.new()
	dash.custom_minimum_size = Vector2(14, 8)
	dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cmp.add_child(dash)
	cmp.add_child(HudBar._label("moyenne des %s" % _race_name(a), 11, SimTheme.FROST_3))
	col.add_child(cmp)
	return col


func _habits(a: Adventurer) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	var end := roundi((a.debut + a.duree) / 60.0) % 24
	grid.add_child(_fact("clock", "Joue", "%s, %d h – %d h" % [PROFILE_NAMES.get(a.profil, a.profil),
			(a.debut / 60) % 24, end]))
	grid.add_child(_fact("calendar", "Sessions", "environ %s" % _approx(a.duree)))
	grid.add_child(_fact("map-pin", "Coin préféré", _favourite(a)))
	var mood := roundi(a.humeur)
	grid.add_child(_fact("face-smile", "Humeur", "%d %%, %s" % [mood, mood_word(mood)],
			SimTheme.ALERT if mood < 35 else SimTheme.FROST))
	return grid


static func mood_word(mood: int) -> String:
	if mood >= 75:
		return "ravi"
	if mood >= 55:
		return "content"
	if mood >= 35:
		return "mitigé"
	return "frustré"


static func _approx(minutes: int) -> String:
	if minutes < 60:
		return "%d min" % (roundi(minutes / 5.0) * 5)
	var halves := roundi(minutes / 30.0)
	return "%d h" % (halves / 2) if halves % 2 == 0 else "%d h 30" % (halves / 2)


func _favourite(a: Adventurer) -> String:
	var best := Vector2i.ZERO
	var best_score := -INF
	for c in a.coins:
		if float(a.coins[c]) > best_score:
			best_score = float(a.coins[c])
			best = c
	if best_score == -INF:
		return "pas encore"
	var st := _session.world.sim
	return PlaceNamer.name_of(PlaceNamer.cell_center(best), st.arrival, _session.world, _session.decor_registry)


func _fact(icon: String, caption: String, value: String, color := SimTheme.FROST) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i := SimIcon.make(icon, SimTheme.FROST_3, 16.0)
	i.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(i)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(HudBar._label(caption, 11, SimTheme.FROST_3))
	var v := HudBar._label(value, 13, color)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.custom_minimum_size = Vector2(110, 0)
	col.add_child(v)
	row.add_child(col)
	return row


func _heading(text: String) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 18)
	m.add_theme_constant_override("margin_bottom", 10)
	m.add_child(HudBar._label(text, 12, SimTheme.FROST_2, true))
	return m


# --- Journal --------------------------------------------------------------------------------------------------

func _pane_journal(a: Adventurer, now: float) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	for f in FILTER_NAMES:
		var key: String = f[0]
		var b := _pill(f[1], key == _filter, 11)
		b.pressed.connect(func():
			_filter = key
			refresh(true))
		flow.add_child(b)
	for f in JournalEntry.FUTURE_FILTERS:
		var b := _pill(f[1], false, 11)
		b.disabled = true
		b.modulate.a = 0.35
		b.tooltip_text = "Arrive avec %s" % f[2]
		flow.add_child(b)
		_future_buttons.append(b)
	_pane.add_child(flow)
	var list := JournalList.new()
	list.name_clicked.connect(open_linked)
	list.set_journal(a, now, _name_of)
	list.set_filter(_filter)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 6)
	m.add_child(list)
	_pane.add_child(m)


# --- Relations ------------------------------------------------------------------------------------------------

static func _by_affinity(x: Relation, y: Relation) -> bool:
	return x.affinite > y.affinite


func _pane_relations(a: Adventurer, now: float) -> void:
	var rels: Array = a.relations.values().filter(func(r): return _adv(r.other) != null)
	rels.sort_custom(_by_affinity)
	var friends := rels.filter(func(r): return r.label() == "Ami")
	var others := rels.filter(func(r): return r.label() != "Ami")
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 6)
	for p in [["tous", "Tous", rels.size()], ["amis", "Amis", friends.size()],
			["connaissances", "Connaissances", others.size()]]:
		var key: String = p[0]
		var b := _pill("%s  %d" % [p[1], p[2]], key == _rel_filter, 12)
		b.pressed.connect(func():
			_rel_filter = key
			refresh(true))
		pills.add_child(b)
	_pane.add_child(pills)
	var shown: Array = {"tous": rels, "amis": friends, "connaissances": others}[_rel_filter]
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 12)
	_pane.add_child(m)
	if shown.is_empty():
		m.add_child(HudBar._label("Personne pour l'instant.", 12, SimTheme.FROST_3))
		return
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	m.add_child(list)
	for i in shown.size():
		if i > 0:
			list.add_child(_hline())
		list.add_child(_relation_row(shown[i], now))


func _relation_row(r: Relation, now: float) -> Button:
	var o := _adv(r.other)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 76)
	b.tooltip_text = "Ouvrir la fiche de %s" % o.nom
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0, 0, 0, 0)
	n.set_corner_radius_all(12)
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(SimTheme.FROST, 0.06)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	var other := r.other
	b.pressed.connect(func(): open_linked(other))
	_rel_buttons.append(b)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [["margin_left", 8], ["margin_right", 8], ["margin_top", 10], ["margin_bottom", 10]]:
		m.add_theme_constant_override(side[0], side[1])
	b.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	var face := TextureRect.new()
	face.texture = _portrait(o)
	row.add_child(_portrait_frame(face, 40.0, 12))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 2)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.add_child(HudBar._label(o.nom, 14, Color.WHITE, true))
	var parts := [_race_name(o), "croisé %d fois" % r.rencontres, "il y a %s" % JournalFormat.since(r.derniere, now)]
	for i in parts.size():
		parts[i] = (parts[i] as String).replace(" ", NBSP) # lines break only between the parts
	var sub := HudBar._label(" · ".join(parts), 12, SimTheme.FROST_3)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(sub)
	row.add_child(who)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := r.label()
	var tag_color: Color = {"Ami": SimTheme.OK, "Le froisse": SimTheme.ALERT}.get(label, SimTheme.FROST_2)
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := StyleBoxFlat.new()
	tb.bg_color = Color(tag_color, 0.16) if label != "Connaissance" else Color(SimTheme.FROST, 0.08)
	tb.set_corner_radius_all(11)
	tb.content_margin_left = 10
	tb.content_margin_right = 10
	tb.content_margin_top = 3
	tb.content_margin_bottom = 4
	tag.add_theme_stylebox_override("panel", tb)
	tag.add_child(HudBar._label(label, 11, tag_color, true))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(tag)
	var gauge := _Gauge.new()
	gauge.value = r.affinite
	gauge.custom_minimum_size = Vector2(5 * 14 + 4 * 3, 4)
	gauge.size_flags_horizontal = Control.SIZE_SHRINK_END
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(gauge)
	row.add_child(right)
	return b


# --- Small parts ----------------------------------------------------------------------------------------------

func _pill(text: String, on: bool, font_size := 12) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var n := StyleBoxFlat.new()
	n.bg_color = SimTheme.FROST if on else Color(0, 0, 0, 0)
	n.set_corner_radius_all(12)
	n.set_border_width_all(1)
	n.border_color = SimTheme.FROST if on else NIGHT_LINE
	n.content_margin_left = 10
	n.content_margin_right = 10
	n.content_margin_top = 3
	n.content_margin_bottom = 4
	var h: StyleBoxFlat = n.duplicate()
	if not on:
		h.border_color = Color(SimTheme.FROST, 0.3)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("disabled", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", SimTheme.font(on))
	b.add_theme_font_size_override("font_size", font_size)
	var ink := SimTheme.NIGHT if on else SimTheme.FROST_2
	for c in ["font_color", "font_disabled_color", "font_pressed_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_hover_color", SimTheme.NIGHT if on else Color.WHITE)
	return b


## Frees a node taken out of the sheet: later in the tree (a click on it may still be running), now outside it.
func _drop(n: Node) -> void:
	if is_inside_tree():
		n.queue_free()
	else:
		n.free()


func _adv(id: int) -> Adventurer:
	if _session == null or _session.world == null or id < 0:
		return null
	return _session.world.sim.by_id(id)


func _now() -> float:
	return _session.world.sim.clock.minutes


func _name_of(id: int) -> String:
	var o := _adv(id)
	return o.nom if o != null else "?"


func _race_def(a: Adventurer) -> RaceDef:
	var r := _session.world.race_by_id(a.race_id)
	if r == null and not a.race_snapshot.is_empty():
		r = RaceDef.from_dict(a.race_snapshot)
	return r


func _race_name(a: Adventurer) -> String:
	var r := _race_def(a)
	return r.name if r != null else "?"


## The mean wishes of the adventurers of the same race.
func _race_mean(a: Adventurer) -> PackedFloat32Array:
	var sum := PackedFloat32Array([0, 0, 0, 0, 0])
	var n := 0
	for o in _session.world.sim.adventurers:
		if o.race_id != a.race_id:
			continue
		n += 1
		for i in 5:
			sum[i] += o.penchants[i]
	for i in 5:
		sum[i] = sum[i] / maxf(n, 1)
	return sum


func _portrait(a: Adventurer) -> Texture2D:
	var races := {}
	for r in _session.world.races:
		races[r.id] = r
	return _portraits.portrait(a, races, _session.race_parts, _atlas)


class _Dot:
	extends Control
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(size / 2.0, minf(size.x, size.y) / 2.0, color, true, -1.0, true)


class _Dash:
	extends Control

	func _draw() -> void:
		draw_dashed_line(Vector2(0, size.y / 2.0), Vector2(size.x, size.y / 2.0), SimTheme.FROST_3, 1.5, 3.0)


## Five segments of affinity, green for a friend, warm red when it frets.
class _Gauge:
	extends Control
	var value := 0.0

	func _draw() -> void:
		var filled := ceili(absf(value) * 5.0 - 0.001)
		for i in 5:
			var c := Color(SimTheme.FROST, 0.14)
			if i < filled:
				c = SimTheme.OK if value >= 0.0 else SimTheme.ALERT
			draw_rect(Rect2(i * 17.0, 0, 14, 4), c)
