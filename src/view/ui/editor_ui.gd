class_name EditorUI
extends Control
## Editing interface: menu, tools and their settings, status bar, dialogs. Delegates every change to WorldSession.

enum Tool { NAVIGATE, UNLOCK, PAINT, ERASE, FILL, SMOOTH, GENERATE, DECOR_PLACE, DECOR_BRUSH, SELECT, MANNEQUIN }
## The three views of the dock (ADR-0019 §3): the map, the race editor, the players (registry and sheet).
enum View { CARTE, RACES, JOUEURS }

const NOTICE_SECONDS := 4.0
const FILL_PROGRESS_DELAY := 0.3
const TOOL_PANEL_TOP := 12.0
const TOOL_PANEL_BOTTOM_MARGIN := 44.0 # status bar and a gap
const DOCK_BOTTOM := 36.0 # the dock's gap above the bottom edge (the status bar is under it)
const DOCK_ROOM := DOCK_BOTTOM + MenuDock.BUTTON_SIZE.y + 12.0 + 10.0 # what the dock takes at the bottom, and a gap
const UNDER_WORLD := TOOL_PANEL_TOP + ClockChip.HEIGHT + 10.0 # the right column starts under the world block
const UNDER_HUD := TOOL_PANEL_TOP + 64.0 + 10.0 # the left column (rail, races list) starts under the figures bar
const TOOL_LABELS := [[Tool.NAVIGATE, "Navigation"], [Tool.UNLOCK, "Débloquer un bloc"], [Tool.PAINT, "Pinceau"],
		[Tool.ERASE, "Gomme"], [Tool.FILL, "Remplissage"], [Tool.SMOOTH, "Adoucir"], [Tool.GENERATE, "Générer un bloc"],
		[Tool.DECOR_PLACE, "Poser un décor"], [Tool.DECOR_BRUSH, "Pinceau de décor"], [Tool.SELECT, "Sélection"],
		[Tool.MANNEQUIN, "Mannequin"]]

var _session: WorldSession
var _world_view: WorldView
var _camera: CameraController
var _tool := Tool.NAVIGATE
var _view := View.CARTE
## The view J and the registry's cross go back to.
var _prev_view := View.CARTE
var _dock: MenuDock
## Tests: the adventurer a click picks, instead of the one under the mouse (-1: none).
var _pick_override := -1
var _race_editor: RaceEditor
var _race_backdrop: ColorRect

var _status: Label
var _status_line: StatusLine # the same node as _status
## The world, top right: undo, redo, the name and its menu (ADR-0019 §3).
var _world_menu: WorldMenu
var _new_dialog: PaperDialog
var _new_name: LineEdit
var _new_seed: LineEdit
## The two template cards, Exemple then Vierge (index = WorldSession.Template).
var _new_template_cards: Array[Button] = []
var _load_dialog: PaperDialog
var _load_list: ItemList
var _confirm_dialog: PaperDialog
## Last save time of each world folder (unix seconds), read when the load window opens; set by the tests.
var _world_dates := {}
var _pending_action: Callable
var _status_message := ""
var _status_message_until := 0.0
var _tool_rail: ToolRail
## The layers panel is wanted open (the rail's Calques button); it shows in the Carte view without a sheet.
var _layers_open := true
const HUD_HEIGHT := 64.0 # the figures bar, above the rail
var _ground_ids := PackedStringArray()
var _ground_list: TileChoice # item 0 « Aucun sol », then _ground_ids
var _detail_checks: Array[CheckBox] = []
var _detail_ids := PackedStringArray() # detail id of each check, in the order of _detail_checks and _erase_checks
var _distribution: Segments
var _details_count: Label
var _unlock_segments: Segments
var _edge_switch: CheckButton
var _edge_box: Control
var _delete_selection_btn: Button
var _erase_ground: CheckBox
var _erase_checks: Array[CheckBox] = []
var _tool_panel: ToolSettings
var _tool_scroll: ScrollContainer
var _tool_col: VBoxContainer
var _layers_panel: LayersPanel
var _unlock_box: Control
var _ground_box: Control
var _size_box: Control
var _strength_box: Control
var _details_box: Control
var _erase_box: Control
var _threshold_box: Control
var _size_slider: HSlider
var _hardness_slider: HSlider
var _strength_slider: HSlider
var _threshold_slider: HSlider
var _progress_panel: GlassPanel
var _progress_bar: ProgressBar
var _progress_pct: Label
var _stroking := false
var _filling := false
var _fill_started := 0.0
## Decor (ADR-0015 §2).
const ROTATE_STEP := 15.0
const SCALE_STEP := 1.1
## A press released closer than this (screen pixels) is a click, not a rectangle.
const CLICK_SLOP := 4.0
var _decor_panel: DecorPanel
var _mannequin_panel: MannequinPanel
var _erase_decor: CheckBox
var _erase_decor_checks: Array[CheckBox] = []
var _erase_decor_ids := PackedStringArray()
var _selection_box: VBoxContainer
var _selection_label: Label
var _selection_buttons: Array[Control] = []
var _recolor: ColorPickerButton
var _ghost: DecorItem
var _decor_stroking := false
var _moving := false
var _rect_dragging := false
var _drag_start := Vector2.ZERO
var _drag_shift := false
var _bubbles: BubbleLayer
var _hud: HudBar
var _clock: ClockChip
## The messages of the interface (ADR-0019 §4), shown by the bell and the stack under the clock.
var notices := Notices.new()
var _bell: BellChip
var _notice_stack: NoticeStack
var _notice_box: CenterContainer
var _sim_settings: SimSettingsPanel
var _sheet: AdventurerSheet
var _registry: PlayerRegistry
var _registry_dim: ColorRect
## Dev mode (ADR-0018 §1): the debug tools exist only then. Read at setup(); tests may set it before.
var dev_mode := OS.is_debug_build()
var _debug_panel: DebugPanel
const SHEET_MARGIN := 12.0
const PICK_RADIUS := 10.0 # screen pixels around an adventurer's feet
const REGISTRY_DIM := Color(6 / 255.0, 9 / 255.0, 12 / 255.0, 0.35) # the map darkens behind the registry
const REGISTRY_GAP := 10.0 # between the figures bar and the registry


