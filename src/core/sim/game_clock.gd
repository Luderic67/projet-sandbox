class_name GameClock
extends RefCounted
## The game time (ADR-0017 §2): minutes since Day 1, 00:00. One real second is one game minute.

const OPENING := 1080.0 ## Day 1, 18:00: a new server opens in the evening.
const MINUTES_PER_DAY := 1440

var minutes := 0.0
var paused := false


## Advances by real_seconds (one game minute each); returns the game minutes advanced (0 when paused).
func advance(real_seconds: float) -> float:
	if paused or real_seconds <= 0.0:
		return 0.0
	minutes += real_seconds
	return real_seconds


func day() -> int:
	return int(minutes / MINUTES_PER_DAY) + 1


func minute_of_day() -> int:
	return int(minutes) % MINUTES_PER_DAY


func hour() -> int:
	return minute_of_day() / 60


func label() -> String:
	return "Jour %d · %s" % [day(), fmt_hm(minutes)]


## « 21:40 » for a time in game minutes (the day is ignored).
static func fmt_hm(m: float) -> String:
	var mod := int(m) % MINUTES_PER_DAY
	return "%02d:%02d" % [mod / 60, mod % 60]
