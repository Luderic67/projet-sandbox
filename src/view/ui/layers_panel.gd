class_name LayersPanel
extends PanelContainer
## Layers panel (ADR-0013), on the right of the screen: the layers from top to bottom, folders as foldable
## parent rows (an empty folder on top), eye and lock per row, the active layer selected. Every change goes
## through WorldSession.

const COL_NAME := 0
const COL_EYE := 1
const COL_LOCK := 2
const HEAD_BUTTONS := [["Nouveau calque", "plus"], ["Nouveau groupe", "folder-plus"]]
const FOOT_BUTTONS := [["Dupliquer", "copy"], ["Fusionner vers le bas", "layers-merge"], ["Supprimer", "bin"]]
const WIDTH := 300.0
const ICON_SIDE := 16.0 # Keyline icons (Icons): eye / eye-off, lock / unlock
const ICON_COLUMN_WIDTH := 28

var _session: WorldSession
var _world: WorldData
var _tree: Tree
var _col: VBoxContainer
var _opacity: HSlider
var _opacity_label: Label
var _opacity_name: Label
var _buttons: Dictionary = {} # text -> Button
var _layer_items: Dictionary = {} # layer id -> TreeItem
var _folder_items: Dictionary = {} # folder id -> TreeItem
var _selected_folder := -1 # last folder row clicked (« Supprimer » then deletes it)
var _refreshing := false
var _dragging_opacity := false
var _opacity_start := 1.0
var _pending_clicks: Array = [] # [row metadata, column]: clicks handled after the tree is done with the event


func setup(session: WorldSession) -> void:
	_session = session
	if theme == null:
		theme = SimTheme.build()
	custom_minimum_size = Vector2(WIDTH, 0)
	var box := SimTheme.glass_box(20)
	box.bg_color = Color(SimTheme.GLASS, 0.84)
	box.set_content_margin_all(0)
	box.content_margin_top = 12
	box.content_margin_bottom = 16
	add_theme_stylebox_override("panel", box)
	_build()
	_session.world_replaced.connect(func(_w): _bind_world())
	_session.active_layer_changed.connect(func(_id): refresh())
	_bind_world()


## Rebuilds the rows from the world.
func refresh() -> void:
	if _tree == null or _session == null or _session.world == null:
		return
	_refreshing = true
	_tree.clear()
	_layer_items.clear()
	_folder_items.clear()
	var root := _tree.create_item()
	var w := _session.world
	var used := {}
	for l in w.layers:
		if l.folder_id >= 0:
			used[l.folder_id] = true
	for f in w.folders:
		if not used.has(f.id):
			_folder_items[f.id] = _folder_row(root, f)
	for i in range(w.layers.size() - 1, -1, -1):
		var l := w.layers[i]
		var parent := root
		if l.folder_id >= 0 and w.folder_by_id(l.folder_id) != null:
			if not _folder_items.has(l.folder_id):
				_folder_items[l.folder_id] = _folder_row(root, w.folder_by_id(l.folder_id))
			parent = _folder_items[l.folder_id]
		_layer_items[l.id] = _layer_row(parent, l)
	var active := _session.active_layer()
	if active != null and _layer_items.has(active.id):
		var it: TreeItem = _layer_items[active.id]
		it.select(COL_NAME)
	_opacity.editable = active != null
	_opacity.set_value_no_signal(roundf((active.opacity if active != null else 1.0) * 100.0))
	_opacity_label.text = "%d %%" % int(_opacity.value)
	_opacity_name.text = "Opacité · " + active.name if active != null else "Opacité"
	_buttons["Dupliquer"].disabled = active == null
	_buttons["Fusionner vers le bas"].disabled = active == null or w.layer_index(active.id) <= 0
	_buttons["Supprimer"].disabled = active == null and _selected_folder < 0
	_refreshing = false


func item_for_layer(id: int) -> TreeItem:
	return _layer_items.get(id)


func item_for_folder(id: int) -> TreeItem:
	return _folder_items.get(id)


## Presses the panel button with this text (tests).
func press(button_name: String) -> void:
	var b: Button = _buttons.get(button_name)
	if b != null and not b.disabled:
		b.pressed.emit()


## A click on a cell: eye or lock toggles, the name makes the layer active (or selects the folder).
func click_cell(item: TreeItem, column: int) -> void:
	if item == null:
		return
	var meta: Dictionary = item.get_metadata(COL_NAME)
	var w := _session.world
	if meta.has("layer"):
		var l := w.layer_by_id(meta["layer"])
		if l == null:
			return
		_selected_folder = -1
		match column:
			COL_EYE: _session.set_layer_visible(l.id, not l.visible)
			COL_LOCK: _session.set_layer_locked(l.id, not l.locked)
			_: _session.set_active_layer(l.id)
	else:
		var f := w.folder_by_id(meta["folder"])
		if f == null:
			return
		_selected_folder = f.id
		match column:
			COL_EYE: _session.set_folder_visible(f.id, not f.visible)
			COL_LOCK: _session.set_folder_locked(f.id, not f.locked)
	refresh()