func setup(session: WorldSession, world_view: WorldView, camera: CameraController) -> void:
	_session = session
	_world_view = world_view
	_camera = camera
	theme = SimTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubbles = BubbleLayer.new() # first child: under every panel
	add_child(_bubbles)
	_bubbles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bubbles.bind(session, world_view.adventurers, camera)
	_build_tool_panel()
	_build_layers_panel()
	_build_status_bar()
	_build_sim_hud()
	_build_sheet()
	_build_registry()
	if dev_mode:
		_build_debug()
	_build_race_editor()
	_build_dock_and_world()
	_build_dialogs()
	get_tree().auto_accept_quit = false # closing goes through request_quit()
	_session.history.changed.connect(_refresh)
	_session.dirty_changed.connect(func(_d): _refresh())
	_session.world_replaced.connect(func(_w): _world_view.clear_mannequins(); _refresh())
	_session.notice.connect(func(text): _show_status(text, NOTICE_SECONDS))
	_world_view.notice.connect(func(text): _show_status(text, NOTICE_SECONDS))
	_session.selection_changed.connect(_on_selection_changed)
	_on_selection_changed()
	_refresh()
	if not _session.registry_errors.is_empty():
		notices.push(Notices.Kind.ERROR, "Définitions des types de sol invalides", _session.registry_errors)
	if not _session.registry.warnings.is_empty():
		notices.push(Notices.Kind.WARNING, "Avertissements sur les types de sol", _session.registry.warnings)


# --- Building -----------------------------------------------------------------

## Tests: lays the panels out as a frame would.
func _layout_for_test() -> void:
	_place_sim_hud()
	_place_registry()
	_fit_tool_panel()


## The dock of the views at the bottom centre, the world (undo, redo, name and menu) at the top right.
func _build_dock_and_world() -> void:
	_dock = MenuDock.new(dev_mode)
	_dock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dock.offset_bottom = -DOCK_BOTTOM
	add_child(_dock)
	_dock.view_requested.connect(func(v): set_view(_prev_view if v == View.JOUEURS and _view == View.JOUEURS else v))
	_dock.debug_toggled.connect(func(): toggle_debug())
	_world_menu = WorldMenu.new(_session)
	_world_menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_world_menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_world_menu.offset_right = -12.0
	_world_menu.offset_top = TOOL_PANEL_TOP
	_world_menu.new_requested.connect(func(): _guard_unsaved(_open_new_dialog))
	_world_menu.load_requested.connect(func(): _guard_unsaved(_open_load_dialog))
	_world_menu.save_requested.connect(_save)
	add_child(_world_menu)


func dock() -> MenuDock:
	return _dock


func _build_tool_panel() -> void:
	_tool_rail = ToolRail.new()
	_tool_rail.position = Vector2(12, UNDER_HUD)
	add_child(_tool_rail)
	_tool_rail.tool_picked.connect(_set_tool)
	_tool_rail.layers_toggled.connect(func(on):
		_layers_open = on
		_layers_panel.visible = on and _view == View.CARTE and not _sheet.visible)
	var panel := ToolSettings.new()
	panel.position = Vector2(_tool_rail.position.x + ToolRail.WIDTH + 10.0, _tool_rail.position.y)
	add_child(panel)
	_tool_panel = panel
	# Scrolls when the window is too short for the settings of the selected tool (see _fit_tool_panel).
	_tool_scroll = panel.scroll()
	_tool_col = panel.content
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_tool_panel)
	_build_settings(panel.content)
	_set_tool(_tool)


## Layers panel, on the right under the top bar.
func _build_layers_panel() -> void:
	_layers_panel = LayersPanel.new()
	_layers_panel.theme = theme
	_layers_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_layers_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_layers_panel)
	_layers_panel.setup(_session)
	_layers_panel.offset_top = UNDER_WORLD
	_layers_panel.offset_right = -8
	_layers_panel.offset_left = -8 - _layers_panel.custom_minimum_size.x


