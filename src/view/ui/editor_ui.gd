class_name EditorUI
extends Control
## Editing interface: menu, tools and their settings, status bar, dialogs. Delegates every change to WorldSession.

enum Tool { NAVIGATE, UNLOCK, PAINT, ERASE, FILL, SMOOTH, GENERATE, DECOR_PLACE, DECOR_BRUSH, SELECT, MANNEQUIN, RIVER, WATER,
		PATH }
## The three views of the dock (ADR-0019 §3): the map, the race editor, the players (registry and sheet).
enum View { CARTE, RACES, JOUEURS }

const NOTICE_SECONDS := 4.0
const FILL_PROGRESS_DELAY := 0.3
const MARGIN := 20.0 # every panel keeps 20 px from the screen edges (the maquette)
const TOOL_PANEL_TOP := MARGIN
const TOOL_PANEL_BOTTOM_MARGIN := 44.0 # status bar and a gap
const DOCK_BOTTOM := MARGIN # the dock's gap above the bottom edge
const DOCK_ROOM := DOCK_BOTTOM + MenuDock.BUTTON_SIZE.y + 12.0 + 10.0 # what the dock takes at the bottom, and a gap
const UNDER_WORLD := 86.0 # the right column starts under the world block (the maquette)
const UNDER_HUD := 86.0 # the left column (rail, races list) starts under the figures bar
const TOOL_LABELS := [[Tool.NAVIGATE, "Navigation"], [Tool.UNLOCK, "Débloquer un bloc"], [Tool.PAINT, "Pinceau"],
		[Tool.ERASE, "Gomme"], [Tool.FILL, "Remplissage"], [Tool.SMOOTH, "Adoucir"], [Tool.GENERATE, "Générer un bloc"],
		[Tool.DECOR_PLACE, "Poser un décor"], [Tool.DECOR_BRUSH, "Pinceau de décor"], [Tool.SELECT, "Sélection"],
		[Tool.MANNEQUIN, "Mannequin"], [Tool.RIVER, "Rivière"], [Tool.WATER, "Eau"], [Tool.PATH, "Chemin"]]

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
var _load_scroll: ScrollContainer
var _load_empty: Label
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
var _erase_details: CheckBox # « Détails »: off, no detail is erased
var _erase_wear: CheckBox # « Sentiers naturels »: the eraser also wipes the wear of the ground
## River, Lake and Path (ADR-0020 §3).
var _trace_panel: TracePanel
var _water_panel: WaterPanel
var _water_pick := Vector2.INF # a point of the chosen water
var _water_shown := []
var _rise_box: VBoxContainer
var _rise_speed: Segments
var _trace_dragging := false
var _water_stroking := false
## A width change from the panel's slider, in progress (a trace drag on the WIDTH part).
var _width_dragging := false
## The chosen point of the chosen trace, -1 when none.
var _trace_point := -1
## What the panel and the handles last showed (selected id, point, trace instance), to refresh on a change only.
var _trace_shown := []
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
var _selection_actions: GridContainer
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
const SHEET_MARGIN := MARGIN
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
	_world_menu.offset_right = -MARGIN
	_world_menu.offset_top = TOOL_PANEL_TOP
	_world_menu.new_requested.connect(func(): _guard_unsaved(_open_new_dialog))
	_world_menu.load_requested.connect(func(): _guard_unsaved(_open_load_dialog))
	_world_menu.save_requested.connect(_save)
	add_child(_world_menu)


func dock() -> MenuDock:
	return _dock


func _build_tool_panel() -> void:
	_tool_rail = ToolRail.new()
	_tool_rail.position = Vector2(MARGIN, UNDER_HUD)
	add_child(_tool_rail)
	_tool_rail.tool_picked.connect(_set_tool)
	_tool_rail.layers_toggled.connect(func(on):
		_layers_open = on
		_layers_panel.visible = on and _view == View.CARTE and not _sheet.visible)
	var panel := ToolSettings.new()
	panel.position = Vector2(_tool_rail.position.x + ToolRail.WIDTH + 16.0, _tool_rail.position.y)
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
	_layers_panel.offset_right = -MARGIN
	_layers_panel.offset_left = -MARGIN - _layers_panel.custom_minimum_size.x


