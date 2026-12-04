class_name EditorUI
extends Control
## Palier 0 editing interface: menu, tools, status bar, dialogs. Delegates every change to WorldSession.

enum Tool { NAVIGATE, UNLOCK }

const SAVED_MESSAGE_SECONDS := 3.0

var _session: WorldSession
var _world_view: WorldView
var _camera: CameraController
var _tool := Tool.NAVIGATE

var _title: Label
var _status: Label
var _undo_btn: Button
var _redo_btn: Button
var _new_dialog: ConfirmationDialog
var _new_name: LineEdit
var _new_seed: LineEdit
var _load_dialog: ConfirmationDialog
var _load_list: ItemList
var _confirm_dialog: ConfirmationDialog
var _message_dialog: AcceptDialog
var _pending_action: Callable
var _status_message := ""
var _status_message_until := 0.0


func setup(session: WorldSession, world_view: WorldView, camera: CameraController) -> void:
	_session = session
	_world_view = world_view
	_camera = camera
	theme = EditorTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_tool_panel()
	_build_status_bar()
	_build_dialogs()
	get_tree().auto_accept_quit = false # closing goes through request_quit()
	_session.history.changed.connect(_refresh)
	_session.dirty_changed.connect(func(_d): _refresh())
	_session.world_replaced.connect(func(_w): _refresh())
	_refresh()
	if not _session.registry_errors.is_empty():
		_show_message("Définitions des types de sol invalides :\n" + "\n".join(_session.registry_errors))


