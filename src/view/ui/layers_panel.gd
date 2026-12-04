class_name LayersPanel
extends PanelContainer
## Layers panel (ADR-0013), on the right of the screen: the layers from top to bottom, folders as foldable
## parent rows (an empty folder on top), eye and lock per row, the active layer selected. Every change goes
## through WorldSession.

const COL_EYE := 0
const COL_LOCK := 1
const COL_NAME := 2
const BUTTONS := ["+ Calque", "+ Dossier", "Dupliquer", "Fusionner vers le bas", "Supprimer"]

var _session: WorldSession
var _world: WorldData
var _tree: Tree
var _opacity: HSlider
var _opacity_label: Label
var _buttons: Dictionary = {} # text -> Button
var _layer_items: Dictionary = {} # layer id -> TreeItem
var _folder_items: Dictionary = {} # folder id -> TreeItem
var _selected_folder := -1 # last folder row clicked (« Supprimer » then deletes it)
var _refreshing := false
var _dragging_opacity := false
var _opacity_start := 1.0


func setup(session: WorldSession) -> void:
	_session = session
	if theme == null:
		theme = EditorTheme.build()
	custom_minimum_size = Vector2(260, 0)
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
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var title := Label.new()
	title.text = "Calques"
	title.add_theme_color_override("font_color", EditorTheme.TITLE)
	col.add_child(title)
	_tree = Tree.new()
	_tree.columns = 3
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.custom_minimum_size = Vector2(0, 260)
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.set_column_expand(COL_EYE, false)
	_tree.set_column_custom_minimum_width(COL_EYE, 28)
	_tree.set_column_expand(COL_LOCK, false)
	_tree.set_column_custom_minimum_width(COL_LOCK, 28)
	_tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN | Tree.DROP_MODE_ON_ITEM
	_tree.item_mouse_selected.connect(_on_mouse_selected)
	_tree.item_activated.connect(_on_activated)
	_tree.item_edited.connect(_on_edited)
	_tree.item_collapsed.connect(_on_collapsed)
	_tree.set_drag_forwarding(_get_drag_data_fw, _can_drop_data_fw, _drop_data_fw)
	col.add_child(_tree)
	var head := HBoxContainer.new()
	var ol := Label.new()
	ol.text = "Opacité"
	ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ol)
	_opacity_label = Label.new()
	_opacity_label.add_theme_color_override("font_color", EditorTheme.MUTED)
	head.add_child(_opacity_label)
	col.add_child(head)
	_opacity = HSlider.new()
	_opacity.min_value = 0.0
	_opacity.max_value = 100.0
	_opacity.step = 1.0
	_opacity.focus_mode = Control.FOCUS_NONE
	_opacity.drag_started.connect(_on_opacity_drag_started)
	_opacity.drag_ended.connect(_on_opacity_drag_ended)
	_opacity.value_changed.connect(_on_opacity_changed)
	col.add_child(_opacity)
	var grid := GridContainer.new()
	grid.columns = 2
	for text in BUTTONS:
		var b := Button.new()
		b.text = text
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_button.bind(text))
		grid.add_child(b)
		_buttons[text] = b
	col.add_child(grid)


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
	_set_icons(it, l.visible, l.locked)
	it.set_text(COL_NAME, l.name)
	if l.opacity < 1.0:
		it.set_suffix(COL_NAME, "%d %%" % roundi(l.opacity * 100.0))
	return it


func _folder_row(parent: TreeItem, f: LayerFolder) -> TreeItem:
	var it := _tree.create_item(parent)
	it.set_metadata(COL_NAME, {"folder": f.id})
	_set_icons(it, f.visible, f.locked)
	it.set_text(COL_NAME, "▸ " + f.name if f.collapsed else f.name)
	it.set_custom_color(COL_NAME, EditorTheme.TITLE)
	it.collapsed = f.collapsed
	return it


## The eye is greyed when hidden, the lock greyed when unlocked. Drawn icons: the emoji characters 👁 and
## 🔒 are missing or always in colour in the default font, so they could not be greyed.
func _set_icons(it: TreeItem, is_visible: bool, is_locked: bool) -> void:
	var off := EditorTheme.MUTED.darkened(0.55)
	it.set_icon(COL_EYE, _icon(true))
	it.set_icon_modulate(COL_EYE, EditorTheme.TEXT if is_visible else off)
	it.set_tooltip_text(COL_EYE, "Afficher ou cacher")
	it.set_icon(COL_LOCK, _icon(false))
	it.set_icon_modulate(COL_LOCK, EditorTheme.ACCENT if is_locked else off)
	it.set_tooltip_text(COL_LOCK, "Verrouiller ou déverrouiller")


static var _icons := {}


## White 14×14 icon: an eye (eye = true) or a padlock.
static func _icon(eye: bool) -> Texture2D:
	if _icons.has(eye):
		return _icons[eye]
	var img := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	for y in 14:
		for x in 14:
			var p := Vector2(x + 0.5, y + 0.5)
			var a := 0.0
			if eye:
				var e := Vector2((p.x - 7.0) / 6.5, (p.y - 7.0) / 3.8).length()
				var pupil := p.distance_to(Vector2(7, 7))
				a = 1.0 if (e <= 1.0 and e >= 0.72) or pupil <= 1.9 else 0.0
			else:
				var body := p.x >= 2.5 and p.x <= 11.5 and p.y >= 6.5 and p.y <= 12.5
				var r := p.distance_to(Vector2(7, 6.5))
				var shackle := p.y <= 6.5 and r >= 2.4 and r <= 3.9
				var hole := absf(p.x - 7.0) <= 0.8 and p.y >= 8.5 and p.y <= 10.5
				a = 1.0 if (body and not hole) or shackle else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_icons[eye] = ImageTexture.create_from_image(img)
	return _icons[eye]


# --- Events -------------------------------------------------------------------

func _on_button(text: String) -> void:
	var active := _session.active_layer()
	match text:
		"+ Calque": _session.add_layer()
		"+ Dossier": _session.add_folder()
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


func _on_mouse_selected(pos: Vector2, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	click_cell(_tree.get_item_at_position(pos), _tree.get_column_at_position(pos))


## Double-click on a row: its name becomes editable.
func _on_activated() -> void:
	var it := _tree.get_selected()
	if it == null:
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
