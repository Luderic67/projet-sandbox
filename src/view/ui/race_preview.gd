class_name RacePreview
extends Control
## The preview of the race editor (spec « L'éditeur de races », maquette races-editeur.html): a SubViewport on a
## grass background with its own CharacterView, sharing the parts atlas. Two layouts:
##   Individus: one individual at 600 %, a crowd of 12 at 200 %, then 60 individuals at 100 % that walk;
##   Groupes: alone, two and three at min(400 %, width ÷ 150), then the same 60 in groups of 1 to 3 walking across.
## Direction and animation apply to the large figures; « 🎲 Retirer » draws other individuals; « Montrer le repère »
## marks the point above each head (ADR-0016 §1). portrait() renders the small figures of the race list.
## The scene fills the whole control (it fades to night at the edges); the figures keep to the stage, between the
## panels that float over it; the bar floats at the bottom centre (place_bar).

enum View { INDIVIDUS, GROUPES }

const BACKGROUND := Color("#5f7040")
const ANCHOR_COLOR := Color("#f0e4be")
const PORTRAIT_SIZE := Vector2i(56, 72)
const FALLBACK_SIZE := Vector2(800, 600)
const CROWD := 12
const MASSES := 60
const D := CharacterModel.Dir
const A := CharacterModel.Anim

var _parts: RacePartRegistry
var _atlas: CharacterAtlas
var _races: Array[RaceDef] = []
var _race_id := -1
var _dir := D.FACE
var _anim := A.REPOS
var _view_mode := View.INDIVIDUS
var _show_anchor := false
var _base_seed := 1
var _container: SubViewportContainer
var _viewport: SubViewport
var _backdrop: _Backdrop
var _characters: CharacterView
var _overlay: _Overlay
var _bands: Array[Dictionary] = [] # {group, x, y, v}
var _time := 0.0
var _dir_buttons: Array[Button] = []
var _anim_buttons: Array[Button] = []
var _view_buttons: Array[Button] = []
var _legend := "" # the layout in words (tests)
var _bar_box: PanelContainer
var _vignette: TextureRect
var _anchor_box: CheckBox
var _portraits := {} # race id -> {viewport, view}
var _empty_icon: ImageTexture
## Margins of the stage, where the figures stand: left, top, right, bottom (Rect2 used as four numbers).
var stage := Rect2(0, 0, 0, 0)
var _crowd_caption: Label
var _mass_caption: Label


func setup(parts: RacePartRegistry, atlas: CharacterAtlas) -> void:
	_parts = parts
	_atlas = atlas
	_bar_box = _bar()
	var top := _bar_box.get_child(0) as HBoxContainer
	var dg := ButtonGroup.new()
	var dirs := _segments(top, "Direction")
	for entry in [[D.FACE, "Face"], [D.PROFIL, "Profil"], [D.DOS, "Dos"]]:
		var d: int = entry[0]
		_dir_buttons.append(_toggle(dirs, entry[1], dg, d == _dir, func(): set_dir(d)))
	var ag := ButtonGroup.new()
	var anims := _segments(top, "Animation")
	for entry in [[A.REPOS, "Repos"], [A.MARCHE, "Marche"], [A.COURSE, "Course"], [A.INTERACTION, "Interaction"]]:
		var a: int = entry[0]
		_anim_buttons.append(_toggle(anims, entry[1], ag, a == _anim, func(): set_anim(a)))
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.resized.connect(func(): _layout.call_deferred())
	add_child(_container)
	_vignette = TextureRect.new()
	_vignette.texture = _night_vignette()
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_container.add_child(_vignette)
	_viewport = SubViewport.new()
	_viewport.disable_3d = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_container.add_child(_viewport)
	_backdrop = _Backdrop.new()
	_viewport.add_child(_backdrop)
	_characters = CharacterView.new()
	_characters.bind(parts, atlas)
	_viewport.add_child(_characters)
	_overlay = _Overlay.new()
	_overlay.preview = self
	_viewport.add_child(_overlay)
	var bottom := top
	var vg := ButtonGroup.new()
	var views := _segments(bottom, "Vue")
	for entry in [[View.INDIVIDUS, "Individus"], [View.GROUPES, "Groupes"]]:
		var v: int = entry[0]
		_view_buttons.append(_toggle(views, entry[1], vg, v == _view_mode, func(): set_view_mode(v)))
	var reroll := Button.new()
	reroll.theme_type_variation = "SoftButton"
	reroll.custom_minimum_size.y = 34
	reroll.text = "Retirer la foule"
	reroll.icon = Icons.texture("dice-5", 16.0)
	reroll.tooltip_text = "Tirer d'autres individus"
	reroll.focus_mode = Control.FOCUS_NONE
	reroll.pressed.connect(roll)
	bottom.add_child(reroll)
	var anchor := CheckBox.new()
	anchor.text = "Montrer le repère"
	anchor.focus_mode = Control.FOCUS_NONE
	anchor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	anchor.toggled.connect(set_show_anchor)
	bottom.add_child(anchor)
	_anchor_box = anchor
	_crowd_caption = _caption()
	_mass_caption = _caption()
	add_child(_bar_box)
	atlas.built.connect(_refresh_portraits)
	roll()