func rename_item(item: TreeItem, new_name: String) -> void:
	var meta: Dictionary = item.get_metadata(COL_NAME)
	if meta.has("layer"):
		_session.rename_layer(meta["layer"], new_name)
	else:
		_session.rename_folder(meta["folder"], new_name)
	refresh()


## The opacity slider moved to value (0..100); start: its value when the drag began.
func set_opacity_from_slider(value: float, start: float) -> void:
	var l := _session.active_layer()
	if l != null:
		_session.set_layer_opacity(l.id, value / 100.0, start / 100.0)


## Moves layer id next to a row: section -1 above it, 1 below it; on a folder row with section 0, into
## that folder. Dropped next to a layer, the layer takes that layer's folder; next to a folder row, it
## leaves folders and goes above or below the folder's layers.
func drop_layer(id: int, target_layer_id: int, section: int, target_folder_id := -1) -> bool:
	var w := _session.world
	var l := w.layer_by_id(id)
	if l == null or id == target_layer_id:
		return false
	var stack := w.layers.duplicate()
	stack.erase(l)
	if target_layer_id >= 0:
		var t := w.layer_by_id(target_layer_id)
		if t == null:
			return false
		var ti := stack.find(t)
		return _session.move_layer(id, ti + 1 if section < 0 else ti, t.folder_id)
	if target_folder_id < 0 or w.folder_by_id(target_folder_id) == null:
		return false
	if section == 0:
		return _session.move_layer(id, w.layer_index(id), target_folder_id)
	var lo := stack.size()
	var hi := -1
	for i in stack.size():
		if stack[i].folder_id == target_folder_id:
			lo = mini(lo, i)
			hi = maxi(hi, i)
	if hi < 0:
		return _session.move_layer(id, w.layer_index(id), -1)
	return _session.move_layer(id, hi + 1 if section < 0 else lo, -1)


# --- Building -----------------------------------------------------------------

func _build() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_col = col
	# Head: the title, then « Nouveau calque » and « Nouveau groupe » as icons.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	var head := _margins(16, 10, 4)
	head.add_child(top)
	col.add_child(head)
	var title := Label.new()
	title.text = "Calques"
	title.add_theme_font_override("font", SimTheme.font(true))
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	for entry in HEAD_BUTTONS:
		var b := _make_button(entry[0], entry[1])
		b.text = "" # icon only, the name in the tooltip
		b.icon = Icons.texture(entry[1], 17.0)
		b.custom_minimum_size = Vector2(32, 32)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.add_theme_color_override("icon_normal_color", SimTheme.FROST)
		top.add_child(b)
	# The rows: the name first, then the eye and the padlock.
	_tree = Tree.new()
	_tree.columns = 3
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.custom_minimum_size = Vector2(0, 252)
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.set_column_expand(COL_EYE, false)
	_tree.set_column_custom_minimum_width(COL_EYE, ICON_COLUMN_WIDTH)
	_tree.set_column_expand(COL_LOCK, false)
	_tree.set_column_custom_minimum_width(COL_LOCK, ICON_COLUMN_WIDTH + 4)
	_tree.add_theme_constant_override("v_separation", 11) # 36 px rows
	_tree.add_theme_constant_override("item_margin", 20)
	_tree.add_theme_constant_override("inner_item_margin_left", 2)
	_tree.add_theme_constant_override("draw_guides", 0)
	_tree.add_theme_constant_override("draw_relationship_lines", 0)
	_tree.add_theme_constant_override("h_separation", 0)
	_tree.add_theme_font_size_override("font_size", 13)
	_tree.add_theme_color_override("font_color", Color("#d5dce3"))
	_tree.add_theme_color_override("font_selected_color", Color.WHITE)
	var chevron := Icons.texture("chevron-down", 13.0)
	_tree.add_theme_icon_override("arrow", chevron)
	_tree.add_theme_icon_override("arrow_collapsed", Icons.texture("chevron-right", 13.0))
	_tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN | Tree.DROP_MODE_ON_ITEM
	_tree.item_mouse_selected.connect(_on_mouse_selected)
	_tree.button_clicked.connect(_on_tree_button)
	_tree.item_activated.connect(_on_activated)
	_tree.item_edited.connect(_on_edited)
	_tree.item_collapsed.connect(_on_collapsed)
	_tree.set_drag_forwarding(_get_drag_data_fw, _can_drop_data_fw, _drop_data_fw)
	var rows := _margins(8, 8, 0)
	rows.add_child(_tree)
	col.add_child(rows)
	# Foot, under a hairline: the active layer's opacity, then three action tiles.
	var line := ColorRect.new()
	line.color = SimTheme.LINE
	line.custom_minimum_size = Vector2(0, 1)
	var line_gap := Control.new()
	line_gap.custom_minimum_size.y = 10
	col.add_child(line_gap)
	col.add_child(line)
	var foot_box := VBoxContainer.new()
	foot_box.add_theme_constant_override("separation", 12)
	var foot_margins := _margins(16, 16, 12)
	foot_margins.add_child(foot_box)
	col.add_child(foot_margins)
	var op := VBoxContainer.new()
	op.add_theme_constant_override("separation", 3)
	foot_box.add_child(op)
	var head_op := HBoxContainer.new()
	_opacity_name = Label.new()
	_opacity_name.text = "Opacité"
	_opacity_name.add_theme_font_size_override("font_size", 13)
	_opacity_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opacity_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head_op.add_child(_opacity_name)
	_opacity_label = Label.new()
	_opacity_label.add_theme_font_size_override("font_size", 13)
	_opacity_label.add_theme_color_override("font_color", SimTheme.FROST_2)
	head_op.add_child(_opacity_label)
	op.add_child(head_op)
	_opacity = HSlider.new()
	_opacity.min_value = 0.0
	_opacity.max_value = 100.0
	_opacity.step = 1.0
	_opacity.focus_mode = Control.FOCUS_NONE
	_opacity.drag_started.connect(_on_opacity_drag_started)
	_opacity.drag_ended.connect(_on_opacity_drag_ended)
	_opacity.value_changed.connect(_on_opacity_changed)
	op.add_child(_opacity)
	var foot := GridContainer.new()
	foot.columns = 3
	foot.add_theme_constant_override("h_separation", 6)
	for entry in FOOT_BUTTONS:
		var b := _make_button(entry[0], entry[1])
		EditorUI._action_tile(b, entry[1])
		b.icon = Icons.texture(entry[1], 17.0)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		foot.add_child(b)
	var del: Button = _buttons["Supprimer"]
	del.theme_type_variation = "DangerButton"
	del.add_theme_font_size_override("font_size", 11)
	del.add_theme_font_override("font", SimTheme.font())
	foot_box.add_child(foot)


