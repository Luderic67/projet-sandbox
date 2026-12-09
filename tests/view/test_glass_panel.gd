extends TestCase

var _was := true


func before_each():
	_was = GlassPanel.blur_enabled


func after_each():
	GlassPanel.blur_enabled = _was


func test_verre_sans_flou_plus_opaque():
	GlassPanel.blur_enabled = false
	var p := GlassPanel.new()
	var box := p.get_theme_stylebox("panel") as StyleBoxFlat
	assert_almost_eq(box.bg_color.a, 0.88)
	assert_null(p.blur_rect())
	p.free()


func test_verre_avec_flou_a_son_shader():
	GlassPanel.blur_enabled = true
	var p := GlassPanel.new(20)
	var box := p.get_theme_stylebox("panel") as StyleBoxFlat
	assert_almost_eq(box.bg_color.a, 0.80)
	var r := p.blur_rect()
	assert_not_null(r)
	assert_true(r.material is ShaderMaterial)
	assert_eq((r.material as ShaderMaterial).get_shader_parameter("radius"), 20.0)
	assert_eq(r.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(r.show_behind_parent)
	p.free()


func test_le_flou_suit_la_taille_du_panneau():
	GlassPanel.blur_enabled = true
	var p := GlassPanel.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(p)
	p.size = Vector2(300, 200)
	assert_eq(p.blur_rect().size, Vector2(300, 200))
	assert_eq((p.blur_rect().material as ShaderMaterial).get_shader_parameter("size"), Vector2(300, 200))
	p.free()
