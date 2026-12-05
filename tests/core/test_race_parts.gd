extends TestCase


const PARTS := ["yeux", "oreilles", "coiffure", "cornes", "queue", "bouche", "nez", "pilosite", "motifs", "ailes"]
const COUNTS := [7, 7, 8, 6, 6, 6, 6, 5, 7, 5]


func _catalogue() -> RacePartRegistry:
	var r := RacePartRegistry.new()
	assert_eq(r.load_from_file(RacePartRegistry.DEFAULT_PATH).size(), 0)
	return r


func _variant(id: String, couleur := "peau") -> Dictionary:
	return {"id": id, "name": id, "dessin": "x_" + id, "couleur": couleur}


func _part(n: int, couleur := "peau") -> Dictionary:
	var vs := []
	for i in n:
		vs.append(_variant("v%d" % i, couleur))
	return {"id": "p", "name": "P", "variantes": vs}


func test_les_dix_pieces_dans_l_ordre():
	var r := _catalogue()
	assert_eq(Array(r.part_ids()), PARTS)
	for i in PARTS.size():
		assert_eq(r.variant_ids(PARTS[i]).size(), COUNTS[i], PARTS[i])
	assert_eq(r.part_name("nez"), "Nez / museau")
	assert_eq(r.part_name("motifs"), "Motifs de peau")


func test_une_variante_porte_son_nom_et_sa_couleur():
	var r := _catalogue()
	var meche := r.variant("coiffure", "meche")
	assert_eq(meche["name"], "mèche")
	assert_eq(meche["couleur"], "cheveux")
	assert_eq(meche["dessin"], "coiffure_meche")
	assert_eq(r.variant("cornes", "aucune")["dessin"], "")
	assert_eq(r.variant("queue", "pompon")["couleur"], "cheveux")
	assert_eq(r.variant("queue", "lezard")["couleur"], "peau")
	assert_eq(r.variant("yeux", "grands")["name"], "grands (couleur)")
	assert_true(r.has_variant("ailes", "chauve_souris"))
	assert_false(r.has_variant("ailes", "papillon"))
	assert_eq(r.variant("ailes", "papillon"), {})


func test_cinquante_cinq_dessins():
	var r := _catalogue()
	assert_eq(r.dessins().size(), 55)


func test_une_piece_de_quatre_variantes_est_refusee():
	var r := RacePartRegistry.new()
	var errors := r.load_from_string(JSON.stringify({"pieces": [_part(4)]}))
	assert_eq(errors.size(), 1)
	assert_eq(r.part_ids().size(), 0)


func test_une_couleur_inconnue_est_refusee():
	var r := RacePartRegistry.new()
	var errors := r.load_from_string(JSON.stringify({"pieces": [_part(5, "rouge")]}))
	assert_eq(errors.size(), 1)
	assert_eq(r.part_ids().size(), 0)


func test_json_illisible():
	var r := RacePartRegistry.new()
	assert_eq(r.load_from_string("{").size(), 1)
	assert_eq(r.part_ids().size(), 0)