## Tool settings, shown according to the selected tool (the maquette « Réglages »: small grey section labels, chips,
## tiles, segments and sliders, 16 px between sections).
func _build_settings(col: VBoxContainer) -> void:
	# Navigation: moving by the edges.
	_edge_switch = CheckButton.new()
	_edge_switch.text = "Déplacement par les bords"
	_edge_switch.focus_mode = Control.FOCUS_NONE
	_edge_switch.add_theme_font_size_override("font_size", 13)
	_edge_switch.toggled.connect(func(on): _camera.edge_pan_enabled = on)
	_edge_box = _edge_switch
	col.add_child(_edge_switch)
	# Unlock: blank or generated.
	var unlock := _section("Un bloc débloqué s'ouvre")
	var modes := [WorldSession.UnlockMode.OCEAN, WorldSession.UnlockMode.GENERE]
	_unlock_segments = Segments.new(PackedStringArray(["Océan", "Généré"]))
	_unlock_segments.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_unlock_segments.selected = modes.find(_session.unlock_mode)
	_unlock_segments.changed.connect(func(i): _session.unlock_mode = modes[i])
	unlock.add_child(_unlock_segments)
	_unlock_box = unlock
	col.add_child(unlock)
	# Ground type, sorted by priority, without the blank play space; « Aucun sol » paints details only.
	_ground_list = TileChoice.new("Sol")
	_ground_list.add_item("Aucun sol", -1, Color(0, 0, 0, 0))
	for id in _session.registry.ids():
		if id == GroundTypeRegistry.DEFAULT_GROUND_ID:
			continue
		_ground_ids.append(id)
		_ground_list.add_item(_session.registry.get_def(id).display_name, -1, _session.registry.color_of(id))
	_ground_list.select(1 if _ground_ids.size() > 0 else 0)
	_ground_box = _ground_list
	col.add_child(_ground_list)
	# Details to paint (brush and fill): one wrap of chips, with how many are chosen; then the distribution.
	_details_count = _label("aucun")
	var details := _section("Détails", _details_count)
	details.add_child(_detail_flow(_detail_checks, false))
	for c in _detail_checks:
		c.toggled.connect(func(_on): _count_details())
	var spread := HBoxContainer.new()
	var spread_label := _label("Répartition")
	spread_label.add_theme_font_size_override("font_size", 13)
	spread_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(spread_label)
	_distribution = Segments.new(PackedStringArray(["Naturelle", "Uniforme"]))
	spread.add_child(_distribution)
	var spread_gap := Control.new()
	spread_gap.custom_minimum_size.y = 4
	details.add_child(spread_gap)
	details.add_child(spread)
	_details_box = details
	col.add_child(details)
	# Eraser: what it removes — the ground, the details, the decor; which details and decor types, on demand.
	var erase := _section("Effacer")
	var what := HFlowContainer.new()
	what.add_theme_constant_override("h_separation", 6)
	what.add_theme_constant_override("v_separation", 6)
	erase.add_child(what)
	_erase_ground = _chip("Sol", true)
	_erase_details = _chip("Détails", true)
	_erase_decor = _chip("Décors", true)
	_erase_wear = _chip("Sentiers naturels", false)
	_erase_wear.tooltip_text = "Efface aussi l'usure du sol : les sentiers naturels repartent de zéro"
	for c in [_erase_ground, _erase_details, _erase_decor, _erase_wear]:
		what.add_child(c)
	var pick_types := Button.new()
	pick_types.text = "Choisir…"
	pick_types.tooltip_text = "Choisir les détails et les décors effacés"
	pick_types.toggle_mode = true
	pick_types.focus_mode = Control.FOCUS_NONE
	pick_types.theme_type_variation = "OutlineButton"
	what.add_child(pick_types)
	var types := VBoxContainer.new()
	types.add_theme_constant_override("separation", 8)
	types.visible = false
	erase.add_child(types)
	var detail_types := _detail_flow(_erase_checks, true)
	types.add_child(detail_types)
	var decor_types := _decor_type_flow()
	types.add_child(decor_types)
	pick_types.toggled.connect(func(on): types.visible = on; _fit_tool_panel.call_deferred())
	_erase_details.toggled.connect(func(on): detail_types.visible = on)
	_erase_decor.toggled.connect(func(on): decor_types.visible = on)
	_erase_box = erase
	col.add_child(erase)
	# Decor: place and brush (ADR-0015 §2).
	_decor_panel = DecorPanel.new()
	_decor_panel.setup(_session.decor_registry, _slider_row)
	_decor_panel.changed.connect(func(): _ghost = null)
	col.add_child(_decor_panel)
	# River, Path (ADR-0020 §3).
	_trace_panel = TracePanel.new()
	_trace_panel.setup(_session, _slider_row)
	_trace_panel.kind_changed.connect(func(type_id):
		if _chosen_trace() != null:
			_session.set_trace_type(_session.selected_trace_id, type_id))
	_trace_panel.remove_point_pressed.connect(_remove_trace_point)
	_trace_panel.new_pressed.connect(func(): _session.select_trace(-1))
	_trace_panel.delete_pressed.connect(func():
		if _chosen_trace() != null:
			_session.delete_trace(_session.selected_trace_id))
	_trace_panel.width_drag_started.connect(func(): _width_dragging = _begin_width())
	_trace_panel.width_changed.connect(_set_trace_width)
	_trace_panel.width_drag_ended.connect(func():
		if _width_dragging:
			_width_dragging = false
			_session.end_trace_drag())
	_session.trace_selection_changed.connect(func(): _trace_point = -1; _show_trace())
	_trace_panel.colour_picked.connect(func(id):
		if _chosen_trace() != null:
			_session.set_trace_colour(_session.selected_trace_id, id))
	col.add_child(_trace_panel)
	# Water (ADR-0022 §4).
	_water_panel = WaterPanel.new()
	_water_panel.setup(_session, _slider_row)
	_water_panel.mode_changed.connect(func(): _pick_water(Vector2.INF); _show_water_texts(); _fit_tool_panel.call_deferred())
	_water_panel.type_picked.connect(func(id): _session.set_water_type(_water_pick, id); _show_water())
	_water_panel.colour_picked.connect(func(id): _session.set_water_colour(_water_pick, id); _show_water())
	col.add_child(_water_panel)
	# Mannequins of the races (ADR-0016 §4).
	_mannequin_panel = MannequinPanel.new()
	_mannequin_panel.setup(_session)
	_mannequin_panel.clear_button().pressed.connect(func(): _world_view.clear_mannequins())
	col.add_child(_mannequin_panel)
	# Selection: how many, four action tiles, recolouring, deleting.
	_selection_box = VBoxContainer.new()
	_selection_box.add_theme_constant_override("separation", 12)
	_selection_label = _label("")
	_selection_label.add_theme_font_override("font", SimTheme.font(true))
	_selection_label.add_theme_font_size_override("font_size", 13)
	_selection_box.add_child(_selection_label)
	_selection_actions = GridContainer.new()
	_selection_actions.columns = 4
	_selection_actions.add_theme_constant_override("h_separation", 6)
	for entry in [["−15°", "rotate-ccw", "Tourner (Maj+R)", func(): _session.rotate_selection(-ROTATE_STEP)],
			["+15°", "rotate-cw", "Tourner (R)", func(): _session.rotate_selection(ROTATE_STEP)],
			["Réduire", "minus", "Réduire (−)", func(): _session.scale_selection(1.0 / SCALE_STEP)],
			["Agrandir", "plus", "Agrandir (+)", func(): _session.scale_selection(SCALE_STEP)]]:
		var b := _button(entry[0], entry[3])
		_action_tile(b, entry[1])
		b.tooltip_text = entry[2]
		_selection_actions.add_child(b)
	_selection_box.add_child(_selection_actions)
	var recolor_row := HBoxContainer.new()
	recolor_row.add_theme_constant_override("separation", 10)
	_recolor = ColorPickerButton.new()
	_recolor.edit_alpha = false
	_recolor.color = Color("#a0522d")
	_recolor.tooltip_text = "Recolorer"
	_recolor.custom_minimum_size = Vector2(28, 28)
	SimTheme.style_round_swatch(_recolor)
	_recolor.popup_closed.connect(func(): _session.recolor_selection(_recolor.color, false))
	recolor_row.add_child(_recolor)
	var recolor_label := _label("Recolorer")
	recolor_label.add_theme_font_size_override("font_size", 13)
	recolor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recolor_row.add_child(recolor_label)
	var natural := _button("Couleur naturelle", func(): _session.recolor_selection(Color.WHITE, true))
	natural.theme_type_variation = "OutlineButton"
	natural.custom_minimum_size.y = 28
	recolor_row.add_child(natural)
	_selection_box.add_child(recolor_row)
	_delete_selection_btn = _button("Supprimer la sélection", func(): _session.delete_selection())
	_delete_selection_btn.tooltip_text = "Supprimer la sélection (Suppr)"
	_delete_selection_btn.theme_type_variation = "DangerButton"
	_delete_selection_btn.custom_minimum_size.y = 34
	_selection_box.add_child(_delete_selection_btn)
	for n in _selection_box.find_children("*", "BaseButton", true, false):
		_selection_buttons.append(n)
	col.add_child(_selection_box)
	# Brush.
	var brush := _slider_group()
	_size_slider = _slider_row(brush, "Taille", GroundBrush.MIN_DIAMETER, GroundBrush.MAX_DIAMETER, 96.0, "")
	_hardness_slider = _slider_row(brush, "Dureté", 0.0, 100.0, 30.0, " %")
	_size_box = brush
	col.add_child(brush)
	var strength := _slider_group()
	_strength_slider = _slider_row(strength, "Force", 5.0, 100.0, 45.0, " %")
	_strength_box = strength
	col.add_child(strength)
	# Raising the ground out of the water (ADR-0022 §2).
	_rise_box = VBoxContainer.new()
	_rise_box.add_theme_constant_override("separation", 16)
	_rise_speed = WaterPanel.speed_segments(_rise_box, "Vitesse de montée")
	_rise_box.add_child(RiseSteps.new())
	col.add_child(_rise_box)
	# Fill.
	var fill := _slider_group()
	_threshold_slider = _slider_row(fill, "Seuil", 5.0, 95.0, 50.0, " %")
	_threshold_box = fill
	col.add_child(fill)


