extends TestCase


var _parts: RacePartRegistry


func before_each():
	_parts = RacePartRegistry.new()
	_parts.load_from_file(RacePartRegistry.DEFAULT_PATH)


func _all_dessins() -> Array:
	var out := Array(_parts.dessins())
	out.append_array(CharacterPainter.BODY)
	out.append_array(CharacterPainter.BACK.values())
	return out


func test_chaque_dessin_est_connu_du_peintre():
	var painter := CharacterPainter.new()
	for d in _all_dessins():
		assert_true(painter.known(d), d)
	assert_false(painter.known("inconnu"))


func test_chaque_dessin_a_sa_case_avant_la_cuisson():
	var atlas := CharacterAtlas.new()
	atlas.build(_parts)
	var seen := {}
	for d in _all_dessins():
		var c := atlas.cell(d)
		assert_true(c >= 0, d)
		assert_false(seen.has(c), "case en double : %s" % d)
		seen[c] = true
	assert_eq(atlas.cell("inconnu"), -1)
	# The view packs the cell in 7 bits (half-float custom data, ADR-0016 §3 update of task 7).
	assert_true(seen.size() <= 128, "%d cases" % seen.size())
	var rows := ceili(float(seen.size()) / CharacterAtlas.COLUMNS)
	assert_eq(atlas.size(), Vector2(8 * 192, rows * 192))
	assert_eq(atlas.region(9), Rect2(192, 192, 192, 192))
	atlas.free()


## The runner does not await tests: built (deferred) cannot be waited for here; is_built and the textures are set.
func test_construit_en_headless():
	var atlas := CharacterAtlas.new()
	atlas.build(_parts)
	assert_true(atlas.is_built)
	assert_eq(atlas.textures().size(), 3)
	atlas.free()


func test_ancres_des_dessins():
	assert_eq(CharacterPainter.anchor("yeux_points"), Vector2(0, CharacterModel.HEAD_Y))
	assert_eq(CharacterPainter.anchor("corps_tete"), Vector2(0, CharacterModel.HEAD_Y))
	assert_eq(CharacterPainter.anchor("corps_torse"), Vector2(0, -12))
	assert_eq(CharacterPainter.anchor("ailes_fee"), Vector2(0, -12))
	assert_eq(CharacterPainter.anchor("sol_ombre"), Vector2.ZERO)