## Tool settings, shown according to the selected tool.
func _build_settings(col: VBoxContainer) -> void:
	# Unlock: blank or generated.
	# Navigation: moving by the edges.
	_edge_switch = CheckButton.new()
	_edge_switch.text = "Déplacement par les bords"
	_edge_switch.focus_mode = Control.FOCUS_NONE
	_edge_switch.toggled.connect(func(on): _camera.edge_pan_enabled = on)
	_edge_box = _edge_switch
	col.add_child(_edge_switch)
	# Unlock: blank or generated.
	var unlock := VBoxContainer.new()
	unlock.add_child(_label("Un bloc débloqué s'ouvre"))
	var modes := [WorldSession.UnlockMode.VIERGE, WorldSession.UnlockMode.GENERE]
	_unlock_segments = Segments.new(PackedStringArray(["Vierge", "Généré"]))
	_unlock_segments.selected = modes.find(_session.unlock_mode)
	_unlock_segments.changed.connect(func(i): _session.unlock_mode = modes[i])
	unlock.add_child(_unlock_segments)
	_unlock_box = unlock
	col.add_child(unlock)
	# Ground type, sorted by priority, without the blank play space; « Aucun sol » paints details only.
	var ground := VBoxContainer.new()
	_ground_list = TileChoice.new("Sol")
	_ground_list.add_item("Aucun sol", -1, Color(0, 0, 0, 0))
	for id in _session.registry.ids():
		if id == GroundTypeRegistry.DEFAULT_GROUND_ID:
			continue
		_ground_ids.append(id)
		_ground_list.add_item(_session.registry.get_def(id).display_name, -1, _session.registry.color_of(id))
	_ground_list.select(1 if _ground_ids.size() > 0 else 0)
	ground.add_child(_ground_list)
	_ground_box = ground
	col.add_child(ground)
	# Details to paint (brush and fill), grouped by family.
	var details := VBoxContainer.new()
	var details_head := HBoxContainer.new()
	var details_title := _label("Détails")
	details_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_head.add_child(details_title)
	_details_count = _label("aucun")
	_details_count.add_theme_color_override("font_color", SimTheme.FROST_2)
	details_head.add_child(_details_count)
	details.add_child(details_head)
	details.add_child(_detail_list(_detail_checks, false))
	for c in _detail_checks:
		c.toggled.connect(func(_on): _count_details())
	details.add_child(_label("Répartition"))
	_distribution = Segments.new(PackedStringArray(["Naturelle", "Uniforme"]))
	details.add_child(_distribution)
	_details_box = details
	col.add_child(details)
	# Eraser: what it removes.
	var erase := VBoxContainer.new()
	erase.add_child(_label("Effacer"))
	_erase_ground = CheckBox.new()
	_erase_ground.text = "Sol"
	_erase_ground.button_pressed = true
	erase.add_child(_erase_ground)
	erase.add_child(_detail_list(_erase_checks, true))
	_erase_decor = CheckBox.new()
	_erase_decor.text = "Décors"
	_erase_decor.button_pressed = true
	erase.add_child(_erase_decor)
	erase.add_child(_decor_type_list())
	_erase_box = erase
	col.add_child(erase)
	# Decor: place and brush (ADR-0015 §2).
	_decor_panel = DecorPanel.new()
	_decor_panel.setup(_session.decor_registry, _slider_row)
	_decor_panel.changed.connect(func(): _ghost = null)
	col.add_child(_decor_panel)
	# Mannequins of the races (ADR-0016 §4).
	_mannequin_panel = MannequinPanel.new()
	_mannequin_panel.setup(_session)
	_mannequin_panel.clear_button().pressed.connect(func(): _world_view.clear_mannequins())
	col.add_child(_mannequin_panel)
	# Selection.
	_selection_box = VBoxContainer.new()
	_selection_label = _label("")
	_selection_box.add_child(_selection_label)
	var turn := GridContainer.new()
	turn.columns = 2
	for entry in [["−15°", "rotate-ccw", "Tourner (Maj+R)", func(): _session.rotate_selection(-ROTATE_STEP)],
			["+15°", "rotate-cw", "Tourner (R)", func(): _session.rotate_selection(ROTATE_STEP)],
			["Réduire", "minus", "Réduire (−)", func(): _session.scale_selection(1.0 / SCALE_STEP)],
			["Agrandir", "plus", "Agrandir (+)", func(): _session.scale_selection(SCALE_STEP)]]:
		var b := _button(entry[0], entry[3])
		b.icon = Icons.texture(entry[1], 16.0)
		b.tooltip_text = entry[2]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		turn.add_child(b)
	_selection_box.add_child(turn)
	_recolor = ColorPickerButton.new()
	_recolor.text = "Recolorer"
	_recolor.edit_alpha = false
	_recolor.color = Color("#a0522d")
	_recolor.popup_closed.connect(func(): _session.recolor_selection(_recolor.color, false))
	_selection_box.add_child(_recolor)
	_selection_box.add_child(_button("Couleur naturelle", func(): _session.recolor_selection(Color.WHITE, true)))
	_delete_selection_btn = _button("Supprimer la sélection", func(): _session.delete_selection())
	_delete_selection_btn.tooltip_text = "Supprimer la sélection (Suppr)"
	_style_danger(_delete_selection_btn)
	_selection_box.add_child(_delete_selection_btn)
	for n in _selection_box.find_children("*", "BaseButton", true, false):
		_selection_buttons.append(n)
	col.add_child(_selection_box)
	# Brush.
	var brush := VBoxContainer.new()
	_size_slider = _slider_row(brush, "Taille", GroundBrush.MIN_DIAMETER, GroundBrush.MAX_DIAMETER, 96.0, "")
	_hardness_slider = _slider_row(brush, "Dureté", 0.0, 100.0, 30.0, " %")
	_size_box = brush
	col.add_child(brush)
	var strength := VBoxContainer.new()
	_strength_slider = _slider_row(strength, "Force", 5.0, 100.0, 45.0, " %")
	_strength_box = strength
	col.add_child(strength)
	# Fill.
	var fill := VBoxContainer.new()
	_threshold_slider = _slider_row(fill, "Seuil", 5.0, 95.0, 50.0, " %")
	_threshold_box = fill
	col.add_child(fill)


func _slider_row(parent: Control, text: String, min_v: float, max_v: float, value: float, suffix: String) -> HSlider:
	var head := HBoxContainer.new()
	var name_label := _label(text)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := _label("")
	value_label.add_theme_color_override("font_color", SimTheme.FROST_3)
	head.add_child(value_label)
	parent.add_child(head)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 1.0
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v): value_label.text = "%d%s" % [int(v), suffix])
	value_label.text = "%d%s" % [int(value), suffix]
	parent.add_child(slider)
	return slider


static func _swatch(color: Color) -> ImageTexture:
	var img := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)


func _update_settings_visibility() -> void:
	_edge_box.visible = _tool == Tool.NAVIGATE
	_unlock_box.visible = _tool == Tool.UNLOCK
	var paint_or_fill := _tool == Tool.PAINT or _tool == Tool.FILL
	_ground_box.visible = paint_or_fill
	_details_box.visible = paint_or_fill
	_erase_box.visible = _tool == Tool.ERASE
	_size_box.visible = _tool == Tool.PAINT or _tool == Tool.ERASE or _tool == Tool.SMOOTH
	_strength_box.visible = _size_box.visible or _tool == Tool.FILL
	_threshold_box.visible = _tool == Tool.FILL
	_decor_panel.visible = _tool == Tool.DECOR_PLACE or _tool == Tool.DECOR_BRUSH
	_decor_panel.brush_box.visible = _tool == Tool.DECOR_BRUSH
	_selection_box.visible = _tool == Tool.SELECT
	_mannequin_panel.visible = _tool == Tool.MANNEQUIN
	# « Aucun sol » is for the brush only.
	_ground_list.set_item_disabled(0, _tool == Tool.FILL)
	if _tool == Tool.FILL and _ground_list.selected == 0 and _ground_list.item_count > 1:
		_ground_list.select(1)
	_fit_tool_panel.call_deferred()


