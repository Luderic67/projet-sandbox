extends TestCase

var _t: Theme


func before_each():
	_t = SimTheme.build()


func _flat(name: String, kind: String) -> StyleBoxFlat:
	return _t.get_stylebox(name, kind) as StyleBoxFlat


func test_bouton_actif_givre():
	assert_eq(_flat("pressed", "Button").bg_color, SimTheme.FROST)
	assert_eq(_t.get_color("font_pressed_color", "Button"), SimTheme.NIGHT)
	assert_eq(_t.get_color("icon_pressed_color", "Button"), SimTheme.NIGHT)


func test_bouton_desactive_pali():
	assert_true(_t.get_color("font_disabled_color", "Button").a <= 0.45)
	assert_true(_t.get_color("icon_disabled_color", "Button").a <= 0.45)


func test_bouton_coins_arrondis_sans_cadre_de_focus():
	assert_true(_flat("normal", "Button").corner_radius_top_left >= 10)
	assert_true(_t.get_stylebox("focus", "Button") is StyleBoxEmpty)


func test_curseur_poignee_ronde_blanche():
	var g := _t.get_icon("grabber", "HSlider")
	assert_eq(g.get_size(), Vector2(16, 16))
	var img := g.get_image()
	assert_true(img.get_pixel(8, 8).is_equal_approx(Color.WHITE))
	assert_eq(img.get_pixel(0, 0).a, 0.0) # round: the corner is empty


func test_case_a_cocher_en_puce():
	var on := _flat("pressed", "CheckBox")
	assert_eq(on.bg_color, SimTheme.PAPER)
	assert_true(on.corner_radius_top_left >= 12)
	assert_eq(_t.get_color("font_pressed_color", "CheckBox"), SimTheme.INK)
	assert_eq(_t.get_icon("checked", "CheckBox").get_size(), Vector2.ZERO) # a chip, not a box


func test_interrupteur_vert_quand_actif():
	var on := _t.get_icon("checked", "CheckButton").get_image()
	var off := _t.get_icon("unchecked", "CheckButton").get_image()
	assert_true(on.get_pixel(6, on.get_height() / 2).is_equal_approx(SimTheme.OK))
	assert_false(off.get_pixel(6, off.get_height() / 2).is_equal_approx(SimTheme.OK))


func test_bulle_d_aide_sur_verre():
	assert_eq(_flat("panel", "TooltipPanel").bg_color, SimTheme.GLASS_TIP)
	assert_eq(_t.get_color("font_color", "TooltipLabel"), SimTheme.FROST)


func test_police_de_la_charte():
	assert_eq(_t.default_font, SimTheme.font())


func test_segments_un_seul_choix():
	var s := Segments.new(PackedStringArray(["Vierge", "Généré"]))
	var seen := []
	s.changed.connect(func(i): seen.append(i))
	assert_eq(s.selected, 0)
	s.get_button(1).pressed.emit()
	s.get_button(1).button_pressed = true
	assert_eq(s.selected, 1)
	assert_false(s.get_button(0).button_pressed)
	assert_eq(seen, [1])
	s.free()


func test_segments_choix_par_le_code_sans_signal():
	var s := Segments.new(PackedStringArray(["Naturelle", "Uniforme"]))
	var seen := []
	s.changed.connect(func(i): seen.append(i))
	s.selected = 1
	assert_true(s.get_button(1).button_pressed)
	assert_eq(seen, [])
	s.free()


func _sources(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_sources(dir.path_join(d), out)


func test_plus_aucun_ancien_style():
	var files := []
	_sources("res://src", files)
	assert_true(files.size() > 20)
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for old in ["EditorTheme", "AcceptDialog", "ConfirmationDialog"]:
			assert_false(text.contains(old), "%s nomme %s" % [path, old])


# Tour contre la maquette (2026-12-09).

func _chip_size(text: String) -> Vector2:
	var root := Control.new()
	root.theme = _t
	var c := CheckBox.new()
	c.text = text
	root.add_child(c)
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var s := c.get_combined_minimum_size()
	root.free()
	return s


func test_puce_compacte_comme_la_maquette():
	var s := _chip_size("Sol")
	assert_true(s.x <= 46.0, "pas de place réservée à une case : %s" % s)
	assert_true(s.y <= 28.0, "puce de 12 px avec 5 px de marge : %s" % s)
	assert_eq(_flat("normal", "CheckBox").bg_color.a, 0.0, "puce éteinte : un simple contour")
	assert_true(_flat("normal", "CheckBox").border_width_left == 1)


func test_interrupteur_40_sur_22():
	assert_eq(_t.get_icon("checked", "CheckButton").get_size(), Vector2(40, 22))


func test_bouton_contour_et_bouton_rouge_teinte():
	assert_eq(_t.get_type_variation_base("OutlineButton"), &"Button")
	assert_eq(_flat("normal", "OutlineButton").border_width_left, 1)
	assert_eq(_t.get_type_variation_base("DangerButton"), &"Button")
	var d := _flat("normal", "DangerButton")
	assert_true(d.bg_color.a < 0.2, "rouge teinté, pas plein")
	assert_eq(_t.get_color("font_color", "DangerButton"), SimTheme.DANGER_TEXT)


func test_segments_dans_un_rail():
	assert_eq(_t.get_type_variation_base("SegmentsPanel"), &"PanelContainer")
	assert_eq(_flat("panel", "SegmentsPanel").corner_radius_top_left, 11)
	assert_eq(_t.get_type_variation_base("SegmentButton"), &"Button")
	assert_eq(_flat("pressed", "SegmentButton").corner_radius_top_left, 8)
