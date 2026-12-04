extends TestCase


func test_quantize_somme_exacte():
	for w in [[1.0, 1.0, 1.0], [0.1, 0.2, 0.7], [0.333, 0.333, 0.334, 0, 0, 0, 0, 0]]:
		var b := WeightMath.quantize(PackedFloat32Array(w))
		var s := 0
		for v in b:
			s += v
		assert_eq(s, 255, str(w))
	assert_eq(WeightMath.quantize(PackedFloat32Array([0, 0])), PackedByteArray([255, 0]))


func test_profil_de_touche():
	assert_eq(WeightMath.dab_falloff(0.0, 0.0), 1.0)
	assert_eq(WeightMath.dab_falloff(1.0, 0.5), 0.0)
	assert_eq(WeightMath.dab_falloff(0.4, 0.5), 1.0)
	assert_true(WeightMath.dab_falloff(0.7, 0.5) < 1.0 and WeightMath.dab_falloff(0.7, 0.5) > 0.0)