## Height of the tool panel's scrolling area: its content, at most the room between the top bar and the status
## bar (never under 120 px).
static func tool_panel_height(content: float, viewport_height: float) -> float:
	return minf(content, maxf(viewport_height - TOOL_PANEL_TOP - TOOL_PANEL_BOTTOM_MARGIN - 16.0, 120.0))


## The tool panel takes the height of its content, at most the space between the top bar and the status bar.
func _fit_tool_panel() -> void:
	if _tool_col == null or not is_inside_tree():
		return
	var content := _tool_col.get_combined_minimum_size()
	var room := get_viewport_rect().size.y - _tool_panel.position.y + TOOL_PANEL_TOP - 110.0 # title and help above
	_tool_scroll.custom_minimum_size = Vector2(content.x + 12.0, tool_panel_height(content.y, room))
	_tool_panel.reset_size()


func _tool_names() -> Array:
	var out := []
	for entry in TOOL_LABELS:
		out.append(entry[1])
	return out


## A filled red-brick button (deleting).
static func _style_danger(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = SimTheme.BRICK.lightened(0.1 if state == "hover" else 0.0)
		s.set_corner_radius_all(12)
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		b.add_theme_stylebox_override(state, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, SimTheme.PAPER)


func _count_details() -> void:
	var n := _detail_checks.filter(func(c): return c.button_pressed).size()
	_details_count.text = "aucun" if n == 0 else ("1 choisi" if n == 1 else "%d choisis" % n)


## The race editor, full screen between the top bar and the status bar, shown by the « Races » tab.
## The figures bar right of the tools, the clock in the middle, both just under the top bar (Carte tab only).
func _build_sim_hud() -> void:
	_hud = HudBar.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	add_child(_hud)
	_hud.bind(_session)
	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 6)
	clock_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	clock_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	clock_row.position.y = TOOL_PANEL_TOP
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clock_row)
	_clock = ClockChip.new()
	clock_row.add_child(_clock)
	_clock.bind(_session)
	_bell = BellChip.new(notices)
	clock_row.add_child(_bell)
	_notice_box = CenterContainer.new()
	_notice_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice_box.position.y = TOOL_PANEL_TOP + 48.0
	_notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notice_box)
	_notice_stack = NoticeStack.new(notices)
	_notice_box.add_child(_notice_stack)
	_bell.pressed.connect(func():
		_sim_settings.visible = false
		_notice_box.visible = true
		_notice_stack.expanded = not _notice_stack.expanded)
	_sim_settings = SimSettingsPanel.new()
	_sim_settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_sim_settings.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sim_settings.position.y = TOOL_PANEL_TOP + 48.0
	_sim_settings.visible = false
	add_child(_sim_settings)
	_sim_settings.bind(_session)
	_clock.settings_requested.connect(func():
		_sim_settings.refresh()
		_sim_settings.visible = not _sim_settings.visible
		_notice_stack.expanded = false
		_notice_box.visible = not _sim_settings.visible) # the stack hides behind the settings
	_session.world_replaced.connect(func(_w): _sim_settings.refresh(); _hud.refresh())
	_place_sim_hud()


## The adventurer's sheet: a column on the right, over the layers panel while it is open.
func _build_sheet() -> void:
	_sheet = AdventurerSheet.new()
	_sheet.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_sheet.offset_left = -SHEET_MARGIN - AdventurerSheet.WIDTH
	_sheet.offset_right = -SHEET_MARGIN
	_sheet.offset_top = UNDER_WORLD
	_sheet.offset_bottom = -DOCK_ROOM
	add_child(_sheet)
	_sheet.bind(_session, _world_view.character_atlas())
	_sheet.opened.connect(func(id):
		_layers_panel.visible = false # the sheet takes the right column
		_camera.stop_follow()
		if _world_view.adventurers != null:
			_world_view.adventurers.selected = id)
	_sheet.closed.connect(func():
		_layers_panel.visible = _view == View.CARTE and _layers_open
		_camera.stop_follow()
		if _world_view.adventurers != null:
			_world_view.adventurers.selected = -1)
	_sheet.locate_pressed.connect(func(id):
		_camera.follow(_sheet.locate_target())
		_sheet.set_following(true)
		_bubbles.followed = id)
	_camera.follow_stopped.connect(func():
		_sheet.set_following(false)
		_bubbles.followed = -1)


## The players' registry on the left, the map darkened behind it; the tools step aside while it is open.
func _build_registry() -> void:
	_registry_dim = ColorRect.new()
	_registry_dim.color = REGISTRY_DIM
	_registry_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_registry_dim.visible = false
	add_child(_registry_dim)
	_registry_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(_registry_dim, _bubbles.get_index() + 1) # over the map and its bubbles, under every panel
	_registry = PlayerRegistry.new()
	_registry.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(_registry)
	_registry.bind(_session, _world_view.character_atlas())
	_registry.row_clicked.connect(open_sheet)
	_registry.visibility_changed.connect(func():
		if not _registry.visible and _view == View.JOUEURS:
			set_view(_prev_view)) # the registry's cross closes the view
	_sheet.opened.connect(_registry.set_highlight)
	_sheet.closed.connect(func(): _registry.set_highlight(-1))


## Opens the Joueurs view, or closes it back to the previous view (J, the dock's « Joueurs »).
func toggle_registry() -> void:
	set_view(_prev_view if _view == View.JOUEURS else View.JOUEURS)


func registry() -> PlayerRegistry:
	return _registry


## The debug panel (dev mode only, ADR-0018 §4): at the bottom, just left of the right column (layers, sheet), over the
## status bar; its actions come from DebugActions.
func _build_debug() -> void:
	_debug_panel = DebugPanel.new()
	_debug_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_debug_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_debug_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_debug_panel.offset_right = -2.0 * SHEET_MARGIN - AdventurerSheet.WIDTH
	_debug_panel.offset_left = _debug_panel.offset_right - DebugPanel.WIDTH
	_debug_panel.offset_bottom = -TOOL_PANEL_BOTTOM_MARGIN
	_debug_panel.offset_top = -TOOL_PANEL_BOTTOM_MARGIN
	_debug_panel.visible = false
	add_child(_debug_panel)
	DebugActions.register(_debug_panel, _session)
	_debug_panel.visibility_changed.connect(func(): _dock.set_debug_on(_debug_panel.visible))


