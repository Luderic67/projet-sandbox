extends TestCase
## Height of the ground and its brush (ADR-0022 §1 and §2).

const C := Vector2i(6, 6)
const P := Vector2(6656, 6656) # middle of chunk (6, 6)


func _ocean() -> WorldData:
	return WorldData.create_new("m", 1, HeightMath.OCEAN)


func test_bloc_debloque_est_un_ocean():
	var w := _ocean()
	assert_true(w.unlock_chunk(Vector2i(5, 6)))
	assert_eq(w.get_height(Vector2i(5, 6)).value(10, 10), HeightMath.OCEAN)
	assert_true(HeightMath.is_water(w, Vector2(5600, 6600)))
	assert_null(w.get_height(Vector2i(4, 6)))
	assert_almost_eq(HeightMath.at(w, Vector2(4600, 6600)), HeightMath.OCEAN)


func test_monter_au_centre_plus_vite_qu_au_bord():
	var w := _ocean()
	var b := HeightBrush.begin(w, 200, 90, true)
	b.step_to(P, 1.0)
	var centre := HeightMath.at(w, P)
	var side := HeightMath.at(w, P + Vector2(70, 0))
	assert_true(centre > side + 20.0, "%f et %f" % [centre, side])
	assert_true(side > HeightMath.OCEAN)
	assert_almost_eq(HeightMath.at(w, P + Vector2(110, 0)), HeightMath.OCEAN)


func test_monter_s_arrete_a_la_terre():
	var w := _ocean()
	var b := HeightBrush.begin(w, 200, 180, true)
	for i in 30:
		b.step_to(P, 0.1)
	assert_almost_eq(HeightMath.at(w, P), HeightMath.LAND)


func test_creuser_s_arrete_a_l_ocean():
	var w := WorldData.create_new("m", 1)
	var b := HeightBrush.begin(w, 200, 180, false)
	for i in 30:
		b.step_to(P, 0.1)
	assert_almost_eq(HeightMath.at(w, P), HeightMath.OCEAN)


func test_petits_pas_accumules_font_monter():
	var w := _ocean()
	var b := HeightBrush.begin(w, 400, 30, true)
	for i in 100:
		b.step_to(P, 0.01) # 0.3 level each
	var gain := HeightMath.at(w, P) - HeightMath.OCEAN
	assert_true(absf(gain - 30.0) < 6.0, "gain %f" % gain) # the noise makes it ± 15 %


func test_terre_ferme_intacte_en_montant():
	var w := WorldData.create_new("m", 1, 150)
	var b := HeightBrush.begin(w, 200, 90, true)
	b.step_to(P, 1.0)
	assert_eq(b.end().size(), 0)


func test_etapes_selon_la_hauteur():
	var expected := {24: HeightMath.Stage.OCEAN, 110: HeightMath.Stage.HAUT_FOND, 120: HeightMath.Stage.SABLE,
			130: HeightMath.Stage.PLAGE_MOUILLEE, 140: HeightMath.Stage.PLAGE, 150: HeightMath.Stage.SOL}
	for h in expected:
		assert_eq(HeightMath.stage(h), expected[h], str(h))


func test_coup_sur_deux_blocs():
	var w := _ocean()
	var b := HeightBrush.begin(w, 200, 90, true)
	b.step_to(Vector2(7168, 6656), 1.0)
	assert_eq(b.end().size(), 2)
	# no seam: both sides of the border agree
	assert_true(absf(HeightMath.at(w, Vector2(7166, 6656)) - HeightMath.at(w, Vector2(7170, 6656))) < 12.0)


func test_fin_rend_avant_et_apres():
	var w := _ocean()
	var b := HeightBrush.begin(w, 100, 90, true)
	b.step_to(P, 0.5)
	var r := b.end()
	assert_eq(r.keys(), [C])
	assert_eq(r[C][0].count(HeightMath.OCEAN), 256 * 256)
	assert_eq(r[C][1], w.get_height(C).bytes())


func test_cellules_mouillees():
	var h := HeightChunk.create(C, HeightMath.LAND)
	assert_eq(h.wet_runs().size(), 0)
	for ty in 8:
		for tx in range(8, 16):
			h.data[ty * 256 + tx] = 50
	h.touch()
	assert_eq(h.wet_runs(), [[0, 2, 4], [1, 2, 4]])