## A section of the settings: its small grey label, with a value on the right when given (a chosen name, a count).
static func _section(title: String, value: Label = null) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(section_head(title, value))
	return box


## The head of a section: the label (11.5 px, grey, semi-bold) and its value on the right.
static func section_head(title: String, value: Label = null) -> HBoxContainer:
	var head := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.add_theme_font_override("font", SimTheme.font(true))
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", SimTheme.LABEL)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	if value != null:
		value.add_theme_font_override("font", SimTheme.font(true))
		value.add_theme_font_size_override("font_size", 12)
		value.add_theme_color_override("font_color", SimTheme.FROST_2)
		head.add_child(value)
	return head


## Sliders stacked 12 px apart.
static func _slider_group() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	return box


## A slider with its name and value above it (12.5 px; the value grey, in tabular figures).
func _slider_row(parent: Control, text: String, min_v: float, max_v: float, value: float, suffix: String) -> HSlider:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 3)
	var head := HBoxContainer.new()
	var name_label := _label(text)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := _label("")
	value_label.add_theme_font_size_override("font_size", 13)
	value_label.add_theme_color_override("font_color", SimTheme.FROST_2)
	head.add_child(value_label)
	group.add_child(head)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 1.0
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v): value_label.text = "%d%s" % [int(v), suffix])
	value_label.text = "%d%s" % [int(value), suffix]
	group.add_child(slider)
	parent.add_child(group)
	return slider


