class_name RaceEditor
extends Control
## The Races view (spec « La vue Races », ADR-0016 §4, ADR-0019, the maquette « Races »): the RacePreview fills the
## screen, and over it float
##   left (280 px, glass, as high as its content): the world's races with a portrait each, then « Nouvelle race »,
##     « Dupliquer », « Aléatoire » (a race drawn at random) and « Supprimer » (tinted red, confirmed);
##   right (360 px, glass, scrolling): the chosen race's name, its body settings in %, its three palettes (a round
##     swatch per colour, right click to remove, « + » to add) and its ten parts (« n / m » and one chip per variant);
##   bottom centre, above the dock: the preview's bar.
## Every change goes through the session. On races_changed the widgets are updated in place (a drag or an open
## colour picker survives); on world_replaced the first race is chosen.

const LEFT_WIDTH := 280.0
const RIGHT_WIDTH := 360.0
const BAR_BOTTOM := EditorUI.DOCK_ROOM + 8.0 # the preview bar floats just above the dock
const RIGHT_BOTTOM := 164.0 # the settings end above the bar
const GAP := 20.0 # between a panel and the figures
const SETTINGS := [["taille", "Taille", 70, 140, ""], ["carrure", "Carrure", 70, 140, ""], ["tete", "Tête", 80, 125, ""],
	["ecart", "Écart de taille", 0, 20, "± "]]
const PALETTE_TITLES := {"peaux": "Peaux", "cheveux": "Cheveux / poils", "tenues": "Tenues"}

var selected_id := -1

var _session: WorldSession
var _world: WorldData
var _list: ItemList
var _left: PanelContainer
var _right: PanelContainer
var _list_ids: Array[int] = []
var _add_btn: Button
var _duplicate_btn: Button
var _delete_btn: Button
var _surprise_btn: Button
var _confirm: PaperDialog
var _preview: RacePreview
var _name: LineEdit
var _sliders := {} # key -> HSlider
var _slider_labels := {} # key -> Label
var _palettes := {} # key -> HFlowContainer (swatches, then « + »)
var _chips := {} # part -> {variant -> Button}
var _counts := {} # part -> Label


func setup(session: WorldSession, atlas: CharacterAtlas) -> void:
	_session = session
	var parts := session.race_parts
	if atlas == null:
		atlas = CharacterAtlas.new()
		add_child(atlas)
		atlas.build(parts)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview = RacePreview.new()
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_preview)
	_preview.setup(parts, atlas)
	_preview.stage = Rect2(EditorUI.MARGIN + LEFT_WIDTH + GAP, EditorUI.UNDER_HUD,
			EditorUI.MARGIN + RIGHT_WIDTH + GAP, BAR_BOTTOM + 60.0) # left, top, right, bottom margins
	_preview.place_bar(BAR_BOTTOM)
	add_child(_build_left())
	add_child(_build_right())
	_session.world_replaced.connect(func(_w): _bind_world())
	_bind_world()


func race_list() -> ItemList:
	return _list


func left_panel() -> PanelContainer:
	return _left


func right_panel() -> PanelContainer:
	return _right


func add_button() -> Button:
	return _add_btn


func duplicate_button() -> Button:
	return _duplicate_btn


func delete_button() -> Button:
	return _delete_btn


func confirm_dialog() -> PaperDialog:
	return _confirm


func surprise_button() -> Button:
	return _surprise_btn


func name_edit() -> LineEdit:
	return _name


func preview() -> RacePreview:
	return _preview


func slider(key: String) -> HSlider:
	return _sliders[key]


func chip(part: String, variant: String) -> Button:
	return _chips[part][variant]


func part_count(part: String) -> String:
	return _counts[part].text


func palette_buttons(key: String) -> Array:
	return _palettes[key].get_children().filter(func(c): return c is ColorPickerButton)