## Opens or closes the debug panel (the « Debug » button); it opens on the map.
func toggle_debug() -> void:
	if _debug_panel == null:
		return
	if not _debug_panel.visible and _view == View.RACES:
		set_view(View.CARTE)
		if _view == View.RACES:
			_dock.set_debug_on(false)
			return
	_debug_panel.visible = not _debug_panel.visible


func debug_button() -> Button:
	return _dock.debug_button()


func debug_panel() -> DebugPanel:
	return _debug_panel


## Under the figures bar, from the tools' left edge to the sheet's column, down to the status bar.
func _place_registry() -> void:
	var top := _hud.position.y + _hud.size.y + REGISTRY_GAP
	_registry.position = Vector2(12.0, top)
	_registry.size = Vector2(minf(PlayerRegistry.MAX_WIDTH, size.x - PlayerRegistry.SIDE_ROOM),
		maxf(0.0, size.y - DOCK_ROOM - top))


## Opens an adventurer's sheet, in the Joueurs view.
func open_sheet(id: int) -> void:
	if _view != View.JOUEURS:
		set_view(View.JOUEURS)
		if _view != View.JOUEURS:
			return
	_sheet.open(id)


func sheet() -> AdventurerSheet:
	return _sheet


## The figures bar follows the right edge of the tool panel.
func _place_sim_hud() -> void:
	_hud.position = Vector2(12.0, TOOL_PANEL_TOP)


func _build_race_editor() -> void:
	_race_backdrop = ColorRect.new() # the night behind the Races view, under every panel
	_race_backdrop.color = SimTheme.NIGHT
	_race_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_race_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_race_backdrop.visible = false
	add_child(_race_backdrop)
	move_child(_race_backdrop, 1)
	_race_editor = RaceEditor.new()
	_race_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_race_editor.offset_top = UNDER_HUD
	_race_editor.offset_bottom = -DOCK_ROOM
	_race_editor.offset_left = 12.0
	_race_editor.offset_right = -12.0
	_race_editor.visible = false
	add_child(_race_editor)
	_race_editor.setup(_session, _world_view.character_atlas())


## Shows a view of the dock (ADR-0019 §3). Ignored while a fill or a load is running.
## - Carte: the map, its tools and layers; no sheet.
## - Races: the race editor in place of the map.
## - Joueurs: the map darkened, the registry on the left and the sheet on the right; the tools and layers step aside.
func set_view(v: int) -> void:
	if _session.is_busy():
		_dock.set_current(_view)
		return
	if v == View.JOUEURS and _view != View.JOUEURS:
		_prev_view = _view
	_view = v
	_dock.set_current(v)
	var races := v == View.RACES
	var players := v == View.JOUEURS
	_race_editor.visible = races
	_race_backdrop.visible = races
	_status_line.visible = v == View.CARTE
	_tool_rail.visible = v == View.CARTE
	_tool_panel.set_shown(v == View.CARTE)
	_layers_panel.visible = v == View.CARTE and _layers_open
	_registry_dim.visible = players
	if _registry.visible != players:
		_registry.visible = players
	if not players:
		_sheet.close()
	if races:
		_sim_settings.visible = false
		if _debug_panel != null:
			_debug_panel.visible = false
	_world_view.visible = not races
	_camera.set_process_unhandled_input(not races)
	_camera.set_process(not races)
	if v != View.CARTE:
		_world_view.set_mannequin_ghost(Vector2.ZERO, -1, false)
		_world_view.set_brush_cursor(Vector2.ZERO, 0.0, false)
		_world_view.set_hover_chunk(Vector2i.ZERO, false)


func current_view() -> int:
	return _view


## The status line, bare text bottom right, in the Carte view only.
func _build_status_bar() -> void:
	_status_line = StatusLine.new()
	add_child(_status_line)
	_status = _status_line


func _build_dialogs() -> void:
	_new_dialog = PaperDialog.new("Nouveau monde")
	var form := _new_dialog.content
	form.add_child(_label("Nom"))
	_new_name = LineEdit.new()
	form.add_child(_new_name)
	form.add_child(_label("Graine"))
	_new_seed = LineEdit.new()
	_new_seed.placeholder_text = "vide : une graine au hasard"
	form.add_child(_new_seed)
	form.add_child(_label("Modèle"))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	form.add_child(cards)
	var group := ButtonGroup.new()
	for t in [["Exemple", "quelques calques et une petite carte"], ["Vierge", "aucun calque, tout est à faire"]]:
		var c := _template_card(t[0], t[1])
		c.button_group = group
		cards.add_child(c)
		_new_template_cards.append(c)
	_new_dialog.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	_new_dialog.add_button("Créer le monde", PaperDialog.ButtonKind.PRIMARY, _create_world)
	add_child(_new_dialog)

	_load_dialog = PaperDialog.new("Charger un monde")
	_load_list = ItemList.new()
	_load_list.custom_minimum_size = Vector2(380, 260)
	_load_list.item_activated.connect(func(i): _load_list.select(i); _load_dialog.close(); _load_selected())
	_load_dialog.content.add_child(_load_list)
	_load_dialog.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	_load_dialog.add_button("Charger", PaperDialog.ButtonKind.PRIMARY, _load_selected)
	add_child(_load_dialog)

	_confirm_dialog = PaperDialog.new("Modifications non sauvegardées")
	_confirm_dialog.text = "Des modifications ne sont pas sauvegardées. Continuer quand même ?"
	_confirm_dialog.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	_confirm_dialog.add_button("Continuer", PaperDialog.ButtonKind.PRIMARY, func(): _pending_action.call())
	add_child(_confirm_dialog)

	_progress_panel = GlassPanel.new(16)
	_progress_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_progress_panel.custom_minimum_size = Vector2(340, 0)
	_progress_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_progress_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	box.add_child(head)
	var what := _label("Remplissage en cours…")
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(what)
	_progress_pct = _label("0 %")
	_progress_pct.add_theme_color_override("font_color", SimTheme.FROST_2)
	head.add_child(_progress_pct)
	_progress_bar = ProgressBar.new()
	_progress_bar.max_value = 1.0
	_progress_bar.step = 0.001
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size.y = 6
	box.add_child(_progress_bar)
	var cancel := _button("Annuler", _cancel_fill)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(cancel)
	_progress_panel.add_child(box)
	_progress_panel.visible = false
	add_child(_progress_panel)