func character_view() -> CharacterView:
	return _characters


## Shows race race_id among races; draws new individuals when the race changes.
func set_race(race_id: int, races: Array[RaceDef]) -> void:
	_races = races
	_characters.set_races(races)
	if race_id != _race_id:
		_race_id = race_id
		roll()
	else:
		_characters.mark_dirty()


func set_dir(d: int) -> void:
	_dir = d
	_sync_buttons()
	_layout()


func set_anim(a: int) -> void:
	_anim = a
	_sync_buttons()
	_layout()


func set_view_mode(v: int) -> void:
	_view_mode = v
	_sync_buttons()
	_layout()


func set_show_anchor(on: bool) -> void:
	_show_anchor = on
	_anchor_box.set_pressed_no_signal(on)
	_overlay.queue_redraw()


## Draws other individuals of the race.
func roll() -> void:
	_base_seed = randi() % 1000000
	_layout()


## A small figure of race (face, at rest) for the race list; an empty icon in headless.
func portrait(race: RaceDef) -> Texture2D:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		if _empty_icon == null:
			_empty_icon = ImageTexture.create_from_image(Image.create_empty(PORTRAIT_SIZE.x / 2, PORTRAIT_SIZE.y / 2, false, Image.FORMAT_RGBA8))
		return _empty_icon
	var p: Dictionary = _portraits.get(race.id, {})
	if p.is_empty():
		var vp := SubViewport.new()
		vp.size = PORTRAIT_SIZE
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var view := CharacterView.new()
		view.bind(_parts, _atlas)
		vp.add_child(view)
		add_child(vp)
		p = {"viewport": vp, "view": view}
		_portraits[race.id] = p
	var v: CharacterView = p["view"]
	v.set_races([race] as Array[RaceDef])
	var g := CharacterGroup.make(1, Vector2(28, 68), D.FACE, [Vector2i(race.id, 99)])
	g.display_scale = 2.0
	v.set_groups([g] as Array[CharacterGroup])
	(p["viewport"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	return (p["viewport"] as SubViewport).get_texture()


## Frees the portraits of the races not in ids.
func prune_portraits(ids: Array) -> void:
	for id in _portraits.keys():
		if not id in ids:
			(_portraits[id]["viewport"] as SubViewport).queue_free()
			_portraits.erase(id)


func _refresh_portraits() -> void:
	for p in _portraits.values():
		(p["view"] as CharacterView).mark_dirty()
		(p["viewport"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if not is_visible_in_tree(): # the map tab: no walking bands to rebuild
		return
	_time += delta
	if _view_mode == View.GROUPES and not _bands.is_empty():
		_move_bands()
	if _show_anchor or _view_mode == View.GROUPES:
		_overlay.queue_redraw()


func _area() -> Vector2:
	var s := _container.size if _container != null else Vector2.ZERO
	return s if s.x >= 100 and s.y >= 100 else FALLBACK_SIZE


## Places the groups of the current layout.
func _layout() -> void:
	if _characters == null:
		return
	var s := _area()
	_backdrop.area = s
	_backdrop.queue_redraw()
	var groups: Array[CharacterGroup] = []
	_bands.clear()
	var id := 1
	var sd := _base_seed
	if _view_mode == View.INDIVIDUS:
		_legend = "En haut : un individu à 600 %. En bas : une foule de 12 à 200 %, puis 60 individus à 100 % (taille réelle sur la carte)."
		var st := _stage(s)
		groups.append(_make(id, Vector2(st.get_center().x, st.position.y + st.size.y * 0.62), _dir, _anim, [sd], 6.0))
		id += 1
		sd += 1
		var step := minf(46.0, st.size.x / CROWD)
		var crowd_y := st.position.y + st.size.y * 0.80
		for i in CROWD:
			groups.append(_make(id, Vector2(st.get_center().x + (i - (CROWD - 1) / 2.0) * step, crowd_y), _dir, _anim, [sd], 2.0))
			id += 1
			sd += 1
		var walk := A.MARCHE if _anim == A.REPOS else _anim
		var mass_w := minf(st.size.x, 600.0)
		var mass_x := st.get_center().x - mass_w / 2.0
		var mass_y := st.position.y + st.size.y * 0.93
		_place_caption(_crowd_caption, "Une foule à 200 %", st.get_center().x - (CROWD / 2.0) * step - 16.0, crowd_y)
		_place_caption(_mass_caption, "Taille réelle sur la carte", mass_x - 16.0, mass_y)
		for i in MASSES:
			var foot := Vector2(mass_x + (i % 30) * (mass_w / 29.0), mass_y + floorf(i / 30.0) * 22 + (i % 2) * 4)
			groups.append(_make(id, foot, Mannequins.dir_of(sd), walk, [sd], 1.0))
			id += 1
			sd += 1
	else:
		_legend = "En haut : seul, à deux, à trois, à 400 %. En bas : 60 individus en groupes de 1 à 3 qui se déplacent ensemble, à 100 %."
		_crowd_caption.visible = false
		_mass_caption.visible = false
		var st := _stage(s)
		var gs := minf(4.0, st.size.x / 150.0)
		for n in [1, 2, 3]:
			var members := []
			for k in n:
				members.append(sd)
				sd += 1
			groups.append(_make(id, _group_foot(st, n - 1), _dir, _anim, members, gs))
			id += 1
		var left := MASSES
		while left > 0:
			var n := mini(left, 1 + RaceRoller.fnv1a("%d|bande" % sd) % 3)
			var members := []
			for k in n:
				members.append(sd)
				sd += 1
			var g := _make(id, Vector2.ZERO, D.PROFIL, A.MARCHE, members, 1.0)
			id += 1
			groups.append(g)
			_bands.append({"group": g, "x": _unit(sd, "x"), "y": _unit(sd, "y"), "v": 14.0 + _unit(sd, "v") * 10.0})
			left -= n
		_move_bands()
	_characters.set_groups(groups)
	_overlay.queue_redraw()


func _move_bands() -> void:
	var st := _stage(_area())
	var span := st.size.x + 80.0
	var top := st.position.y + st.size.y * 0.74
	var h := st.size.y * 0.22
	for b in _bands:
		var g: CharacterGroup = b["group"]
		g.foot = Vector2(st.position.x + fmod(b["x"] * span + _time * b["v"], span) - 40.0, top + b["y"] * h)
	_characters.mark_dirty()


func _make(id: int, foot: Vector2, dir: int, anim: int, seeds: Array, scale: float) -> CharacterGroup:
	var members := []
	for g in seeds:
		members.append(Vector2i(_race_id, g))
	var group := CharacterGroup.make(id, foot, dir, members, anim)
	group.display_scale = scale
	return group


## The feet of the alone / two / three groups (Groupes), on a third of the stage each.
static func _group_foot(st: Rect2, i: int) -> Vector2:
	return Vector2(st.position.x + st.size.x * (1 + 2 * i) / 6.0, st.position.y + st.size.y * 0.55)


static func _unit(sd: int, key: String) -> float:
	return float(RaceRoller.fnv1a("%d|%s" % [sd, key])) / 4294967296.0


func _sync_buttons() -> void:
	var dirs := [D.FACE, D.PROFIL, D.DOS]
	for i in _dir_buttons.size():
		_dir_buttons[i].set_pressed_no_signal(dirs[i] == _dir)
	for i in _anim_buttons.size():
		_anim_buttons[i].set_pressed_no_signal(i == _anim)
	for i in _view_buttons.size():
		_view_buttons[i].set_pressed_no_signal(i == _view_mode)


## The bar: a glass pill on one row (the maquette): each group's grey label and its segments, then the buttons.
func _bar() -> PanelContainer:
	var pill := PanelContainer.new()
	var box := SimTheme.glass_box(18)
	box.content_margin_left = 14
	box.content_margin_right = 8
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	pill.add_child(row)
	return pill


## The bar floats at the bottom centre, bottom px above the edge.
func place_bar(bottom: float) -> void:
	_bar_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar_box.offset_bottom = -bottom
	_bar_box.offset_top = -bottom


## A group of the bar: its label, then its choices in a faint rail; the rail's row is returned.
func _segments(parent: Control, title: String) -> HBoxContainer:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 8)
	group.add_child(_title(title))
	var rail := PanelContainer.new()
	rail.theme_type_variation = "SegmentsPanel"
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	rail.add_child(row)
	group.add_child(rail)
	parent.add_child(group)
	return row


## The stage: the area left between the floating panels.
func _stage(s: Vector2) -> Rect2:
	var r := Rect2(stage.position, s - stage.position - stage.size)
	return r if r.size.x >= 200.0 and r.size.y >= 200.0 else Rect2(Vector2.ZERO, s)


func _caption() -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#d5dce3"))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## A caption ending at x, its middle a little above the feet at y.
func _place_caption(l: Label, text: String, x: float, y: float) -> void:
	l.text = text
	l.visible = true
	l.reset_size()
	l.position = Vector2(x - l.size.x, y - 14.0 - l.size.y / 2.0)


## The scene fades to night at its edges (the mockup's vignette).
static func _night_vignette() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.86, 1.0])
	var n := SimTheme.NIGHT
	g.colors = PackedColorArray([Color(n, 0.0), Color(n, 0.0), Color(n, 0.6), Color(n, 0.95)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


func bar() -> PanelContainer:
	return _bar_box


func scene() -> SubViewportContainer:
	return _container


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", SimTheme.font(true))
	l.add_theme_color_override("font_color", SimTheme.LABEL)
	l.add_theme_font_size_override("font_size", 12)
	return l


func _toggle(parent: Control, text: String, group: ButtonGroup, pressed: bool, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "SegmentButton"
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.button_group = group
	b.button_pressed = pressed
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b


## The grass behind the figures: a flat colour and soft blotches, like the mockup.
class _Backdrop:
	extends Node2D

	var area := Vector2(800, 600)
	var _blobs: Array = []

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 17
		for i in 500:
			_blobs.append([rng.randf(), rng.randf(), 2.0 + rng.randf() * 16.0,
				Color((40 + rng.randf() * 60) / 255.0, (60 + rng.randf() * 50) / 255.0, (25 + rng.randf() * 30) / 255.0, 0.16)])

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, area), BACKGROUND)
		for b in _blobs:
			draw_circle(Vector2(b[0] * area.x, b[1] * area.y), b[2], b[3], true, -1.0, true)


## The marks above the heads, and the labels of the groups.
class _Overlay:
	extends Node2D

	var preview: RacePreview

	func _draw() -> void:
		var view := preview._characters
		if preview._view_mode == View.GROUPES:
			var st := preview._stage(preview._area())
			var gs := minf(4.0, st.size.x / 150.0)
			var font := ThemeDB.fallback_font
			for i in 3:
				var text: String = ["Seul", "À deux", "À trois"][i]
				var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(font, RacePreview._group_foot(st, i) + Vector2(-w / 2, 11 * gs + 6), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f0ead8"))
		if not preview._show_anchor:
			return
		for g in view.groups():
			for i in g.members.size():
				var p := view.head_anchor(g, i)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3), p + Vector2(3, 0), p + Vector2(0, 3),
					p + Vector2(-3, 0)]), ANCHOR_COLOR)