## Chooses race id and shows it.
func select(id: int) -> void:
	if _world == null or _world.race_by_id(id) == null:
		return
	selected_id = id
	_sync_list()
	_sync_settings()
	_preview.set_race(id, _world.races)


## Deletes the chosen race (after the confirmation) and chooses its neighbour.
func delete_selected() -> void:
	var at := _list_ids.find(selected_id)
	if _session.remove_race(selected_id):
		var ids := _world.races.map(func(r: RaceDef): return r.id)
		select(ids[clampi(at, 0, ids.size() - 1)])


func add_color(key: String) -> void:
	var r := _race()
	if r == null:
		return
	var p := r.palette(key)
	var c := p[p.size() - 1] if p.size() > 0 else Color.WHITE
	p.append(c.lightened(0.12) if c.v < 0.8 else c.darkened(0.12))
	_session.set_race_colors(r.id, key, p)


func remove_color(key: String, index: int) -> void:
	var r := _race()
	if r == null:
		return
	var p := r.palette(key)
	if index < 0 or index >= p.size():
		return
	p.remove_at(index)
	if not _session.set_race_colors(r.id, key, p):
		_sync_palette(key)


# --- Building ---------------------------------------------------------------------------------------------

func _build_left() -> Control:
	var panel := _glass(12)
	panel.custom_minimum_size = Vector2(LEFT_WIDTH, 0)
	panel.position = Vector2(EditorUI.MARGIN, EditorUI.UNDER_HUD)
	_left = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := _heading("Races du monde", true)
	title.add_theme_color_override("font_color", Color.WHITE)
	var title_box := MarginContainer.new()
	title_box.add_theme_constant_override("margin_left", 4)
	title_box.add_child(title)
	col.add_child(title_box)
	_list = ItemList.new()
	_list.auto_height = true
	_list.fixed_icon_size = Vector2i(28, 36)
	_list.icon_mode = ItemList.ICON_MODE_LEFT
	_list.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var row_on := StyleBoxFlat.new()
	row_on.bg_color = Color(SimTheme.FROST, 0.10)
	row_on.set_corner_radius_all(12)
	row_on.border_width_left = 2
	row_on.border_color = Color.WHITE
	row_on.anti_aliasing = true
	var row_hover := StyleBoxFlat.new()
	row_hover.bg_color = SimTheme.FROST_HOVER
	row_hover.set_corner_radius_all(12)
	for st in ["selected", "selected_focus"]:
		_list.add_theme_stylebox_override(st, row_on)
	_list.add_theme_stylebox_override("hovered", row_hover)
	_list.add_theme_stylebox_override("cursor", StyleBoxEmpty.new())
	_list.add_theme_stylebox_override("cursor_unfocused", StyleBoxEmpty.new())
	_list.add_theme_constant_override("v_separation", 4)
	_list.add_theme_color_override("guide_color", Color(0, 0, 0, 0))
	_list.add_theme_constant_override("h_separation", 12)
	_list.add_theme_constant_override("icon_margin", 12)
	_list.add_theme_font_override("font", SimTheme.font(true))
	_list.add_theme_font_size_override("font_size", 14)
	_list.add_theme_color_override("font_color", Color("#d5dce3"))
	_list.add_theme_color_override("font_selected_color", Color.WHITE)
	_list.add_theme_color_override("font_hovered_color", Color.WHITE)
	_list.add_theme_color_override("font_hovered_selected_color", Color.WHITE)
	_list.item_selected.connect(func(i: int): select(_list_ids[i]))
	col.add_child(_list)
	var buttons := GridContainer.new()
	buttons.columns = 2
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	col.add_child(buttons)
	_add_btn = _button(buttons, "Nouvelle race", func(): select(_session.add_race()), "plus")
	_duplicate_btn = _button(buttons, "Dupliquer", func(): select(_session.duplicate_race(selected_id)), "copy")
	_surprise_btn = _button(buttons, "Aléatoire", func(): select(_session.surprise_race()), "dice-5")
	_surprise_btn.tooltip_text = "Une race tirée au hasard, comme point de départ"
	_delete_btn = _button(buttons, "Supprimer", _ask_delete, "bin")
	_delete_btn.theme_type_variation = "DangerButton"
	_delete_btn.add_theme_font_override("font", SimTheme.font())
	_delete_btn.add_theme_constant_override("h_separation", 7)
	_delete_btn.custom_minimum_size.y = 36
	var note := Label.new()
	note.text = "Un nouveau monde part de quatre races d'exemple, qu'on garde, modifie ou supprime."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = LEFT_WIDTH - 32.0
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", SimTheme.LABEL)
	var note_box := MarginContainer.new()
	note_box.add_theme_constant_override("margin_left", 4)
	note_box.add_theme_constant_override("margin_right", 4)
	note_box.add_child(note)
	col.add_child(note_box)
	_confirm = PaperDialog.new()
	_confirm.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	_confirm.add_button("Supprimer", PaperDialog.ButtonKind.DANGER, delete_selected)
	add_child(_confirm)
	return panel