# --- Building -----------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	row.add_child(_button("Nouveau", func(): _guard_unsaved(_open_new_dialog)))
	row.add_child(_button("Charger", func(): _guard_unsaved(_open_load_dialog)))
	row.add_child(_button("Sauvegarder", _save))
	_undo_btn = _button("Annuler", func(): _session.undo())
	_redo_btn = _button("Rétablir", func(): _session.redo())
	row.add_child(_undo_btn)
	row.add_child(_redo_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_title = Label.new()
	_title.add_theme_color_override("font_color", EditorTheme.TITLE)
	row.add_child(_title)


func _build_tool_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(8, 56)
	panel.custom_minimum_size = Vector2(220, 0)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title := Label.new()
	title.text = "Outils"
	title.add_theme_color_override("font_color", EditorTheme.TITLE)
	col.add_child(title)
	var group := ButtonGroup.new()
	for entry in [[Tool.NAVIGATE, "Navigation"], [Tool.UNLOCK, "Débloquer un bloc"]]:
		var b := Button.new()
		b.text = entry[1]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = entry[0] == _tool
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var tool_id: int = entry[0]
		b.pressed.connect(func(): _set_tool(tool_id))
		col.add_child(b)
	var edge := CheckBox.new()
	edge.text = "Déplacement par les bords"
	edge.toggled.connect(func(on): _camera.edge_pan_enabled = on)
	col.add_child(edge)


func _build_status_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	_status = Label.new()
	bar.add_child(_status)


func _build_dialogs() -> void:
	_new_dialog = ConfirmationDialog.new()
	_new_dialog.title = "Nouveau monde"
	_new_dialog.ok_button_text = "Créer"
	_new_dialog.cancel_button_text = "Annuler"
	var form := VBoxContainer.new()
	form.add_child(_label("Nom"))
	_new_name = LineEdit.new()
	form.add_child(_new_name)
	form.add_child(_label("Graine"))
	_new_seed = LineEdit.new()
	_new_seed.placeholder_text = "vide = aléatoire"
	form.add_child(_new_seed)
	_new_dialog.add_child(form)
	_new_dialog.confirmed.connect(func(): _session.new_world(_new_name.text.strip_edges() if not _new_name.text.strip_edges().is_empty() else "Nouveau monde", _new_seed.text))
	add_child(_new_dialog)

	_load_dialog = ConfirmationDialog.new()
	_load_dialog.title = "Charger un monde"
	_load_dialog.ok_button_text = "Charger"
	_load_dialog.cancel_button_text = "Annuler"
	_load_list = ItemList.new()
	_load_list.custom_minimum_size = Vector2(360, 260)
	_load_list.item_activated.connect(func(_i): _load_dialog.hide(); _load_selected())
	_load_dialog.add_child(_load_list)
	_load_dialog.confirmed.connect(_load_selected)
	add_child(_load_dialog)

	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.title = "Modifications non sauvegardées"
	_confirm_dialog.dialog_text = "Des modifications ne sont pas sauvegardées. Continuer quand même ?"
	_confirm_dialog.ok_button_text = "Continuer"
	_confirm_dialog.cancel_button_text = "Annuler"
	_confirm_dialog.confirmed.connect(func(): _pending_action.call())
	add_child(_confirm_dialog)

	_message_dialog = AcceptDialog.new()
	_message_dialog.title = "Information"
	add_child(_message_dialog)


# --- Actions ------------------------------------------------------------------

## Quits, asking first if there are unsaved changes (window close button).
func request_quit() -> void:
	_guard_unsaved(func(): get_tree().quit())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()


func _guard_unsaved(action: Callable) -> void:
	if _session.is_dirty:
		_pending_action = action
		_confirm_dialog.popup_centered()
	else:
		action.call()


func _open_new_dialog() -> void:
	_new_name.text = "Nouveau monde"
	_new_seed.text = ""
	_new_dialog.popup_centered(Vector2i(380, 0))
	_new_name.grab_focus()
	_new_name.select_all()


func _open_load_dialog() -> void:
	_load_list.clear()
	for w in WorldSerializer.list_worlds(WorldSerializer.WORLDS_ROOT):
		_load_list.add_item(w)
	if _load_list.item_count > 0:
		_load_list.select(0)
	_load_dialog.popup_centered()


func _load_selected() -> void:
	var sel := _load_list.get_selected_items()
	if sel.is_empty():
		return
	var r := _session.load_world_dir(_load_list.get_item_text(sel[0]))
	if not r.error.is_empty():
		_show_message(r.error)
	elif not r.warnings.is_empty():
		_show_message("Monde chargé avec des avertissements :\n" + "\n".join(r.warnings))


func _save() -> void:
	var err := _session.save()
	if err == OK:
		_status_message = "Monde sauvegardé"
		_status_message_until = Time.get_ticks_msec() / 1000.0 + SAVED_MESSAGE_SECONDS
	else:
		_show_message("Échec de la sauvegarde (%s)." % error_string(err))


func _set_tool(t: int) -> void:
	_tool = t
	_world_view.set_hover_chunk(Vector2i.ZERO, false)


func _show_message(text: String) -> void:
	_message_dialog.dialog_text = text
	_message_dialog.popup_centered()


# --- Input & refresh ----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _tool == Tool.UNLOCK:
			_session.unlock_at(_world_view.get_global_mouse_position())
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.ctrl_pressed:
			match k.keycode:
				KEY_N: _guard_unsaved(_open_new_dialog)
				KEY_O: _guard_unsaved(_open_load_dialog)
				KEY_S: _save()
				KEY_Z:
					if k.shift_pressed: _session.redo()
					else: _session.undo()
				KEY_Y: _session.redo()
				_: return
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F9 and OS.is_debug_build():
			_session.execute(UnlockAllCommand.new(_session.world, GroundTypeRegistry.DEFAULT_GROUND_ID))
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _session == null:
		return
	var mouse := _world_view.get_global_mouse_position()
	var c := WorldData.chunk_coord_at(mouse)
	if _tool == Tool.UNLOCK:
		_world_view.set_hover_chunk(c, true)
	var now := Time.get_ticks_msec() / 1000.0
	var text := "x : %d   y : %d · bloc (%d, %d) · zoom %d %% · %d i/s" % [
		int(mouse.x), int(mouse.y), c.x, c.y, roundi(_camera.zoom.x * 100.0), Engine.get_frames_per_second()]
	if now < _status_message_until:
		text = _status_message + "   —   " + text
	_status.text = text


func _refresh() -> void:
	_title.text = _session.world.world_name + (" •" if _session.is_dirty else "")
	_undo_btn.disabled = not _session.history.can_undo()
	_redo_btn.disabled = not _session.history.can_redo()


func _button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_pressed)
	return b


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l
