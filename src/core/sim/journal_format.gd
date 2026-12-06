class_name JournalFormat
extends RefCounted
## How the journal reads (spec « Le journal »): sessions from the most recent, one line per entry, and the short
## « depuis » and « vu » texts of the sheet and the registry.

const DAY := 1440.0
const EVENING := 1020 # a session started today from 17:00 is « Ce soir »


## [{title, range, entries}], the most recent session first, the entries of each from the most recent. A session runs
## from a connexion to its deconnexion; a departure or a return outside a session is a session of its own.
static func sessions(journal: Array[JournalEntry], now: float) -> Array[Dictionary]:
	var groups: Array = [] # [entries: Array, closed: bool]
	var open: Array = []
	var is_open := false
	for e in journal:
		if e.k == "connexion":
			if is_open:
				groups.append([open, true])
			open = [e]
			is_open = true
		elif e.k == "deconnexion":
			if not is_open:
				open = []
			open.append(e)
			groups.append([open, true])
			open = []
			is_open = false
		elif not is_open and (e.k == "depart" or e.k == "retour"):
			groups.append([[e], true])
		else:
			if not is_open:
				open = []
				is_open = true
			open.append(e)
	if is_open:
		groups.append([open, false])
	var out: Array[Dictionary] = []
	for gi in range(groups.size() - 1, -1, -1):
		var entries: Array = groups[gi][0]
		var start: float = entries[0].t
		var end: float = entries[entries.size() - 1].t
		var live: bool = not groups[gi][1] and gi == groups.size() - 1
		var range_text := GameClock.fmt_hm(start)
		if live:
			range_text += " – maintenant"
		elif end > start:
			range_text += " – " + GameClock.fmt_hm(end)
		var rev := entries.duplicate()
		rev.reverse()
		out.append({"title": _title(start, now), "range": range_text, "entries": rev})
	return out


## {verb, text, who_name}: the verb next to the time, the line itself, and the other adventurer's name, if any.
static func line(e: JournalEntry, names: Callable) -> Dictionary:
	var who := str(names.call(e.who)) if e.who >= 0 else ""
	var verb := ""
	var text := e.txt
	match e.k:
		"connexion":
			text = e.txt if e.txt != "" else "Se connecte"
		"deconnexion":
			text = e.txt if e.txt != "" else "Se déconnecte"
		"pense":
			verb = "pense"
		"dit":
			verb = "dit"
			text = "« %s »" % e.txt
		"repond":
			verb = "répond"
			text = "« %s »" % e.txt
		"rencontre":
			verb = "rencontre"
			text = "Retrouve %s, %dᵉ fois" % [who, e.n] if e.n > 1 else "Rencontre %s" % who
		"decouvre":
			verb = "découvre"
		"cherche":
			verb = "cherche"
		"renonce":
			verb = "renonce"
	return {"verb": verb, "text": text, "who_name": who}


## « 42 min », « 1 h 12 », « hier », « 3 jours ».
static func since(t: float, now: float) -> String:
	var d := maxf(0.0, now - t)
	var days := int(now / DAY) - int(t / DAY)
	if d < 720.0 or days == 0:
		return _duration(d)
	if days == 1:
		return "hier"
	return "%d jours" % days


## « maintenant » when online, else how long ago it was last seen.
static func seen(a: Adventurer, now: float) -> String:
	if a.online:
		return "maintenant"
	var d := maxf(0.0, now - a.derniere_presence)
	if d < 60.0:
		return "il y a %d min" % int(d)
	if d < DAY:
		return "il y a %d h" % int(d / 60.0)
	return "il y a %d j" % int(d / DAY)


static func _duration(d: float) -> String:
	var m := int(d)
	if m < 60:
		return "%d min" % m
	if m % 60 == 0:
		return "%d h" % (m / 60)
	return "%d h %02d" % [m / 60, m % 60]


static func _title(start: float, now: float) -> String:
	var days := int(now / DAY) - int(start / DAY)
	if days <= 0:
		return "Ce soir" if fposmod(start, DAY) >= EVENING else "Aujourd'hui"
	if days == 1:
		return "Hier"
	return "Jour %d" % (int(start / DAY) + 1)
