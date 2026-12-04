extends TestCase


func test_zoom_borne():
	assert_eq(CameraMath.next_zoom(1.0, 1), 1.15)
	assert_eq(CameraMath.next_zoom(4.0, 3), 4.0)
	assert_eq(CameraMath.next_zoom(0.13, -5), 0.125)


func test_le_point_sous_le_curseur_reste_fixe():
	var cam := Vector2(1000, 1000)
	var cursor := Vector2(1400, 800)
	var new_pos := CameraMath.zoom_towards(cam, 1.0, 2.0, cursor)
	assert_eq(new_pos, Vector2(1200, 900))
	# position écran du curseur conservée : (cursor - cam) * zoom
	assert_eq((cursor - new_pos) * 2.0, (cursor - cam) * 1.0)


func test_centre_borne_au_monde():
	var r := Rect2(0, 0, 16384, 16384)
	assert_eq(CameraMath.clamp_center(Vector2(-50, 20000), r), Vector2(0, 16384))
	assert_eq(CameraMath.clamp_center(Vector2(500, 500), r), Vector2(500, 500))


func test_cadrage_dune_zone():
	# 4x4 blocs (4096 px) dans une fenêtre 1920x1080 : le côté limitant est la hauteur.
	var z := CameraMath.fit_zoom(Rect2(6144, 6144, 4096, 4096), Vector2(1920, 1080))
	assert_eq(z, 1080.0 / 4096.0)
	assert_eq(CameraMath.fit_zoom(Rect2(0, 0, 10, 10), Vector2(1920, 1080)), CameraMath.ZOOM_MAX)
	assert_eq(CameraMath.fit_zoom(Rect2(0, 0, 16384 * 4, 16384 * 4), Vector2(1920, 1080)), CameraMath.ZOOM_MIN)