## An icon over a short label, in the selection's grid.
static func _action_tile(b: Button, icon_name: String) -> void:
	b.theme_type_variation = "ActionTile"
	b.icon = Icons.texture(icon_name, 18.0)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE


static func _chip(text: String, pressed: bool) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = pressed
	c.focus_mode = Control.FOCUS_NONE
	return c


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
	_rise_box.visible = _tool == Tool.PAINT
	_water_panel.visible = _tool == Tool.WATER
	_decor_panel.visible = _tool == Tool.DECOR_PLACE or _tool == Tool.DECOR_BRUSH
	_decor_panel.brush_box.visible = _tool == Tool.DECOR_BRUSH
	_selection_box.visible = _tool == Tool.SELECT
	_mannequin_panel.visible = _tool == Tool.MANNEQUIN
	_trace_panel.visible = _trace_tool()
	if _trace_tool():
		_trace_panel.show_tool(_tool)
		_show_trace()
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
	_tool_scroll.custom_minimum_size = Vector2(ToolSettings.CONTENT_WIDTH, tool_panel_height(content.y, room))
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
	_notice_box.position.y = TOOL_PANEL_TOP + 50.0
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
	_sim_settings.position.y = TOOL_PANEL_TOP + 50.0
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
	_sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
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
	_debug_panel.offset_bottom = -DOCK_ROOM # above the dock
	_debug_panel.offset_top = -DOCK_ROOM
	_debug_panel.visible = false
	add_child(_debug_panel)
	DebugActions.register(_debug_panel, _session, _world_view)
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
	_registry.position = Vector2(MARGIN, top)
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
	_hud.position = Vector2(MARGIN, TOOL_PANEL_TOP)


