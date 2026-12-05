extends TestCase


const D := CharacterModel.Dir


func _approx(a: PackedVector2Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true


func test_formations_de_face_et_de_dos():
	assert_eq(GroupFormation.offsets(1, D.FACE), PackedVector2Array([Vector2.ZERO]))
	assert_true(_approx(GroupFormation.offsets(3, D.FACE), [Vector2(0, 5), Vector2(-8, -3), Vector2(8, -3)]))
	assert_true(_approx(GroupFormation.offsets(3, D.DOS), [Vector2(0, -5), Vector2(-8, 3), Vector2(8, 3)]))
	assert_true(_approx(GroupFormation.offsets(2, D.FACE), [Vector2(-6, -1.5), Vector2(6, 1.5)]))


func test_formations_de_profil():
	assert_true(_approx(GroupFormation.offsets(2, D.PROFIL), [Vector2(-1.95, -3.3), Vector2(1.95, 3.3)]))
	assert_true(_approx(GroupFormation.offsets(2, D.PROFIL_G), [Vector2(1.95, -3.3), Vector2(-1.95, 3.3)]))
	assert_true(_approx(GroupFormation.offsets(3, D.PROFIL, 2.0), [Vector2(13, 0), Vector2(-7.8, -8.8), Vector2(-7.8, 8.8)]))


func test_anneau():
	assert_eq(GroupFormation.ring(1, D.FACE), Rect2())
	var r := GroupFormation.ring(2, D.FACE)
	assert_true(r.position.is_equal_approx(Vector2(-15, -5.5)), str(r))
	assert_true(r.size.is_equal_approx(Vector2(30, 11)), str(r))
	for p in GroupFormation.offsets(2, D.FACE):
		assert_true(r.has_point(p))


func test_ordre_de_dessin_du_haut_vers_le_bas():
	assert_eq(GroupFormation.draw_order(3, D.FACE), PackedInt32Array([1, 2, 0]))
	assert_eq(GroupFormation.draw_order(3, D.DOS), PackedInt32Array([0, 1, 2]))
	assert_eq(GroupFormation.draw_order(1, D.FACE), PackedInt32Array([0]))


func test_foule_de_cinquante():
	var always := func(_p: Vector2) -> bool: return true
	var groups := CrowdPlacer.place(Vector2(100, 100), 50, 7, always)
	var total := 0
	for g in groups:
		assert_true(g["n"] >= 1 and g["n"] <= 3)
		assert_true(g["foot"].distance_to(Vector2(100, 100)) <= 200.0)
		assert_true(g["dir"] >= 0 and g["dir"] <= 3)
		total += g["n"]
	assert_eq(total, 50)
	for i in groups.size():
		for j in range(i + 1, groups.size()):
			assert_true(groups[i]["foot"].distance_to(groups[j]["foot"]) >= 44.0)
	var again := CrowdPlacer.place(Vector2(100, 100), 50, 7, always)
	assert_eq(again.size(), groups.size())
	for i in groups.size():
		assert_eq(again[i]["foot"], groups[i]["foot"])


func test_foule_seulement_ou_l_on_peut_se_tenir():
	var right := func(p: Vector2) -> bool: return p.x >= 0.0
	var groups := CrowdPlacer.place(Vector2.ZERO, 50, 3, right)
	assert_true(groups.size() > 0)
	for g in groups:
		assert_true(g["foot"].x >= 0.0)


func test_foule_sans_place():
	var never := func(_p: Vector2) -> bool: return false
	assert_eq(CrowdPlacer.place(Vector2.ZERO, 50, 3, never).size(), 0)
