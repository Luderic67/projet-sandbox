class_name AdventurerRoller
extends RefCounted
## Draws an adventurer from its number (ADR-0017 §1 and §4). Every trait has its own hash fnv1a("graine|trait"), so
## the same number always gives the same person.

const NAMES_PATH := "res://data/adventurer_names.json"
## Example races recognised by their name; any other race draws from the common list.
const RACE_LISTS := {"Humains": "humains", "Orcs": "orcs", "Elfes sylvains": "elfes", "Elfes": "elfes",
	"Lapinins": "lapinins"}
## Profile -> [first start minute, last start minute] (the night one runs past midnight), weight.
const PROFILES := {"matin": [420, 540], "midi": [720, 780], "apres_midi": [840, 1020], "soir": [1080, 1260],
	"nuit": [1320, 1500]}
const PROFILE_WEIGHTS := {"matin": 10, "midi": 10, "apres_midi": 15, "soir": 50, "nuit": 15}
const FREQUENCIES := {"quotidien": 50, "un_sur_deux": 30, "parfois": 20}
const CARACTERE_WEIGHTS := [30, 45, 25]


static func load_names(path := NAMES_PATH) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("%s : liste de noms illisible" % path)
		return {"commune": ["Aventurier"]}
	return data


static func roll(id: int, graine: int, race: RaceDef, names: Dictionary, taken: Dictionary, inscrit: float) -> Adventurer:
	var a := Adventurer.new()
	a.id = id
	a.graine = graine
	a.race_id = race.id
	a.inscrit = inscrit
	a.nom = _name(graine, race.name, names, taken)
	# 1 or 2 strong wishes, chosen by highest score
	var strong := 1 if unit(graine, "fortes") < 0.6 else 2
	var order := range(Adventurer.WISHES.size())
	order.sort_custom(func(x, y): return _hash(graine, "envie|%s" % Adventurer.WISHES[x]) > _hash(graine, "envie|%s" % Adventurer.WISHES[y]))
	for rank in order.size():
		var w: int = order[rank]
		var u := unit(graine, "penchant|%s" % Adventurer.WISHES[w])
		a.penchants[w] = 0.6 + 0.4 * u if rank < strong else 0.05 + 0.4 * u
	a.patience = unit(graine, "patience")
	a.bavardage = unit(graine, "bavardage")
	a.caractere = _weighted_index(CARACTERE_WEIGHTS, unit(graine, "caractere")) as Adventurer.Caractere
	a.profil = _weighted_key(PROFILE_WEIGHTS, unit(graine, "profil"))
	var r: Array = PROFILES[a.profil]
	a.debut = posmod(r[0] + int(round(unit(graine, "debut") * (r[1] - r[0]) / 5.0)) * 5, 1440)
	# 30..240, median about 120
	a.duree = clampi(int(round((30.0 + 210.0 * pow(unit(graine, "duree"), 1.22)) / 5.0)) * 5, 30, 240)
	a.frequence = _weighted_key(FREQUENCIES, unit(graine, "frequence"))
	a.humeur = SimTuning.MOOD_START + (8.0 if a.caractere == Adventurer.Caractere.ENJOUE else
		(-8.0 if a.caractere == Adventurer.Caractere.RONCHON else 0.0))
	return a


static func unit(graine: int, trait_name: String) -> float:
	return _hash(graine, trait_name) / 4294967296.0


static func _hash(graine: int, trait_name: String) -> int:
	return RaceRoller.fnv1a("%d|%s" % [graine, trait_name])


static func _name(graine: int, race_name: String, names: Dictionary, taken: Dictionary) -> String:
	var lists: Array[String] = []
	if RACE_LISTS.has(race_name):
		lists.append(RACE_LISTS[race_name])
	lists.append("commune")
	for l in lists:
		var free := []
		for n in names.get(l, []):
			if not taken.has(n):
				free.append(n)
		if not free.is_empty():
			return free[_hash(graine, "nom|%s" % l) % free.size()]
	var common: Array = names.get("commune", ["Aventurier"])
	var base: String = common[_hash(graine, "nom|commune") % common.size()]
	var k := 2
	while taken.has("%s %d" % [base, k]):
		k += 1
	return "%s %d" % [base, k]


static func _weighted_index(weights: Array, u: float) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var acc := 0.0
	for i in weights.size():
		acc += weights[i]
		if u * total < acc:
			return i
	return weights.size() - 1


static func _weighted_key(weights: Dictionary, u: float) -> String:
	var keys := weights.keys()
	return keys[_weighted_index(weights.values(), u)]