func _build_race_editor() -> void:
	_race_backdrop = ColorRect.new() # the night behind the Races view, under every panel
	_race_backdrop.color = SimTheme.NIGHT
	_race_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_race_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_race_backdrop.visible = false
	add_child(_race_backdrop)
	move_child(_race_backdrop, 1)
	_race_editor = RaceEditor.new() # the whole screen, under the top of the screen and the dock
	_race_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_race_editor.visible = false
	add_child(_race_editor)
	move_child(_race_editor, _race_backdrop.get_index() + 1)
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
		_world_view.set_pointer(Vector2.ZERO, false)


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
	_new_name = LineEdit.new()
	_new_name.custom_minimum_size.y = 40
	form.add_child(_paper_field("Nom", _new_name))
	_new_seed = LineEdit.new()
	_new_seed.custom_minimum_size.y = 40
	_new_seed.placeholder_text = "Vide : une graine au hasard"
	form.add_child(_paper_field("Graine", _new_seed))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	form.add_child(_paper_field("Modèle", cards))
	var group := ButtonGroup.new()
	for t in [["Exemple", "Une grande île déjà peinte"], ["Vierge", "Un océan et une petite île"]]:
		var c := _template_card(t[0], t[1])
		c.button_group = group
		cards.add_child(c)
		_new_template_cards.append(c)
	_new_dialog.add_button("Annuler", PaperDialog.ButtonKind.CANCEL, func(): pass)
	_new_dialog.add_button("Créer le monde", PaperDialog.ButtonKind.PRIMARY, _create_world)
	add_child(_new_dialog)

	_load_dialog = PaperDialog.new("Charger un monde")
	_load_dialog.content.add_theme_constant_override("separation", 14)
	_load_list = ItemList.new()
	_load_list.custom_minimum_size = Vector2(PaperDialog.WIDTH - 2 * PaperDialog.PADDING, 0)
	_load_list.auto_height = true
	_load_list.max_text_lines = 2
	_load_list.fixed_icon_size = Vector2i(40, 40)
	_load_list.icon_mode = ItemList.ICON_MODE_LEFT
	_load_list.focus_mode = Control.FOCUS_NONE
	_load_list.item_activated.connect(func(i): _load_list.select(i); _load_dialog.close(); _load_selected())
	var scroll := ScrollContainer.new() # a long list of worlds scrolls
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 0
	_load_scroll = scroll
	scroll.add_child(_load_list)
	_load_dialog.content.add_child(scroll)
	_load_empty = Label.new()
	_load_empty.text = "Aucun monde sauvegardé pour l'instant."
	_load_empty.add_theme_font_size_override("font_size", 13)
	_load_empty.add_theme_color_override("font_color", PaperDialog.MUTED)
	_load_dialog.content.add_child(_load_empty)
	var hint := Label.new()
	hint.text = "Double-clic pour charger tout de suite."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", PaperDialog.MUTED)
	_load_dialog.content.add_child(hint)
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


## A field of a window: its small grey label above the widget (the maquette).
static func _paper_field(title: String, widget: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = title
	l.add_theme_font_override("font", SimTheme.font(true))
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", PaperDialog.MUTED)
	box.add_child(l)
	box.add_child(widget)
	return box


## A template card of « Nouveau monde »: a thumbnail, its name in bold and a grey line saying what it holds;
## outlined in ink when chosen. The words are also its tooltip.
func _template_card(title: String, line: String) -> Button:
	var c := Button.new()
	c.toggle_mode = true
	c.tooltip_text = title + " : " + line
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var on: bool = (state as String).contains("pressed")
		var b := StyleBoxFlat.new()
		b.bg_color = Color.WHITE
		b.set_border_width_all(2 if on else 1)
		b.border_color = SimTheme.INK if on else (Color("#e3dfd4") if state == "normal" else PaperDialog.LINE.darkened(0.15))
		b.set_corner_radius_all(14)
		b.anti_aliasing = true
		c.add_theme_stylebox_override(state, b)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	c.add_child(margin)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	margin.add_child(col)
	var thumb := TextureRect.new()
	thumb.texture = _template_thumb(title == "Vierge")
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_SCALE
	thumb.custom_minimum_size.y = 64
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(thumb)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_override("font", SimTheme.font(true))
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", SimTheme.INK)
	col.add_child(name_label)
	var what := Label.new()
	what.text = line
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.custom_minimum_size.x = 140
	what.add_theme_font_size_override("font_size", 12)
	what.add_theme_color_override("font_color", PaperDialog.MUTED)
	col.add_child(what)
	c.custom_minimum_size.y = 64 + 4 + 18 + 4 + 34 + 20
	return c


## The thumbnail of a template: a little green map (Exemple) or faint stripes on paper (Vierge), 166 × 64.
static func _template_thumb(blank: bool) -> ImageTexture:
	var w := 166
	var h := 64
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			# The ocean, and one island (two for the example): shallows, beach, then grass.
			var land := -1.0
			for blob in [[0.5, 0.5, 0.17]] if blank else [[0.47, 0.5, 0.62], [0.86, 0.72, 0.16]]:
				var d := Vector2((x / float(w) - blob[0]) * w / h * (1.0 if blank else 0.62), y / float(h) - blob[1])
				var a := d.angle()
				var edge: float = blob[2] * (1.0 + 0.13 * sin(a * 3.0 + 1.0) + 0.08 * sin(a * 5.0 + 4.0) + 0.04 * sin(a * 9.0))
				land = maxf(land, edge * 0.72 - d.length())
			var col := Color("#12283a").lerp(Color("#36646a"), smoothstep(-0.14, -0.01, land))
			col = col.lerp(Color("#b09d74"), smoothstep(-0.012, 0.004, land))
			col = col.lerp(Color("#6a7a46").lerp(Color("#4f6038"), 0.5 + 0.5 * sin(x * 0.11) * cos(y * 0.17)), smoothstep(0.02, 0.045, land))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(_round_corners(img, 9))


## A saved world's thumbnail: a soft disc of a colour drawn from its name, 40 × 40 with round corners.
static func _world_thumb(world_name: String) -> ImageTexture:
	var tints := [Color("#6f7f45"), Color("#9b7d58"), Color("#7d8fa0"), Color("#5f7a3e")]
	var tint: Color = tints[absi(hash(world_name)) % tints.size()]
	var n := 40
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - 0.40 * n, y - 0.45 * n).length() / (0.8 * n)
			img.set_pixel(x, y, tint.lerp(Color("#2a3226"), clampf(d, 0.0, 1.0)))
	return ImageTexture.create_from_image(_round_corners(img, 10))