## A template card of « Nouveau monde »: its name and a line saying what it holds; ink when chosen.
func _template_card(title: String, line: String) -> Button:
	var c := Button.new()
	c.toggle_mode = true
	c.text = title + "
" + line
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(0, 64)
	c.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var on: bool = (state as String).contains("pressed")
		var b := StyleBoxFlat.new()
		b.bg_color = SimTheme.INK if on else Color(SimTheme.INK, 0.04 if state == "normal" else 0.08)
		b.set_border_width_all(1)
		b.border_color = Color(SimTheme.INK, 0.9 if on else 0.16)
		b.set_corner_radius_all(12)
		b.set_content_margin_all(12)
		b.anti_aliasing = true
		c.add_theme_stylebox_override(state, b)
	for col in ["font_color", "font_hover_color"]:
		c.add_theme_color_override(col, SimTheme.INK)
	for col in ["font_pressed_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(col, SimTheme.PAPER)
	return c


## The bar and the percentage of the fill in progress.
func _show_progress(p: float) -> void:
	_progress_bar.value = p
	_progress_pct.text = "%d %%" % roundi(p * 100.0)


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
		_confirm_dialog.open()
	else:
		action.call()


func _open_new_dialog() -> void:
	_new_name.text = "Nouveau monde"
	_new_seed.text = ""
	_new_template_cards[0].button_pressed = true
	_new_dialog.open()
	_new_name.grab_focus()
	_new_name.select_all()


func _create_world() -> void:
	var n := _new_name.text.strip_edges()
	_session.new_world(n if not n.is_empty() else "Nouveau monde", _new_seed.text,
			WorldSession.Template.VIERGE if _new_template_cards[1].button_pressed else WorldSession.Template.EXEMPLE)


func _open_load_dialog() -> void:
	_load_list.clear()
	var root := _session.worlds_root()
	var worlds := Array(WorldSerializer.list_worlds(root))
	for w: String in worlds:
		if not _world_dates.has(w):
			_world_dates[w] = FileAccess.get_modified_time(root.path_join(w).path_join(WorldSerializer.WORLD_FILE))
	worlds.sort_custom(func(a, b): return _world_dates[a] > _world_dates[b]) # the most recent first
	for w: String in worlds:
		var when := Time.get_datetime_string_from_unix_time(_world_dates[w] + _utc_offset_seconds(), true)
		var i := _load_list.add_item("%s    ·    %s/%s/%s %s" % [w, when.substr(8, 2), when.substr(5, 2), when.substr(0, 4),
				when.substr(11, 5)])
		_load_list.set_item_metadata(i, w)
	if _load_list.item_count > 0:
		_load_list.select(0)
	_load_dialog.open()


static func _utc_offset_seconds() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


func _load_selected() -> void:
	var sel := _load_list.get_selected_items()
	if sel.is_empty():
		return
	_report_load(_session.load_world_dir(_load_list.get_item_metadata(sel[0])))


## One message for a load: an error, a warning with the list of warnings as details, or a success.
func _report_load(r: WorldLoadResult) -> void:
	if not r.error.is_empty():
		notices.push(Notices.Kind.ERROR, r.error)
	elif not r.warnings.is_empty():
		notices.push(Notices.Kind.WARNING, "Monde chargé avec %d avertissement%s" % [r.warnings.size(),
				"s" if r.warnings.size() > 1 else ""], r.warnings)
	else:
		notices.push(Notices.Kind.SUCCESS, "Monde chargé")


func _save() -> void:
	if _session.is_busy():
		return
	var err := _session.save()
	if err == OK:
		_world_menu.mark_saved()
		notices.push(Notices.Kind.SUCCESS, "Monde sauvegardé")
	else:
		notices.push(Notices.Kind.ERROR, "Échec de la sauvegarde (%s)" % error_string(err))


func _set_tool(t: int) -> void:
	_tool = t
	_world_view.set_hover_chunk(Vector2i.ZERO, false)
	_world_view.set_brush_cursor(Vector2.ZERO, 0.0, false)
	_world_view.set_mannequin_ghost(Vector2.ZERO, -1, false)
	_world_view.set_decor_ghost(null)
	_world_view.set_selection_rect(Rect2(), false)
	_ghost = null
	if _tool_rail != null:
		_tool_rail.set_tool(t)
		_tool_panel.show_tool(t, TOOL_LABELS.filter(func(e): return e[0] == t)[0][1])
	_update_settings_visibility()


## G key: reference grid over all the terrain, or only on blank play space.
func _toggle_grid() -> void:
	_world_view.set_grid_everywhere(not _world_view.grid_everywhere)


func _show_status(text: String, seconds: float) -> void:
	_status_message = text
	_status_message_until = Time.get_ticks_msec() / 1000.0 + seconds


## Selected ground type, "" for « Aucun sol ».
func _selected_ground() -> String:
	var i := _ground_list.selected - 1
	if i < 0:
		return "" if _tool != Tool.FILL or _ground_ids.is_empty() else _ground_ids[0]
	return _ground_ids[i] if i < _ground_ids.size() else ""


## Current brush settings for the selected tool.
func brush_settings() -> BrushSettings:
	var mode := GroundBrush.Mode.SMOOTH if _tool == Tool.SMOOTH else GroundBrush.Mode.PAINT
	var id := ""
	if _tool == Tool.PAINT or _tool == Tool.FILL:
		id = _selected_ground()
	elif _tool == Tool.ERASE:
		id = ChunkData.TRANSPARENT
	var b := BrushSettings.of(mode, id, _size_slider.value, _hardness_slider.value / 100.0, _strength_slider.value / 100.0)
	if _tool == Tool.PAINT or _tool == Tool.FILL:
		for i in _detail_checks.size():
			if _detail_checks[i].button_pressed:
				b.detail_ids.append(_detail_ids[i])
		b.regular = _distribution.selected == 1
	elif _tool == Tool.ERASE:
		b.erase_ground = _erase_ground.button_pressed
		for i in _erase_checks.size():
			if _erase_checks[i].button_pressed:
				b.erase_ids.append(_detail_ids[i])
		b.erase_decor = _erase_decor.button_pressed
		for i in _erase_decor_checks.size():
			if _erase_decor_checks[i].button_pressed:
				b.erase_decor_ids.append(_erase_decor_ids[i])
	return b


## Current settings of the decor tools: the checked types, their colours and proportions (ADR-0015 §2).
func decor_settings() -> DecorSettings:
	return _decor_panel.settings()


## Place tool: puts the ghost at pos, then a new element will be drawn. Without a checked type, says so.
func _place_decor(pos: Vector2) -> bool:
	if _ghost == null:
		_ghost = _session.next_decor(decor_settings())
		if _ghost == null:
			return false
	if not _session.place_decor(_ghost, pos):
		return false
	_ghost = null
	return true


func _begin_decor_stroke(pos: Vector2) -> void:
	_session.begin_decor_stroke(decor_settings())
	if _session.is_busy():
		_decor_stroking = true
		_session.decor_stroke_to(pos)
		_refresh()


func _end_decor_stroke() -> void:
	_decor_stroking = false
	_session.end_decor_stroke()
	_refresh()


## Selection tool press: on a selected element (or an unselected one, which gets selected) starts a move;
## elsewhere, or with Shift, starts a rectangle (a click when released in place).
func _begin_select(pos: Vector2, shift: bool) -> void:
	_drag_start = pos
	_drag_shift = shift
	var layer := _session.active_layer()
	var id := layer.decor.pick(pos, _session.decor_registry) if layer != null else -1
	if not shift and id >= 0:
		if not _session.selection.has(id):
			_session.select_at(pos, false)
		_session.begin_move()
		_moving = _session.is_busy()
		return
	_rect_dragging = true


func _end_select(pos: Vector2) -> void:
	if _moving:
		_moving = false
		_session.preview_move(pos - _drag_start)
		_session.end_move()
		_refresh()
	elif _rect_dragging:
		_rect_dragging = false
		_world_view.set_selection_rect(Rect2(), false)
		var slop := CLICK_SLOP / maxf(_camera.zoom.x, 0.001)
		if pos.distance_to(_drag_start) <= slop:
			_session.select_at(_drag_start, _drag_shift)
		else:
			_session.select_rect(Rect2(_drag_start, pos - _drag_start), _drag_shift)


func _on_selection_changed() -> void:
	var n := _session.selection.size()
	_selection_label.text = "Aucune sélection" if n == 0 else ("%d sélectionné" % n if n == 1 else "%d sélectionnés" % n)
	for b in _selection_buttons:
		(b as BaseButton).disabled = n == 0
	_world_view.set_decor_selection(_session.active_layer_id, _session.selection)


## Selection tool keys: Échap, Suppr, R / Maj+R, + / −. True when handled.
func _selection_key(k: InputEventKey) -> bool:
	match k.keycode:
		KEY_ESCAPE: _session.clear_selection()
		KEY_DELETE: _session.delete_selection()
		KEY_R: _session.rotate_selection(-ROTATE_STEP if k.shift_pressed else ROTATE_STEP)
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: _session.scale_selection(SCALE_STEP)
		KEY_MINUS, KEY_KP_SUBTRACT: _session.scale_selection(1.0 / SCALE_STEP)
		_: return false
	return true


func _begin_stroke(pos: Vector2) -> void:
	_session.begin_stroke(brush_settings())
	if _session.is_busy():
		_stroking = true
		_session.stroke_to(pos)
		_refresh()


func _end_stroke() -> void:
	_stroking = false
	_session.end_stroke()
	_refresh()


func _start_fill(pos: Vector2) -> void:
	_session.start_fill(pos, brush_settings(), _threshold_slider.value / 100.0)
	if _session.is_busy():
		_filling = true
		_fill_started = Time.get_ticks_msec() / 1000.0
		_refresh()


func _cancel_fill() -> void:
	_session.cancel_fill()
	_end_fill()


func _end_fill() -> void:
	_filling = false
	_progress_panel.visible = false
	_refresh()



# --- Input & refresh ----------------------------------------------------------

## While a stroke is in progress, mouse moves and the release are followed even over the panels.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE \
			and not _typing():
		_session.toggle_pause()
		_clock.refresh()
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if _decor_stroking or _moving or _rect_dragging:
		var pos := _world_view.get_global_mouse_position()
		var release: bool = event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if _decor_stroking and (event is InputEventMouseMotion or release):
			_session.decor_stroke_to(pos)
			if release:
				_end_decor_stroke()
		elif release:
			_end_select(pos)
		elif event is InputEventMouseMotion and _moving:
			_session.preview_move(pos - _drag_start)
		elif event is InputEventMouseMotion:
			_world_view.set_selection_rect(Rect2(_drag_start, pos - _drag_start), true)
		return
	if not _stroking:
		return
	if event is InputEventMouseMotion:
		_session.stroke_to(_world_view.get_global_mouse_position())
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_session.stroke_to(_world_view.get_global_mouse_position())
		_end_stroke()


## The adventurer under pos (or the one a test chose), -1 if none.
func _pick_adventurer(pos: Vector2) -> int:
	if _pick_override >= 0:
		return _pick_override
	if _world_view.adventurers == null:
		return -1
	return _world_view.adventurers.pick(pos, PICK_RADIUS / _camera.zoom.x)


## R turns the selected decors (Sélection tool, map view) rather than opening the races.
func _rotating_selection() -> bool:
	return _view == View.CARTE and _tool == Tool.SELECT and not _session.selection.is_empty()


func _handled() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


## True while a text field has the keyboard (Space then types a space).
func _typing() -> bool:
	if not is_inside_tree():
		return false
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _session.is_busy() or _view == View.RACES:
			return
		var pos := _world_view.get_global_mouse_position()
		if _view == View.JOUEURS: # the tools step aside: a click picks an adventurer
			var id := _pick_adventurer(pos)
			if id < 0:
				return # a click in the void leaves the sheet open
			_sheet.open(id)
			get_viewport().set_input_as_handled()
			return
		match _tool:
			Tool.UNLOCK: _session.unlock_at(pos)
			Tool.PAINT, Tool.ERASE, Tool.SMOOTH: _begin_stroke(pos)
			Tool.FILL: _start_fill(pos)
			Tool.GENERATE: _session.generate_at(pos)
			Tool.DECOR_PLACE: _place_decor(pos)
			Tool.DECOR_BRUSH: _begin_decor_stroke(pos)
			Tool.SELECT: _begin_select(pos, (event as InputEventMouseButton).shift_pressed)
			Tool.MANNEQUIN: _world_view.place_mannequin(pos, _mannequin_panel.race_id(), _mannequin_panel.crowd())
			_: return # Navigation: the camera drags; the map view opens no sheet (spec « Les aventuriers dans la vue Carte »)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_G \
			and not (event as InputEventKey).ctrl_pressed and not get_viewport().gui_get_focus_owner() is LineEdit:
		_toggle_grid()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		var plain := not k.ctrl_pressed and not k.alt_pressed and not _typing()
		# Escape, in order: a window and the world menu close themselves first (their _input), then the list of
		# messages, the sheet, the Joueurs view (back to the previous view), and last the decor selection.
		if k.keycode == KEY_ESCAPE and _notice_stack.expanded:
			_notice_stack.expanded = false
			_handled()
		elif k.keycode == KEY_ESCAPE and _sheet.visible:
			_sheet.close()
			_handled()
		elif k.keycode == KEY_ESCAPE and _view == View.JOUEURS:
			set_view(_prev_view)
			_handled()
		elif k.keycode == KEY_J and plain:
			toggle_registry()
			_handled()
		elif k.keycode == KEY_C and plain:
			set_view(View.CARTE)
			_handled()
		elif k.keycode == KEY_R and plain and not _rotating_selection():
			set_view(View.RACES)
			_handled()
		elif k.ctrl_pressed:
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
		elif _tool == Tool.SELECT and not _session.is_busy() and _selection_key(k):
			if is_inside_tree():
				get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F9 and dev_mode:
			_session.execute(UnlockAllCommand.new(_session.world))
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _session == null:
		return
	_place_sim_hud()
	if _registry.visible:
		_place_registry()
	var mouse := _world_view.get_global_mouse_position()
	var c := WorldData.chunk_coord_at(mouse)
	if _view == View.RACES:
		_status.text = _status_message if Time.get_ticks_msec() / 1000.0 < _status_message_until else ""
		return
	if _tool == Tool.UNLOCK:
		_world_view.set_hover_chunk(c, true)
	var brush_tool := _tool == Tool.PAINT or _tool == Tool.ERASE or _tool == Tool.SMOOTH
	if _tool == Tool.DECOR_BRUSH:
		_world_view.set_brush_cursor(mouse, _decor_panel.brush_diameter(), true)
	else:
		_world_view.set_brush_cursor(mouse, _size_slider.value, brush_tool)
	_world_view.set_mannequin_ghost(mouse, _mannequin_panel.race_id(), _tool == Tool.MANNEQUIN)
	if _tool == Tool.DECOR_PLACE:
		# The ghost: the element the next click puts, already drawn (shape, colour, angle).
		if _ghost == null and _decor_panel.has_checked_type():
			_ghost = _session.next_decor(decor_settings())
		if _ghost != null:
			_ghost.pos = mouse
		_world_view.set_decor_ghost(_ghost)
	var now := Time.get_ticks_msec() / 1000.0
	if _stroking:
		_session.process_stroke()
	if _filling:
		if _session.process_fill():
			_end_fill()
		else:
			_progress_panel.visible = now - _fill_started >= FILL_PROGRESS_DELAY
			_show_progress(_session.fill_progress())
	var text := StatusLine.text_for(mouse, c, _camera.zoom.x, roundi(Engine.get_frames_per_second()))
	if now < _status_message_until:
		text = _status_message + "   —   " + text
	_status.text = text


func _refresh() -> void:
	_world_menu.set_busy(_session.is_busy())


func _button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_pressed)
	return b


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


