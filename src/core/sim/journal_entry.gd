class_name JournalEntry
extends RefCounted
## One line of an adventurer's journal (ADR-0017 §1): when, what kind, the text, who with and how many times.

const KINDS := ["connexion", "deconnexion", "pense", "dit", "repond", "rencontre", "decouvre", "cherche", "renonce",
	"depart", "retour"]
## Journal filters of this palier: filter key -> kinds it shows.
const FILTERS := {"pensees": ["pense"], "paroles": ["dit", "repond"], "rencontres": ["rencontre"],
	"connexions": ["connexion", "deconnexion", "depart", "retour"], "decouvertes": ["decouvre"]}
## Filters of the next paliers, shown greyed: [key, label, what brings them].
const FUTURE_FILTERS := [["combats", "Combats", "les combats"], ["butin", "Butin", "les objets"],
	["echanges", "Échanges", "l'hôtel des ventes"], ["quetes", "Quêtes", "les quêtes"], ["metiers", "Métiers", "les métiers"]]

var t := 0.0
var k := ""
var txt := ""
var who := -1
var n := 0


static func make(at: float, kind: String, text := "", other := -1, times := 0) -> JournalEntry:
	var e := JournalEntry.new()
	e.t = at
	e.k = kind
	e.txt = text
	e.who = other
	e.n = times
	return e


func to_dict() -> Dictionary:
	var d := {"t": t, "k": k}
	if txt != "":
		d["txt"] = txt
	if who >= 0:
		d["who"] = who
	if n > 0:
		d["n"] = n
	return d


static func from_dict(d: Dictionary) -> JournalEntry:
	return make(float(d.get("t", 0.0)), str(d.get("k", "")), str(d.get("txt", "")), int(d.get("who", -1)),
		int(d.get("n", 0)))