static func _round_corners(img: Image, r: int) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var cx := clampi(x, r, w - 1 - r)
			var cy := clampi(y, r, h - 1 - r)
			var d := Vector2(x - cx, y - cy).length()
			if d > r - 0.5:
				var c := img.get_pixel(x, y)
				c.a = clampf(r + 0.5 - d, 0.0, 1.0)
				img.set_pixel(x, y, c)
	return img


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
		var i := _load_list.add_item("%s\nSauvegardé le %s/%s/%s à %s" % [w, when.substr(8, 2), when.substr(5, 2),
				when.substr(0, 4), when.substr(11, 5)], _world_thumb(w))
		_load_list.set_item_metadata(i, w)
	if _load_list.item_count > 0:
		_load_list.select(0)
	_load_scroll.custom_minimum_size.y = minf(_load_list.get_combined_minimum_size().y, 320.0)
	_load_scroll.visible = _load_list.item_count > 0
	_load_empty.visible = _load_list.item_count == 0
	_load_dialog.primary().disabled = _load_list.item_count == 0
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
	if _world_view.trace_handles != null:
		_world_view.trace_handles.show_trace(null, -1, 1.0)
	if _tool_rail != null:
		_tool_rail.set_tool(t)
		_tool_panel.show_tool(t, TOOL_LABELS.filter(func(e): return e[0] == t)[0][1])
	_update_settings_visibility()
	_pick_water(Vector2.INF)
	if t == Tool.WATER and _tool_panel != null:
		_show_water_texts()


