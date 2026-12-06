class_name Phrasebook
extends RefCounted
## The phrases of the adventurers (ADR-0017 §4), by topic and by character, in data/phrases.json. pick() never gives
## back a phrase of `avoid` (the caller passes the speaker's last phrase and what was said around lately) and fills
## the place-holders {decor}, {lieu} and {nom}, preferring the phrases whose place-holders it can fill.

const PATH := "res://data/phrases.json"
const MIN_PER_CARACTERE := 8
const TOPICS := ["salut", "au_revoir", "plainte_recolte", "plainte_monstres", "plainte_quetes", "plainte_personne",
	"plainte_tour", "question_recolte", "question_monstres", "question_quetes", "reponse_oui", "reponse_non",
	"decor_dense", "decor_vide", "decor_vegetation", "decor_rochers", "repere_ressource", "nouveau_bloc", "decouverte",
	"humeur_bonne", "humeur_mauvaise", "menace_depart", "retour"]
const HOLDERS := ["decor", "lieu", "nom"]
## Used only when no phrase of a topic can do without a missing place-holder.
const FALLBACK := {"decor": "arbres", "lieu": "par ici", "nom": "toi"}

var _phrases := {} # topic -> [enjoue: Array, neutre: Array, ronchon: Array]


func load_from_file(path := PATH) -> PackedStringArray:
	var errors := PackedStringArray()
	_phrases.clear()
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		errors.append("%s : fichier illisible" % path)
		return errors
	for topic in TOPICS:
		if not data.has(topic) or not data[topic] is Dictionary:
			errors.append("sujet « %s » absent" % topic)
			continue
		var lists := []
		for key in Adventurer.CARACTERE_KEYS:
			var l = data[topic].get(key, [])
			var clean := []
			if l is Array:
				for p in l:
					if p is String and p != "":
						clean.append(p)
			if clean.size() < MIN_PER_CARACTERE:
				errors.append("sujet « %s », caractère « %s » : %d tournures, il en faut %d" % [topic, key,
					clean.size(), MIN_PER_CARACTERE])
			lists.append(clean)
		_phrases[topic] = lists
	return errors


func count(topic: String, caractere: int) -> int:
	return (_phrases[topic][caractere] as Array).size() if _phrases.has(topic) else 0


func has_template(text: String) -> bool:
	for topic in _phrases:
		for l in _phrases[topic]:
			if text in l:
				return true
	return false


func pick(topic: String, caractere: int, rng: RandomNumberGenerator, vars := {}, avoid := PackedStringArray()) -> String:
	if not _phrases.has(topic):
		return ""
	var all: Array = _phrases[topic][clampi(caractere, 0, 2)]
	if all.is_empty():
		return ""
	var fillable := all.filter(func(p): return _fillable(p, vars))
	var pool := fillable if not fillable.is_empty() else all
	var fresh := []
	for p in pool:
		if not _fill(p, vars) in avoid:
			fresh.append(p)
	if fresh.is_empty():
		fresh = pool
	return _fill(fresh[rng.randi_range(0, fresh.size() - 1)], vars)


static func _fillable(p: String, vars: Dictionary) -> bool:
	for h in HOLDERS:
		if ("{%s}" % h) in p and not vars.has(h):
			return false
	return true


static func _fill(p: String, vars: Dictionary) -> String:
	for h in HOLDERS:
		p = p.replace("{%s}" % h, str(vars.get(h, FALLBACK[h])))
	return p