static func _margins(side: int, right: int, top: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", side)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", 0)
	return m


func _make_button(text: String, icon_name: String) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = Icons.texture(icon_name, 16.0)
	b.tooltip_text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_on_button.bind(text))
	_buttons[text] = b
	return b


func column() -> VBoxContainer:
	return _col


func tree() -> Tree:
	return _tree


func opacity_slider() -> HSlider:
	return _opacity


func button(text: String) -> Button:
	return _buttons.get(text)


func _bind_world() -> void:
	if _world != null and _world.layers_changed.is_connected(refresh):
		_world.layers_changed.disconnect(refresh)
	_world = _session.world
	_selected_folder = -1
	if _world != null:
		_world.layers_changed.connect(refresh)
	refresh()


func _layer_row(parent: TreeItem, l: LayerData) -> TreeItem:
	var it := _tree.create_item(parent)
	it.set_metadata(COL_NAME, {"layer": l.id})
	_set_icons(it, l.visible, l.locked, "le calque")
	it.set_text(COL_NAME, l.name)
	if not l.visible:
		it.set_custom_color(COL_NAME, Color("#6f7a85"))
	if l.opacity < 1.0:
		it.set_suffix(COL_NAME, "%d %%" % roundi(l.opacity * 100.0))
	return it


func _folder_row(parent: TreeItem, f: LayerFolder) -> TreeItem:
	var it := _tree.create_item(parent)
	it.set_metadata(COL_NAME, {"folder": f.id})
	_set_icons(it, f.visible, f.locked, "le dossier")
	it.set_text(COL_NAME, f.name)
	it.set_custom_font(COL_NAME, SimTheme.font(true))
	it.set_custom_color(COL_NAME, SimTheme.FROST if f.visible else SimTheme.FROST_3)
	it.collapsed = f.collapsed
	return it


## Eye and lock are buttons of the tree (hover and pressed states): open or closed eye, closed (gold) or
## open padlock. White SVG icons, tinted here.
func _set_icons(it: TreeItem, is_visible: bool, is_locked: bool, what: String) -> void:
	it.add_button(COL_EYE, Icons.texture("eye" if is_visible else "eye-off", ICON_SIDE), 0, false,
			("Cacher " if is_visible else "Afficher ") + what)
	it.set_button_color(COL_EYE, 0, SimTheme.FROST if is_visible else Color("#6f7a85"))
	it.add_button(COL_LOCK, Icons.texture("lock" if is_locked else "unlock", ICON_SIDE), 0, false,
			("Déverrouiller " if is_locked else "Verrouiller ") + what)
	it.set_button_color(COL_LOCK, 0, SimTheme.FROST if is_locked else Color("#6f7a85"))