## G key: reference grid over everything, water included.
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
	b.rise_speed = _rise_speed.selected
	if _tool == Tool.PAINT or _tool == Tool.FILL:
		for i in _detail_checks.size():
			if _detail_checks[i].button_pressed:
				b.detail_ids.append(_detail_ids[i])
		b.regular = _distribution.selected == 1
	elif _tool == Tool.ERASE:
		b.erase_ground = _erase_ground.button_pressed
		for i in _erase_checks.size():
			if _erase_details.button_pressed and _erase_checks[i].button_pressed:
				b.erase_ids.append(_detail_ids[i])
		b.erase_decor = _erase_decor.button_pressed
		b.erase_wear = _erase_wear.button_pressed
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
	if _trace_dragging or _water_stroking:
		var at := _world_view.get_global_mouse_position()
		if event is InputEventMouseMotion:
			_trace_motion(at)
		elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_trace_release(at)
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
			Tool.RIVER, Tool.PATH: _trace_press(pos)
			Tool.WATER: _water_press(pos)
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
		elif k.keycode == KEY_ESCAPE and _view == View.CARTE and _tool == Tool.WATER and _water_pick != Vector2.INF:
			_pick_water(Vector2.INF)
			_handled()
		elif k.keycode == KEY_ESCAPE and _view == View.CARTE and _trace_tool() and _session.selected_trace_id >= 0 				and not _session.is_busy():
			_session.select_trace(-1)
			_handled()
		elif (k.keycode == KEY_DELETE or k.keycode == KEY_BACKSPACE) and plain and _view == View.CARTE 				and (_tool == Tool.RIVER or _tool == Tool.PATH) and not _session.is_busy():
			_remove_trace_point()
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
	_world_view.set_pointer(mouse, _view == View.CARTE and get_viewport().gui_get_hovered_control() == null)
	if _tool == Tool.UNLOCK:
		_world_view.set_hover_chunk(c, true)
	var brush_tool := _tool == Tool.PAINT or _tool == Tool.ERASE or _tool == Tool.SMOOTH
	if _tool == Tool.DECOR_BRUSH:
		_world_view.set_brush_cursor(mouse, _decor_panel.brush_diameter(), true)
	else:
		_world_view.set_brush_cursor(mouse, _size_slider.value, brush_tool)
	_world_view.set_mannequin_ghost(mouse, _mannequin_panel.race_id(), _tool == Tool.MANNEQUIN)
	if _trace_tool():
		var t := _chosen_trace()
		var shown := [_session.selected_trace_id, _trace_point, t.get_instance_id() if t != null else 0, _camera.zoom.x]
		if shown != _trace_shown:
			_show_trace()
	if _tool == Tool.WATER:
		_world_view.set_brush_cursor(mouse, _water_panel.size_slider.value, not _water_panel.picking())
		if _water_shown != _water_state():
			_show_water()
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


# --- Water ----------------------------------------------------------------------

func water_panel() -> WaterPanel:
	return _water_panel


## A press with the Eau tool: digs, or chooses the whole water under it (nothing on the land).
func _water_press(pos: Vector2) -> void:
	if _water_panel.picking():
		_pick_water(pos)
		return
	_session.begin_dig(_water_panel.size_slider.value, _water_panel.speed.selected)
	if _session.is_busy():
		_water_stroking = true
		_session.dig_to(pos)


func _pick_water(pos: Vector2) -> void:
	_water_pick = pos if pos != Vector2.INF and _session.water_body_at(pos) >= 0 else Vector2.INF
	_show_water()


## [body, type, colour] of the chosen water, empty for none.
func _water_state() -> Array:
	var id := _session.water_body_at(_water_pick) if _water_pick != Vector2.INF else -1
	return [id, _session.water_bodies.type_of(id), _session.water_bodies.colour_of(id)] if id >= 0 else []


## The panel and the map show the chosen water (it may have dried up since).
func _show_water() -> void:
	_water_shown = _water_state()
	if _water_shown.is_empty():
		_water_pick = Vector2.INF
		_water_panel.show_body("", "")
	else:
		_water_panel.show_body(_water_shown[1], _water_shown[2])
	if _world_view.water != null:
		_world_view.water.select(_water_pick)
	_fit_tool_panel.call_deferred()


func _show_water_texts() -> void:
	var i := _water_panel.modes.selected
	_tool_panel.set_texts(WaterPanel.HELP[i], WaterPanel.GESTURES[i])


# --- River, Path ----------------------------------------------------------------

## Debug and tests: chooses a point of the chosen trace.
func choose_trace_point(i: int) -> void:
	_trace_point = i
	_show_trace()


func trace_panel() -> TracePanel:
	return _trace_panel


func _trace_tool() -> bool:
	return _tool == Tool.RIVER or _tool == Tool.PATH


## The chosen trace, on the active layer and of the tool's family (a river for Rivière, a path for Chemin), or null.
func _chosen_trace() -> Trace:
	var l := _session.active_layer()
	if l == null or _session.selected_trace_id < 0 or not l.traces.has(_session.selected_trace_id):
		return null
	var t := l.traces.get_trace(_session.selected_trace_id)
	var def := _session.trace_registry.get_def(t.type_id)
	if def == null or (_tool == Tool.RIVER) != def.is_water():
		return null
	return t


## The panel and the handles show the chosen trace and its chosen point.
func _show_trace() -> void:
	var t := _chosen_trace() if _tool == Tool.RIVER or _tool == Tool.PATH else null
	if t == null:
		_trace_point = -1
	elif _trace_point >= t.points.size():
		_trace_point = t.points.size() - 1
	_trace_shown = [_session.selected_trace_id, _trace_point, t.get_instance_id() if t != null else 0, _camera.zoom.x]
	_trace_panel.show_trace(t, _trace_point, _session.trace_registry.get_def(t.type_id) if t != null else null)
	if _world_view.trace_handles != null:
		_world_view.trace_handles.show_trace(t, _trace_point, _camera.zoom.x)


