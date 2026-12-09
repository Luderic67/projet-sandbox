extends TestCase
## The status line and the shortcuts (spec « Les raccourcis », « Ce qui est toujours là »).

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _session(template := WorldSession.Template.VIERGE) -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", template)
	return s


func _ui(s: WorldSession) -> EditorUI:
	var root := (Engine.get_main_loop() as SceneTree).root
	var view := WorldView.new()
	var cam := CameraController.new()
	var ui := EditorUI.new()
	for n in [view, cam, ui]:
		root.add_child(n)
		_nodes.append(n)
	view.bind_world(s.world, s.registry, null, null, s.race_parts)
	ui.setup(s, view, cam)
	return ui


func _key(code: int, ctrl := false, shift := false) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.ctrl_pressed = ctrl
	k.shift_pressed = shift
	k.pressed = true
	return k


## A world with one oak selected, the Sélection tool in hand.
func _selected_oak() -> Array:
	var s := _session()
	s.add_layer("A")
	var it := DecorItem.new()
	it.type_id = "chene"
	s.place_decor(it, Vector2(7000, 7000))
	var ui := _ui(s)
	ui._set_tool(EditorUI.Tool.SELECT)
	s.select_at(Vector2(7000, 7000), false)
	return [s, ui]


func _oak(s: WorldSession) -> DecorItem:
	return s.active_layer().decor.all()[0]


func test_barre_d_etat_texte_nu_vue_carte_seulement():
	var ui := _ui(_session())
	var line := ui._status_line
	assert_true(line is StatusLine)
	assert_eq(line.text_for(Vector2(1204.6, 836.2), Vector2i(3, 2), 1.0, 60),
			"x 1 204 · y 836   Bloc 3, 2   Zoom 100 %   60 i/s")
	assert_true(line.get_theme_constant("shadow_outline_size") > 0 or line.get_theme_color("font_shadow_color").a > 0.0)
	var f := line.get_theme_font("font") as FontVariation
	assert_not_null(f)
	assert_eq(f.opentype_features.get(TextServerManager.get_primary_interface().name_to_tag("tnum")), 1)
	assert_true(line.is_visible_in_tree())
	ui.set_view(EditorUI.View.RACES)
	assert_false(line.is_visible_in_tree())
	ui.set_view(EditorUI.View.JOUEURS)
	assert_false(line.is_visible_in_tree())
	ui.set_view(EditorUI.View.CARTE)
	assert_true(line.is_visible_in_tree())


func test_echap_ordre():
	var sp := _selected_oak()
	var s: WorldSession = sp[0]
	var ui: EditorUI = sp[1]
	ui.notices.push(Notices.Kind.SUCCESS, "Bonjour")
	ui._notice_stack.expanded = true
	ui.set_view(EditorUI.View.JOUEURS)
	ui._unhandled_input(_key(KEY_ESCAPE)) # 1: the list of messages
	assert_false(ui._notice_stack.expanded)
	assert_eq(ui.current_view(), EditorUI.View.JOUEURS)
	ui._unhandled_input(_key(KEY_ESCAPE)) # 2: the Joueurs view goes back to the previous one
	assert_eq(ui.current_view(), EditorUI.View.CARTE)
	assert_eq(s.selection.size(), 1)
	ui._unhandled_input(_key(KEY_ESCAPE)) # 3: the decor selection
	assert_eq(s.selection.size(), 0)


func test_echap_vue_joueurs_revient_aux_races():
	var ui := _ui(_session())
	ui.set_view(EditorUI.View.RACES)
	ui.set_view(EditorUI.View.JOUEURS)
	ui._unhandled_input(_key(KEY_ESCAPE))
	assert_eq(ui.current_view(), EditorUI.View.RACES)


func test_c_vue_carte():
	var ui := _ui(_session())
	ui.set_view(EditorUI.View.RACES)
	ui._unhandled_input(_key(KEY_C))
	assert_eq(ui.current_view(), EditorUI.View.CARTE)


func test_r_vue_races_ou_tourne_la_selection():
	var ui := _ui(_session())
	ui._unhandled_input(_key(KEY_R))
	assert_eq(ui.current_view(), EditorUI.View.RACES)
	var sp := _selected_oak()
	var s: WorldSession = sp[0]
	var ui2: EditorUI = sp[1]
	ui2._unhandled_input(_key(KEY_R))
	assert_eq(ui2.current_view(), EditorUI.View.CARTE)
	assert_almost_eq(_oak(s).angle, deg_to_rad(EditorUI.ROTATE_STEP))
	ui2._unhandled_input(_key(KEY_R, false, true))
	assert_almost_eq(_oak(s).angle, 0.0)


func test_j_vue_joueurs():
	var ui := _ui(_session())
	ui._unhandled_input(_key(KEY_J))
	assert_eq(ui.current_view(), EditorUI.View.JOUEURS)


func test_espace_pause():
	var s := _session()
	var ui := _ui(s)
	var paused := s.world.sim.clock.paused
	ui._input(_key(KEY_SPACE))
	assert_eq(s.world.sim.clock.paused, not paused)


func test_g_grille():
	var ui := _ui(_session())
	var grid := ui._world_view.grid_everywhere
	ui._unhandled_input(_key(KEY_G))
	assert_eq(ui._world_view.grid_everywhere, not grid)


func test_ctrl_n_ctrl_o_ctrl_s():
	var s := _session()
	var ui := _ui(s)
	ui._unhandled_input(_key(KEY_S, true))
	assert_false(s.is_dirty)
	ui._unhandled_input(_key(KEY_N, true))
	assert_true(ui._new_dialog.is_open())
	ui._new_dialog.close()
	ui._unhandled_input(_key(KEY_O, true))
	assert_true(ui._load_dialog.is_open())
	ui._load_dialog.close()


func test_ctrl_z_ctrl_y():
	var s := _session()
	var ui := _ui(s)
	var n := s.world.layers.size()
	s.add_layer("B")
	ui._unhandled_input(_key(KEY_Z, true))
	assert_eq(s.world.layers.size(), n)
	ui._unhandled_input(_key(KEY_Y, true))
	assert_eq(s.world.layers.size(), n + 1)


func test_suppr_plus_moins_sur_la_selection():
	var sp := _selected_oak()
	var s: WorldSession = sp[0]
	var ui: EditorUI = sp[1]
	var t := _oak(s).taille
	ui._unhandled_input(_key(KEY_PLUS))
	assert_almost_eq(_oak(s).taille, t * EditorUI.SCALE_STEP)
	ui._unhandled_input(_key(KEY_MINUS))
	assert_almost_eq(_oak(s).taille, t)
	ui._unhandled_input(_key(KEY_DELETE))
	assert_eq(s.active_layer().decor.all().size(), 0)


func test_f9_en_mode_dev_seulement():
	var s := _session()
	var ui := _ui(s)
	ui.dev_mode = false
	ui._unhandled_input(_key(KEY_F9))
	assert_false(s.world.is_unlocked(Vector2i(0, 0)))
	ui.dev_mode = true
	ui._unhandled_input(_key(KEY_F9))
	assert_true(s.world.is_unlocked(Vector2i(0, 0)))