## Scrolling list of one check per detail kind, under the titles of their families (Plantes, Objets posés, Traces
## au sol, Eau et glace). The checks go into `checks`, in the order of _detail_ids.
func _detail_list(checks: Array[CheckBox], pressed: bool) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 170)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var fill_ids := _detail_ids.is_empty()
	for f in DetailTypeDef.FAMILIES.size():
		var defs := _session.detail_registry.by_family(DetailTypeDef.FAMILIES[f])
		if defs.is_empty():
			continue
		var title := _label(DetailTypeDef.FAMILY_TITLES[f])
		title.add_theme_color_override("font_color", SimTheme.FROST_3)
		title.add_theme_font_size_override("font_size", 12)
		list.add_child(title)
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		list.add_child(chips)
		for d in defs:
			var cb := CheckBox.new()
			cb.text = d.name
			cb.button_pressed = pressed
			cb.focus_mode = Control.FOCUS_NONE
			chips.add_child(cb)
			checks.append(cb)
			if fill_ids:
				_detail_ids.append(d.id)
	return scroll


## Eraser: one check per decor type (all checked), under the titles of their families. The checks go into
## _erase_decor_checks, in the order of _erase_decor_ids.
func _decor_type_list() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 140)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for f in DecorTypeDef.FAMILIES.size():
		var defs := _session.decor_registry.by_family(DecorTypeDef.FAMILIES[f])
		if defs.is_empty():
			continue
		var title := _label(DecorTypeDef.FAMILY_TITLES[f])
		title.add_theme_color_override("font_color", SimTheme.FROST)
		list.add_child(title)
		for d in defs:
			var cb := CheckBox.new()
			cb.text = d.name
			cb.button_pressed = true
			list.add_child(cb)
			_erase_decor_checks.append(cb)
			_erase_decor_ids.append(d.id)
	return scroll
