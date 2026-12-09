class_name Adventurer
extends RefCounted
## One simulated player of the MMO (ADR-0017 §1): identity, personality, habits, saved state, journal and relations,
## plus the state of the session in progress, which is not saved (a reload starts every walker on a new decision).

enum Status { EN_LIGNE, HORS_LIGNE, PARTI, REVENU }
enum Caractere { ENJOUE, NEUTRE, RONCHON }

const WISHES := ["metiers", "exploration", "quetes", "social", "combat"]
const WISH_NAMES := {"metiers": "Métiers", "exploration": "Exploration", "quetes": "Quêtes", "social": "Social",
	"combat": "Combat"}
const STATUS_NAMES := ["En ligne", "Hors ligne", "Parti", "Revenu"]
const CARACTERE_KEYS := ["enjoue", "neutre", "ronchon"]

# identity
var id := 0
var nom := ""
var race_id := 0
var graine := 0
var inscrit := 0.0
# personality
var penchants := PackedFloat32Array([0, 0, 0, 0, 0])
var patience := 0.5
var bavardage := 0.5
var caractere := Caractere.NEUTRE
# habits
var profil := "soir"
var debut := 1080
var duree := 120
var frequence := "quotidien"
# state
var status := Status.HORS_LIGNE
var online := false
var humeur := 70.0
var pos := Vector2.ZERO
var temps_de_jeu := 0.0
var derniere_presence := 0.0
# complaints and departures
var plaintes := {} # complaint key -> Array of game minutes
var mauvaises_sessions := 0
var depart := {} # {t, raison, changes}
var retours := 0
var race_snapshot := {}
# places
var visites := {} # Vector2i place cell -> game minute of the last visit
var coins := {} # Vector2i place cell -> score
var journal: Array[JournalEntry] = []
var relations := {} # other id -> Relation

# session in progress (not saved)
var activity := ""
var path := PackedVector2Array()
var target := Vector2.ZERO
var next_think := 0.0
var patience_left := 0.0
var seek_wish := ""
var talk_with := -1
var session_start := 0.0
var session_end := 0.0
var session_mood_gain := 0.0
var session_renounced := false
var dir := 0 # CharacterModel.Dir
var moving := false
var run := false
var last_think := 0.0
var last_complaint := 0.0
var idle_until := 0.0
var act_steps := 0 ## discoveries of the current exploration, lines of the current conversation
var half_warned := false
var last_said := ""
var last_place := "" ## the last place noted as discovered this session
var activity_since := 0.0 ## game minute the current activity started (the sheet's « depuis »)
var lane := 0.0 ## own lateral offset in [-1, 1] (ADR-0020 §6)
var lane_phase := 0.0 ## phase of its slow drift
var lane_hw := -1.0 ## cached half corridor of the current segment, -1 to compute
var lane_key := -1 ## path size when lane_hw was computed


func main_wish() -> String:
	var best := 0
	for i in range(1, penchants.size()):
		if penchants[i] > penchants[best]:
			best = i
	return WISHES[best]


func wish_index(w: String) -> int:
	return WISHES.find(w)


func to_dict() -> Dictionary:
	var vis := []
	for c in visites:
		vis.append([c.x, c.y, visites[c]])
	var cns := []
	for c in coins:
		cns.append([c.x, c.y, coins[c]])
	var jr := []
	for e in journal:
		jr.append(e.to_dict())
	var rel := []
	for o in relations:
		rel.append((relations[o] as Relation).to_dict())
	return {
		"id": id, "nom": nom, "race_id": race_id, "graine": graine, "inscrit": inscrit,
		"penchants": Array(penchants), "patience": patience, "bavardage": bavardage, "caractere": caractere,
		"profil": profil, "debut": debut, "duree": duree, "frequence": frequence,
		"status": status, "online": online, "humeur": humeur, "pos": [pos.x, pos.y],
		"temps_de_jeu": temps_de_jeu, "derniere_presence": derniere_presence,
		"plaintes": plaintes, "mauvaises_sessions": mauvaises_sessions, "depart": depart, "retours": retours,
		"race_snapshot": race_snapshot, "visites": vis, "coins": cns, "journal": jr, "relations": rel,
	}


static func from_dict(d: Dictionary) -> Adventurer:
	var a := Adventurer.new()
	a.id = int(d.get("id", 0))
	a.nom = str(d.get("nom", ""))
	a.race_id = int(d.get("race_id", 0))
	a.graine = int(d.get("graine", 0))
	a.inscrit = float(d.get("inscrit", 0.0))
	var p: Array = d.get("penchants", [])
	for i in mini(p.size(), WISHES.size()):
		a.penchants[i] = clampf(float(p[i]), 0.0, 1.0)
	a.patience = clampf(float(d.get("patience", 0.5)), 0.0, 1.0)
	a.bavardage = clampf(float(d.get("bavardage", 0.5)), 0.0, 1.0)
	a.caractere = clampi(int(d.get("caractere", Caractere.NEUTRE)), 0, 2) as Caractere
	a.profil = str(d.get("profil", "soir"))
	a.debut = posmod(int(d.get("debut", 1080)), 1440)
	a.duree = clampi(int(d.get("duree", 120)), 30, 240)
	a.frequence = str(d.get("frequence", "quotidien"))
	a.status = clampi(int(d.get("status", Status.HORS_LIGNE)), 0, 3) as Status
	a.online = bool(d.get("online", false))
	a.humeur = clampf(float(d.get("humeur", 70.0)), 0.0, 100.0)
	var ps: Array = d.get("pos", [0, 0])
	if ps.size() == 2:
		a.pos = Vector2(float(ps[0]), float(ps[1]))
	a.temps_de_jeu = float(d.get("temps_de_jeu", 0.0))
	a.derniere_presence = float(d.get("derniere_presence", 0.0))
	var pl: Dictionary = d.get("plaintes", {})
	for key in pl:
		var times := []
		for t in pl[key]:
			times.append(float(t))
		a.plaintes[str(key)] = times
	a.mauvaises_sessions = int(d.get("mauvaises_sessions", 0))
	a.depart = d.get("depart", {})
	a.retours = int(d.get("retours", 0))
	a.race_snapshot = d.get("race_snapshot", {})
	for v in d.get("visites", []):
		a.visites[Vector2i(int(v[0]), int(v[1]))] = float(v[2])
	for v in d.get("coins", []):
		a.coins[Vector2i(int(v[0]), int(v[1]))] = float(v[2])
	for e in d.get("journal", []):
		a.journal.append(JournalEntry.from_dict(e))
	for r in d.get("relations", []):
		var rel := Relation.from_dict(r)
		a.relations[rel.other] = rel
	return a