func _build_right() -> Control:
	_right = _glass(0)
	_right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_right.offset_left = -EditorUI.MARGIN - RIGHT_WIDTH
	_right.offset_right = -EditorUI.MARGIN
	_right.offset_top = EditorUI.UNDER_HUD
	_right.offset_bottom = -RIGHT_BOTTOM
	_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [["left", 16], ["right", 16], ["top", 16], ["bottom", 20]]:
		margin.add_theme_constant_override("margin_" + side[0], side[1])
	scroll.add_child(margin)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 18)
	margin.add_child(col)
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 6)
	name_box.add_child(EditorUI.section_head("Nom de la race"))
	_name = LineEdit.new()
	_name.custom_minimum_size.y = 38
	_name.add_theme_font_override("font", SimTheme.font(true))
	_name.add_theme_font_size_override("font_size", 15)
	_name.add_theme_color_override("font_color", Color.WHITE)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(SimTheme.FROST, 0.07)
	field.set_corner_radius_all(10)
	field.set_border_width_all(1)
	field.border_color = SimTheme.EDGE
	field.content_margin_left = 12
	field.content_margin_right = 12
	field.anti_aliasing = true
	_name.add_theme_stylebox_override("normal", field)
	var field_on := field.duplicate() as StyleBoxFlat
	field_on.border_color = Color(SimTheme.FROST, 0.5)
	_name.add_theme_stylebox_override("focus", field_on)
	_name.text_submitted.connect(func(_t): _commit_name())
	_name.focus_exited.connect(_commit_name)
	name_box.add_child(_name)
	col.add_child(name_box)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.add_child(EditorUI.section_head("Corps"))
	col.add_child(body)
	for s in SETTINGS:
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 3)
		var line := HBoxContainer.new()
		var label := Label.new()
		label.text = s[1]
		label.add_theme_font_size_override("font_size", 13)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var value := Label.new()
		value.add_theme_font_size_override("font_size", 13)
		value.add_theme_color_override("font_color", SimTheme.FROST_2)
		line.add_child(value)
		group.add_child(line)
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = 1
		sl.focus_mode = Control.FOCUS_NONE
		var key: String = s[0]
		sl.value_changed.connect(func(v: float): _on_slider(key, v))
		group.add_child(sl)
		body.add_child(group)
		_sliders[key] = sl
		_slider_labels[key] = value
	var colors := VBoxContainer.new()
	colors.add_theme_constant_override("separation", 10)
	colors.add_child(EditorUI.section_head("Couleurs"))
	col.add_child(colors)
	for key in RaceDef.PALETTES:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		colors.add_child(line)
		var label := Label.new()
		label.text = PALETTE_TITLES[key]
		label.add_theme_font_size_override("font_size", 13)
		label.custom_minimum_size = Vector2(104, 0)
		line.add_child(label)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		line.add_child(flow)
		var plus := Button.new()
		plus.custom_minimum_size = Vector2(22, 22)
		plus.tooltip_text = "Ajouter une couleur (8 au plus)"
		plus.focus_mode = Control.FOCUS_NONE
		plus.icon = Icons.texture("plus", 12.0)
		plus.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			plus.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		plus.draw.connect(func(): _draw_dashed_ring(plus))
		plus.pressed.connect(func(): add_color(key))
		flow.add_child(plus)
		_palettes[key] = flow
	var parts := _session.race_parts
	for part in parts.part_ids():
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		col.add_child(box)
		var count := Label.new()
		box.add_child(EditorUI.section_head(parts.part_name(part), count))
		count.add_theme_color_override("font_color", SimTheme.FROST_2)
		_counts[part] = count
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		box.add_child(flow)
		var chips := {}
		for v in parts.variant_ids(part):
			var b := Button.new()
			b.text = parts.variant(part, v)["name"]
			b.theme_type_variation = "Chip" # chips
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			var vid: String = v
			var p: String = part
			b.toggled.connect(func(on: bool): _on_chip(p, vid, on))
			flow.add_child(b)
			chips[v] = b
		_chips[part] = chips
	return _right


