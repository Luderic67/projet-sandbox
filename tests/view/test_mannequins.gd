extends TestCase

var _nodes: Array[Node] = []


func after_each():
	for n in _nodes:
		n.free()
	_nodes.clear()


func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	return s


func _view(s: WorldSession) -> WorldView:
	var v := WorldView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	_nodes.append(v)
	v.bind_world(s.world, s.registry, null, null, s.race_parts)
	return v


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


func _count(v: WorldView) -> int:
	var n := 0
	for g in v.mannequin_groups():
		n += g.members.size()
	return n


func test_poser_un_puis_le_retirer_en_recliquant():
	var s := _session()
	var v := _view(s)
	assert_eq(v.place_mannequin(Vector2(7000, 7000), 2, false), 1)
	assert_eq(v.place_mannequin(Vector2(7300, 7000), 3, false), 1)
	var groups := v.mannequin_groups()
	assert_eq(groups.size(), 2)
	assert_eq(groups[0].members.size(), 1)
	assert_eq(groups[0].members[0].x, 2)
	assert_eq(groups[0].foot, Vector2(7000, 7000))
	assert_eq(groups[0].anim, CharacterModel.Anim.REPOS)
	assert_eq(v.place_mannequin(Vector2(7003, 7001), 2, false), 0) # on its shadow: removed
	assert_eq(v.mannequin_groups().size(), 1)
	assert_eq(v.mannequin_groups()[0].members[0].x, 3)
	assert_eq(v.character_view().groups().size(), 1)


func test_une_foule_de_cinquante_sur_les_blocs_debloques():
	var s := _session()
	var v := _view(s)
	var c := s.world.unlocked_coords()[0]
	var centre := (Vector2(c) + Vector2(0.5, 0.5)) * WorldData.CHUNK_SIZE
	var placed := v.place_mannequin(centre, 4, true)
	assert_eq(placed, 50)
	assert_eq(_count(v), 50)
	for g in v.mannequin_groups():
		assert_true(g.members.size() >= 1 and g.members.size() <= 3)
		assert_true(s.world.is_unlocked(WorldData.chunk_coord_at(g.foot)), str(g.foot))
		for m in g.members:
			assert_eq(m.x, 4)


func test_supprimer_une_race_retire_ses_groupes():
	var s := _session()
	var v := _view(s)
	v.place_mannequin(Vector2(7000, 7000), 2, false)
	v.place_mannequin(Vector2(7300, 7000), 3, false)
	v.place_mannequin(Vector2(7600, 7000), 2, false)
	assert_true(s.remove_race(2))
	var groups := v.mannequin_groups()
	assert_eq(groups.size(), 1)
	assert_eq(groups[0].members[0].x, 3)
	assert_eq(v.character_view().groups().size(), 1)


func test_tout_retirer_et_changer_de_monde():
	var s := _session()
	var v := _view(s)
	v.place_mannequin(Vector2(7000, 7000), 1, false)
	v.clear_mannequins()
	assert_eq(v.mannequin_groups().size(), 0)
	v.place_mannequin(Vector2(7000, 7000), 1, false)
	s.new_world("n", "2", WorldSession.Template.VIERGE)
	v.bind_world(s.world, s.registry, null, null, s.race_parts)
	assert_eq(v.mannequin_groups().size(), 0)


func test_fantome_translucide():
	var s := _session()
	var v := _view(s)
	v.set_mannequin_ghost(Vector2(10, 20), 3, true)
	var g := v.ghost_view().groups()
	assert_eq(g.size(), 1)
	assert_eq(g[0].alpha, 0.55)
	assert_eq(g[0].members[0].x, 3)
	v.set_mannequin_ghost(Vector2(10, 20), 3, false)
	assert_eq(v.ghost_view().groups().size(), 0)


func test_panneau_du_mannequin():
	var s := _session()
	var ui := _ui(s)
	ui._set_tool(EditorUI.Tool.MANNEQUIN)
	var p: MannequinPanel = ui._mannequin_panel
	assert_true(p.visible)
	assert_eq(p.race_list().item_count, 4)
	p.race_list().select(2)
	assert_eq(p.race_id(), 3)
	assert_false(p.crowd())
	p.crowd_button().button_pressed = true
	assert_true(p.crowd())
	s.add_race()
	assert_eq(p.race_list().item_count, 5)
	assert_eq(p.race_id(), 3) # the choice is kept
	var v: WorldView = ui._world_view
	v.place_mannequin(Vector2(7000, 7000), 1, false)
	p.clear_button().pressed.emit()
	assert_eq(v.mannequin_groups().size(), 0)
	s.new_world("n", "2", WorldSession.Template.VIERGE)
	assert_eq(p.race_list().item_count, 4)
	ui._set_tool(EditorUI.Tool.NAVIGATE)
	assert_false(p.visible)