# --- Events -------------------------------------------------------------------

func _on_button(text: String) -> void:
	var active := _session.active_layer()
	match text:
		"Nouveau calque": _session.add_layer()
		"Nouveau groupe": _session.add_folder()
		"Dupliquer":
			if active != null:
				_session.duplicate_layer(active.id) # the copy becomes active (nothing happens while busy)
		"Fusionner vers le bas":
			if active != null:
				_session.merge_layer_down(active.id)
		"Supprimer":
			if _selected_folder >= 0:
				_session.delete_folder(_selected_folder)
				_selected_folder = -1
			elif active != null:
				_session.delete_layer(active.id)
	refresh()


## A click on a row name makes the layer active (or selects the folder). Eye and lock are buttons.
func _on_mouse_selected(pos: Vector2, button: int) -> void:
	var it := _tree.get_item_at_position(pos)
	if button == MOUSE_BUTTON_LEFT and it != null and _tree.get_column_at_position(pos) == COL_NAME:
		_queue_click(it, COL_NAME)


func _on_tree_button(item: TreeItem, column: int, _id: int, mouse_button: int) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		_queue_click(item, column)


## The tree is rebuilt by a change: doing it while the tree is still handling the click loses clicks, so
## clicks are applied right after.
func _queue_click(item: TreeItem, column: int) -> void:
	if _pending_clicks.is_empty():
		_apply_pending_clicks.call_deferred()
	_pending_clicks.append([(item.get_metadata(COL_NAME) as Dictionary).duplicate(), column])


func _apply_pending_clicks() -> void:
	var clicks := _pending_clicks
	_pending_clicks = []
	for click in clicks:
		var meta: Dictionary = click[0]
		click_cell(item_for_layer(meta["layer"]) if meta.has("layer") else item_for_folder(meta["folder"]), click[1])


## Double-click on a row name: it becomes editable.
func _on_activated() -> void:
	var it := _tree.get_selected()
	if it == null or _tree.get_column_at_position(_tree.get_local_mouse_position()) != COL_NAME:
		return
	var meta: Dictionary = it.get_metadata(COL_NAME)
	if meta.has("folder"):
		it.set_text(COL_NAME, _session.world.folder_by_id(meta["folder"]).name)
	it.set_editable(COL_NAME, true)
	_tree.edit_selected(true)


func _on_edited() -> void:
	var it := _tree.get_edited()
	if it == null or _refreshing:
		return
	it.set_editable(COL_NAME, false)
	rename_item(it, it.get_text(COL_NAME))


func _on_collapsed(item: TreeItem) -> void:
	if _refreshing:
		return
	var meta: Dictionary = item.get_metadata(COL_NAME)
	if meta.has("folder"):
		_session.set_folder_collapsed(meta["folder"], item.collapsed)


func _on_opacity_drag_started() -> void:
	var l := _session.active_layer()
	_dragging_opacity = l != null
	_opacity_start = l.opacity * 100.0 if l != null else 100.0


func _on_opacity_drag_ended(_changed: bool) -> void:
	if not _dragging_opacity:
		return
	_dragging_opacity = false
	set_opacity_from_slider(_opacity.value, _opacity_start)


func _on_opacity_changed(v: float) -> void:
	_opacity_label.text = "%d %%" % int(v)
	if _refreshing:
		return
	var l := _session.active_layer()
	if l == null:
		return
	if _dragging_opacity:
		_session.preview_layer_opacity(l.id, v / 100.0)
	else:
		set_opacity_from_slider(v, l.opacity * 100.0) # click on the track: one undoable step


func _get_drag_data_fw(at: Vector2) -> Variant:
	var it := _tree.get_item_at_position(at)
	if it == null:
		return null
	var meta: Dictionary = it.get_metadata(COL_NAME)
	if not meta.has("layer"):
		return null
	var preview := Label.new()
	preview.text = it.get_text(COL_NAME)
	_tree.set_drag_preview(preview)
	return {"layer": meta["layer"]}


func _can_drop_data_fw(at: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("layer"):
		return false
	var it := _tree.get_item_at_position(at)
	if it == null:
		return false
	var meta: Dictionary = it.get_metadata(COL_NAME)
	var section := _tree.get_drop_section_at_position(at)
	return section != 0 or meta.has("folder")


func _drop_data_fw(at: Vector2, data: Variant) -> void:
	var it := _tree.get_item_at_position(at)
	if it == null:
		return
	var meta: Dictionary = it.get_metadata(COL_NAME)
	var section := _tree.get_drop_section_at_position(at)
	if meta.has("layer"):
		drop_layer(data["layer"], meta["layer"], -1 if section <= 0 else 1)
	else:
		drop_layer(data["layer"], -1, section, meta["folder"])
	refresh()
