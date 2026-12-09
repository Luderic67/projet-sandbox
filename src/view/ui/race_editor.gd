class_name RaceEditor
extends PanelContainer
## The Races view (spec « La vue Races », ADR-0016 §4, ADR-0019), in three columns:
##   left (240 px, glass): the world's races with a portrait each, then « Nouvelle race », « Dupliquer », « Aléatoire »
##     (a race drawn at random) and « Supprimer » (red brick, confirmed);
##   centre: the RacePreview;
##   right (380 px): the chosen race's name, its body settings in %, its three palettes (a swatch per colour, right
##     click to remove, « + » to add) and its ten parts (« n / m » and one chip per variant).
## Every change goes through the session. On races_changed the widgets are updated in place (a drag or an open
## colour picker survives); on world_replaced the first race is chosen.

const LEFT_WIDTH := 240.0
const RIGHT_WIDTH := 380.0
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
	add_theme_stylebox_override("panel", StyleBoxEmpty.new()) # the night behind is the editor's
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	row.add_child(_build_left())
	_preview = RacePreview.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_preview)
	_preview.setup(parts, atlas)
	row.add_child(_build_right())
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
	var panel := _glass()
	panel.custom_minimum_size = Vector2(LEFT_WIDTH, 0)
	_left = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	col.add_child(_heading("Races du monde", true))
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(28, 36)
	_list.icon_mode = ItemList.ICON_MODE_LEFT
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
	EditorUI._style_danger(_delete_btn)
	var note := Label.new()
	note.text = "Un nouveau monde part de quatre races d'exemple, qu'on garde, modifie ou supprime."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", SimTheme.FROST_3)
	col.add_child(note)
	_confirm = PaperDialog.new()
	_confirm.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	_confirm.add_button("Supprimer", PaperDialog.ButtonKind.DANGER, delete_selected)
	add_child(_confirm)
	return panel


func _build_right() -> Control:
	_right = _glass()
	_right.custom_minimum_size = Vector2(RIGHT_WIDTH, 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	scroll.add_child(margin)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	margin.add_child(col)
	_name = LineEdit.new()
	_name.text_submitted.connect(func(_t): _commit_name())
	_name.focus_exited.connect(_commit_name)
	col.add_child(_name)
	col.add_child(_heading("Corps", true))
	for s in SETTINGS:
		var line := HBoxContainer.new()
		col.add_child(line)
		var label := Label.new()
		label.text = s[1]
		label.custom_minimum_size = Vector2(120, 0)
		line.add_child(label)
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = 1
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var key: String = s[0]
		sl.value_changed.connect(func(v: float): _on_slider(key, v))
		line.add_child(sl)
		var value := Label.new()
		value.custom_minimum_size = Vector2(58, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		_sliders[key] = sl
		_slider_labels[key] = value
	col.add_child(_heading("Couleurs", true))
	for key in RaceDef.PALETTES:
		var line := HBoxContainer.new()
		col.add_child(line)
		var label := Label.new()
		label.text = PALETTE_TITLES[key]
		label.custom_minimum_size = Vector2(120, 0)
		line.add_child(label)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(flow)
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(22, 22)
		plus.tooltip_text = "Ajouter une couleur (8 au plus)"
		plus.pressed.connect(func(): add_color(key))
		flow.add_child(plus)
		_palettes[key] = flow
	var parts := _session.race_parts
	for part in parts.part_ids():
		var head := HBoxContainer.new()
		col.add_child(head)
		var title := _heading(parts.part_name(part), true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		var count := Label.new()
		count.add_theme_color_override("font_color", SimTheme.FROST_3)
		head.add_child(count)
		_counts[part] = count
		var flow := HFlowContainer.new()
		col.add_child(flow)
		var chips := {}
		for v in parts.variant_ids(part):
			var b := Button.new()
			b.text = parts.variant(part, v)["name"]
			b.theme_type_variation = "CheckBox" # chips
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			var vid: String = v
			var p: String = part
			b.toggled.connect(func(on: bool): _on_chip(p, vid, on))
			flow.add_child(b)
			chips[v] = b
		_chips[part] = chips
	return _right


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
		b.custom_minimum_size = Vector2(26, 26)
		SimTheme.style_swatch(b)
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


func _glass() -> PanelContainer:
	var p := PanelContainer.new()
	var box := SimTheme.glass_box(16)
	box.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", box)
	return p


func _button(parent: Control, text: String, on_pressed: Callable, icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
	if icon_name != "":
		b.icon = Icons.texture(icon_name, 16.0)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b
