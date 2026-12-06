class_name SimStats
extends RefCounted
## The figures of the HUD (spec « Ce que voit le joueur »), read from the simulation state: who is online, their mean
## mood, what they complain about most, and today's departures and returns.

const COMPLAINT_WINDOW := 180.0 ## game minutes: a complaint counts for three hours
const DELTA_WINDOW := 60.0 ## game minutes: the deltas compare with an hour ago


static func online_count(state: SimState) -> int:
	return state.online().size()


## The mean mood of the players online, rounded; 0 when nobody is online.
static func mood_avg(state: SimState) -> int:
	var on := state.online()
	if on.is_empty():
		return 0
	var sum := 0.0
	for a in on:
		sum += a.humeur
	return roundi(sum / on.size())


## The players online now minus an hour ago; 0 without a snapshot that old.
static func online_delta(state: SimState) -> int:
	var h := _hour_ago(state)
	return 0 if h.is_empty() else online_count(state) - int(h["online"])


## The mean mood now minus an hour ago; 0 without a snapshot that old.
static func mood_delta(state: SimState) -> int:
	var h := _hour_ago(state)
	return 0 if h.is_empty() else mood_avg(state) - int(h["mood"])


## The latest snapshot taken at least DELTA_WINDOW minutes ago, {} if none.
static func _hour_ago(state: SimState) -> Dictionary:
	var limit := state.clock.minutes - DELTA_WINDOW
	var best := {}
	for h in state.hourly:
		if float(h["t"]) <= limit + 0.001:
			best = h
	return best


## The complaint the most players online made in the last three hours: {key, text, share} (share in % of the players
## online), {} when nobody complained. Ties go to the order of Activities.COMPLAINT_TEXTS.
static func top_complaint(state: SimState) -> Dictionary:
	var on := state.online()
	if on.is_empty():
		return {}
	var since := state.clock.minutes - COMPLAINT_WINDOW
	var best := ""
	var best_n := 0
	for key in Activities.COMPLAINT_TEXTS:
		var n := 0
		for a in on:
			for t in a.plaintes.get(key, []):
				if float(t) >= since:
					n += 1
					break
		if n > best_n:
			best = key
			best_n = n
	if best_n == 0:
		return {}
	return {"key": best, "text": Activities.COMPLAINT_TEXTS[best], "share": roundi(100.0 * best_n / on.size())}


## The players who left and those who came back during the current day.
static func today(state: SimState) -> Dictionary:
	var day := state.clock.day()
	var left := 0
	var back := 0
	for a in state.adventurers:
		if a.status == Adventurer.Status.PARTI and not a.depart.is_empty() \
				and int(float(a.depart.get("t", -1.0)) / GameClock.MINUTES_PER_DAY) + 1 == day:
			left += 1
		for e in a.journal:
			if e.k == "retour" and int(e.t / GameClock.MINUTES_PER_DAY) + 1 == day:
				back += 1
	return {"partis": left, "revenus": back}