## « Add a colour »: a dashed ring around the plus.
static func _draw_dashed_ring(b: Button) -> void:
	var c := b.size / 2.0
	var r := minf(c.x, c.y) - 1.0
	var col := Color(SimTheme.FROST, 0.4 if not b.is_hovered() else 0.8)
	var n := 12
	for i in n:
		var a0 := TAU * i / n
		b.draw_arc(c, r, a0, a0 + TAU / n * 0.55, 4, col, 1.5, true)


# --- World and race ---------------------------------------------------------------------------------------

func _bind_world() -> void:
	if _world != null and _world.races_changed.is_connected(_on_races_changed):
		_world.races_changed.disconnect(_on_races_changed)
	_world = _session.world
	if _world == null:
		return
	_world.races_changed.connect(_on_races_changed)
	selected_id = -1
	_preview.prune_portraits([])
	if not _world.races.is_empty():
		select(_world.races[0].id)


func _on_races_changed() -> void:
	if _world.race_by_id(selected_id) == null and not _world.races.is_empty():
		selected_id = _world.races[0].id
	_sync_list()
	_sync_settings()
	_preview.set_race(selected_id, _world.races)


func _race() -> RaceDef:
	return _world.race_by_id(selected_id) if _world != null else null


func _sync_list() -> void:
	_list_ids.clear()
	var ids := []
	for r in _world.races:
		ids.append(r.id)
	_preview.prune_portraits(ids)
	if _list.item_count != _world.races.size():
		_list.clear()
		for r in _world.races:
			_list.add_item(r.name)
	for i in _world.races.size():
		var r := _world.races[i]
		_list_ids.append(r.id)
		_list.set_item_text(i, r.name)
		_list.set_item_icon(i, _preview.portrait(r))
		if r.id == selected_id:
			_list.select(i)


func _sync_settings() -> void:
	var r := _race()
	if r == null:
		return
	if not _name.has_focus():
		_name.text = r.name
	for s in SETTINGS:
		var key: String = s[0]
		var pct := roundf(r.get(key) * 100.0)
		_sliders[key].set_value_no_signal(pct)
		_slider_labels[key].text = "%s%d %%" % [s[4], int(pct)]
	for key in RaceDef.PALETTES:
		_sync_palette(key)
	var parts := _session.race_parts
	for part in parts.part_ids():
		var allowed: PackedStringArray = r.permis.get(part, PackedStringArray())
		var known := 0
		for v in _chips[part]:
			var on: bool = v in allowed
			_chips[part][v].set_pressed_no_signal(on)
			if on:
				known += 1
		_counts[part].text = "%d / %d" % [known, _chips[part].size()]


