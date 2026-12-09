extends TestCase
## The natural trails on the map (ADR-0020 §4.2).

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _view(s: WorldSession) -> WearView:
	var v := WearView.new()
	_nodes.append(v)
	v.bind(s.world)
	return v


func test_un_bloc_use_a_son_sprite():
	var s := _session()
	var v := _view(s)
	assert_null(v.sprite_of(Vector2i(7, 7)))
	s.world.sim.wear.deposit(Vector2(7500, 7500), 0.8, s.world.sim.clock.minutes)
	v.tick(10_000)
	var sp := v.sprite_of(Vector2i(7, 7))
	assert_not_null(sp)
	var img := sp.texture.get_image()
	assert_eq(img.get_size(), Vector2i(128, 128))
	s.world.sim.wear.clear()
	s.world.sim.wear.chunk_worn.emit(Vector2i(7, 7))
	v.tick(20_000)
	assert_null(v.sprite_of(Vector2i(7, 7)))


func test_recuit_limite_a_quatre_blocs_par_image():
	var s := _session()
	var v := _view(s)
	var now := s.world.sim.clock.minutes
	for x in 6:
		s.world.sim.wear.deposit(Vector2(6500 + (x % 3) * 1024, 6500 + (x / 3) * 1024), 0.8, now)
	assert_eq(v.tick(10_000), 4)
	assert_eq(v.tick(10_016), 2)
	assert_eq(v.tick(10_032), 0)


func test_recuit_au_plus_une_fois_par_seconde():
	var s := _session()
	var v := _view(s)
	var now := s.world.sim.clock.minutes
	s.world.sim.wear.deposit(Vector2(7500, 7500), 0.3, now)
	assert_eq(v.tick(10_000), 1)
	s.world.sim.wear.deposit(Vector2(7500, 7500), 0.3, now)
	assert_eq(v.tick(10_500), 0)
	assert_eq(v.tick(11_000), 1)


func test_montrer_l_usure_bascule_l_uniforme():
	var s := _session()
	var v := _view(s)
	assert_false(v.show_heat)
	v.show_heat = true
	assert_true(v.material_of().get_shader_parameter("show_heat"))


func test_action_de_debug_presente_en_mode_dev():
	var s := _session()
	var p := DebugPanel.new()
	_nodes.append(p)
	var wv := WorldView.new()
	_nodes.append(wv)
	wv.bind_world(s.world, s.registry)
	wv.bind_session(s)
	DebugActions.register(p, s, wv)
	assert_true(p.action_titles().has("Montrer l'usure"))
	var i := p.action_titles().find("Montrer l'usure")
	p.action_button(i).pressed.emit()
	assert_true(wv.wear.show_heat)
	assert_eq(p.result_text(), "L'usure du sol est affichée en couleurs.")
	p.action_button(i).pressed.emit()
	assert_false(wv.wear.show_heat)
	assert_eq(p.result_text(), "L'usure du sol n'est plus affichée.")