## The sort the River or Path tool draws.
func _trace_type() -> String:
	return "riviere" if _tool == Tool.RIVER else _trace_panel.path_kind()


## The trace of the tool's family under p, on the active layer (-1: none).
func _trace_at(p: Vector2) -> int:
	var l := _session.active_layer()
	if l == null:
		return -1
	var water := _tool == Tool.RIVER
	for t in l.traces.in_rect(Rect2(p, Vector2.ZERO).grow(100.0)):
		var def := _session.trace_registry.get_def(t.type_id)
		if def == null or def.is_water() != water:
			continue
		var d := TraceGeometry.distance(TraceGeometry.sample(t), p)
		if d.x <= d.y * 0.5 + 12.0:
			return t.id
	return -1


## A press with the River or Path tool: a handle of the chosen trace is dragged; a click on the chosen trace
## inserts a point; on another trace chooses it; elsewhere adds a point at the end (or starts a new trace).
func _trace_press(pos: Vector2) -> void:
	_show_trace()
	var t := _chosen_trace()
	var id := _session.selected_trace_id
	if t != null:
		var h := _world_view.trace_handles.hit(pos)
		if not h.is_empty():
			_trace_point = h["index"]
			_session.begin_trace_drag(id, h["index"], h["part"])
			_trace_dragging = _session.is_busy()
			_show_trace()
			return
		var inserted := _session.insert_trace_point(id, pos)
		if inserted >= 0:
			_trace_point = inserted
			_show_trace()
			return
	var other := _trace_at(pos)
	if other >= 0 and other != id:
		_session.select_trace(other)
		return
	if t != null:
		var added := _session.add_trace_point(id, pos)
		if added >= 0:
			_trace_point = added
	elif _session.new_trace(_trace_type(), pos) >= 0:
		_trace_point = 0
	_show_trace()


func _trace_motion(pos: Vector2) -> void:
	if _water_stroking:
		_session.dig_to(pos)
	elif _trace_dragging:
		_session.trace_drag_to(pos)
		_show_trace()


func _trace_release(pos: Vector2) -> void:
	if _water_stroking:
		_session.dig_to(pos)
		_water_stroking = false
		_session.end_dig()
	elif _trace_dragging:
		_session.trace_drag_to(pos)
		_trace_dragging = false
		_session.end_trace_drag()
		_show_trace()


func _remove_trace_point() -> void:
	if _chosen_trace() != null and _trace_point >= 0 and _session.remove_trace_point(_session.selected_trace_id, _trace_point):
		_show_trace()


## Starts a width change of the chosen point from the panel (one undo step for the whole slide).
func _begin_width() -> bool:
	if _chosen_trace() == null or _trace_point < 0:
		return false
	_session.begin_trace_drag(_session.selected_trace_id, _trace_point, TraceDrag.WIDTH)
	return _session.is_busy()


func _set_trace_width(w: float) -> void:
	var t := _chosen_trace()
	if t == null or _trace_point < 0:
		return
	var once := not _width_dragging
	if once and not _begin_width():
		return
	_session.trace_drag_to(t.points[_trace_point].pos + Vector2(w * 0.5, 0.0))
	if once:
		_session.end_trace_drag()
	_show_trace()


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


## One wrap of chips, one per detail kind, family after family (Plantes, Objets posés, Traces au sol, Eau et glace),
## without titles (the maquette). The chips go into `checks`, in the order of _detail_ids.
func _detail_flow(checks: Array[CheckBox], pressed: bool) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	var fill_ids := _detail_ids.is_empty()
	for f in DetailTypeDef.FAMILIES.size():
		for d in _session.detail_registry.by_family(DetailTypeDef.FAMILIES[f]):
			var cb := _chip(d.name, pressed)
			flow.add_child(cb)
			checks.append(cb)
			if fill_ids:
				_detail_ids.append(d.id)
	return flow


## Eraser: one chip per decor type (all on), family after family. The chips go into _erase_decor_checks, in the
## order of _erase_decor_ids.
func _decor_type_flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for f in DecorTypeDef.FAMILIES.size():
		for d in _session.decor_registry.by_family(DecorTypeDef.FAMILIES[f]):
			var cb := _chip(d.name, true)
			flow.add_child(cb)
			_erase_decor_checks.append(cb)
			_erase_decor_ids.append(d.id)
	return flow