## Matches the swatches of palette key to the race's colours, keeping the buttons that stay.
func _sync_palette(key: String) -> void:
	var r := _race()
	var colors := r.palette(key)
	var flow: HFlowContainer = _palettes[key]
	var buttons := palette_buttons(key)
	while buttons.size() > colors.size():
		var b: Control = buttons.pop_back()
		flow.remove_child(b)
		b.queue_free()
	while buttons.size() < colors.size():
		var b := ColorPickerButton.new()
		b.custom_minimum_size = Vector2(22, 22)
		SimTheme.style_round_swatch(b, Color(1, 1, 1, 0.12), 1)
		b.edit_alpha = false
		b.tooltip_text = "Clic droit : retirer"
		b.color_changed.connect(func(c: Color): _on_swatch(key, b, c))
		b.gui_input.connect(func(e: InputEvent): _on_swatch_input(key, b, e))
		flow.add_child(b)
		flow.move_child(b, flow.get_child_count() - 2)
		buttons.append(b)
	for i in colors.size():
		if buttons[i].color != colors[i]:
			buttons[i].color = colors[i]
	flow.get_child(flow.get_child_count() - 1).visible = colors.size() < RaceDef.MAX_COLORS


# --- Edits ------------------------------------------------------------------------------------------------

func _commit_name() -> void:
	var r := _race()
	if r == null:
		return
	if _name.text.strip_edges() != r.name:
		_session.rename_race(r.id, _name.text)
	_name.text = _race().name


func _on_slider(key: String, pct: float) -> void:
	if _race() != null:
		_session.set_race_value(selected_id, key, pct / 100.0)


func _on_chip(part: String, variant: String, on: bool) -> void:
	if _race() == null:
		return
	if not _session.set_race_variant(selected_id, part, variant, on):
		_chips[part][variant].set_pressed_no_signal(not on)


func _on_swatch(key: String, b: ColorPickerButton, c: Color) -> void:
	var r := _race()
	var i := palette_buttons(key).find(b)
	if r == null or i < 0:
		return
	var p := r.palette(key)
	p[i] = c
	_session.set_race_colors(r.id, key, p)


func _on_swatch_input(key: String, b: ColorPickerButton, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		remove_color(key, palette_buttons(key).find(b))
		b.accept_event()


func _ask_delete() -> void:
	var r := _race()
	if r == null:
		return
	if _world.races.size() <= 1:
		delete_selected() # refused by the session, with its message
		return
	# played: the players leave the game (spec « Supprimer une race jouée »)
	var players := _session.race_player_count(r.id)
	_confirm.title = "Supprimer la race « %s »" % r.name
	if players == 1:
		_confirm.text = "1 joueur joue cette race : il quittera le jeu."
	elif players > 1:
		_confirm.text = "%d joueurs jouent cette race : ils quitteront le jeu." % players
	else:
		_confirm.text = "Supprimer la race « %s » ? Ses mannequins disparaissent de la carte." % r.name
	_confirm.open()


func _heading(text: String, accent := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", SimTheme.FROST)
	if accent:
		l.add_theme_font_override("font", SimTheme.font(true))
		l.add_theme_font_size_override("font_size", 15)
	return l


func _glass(margin: int) -> PanelContainer:
	var p := PanelContainer.new()
	var box := SimTheme.glass_box(20)
	box.bg_color = Color(SimTheme.GLASS, 0.84)
	box.set_content_margin_all(margin)
	if margin > 0:
		box.content_margin_top = 16
		box.content_margin_bottom = 16
	p.add_theme_stylebox_override("panel", box)
	return p


func _button(parent: Control, text: String, on_pressed: Callable, icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
	if icon_name != "":
		b.icon = Icons.texture(icon_name, 16.0)
	b.theme_type_variation = "SoftButton"
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y = 36
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b
