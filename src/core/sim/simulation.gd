class_name Simulation
extends RefCounted
## Runs the adventurers (ADR-0017 §2 to §4): opens the server, follows the clock, connects and disconnects each one
## at its slot of the day, lets at most MAX_THINKS_PER_STEP of them think per step, and walks them along their paths.
## The state lives in WorldData.sim; this object only holds what is rebuilt from it.

signal bubble(adventurer_id: int, kind: String, text: String)
signal connected(id: int)
signal disconnected(id: int)
signal status_changed(id: int)
## Something worth saving happened (a connection, a departure…).
signal progressed

const ARRIVAL_SPREAD := 20.0
const PLAYS := {"quotidien": 1.0, "un_sur_deux": 0.5, "parfois": 0.35}
const EXPLORE_STEPS := 4 ## discoveries before an explorer picks again
const RESOURCE_RADIUS := 120.0
const RECENT_RADIUS := 300.0
const RECENT_MINUTES := 2.0
const MAX_COMPLAINTS := 20 ## per key
const MEET_COOLDOWN := 15.0 ## game minutes before the same two meet again
const REASON_WINDOW := 4320.0 ## game minutes (3 days)
const RETURN_MOOD := 60.0
const NOON := 720
const HOURLY_KEEP := 48.0
const RESUME_MIN := 5.0 ## game minutes an adventurer online at save time stays at least
const TOUR_THOUGHT := "J'ai fait le tour."

var state: SimState
var world: WorldData
var decor_registry: DecorTypeRegistry
var race_parts: RacePartRegistry
var phrases := Phrasebook.new()
var names := {}
var rng := RandomNumberGenerator.new()

var _nav := NavGrid.new()
const LANE_FADE := 40.0
var _space: TraceSpace
var _nav_rev := -1
var _decor_cells := {} # decor id -> Vector2i place cell
var _slots := {} # adventurer id -> {day: Vector2(start, end) or Vector2.INF}
var _talks: Array = [] # {a, b, n, i, next, asked}: conversations in progress (not saved)
## Thinks done since setup (tests and the bench).
var thinks := 0
var _painted := {} # Vector2i chunk -> game minute (int) of its last counted painting
var _recent: Array = [] # [game minute, position, phrase] said lately


## space: water, paths and bridges (ADR-0020), null on a world without them (tests of earlier paliers).
func setup(p_world: WorldData, p_decor_registry: DecorTypeRegistry, p_race_parts: RacePartRegistry,
		space: TraceSpace = null) -> void:
	_space = space
	world = p_world
	state = world.sim
	decor_registry = p_decor_registry
	race_parts = p_race_parts
	names = AdventurerRoller.load_names()
	phrases.load_from_file()
	_nav.bind(world, decor_registry, space, state.wear)
	_nav_rev = _nav.revision
	rng.seed = RaceRoller.fnv1a("%d|simulation" % world.world_seed)
	if state.opened:
		rng.state = state.rng_state
	_index_decor()
	world.layer_decor_changed.connect(_on_decor_changed)
	world.layers_changed.connect(_on_layers_changed)
	world.chunk_unlocked.connect(_on_chunk_unlocked)
	world.layer_chunk_changed.connect(_on_chunk_painted)
	world.height_settled.connect(_on_ground_moved)
	if state.opened:
		_dry_arrival()
		_resume()


## After a load: an adventurer whose race is gone leaves for good (no snapshot: a neutral portrait); those online
## stay online where they were, on a new decision, until the end of their slot of the day.
func _resume() -> void:
	var now := state.clock.minutes
	var day := state.clock.day()
	for a in state.adventurers:
		if a.status != Adventurer.Status.PARTI and world.race_by_id(a.race_id) == null:
			if a.online:
				_disconnect(a, now, "", false)
			_leave(a, now, "race", "Quitte le jeu : %s" % Activities.COMPLAINT_TEXTS["race"])
			continue
		if not a.online:
			continue
		var end := now
		for d in [day - 1, day]:
			var sl := slot(a, d)
			if sl != Vector2.INF and now >= sl.x and now < sl.y:
				end = sl.y
		a.pos = _nav.nearest_free(a.pos)
		_reset_session(a, now, maxf(end, now + RESUME_MIN))
		a.next_think = now


func nav() -> NavGrid:
	return _nav


func place_of(p: Vector2) -> String:
	return PlaceNamer.name_of(p, state.arrival, world, decor_registry)


func step(real_delta: float) -> void:
	if not state.opened:
		_open()
	var advanced := state.clock.advance(real_delta)
	if advanced <= 0.0:
		return
	var now := state.clock.minutes
	if floorf((now - advanced) / 60.0) < floorf(now / 60.0):
		_snapshot(floorf(now / 60.0) * 60.0)
	if floorf((now - advanced - NOON) / GameClock.MINUTES_PER_DAY) < floorf((now - NOON) / GameClock.MINUTES_PER_DAY):
		check_returns(now)
	_schedule(now, advanced)
	_think_due(now)
	_talk_tick(now)
	_move(real_delta)
	state.rng_state = rng.state


## Keeps the figures of the hour that just struck (at most HOURLY_KEEP of them).
func _snapshot(t: float) -> void:
	state.hourly.append({"t": t, "online": SimStats.online_count(state), "mood": SimStats.mood_avg(state)})
	_nav.refresh_wear(state.clock.minutes) # the natural trails regrow (ADR-0020 §5)
	if state.hourly.size() > HOURLY_KEEP:
		state.hourly.pop_front()


func force_think(id: int) -> void:
	var a := state.by_id(id)
	if a != null and a.online:
		_think(a, state.clock.minutes)


# --- Opening and the day ---------------------------------------------------------------------------------

func _open() -> void:
	state.opened = true
	if state.clock.minutes < GameClock.OPENING:
		state.clock.minutes = GameClock.OPENING
	state.arrival = _arrival_point()
	var taken := {}
	for a in state.adventurers:
		taken[a.nom] = true
	var races := world.races
	var count := state.settings.opening_count
	if state.settings.debug_override_count > 0:
		count = state.settings.debug_override_count
	for i in count:
		if races.is_empty():
			break
		var race: RaceDef = races[rng.randi_range(0, races.size() - 1)]
		var id := state.next_id
		state.next_id += 1
		var graine := RaceRoller.fnv1a("%d|aventurier|%d" % [world.world_seed, id])
		var a := AdventurerRoller.roll(id, graine, race, names, taken, state.clock.minutes)
		a.pos = state.arrival
		taken[a.nom] = true
		state.adventurers.append(a)
	state.rng_state = rng.state
	progressed.emit()


## Debug (the measures): every player who has not left connects now, for a long session.
func debug_connect_all(minutes := 600.0) -> void:
	var now := state.clock.minutes
	for a in state.adventurers:
		if not a.online and a.status != Adventurer.Status.PARTI:
			_connect(a, now, now + minutes)


## Debug (the debug panel, ADR-0018): at most `count` players who are offline and have not left, picked at random,
## connect now for their usual session length. The pick has its own generator (the connection itself draws its
## arrival spot from the simulation's, like any connection).
## Returns the ids connected; nothing before the server opens.
func debug_connect_random(count: int) -> Array[int]:
	var ids: Array[int] = []
	if not state.opened:
		return ids
	var pool: Array[Adventurer] = []
	for a in state.adventurers:
		if not a.online and a.status != Adventurer.Status.PARTI:
			pool.append(a)
	var pick := RandomNumberGenerator.new()
	pick.randomize()
	var now := state.clock.minutes
	for i in mini(count, pool.size()):
		var a: Adventurer = pool.pop_at(pick.randi_range(0, pool.size() - 1))
		_connect(a, now, now + a.duree)
		ids.append(a.id)
	return ids


func _arrival_point() -> Vector2:
	var centre := Vector2.ONE * (WorldData.MAX_CHUNKS / 2.0) * WorldData.CHUNK_SIZE
	var p := _nav.nearest_free(centre)
	if _nav.is_free(p):
		return p
	var best := Vector2.INF
	for c in world.unlocked_coords():
		var q := _nav.nearest_free((Vector2(c) + Vector2(0.5, 0.5)) * WorldData.CHUNK_SIZE)
		if _nav.is_free(q) and (best == Vector2.INF or q.distance_to(centre) < best.distance_to(centre)):
			best = q
	return best if best != Vector2.INF else centre


## The slot of day `day` (1-based) as Vector2(start, end) in game minutes, or Vector2.INF when it does not play.
## The day of its sign-up, everyone comes in the 3 hours after the opening.
func slot(a: Adventurer, day: int) -> Vector2:
	var cache: Dictionary = _slots.get(a.id, {})
	if cache.has(day):
		return cache[day]
	var s := _draw_slot(a, day)
	if cache.size() > 4:
		cache.clear()
	cache[day] = s
	_slots[a.id] = cache
	return s


func _draw_slot(a: Adventurer, day: int) -> Vector2:
	var day_start := (day - 1) * float(GameClock.MINUTES_PER_DAY)
	var opening_day := int(a.inscrit / GameClock.MINUTES_PER_DAY) + 1
	if day < opening_day:
		return Vector2.INF
	var key := "jour|%d" % day
	var length := a.duree * (0.8 + 0.4 * AdventurerRoller.unit(a.graine, key + "|duree"))
	if day == opening_day:
		var start := a.inscrit + 180.0 * AdventurerRoller.unit(a.graine, key + "|ouverture")
		return Vector2(start, start + length)
	if AdventurerRoller.unit(a.graine, key + "|joue") >= PLAYS.get(a.frequence, 1.0):
		return Vector2.INF
	var start := day_start + a.debut + 60.0 * AdventurerRoller.unit(a.graine, key + "|heure") - 30.0
	return Vector2(start, start + length)


func _schedule(now: float, advanced: float) -> void:
	var day := state.clock.day()
	for a in state.adventurers:
		if a.online:
			a.temps_de_jeu += advanced
			a.derniere_presence = now
			if now >= a.session_end:
				_disconnect(a, now)
			continue
		if a.status == Adventurer.Status.PARTI:
			continue
		if a.humeur < SimTuning.MOOD_OFFLINE_CAP:
			a.humeur = minf(SimTuning.MOOD_OFFLINE_CAP, a.humeur + SimTuning.MOOD_OFFLINE_RECOVERY * advanced / 60.0)
		for d in [day - 1, day]:
			var s := slot(a, d)
			if s != Vector2.INF and now >= s.x and now < s.y and a.derniere_presence < s.x:
				_connect(a, now, s.y)
				break


func _connect(a: Adventurer, now: float, end: float) -> void:
	var first := a.temps_de_jeu <= 0.0
	var at := a.pos
	if first:
		at = state.arrival + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * ARRIVAL_SPREAD
	a.pos = _nav.nearest_free(at)
	a.online = true
	if a.status == Adventurer.Status.HORS_LIGNE:
		a.status = Adventurer.Status.EN_LIGNE
	a.derniere_presence = now
	_reset_session(a, now, end)
	a.journal.append(JournalEntry.make(now, "connexion"))
	connected.emit(a.id)
	progressed.emit()


func _reset_session(a: Adventurer, now: float, end: float) -> void:
	a.activity = ""
	a.activity_since = now
	a.path = PackedVector2Array()
	a.target = a.pos
	a.next_think = now + (RaceRoller.fnv1a("%d|think" % a.graine) % 60) / 60.0
	a.patience_left = 0.0
	a.seek_wish = ""
	a.talk_with = -1
	a.session_start = now
	a.session_end = end
	a.session_mood_gain = 0.0
	a.session_renounced = false
	a.moving = false
	a.run = false
	a.last_think = now
	a.idle_until = now
	a.act_steps = 0
	a.half_warned = false
	a.last_place = ""
	# Own lane (ADR-0020 §6), from the seed and the session: no draw from the shared generator.
	var h := RaceRoller.fnv1a("%d|lane|%d" % [a.graine, int(now)])
	a.lane = (h % 2001) / 1000.0 - 1.0
	a.lane_phase = float((h / 2001) % 628) / 100.0
	a.lane_hw = -1.0


func _disconnect(a: Adventurer, now: float, text := "", judge := true) -> void:
	for t in _talks.duplicate():
		if t["a"] == a or t["b"] == a:
			_end_talk(t, now)
	a.talk_with = -1
	a.online = false
	a.moving = false
	a.path = PackedVector2Array()
	a.derniere_presence = now
	if a.status == Adventurer.Status.EN_LIGNE:
		a.status = Adventurer.Status.HORS_LIGNE
	a.journal.append(JournalEntry.make(now, "deconnexion", text))
	disconnected.emit(a.id)
	progressed.emit()
	if judge:
		after_session(a, now)


# --- Thinking ---------------------------------------------------------------------------------------------

func _think_due(now: float) -> void:
	var due: Array[Adventurer] = []
	for a in state.adventurers:
		if a.online and a.next_think <= now:
			due.append(a)
	due.sort_custom(_due_first)
	for i in mini(due.size(), SimTuning.MAX_THINKS_PER_STEP):
		_think(due[i], now)


static func _due_first(x: Adventurer, y: Adventurer) -> bool:
	return x.next_think < y.next_think or (x.next_think == y.next_think and x.id < y.id)


func _think(a: Adventurer, now: float) -> void:
	var elapsed := clampf(now - a.last_think, 0.0, 10.0)
	a.last_think = now
	a.next_think = maxf(a.next_think + SimTuning.THINK_EVERY, now)
	thinks += 1
	if a.activity == "talk":
		return
	if a.humeur < SimTuning.MOOD_EARLY_LOGOFF:
		_leave_angry(a, now)
		return
	_look_around(a, now)
	if _try_meet(a, now):
		return
	match a.activity:
		"", "idle":
			if a.activity == "" or now >= a.idle_until:
				_choose(a, now)
		"exploration":
			_explore(a, now)
		"social":
			_social(a, now, elapsed)
		_:
			_seek(a, now, elapsed)
	if a.online and a.activity != "talk" and rng.randf() < SimTuning.thought_chance(a.bavardage):
		_thought(a, now)


func _context(a: Adventurer, now: float) -> Dictionary:
	var others := 0
	for o in state.adventurers:
		if o.online and o.id != a.id:
			others += 1
	var nothing := Activities.explore_target(a, state, _nav, world, rng) == Vector2.INF
	return {"nothing_to_explore": nothing, "others_online": others, "recent_failures": Activities.failures(a, now)}


func _choose(a: Adventurer, now: float) -> void:
	var previous := a.activity
	var next := Activities.choose(a, _context(a, now), rng)
	_start(a, next, now)
	if previous != "" and previous != "idle":
		_emote(a, "reflechit")


func _start(a: Adventurer, activity: String, now: float) -> void:
	a.activity = activity
	a.activity_since = now
	a.act_steps = 0
	a.half_warned = false
	a.run = false
	a.path = PackedVector2Array()
	if activity == "exploration":
		_explore(a, now)
	elif activity.begins_with("seek:") or activity == "social":
		a.seek_wish = activity.trim_prefix("seek:")
		a.patience_left = SimTuning.patience_minutes(a.patience, state.settings, a.status == Adventurer.Status.REVENU)
		a.last_complaint = now - SimTuning.COMPLAINT_EVERY * 0.5
		if activity == "social" and _social_target(a, now) != null:
			_social(a, now, 0.0)
			return
		_note(a, now, "cherche", Activities.SEEK_TEXTS[a.seek_wish])
		_seek(a, now, 0.0)


func _idle(a: Adventurer, now: float) -> void:
	a.activity = "idle"
	a.activity_since = state.clock.minutes
	a.path = PackedVector2Array()
	a.idle_until = now + rng.randf_range(1.0, 3.0)


## Records the place cell under the feet: a new or changed one is a discovery.
func _look_around(a: Adventurer, now: float) -> void:
	var c := PlaceNamer.cell_of(a.pos)
	if not Activities.is_new_place(a, c, state):
		return
	a.visites[c] = now
	a.coins[c] = float(a.coins.get(c, 0.0)) + SimTuning.MOOD_DISCOVERY
	var gain := minf(SimTuning.MOOD_DISCOVERY, SimTuning.MOOD_DISCOVERY_CAP - a.session_mood_gain)
	if gain > 0.0:
		a.session_mood_gain += gain
		_mood(a, gain)
	var lieu := place_of(a.pos)
	if lieu != a.last_place:
		a.last_place = lieu
		_note(a, now, "decouvre", lieu)
	if a.activity == "exploration":
		a.act_steps += 1
	var chunk := WorldData.chunk_coord_at(a.pos)
	if now - float(state.chunks_unlocked.get(chunk, -INF)) < 2.0 * GameClock.MINUTES_PER_DAY:
		_emote(a, "surpris")
		_think_aloud(a, now, "nouveau_bloc", {"lieu": lieu})
	else:
		_emote(a, "content")


func _explore(a: Adventurer, now: float) -> void:
	if not a.path.is_empty():
		return
	if a.act_steps >= EXPLORE_STEPS:
		_choose(a, now)
		return
	var to := Activities.explore_target(a, state, _nav, world, rng)
	if to == Vector2.INF:
		_note(a, now, "pense", TOUR_THOUGHT)
		bubble.emit(a.id, "pensee", TOUR_THOUGHT)
		_complain(a, now, "tour")
		_mood(a, SimTuning.MOOD_BOREDOM)
		_emote(a, "ennui")
		_idle(a, now)
		return
	_walk_to(a, to)


## A search that cannot succeed in this palier: it walks around, complains now and then, and gives up when its
## patience runs out.
func _seek(a: Adventurer, now: float, elapsed: float) -> void:
	var wish := a.seek_wish
	a.patience_left -= elapsed
	var full := SimTuning.patience_minutes(a.patience, state.settings, a.status == Adventurer.Status.REVENU)
	if a.patience_left <= 0.0:
		_note(a, now, "renonce", Activities.RENOUNCE_TEXTS[wish])
		_complain(a, now, Activities.COMPLAINTS[wish])
		_mood(a, SimTuning.MOOD_RENOUNCE)
		a.session_renounced = true
		_emote(a, "fache")
		_idle(a, now)
		return
	if not a.half_warned and a.patience_left < full * 0.5:
		a.half_warned = true
		_emote(a, "perdu")
	if now - a.last_complaint >= SimTuning.COMPLAINT_EVERY:
		a.last_complaint = now
		_say_complaint(a, now, wish)
	if a.path.is_empty():
		var to := Activities.seek_target(a, _nav, rng)
		if to != Vector2.INF:
			_walk_to(a, to)


func _say_complaint(a: Adventurer, now: float, wish: String) -> void:
	var topics: Array = Activities.SEEK_TOPICS[wish]
	if wish == "metiers":
		var seen := DecorSense.around(a.pos, RESOURCE_RADIUS, world, decor_registry)
		var by: Dictionary = seen["by_family"]
		if by.get("arbres", 0) + by.get("roches", 0) > 0:
			_say(a, now, "repere_ressource", {"decor": _resource_plural(a.pos)})
			return
	var topic: String = topics[0]
	if topics[1] != "" and rng.randf() < 0.5:
		topic = topics[1]
	_say(a, now, topic, {})


## The plural of the most frequent tree or rock type near p.
func _resource_plural(p: Vector2) -> String:
	var counts := {}
	for l in world.layers:
		for it in l.decor.in_circle(p, RESOURCE_RADIUS):
			var def := decor_registry.get_def(it.type_id)
			if def != null and (def.famille == "arbres" or def.famille == "roches"):
				counts[def.pluriel] = int(counts.get(def.pluriel, 0)) + 1
	var best := ""
	for k in counts:
		if best == "" or counts[k] > counts[best]:
			best = k
	return best


func _thought(a: Adventurer, now: float) -> void:
	var options: Array = [] # [topic, vars, mood, spot]
	var near := DecorSense.around(a.pos, 160.0, world, decor_registry)
	if near["count"] >= 5:
		var topic := "decor_dense"
		if near["dominant_family"] == "roches":
			topic = "decor_rochers"
		elif near["dominant_family"] == "vegetation":
			topic = "decor_vegetation"
		var def := decor_registry.get_def(near["dominant_type"])
		options.append([topic, {"decor": def.pluriel if def != null else "arbres"}, SimTuning.MOOD_NICE_SPOT, true])
	elif DecorSense.around(a.pos, 250.0, world, decor_registry)["count"] == 0:
		options.append(["decor_vide", {}, SimTuning.MOOD_EMPTY_SPOT, false])
	if a.humeur < 35.0:
		options.append(["menace_depart" if rng.randf() < 0.5 else "humeur_mauvaise", {}, 0.0, false])
	elif a.humeur > 75.0:
		options.append(["humeur_bonne", {}, 0.0, false])
	if options.is_empty():
		return
	var o: Array = options[rng.randi_range(0, options.size() - 1)]
	_think_aloud(a, now, o[0], o[1])
	_mood(a, o[2])
	if o[3]:
		var c := PlaceNamer.cell_of(a.pos)
		a.coins[c] = float(a.coins.get(c, 0.0)) + SimTuning.MOOD_NICE_SPOT


func _leave_angry(a: Adventurer, now: float) -> void:
	var early := a.session_end - now
	var text := "Part fâché"
	if early >= 1.0 and a.session_end < 1e8:
		text = "Part fâché, %s plus tôt que d'habitude" % _early_text(early)
	_disconnect(a, now, text)


static func _early_text(minutes: float) -> String:
	if minutes < 60.0:
		return "%d minutes" % maxi(1, int(round(minutes)))
	var h := int(round(minutes / 60.0))
	match h:
		1:
			return "une heure"
		2:
			return "deux heures"
		3:
			return "trois heures"
	return "%d heures" % h


# --- Encounters and conversations ---------------------------------------------------------------------------

## The social target: a friend online first (joined running), else the closest adventurer online who does not
## offend it; none met in the last MEET_COOLDOWN minutes. Null when nobody fits.
func _social_target(a: Adventurer, now: float) -> Adventurer:
	var best: Adventurer = null
	var best_friend := false
	var best_d := INF
	for o in state.adventurers:
		if o == a or not o.online or _offends(a, o) or _cooling(a, o, now):
			continue
		var friend := _is_friend(a, o)
		var d := a.pos.distance_squared_to(o.pos)
		if (friend and not best_friend) or (friend == best_friend and d < best_d):
			best = o
			best_friend = friend
			best_d = d
	return best


func _social(a: Adventurer, now: float, elapsed: float) -> void:
	var o := _social_target(a, now)
	if o == null:
		_seek(a, now, elapsed)
		return
	var was_running := a.run
	a.run = _is_friend(a, o)
	if a.path.is_empty() or a.target.distance_to(o.pos) > SimTuning.MEET_DISTANCE * 0.5 or a.run != was_running:
		_walk_to(a, o.pos)
		a.run = _is_friend(a, o)


func _is_friend(a: Adventurer, o: Adventurer) -> bool:
	var r: Relation = a.relations.get(o.id)
	return r != null and r.affinite >= SimTuning.FRIEND


func _offends(a: Adventurer, o: Adventurer) -> bool:
	var r: Relation = a.relations.get(o.id)
	return r != null and r.affinite < SimTuning.FROISSE


func _cooling(a: Adventurer, o: Adventurer, now: float) -> bool:
	var r: Relation = a.relations.get(o.id)
	return r != null and r.rencontres > 0 and now - r.derniere < MEET_COOLDOWN


## Starts a conversation or greets someone close by; true when a conversation started.
func _try_meet(a: Adventurer, now: float) -> bool:
	for o in state.adventurers:
		if o == a or not o.online or o.activity == "talk" or _offends(a, o) or _cooling(a, o, now):
			continue
		var d := a.pos.distance_to(o.pos)
		if d >= SimTuning.MEET_DISTANCE:
			continue
		var social := a.activity == "social" or o.activity == "social"
		if social or rng.randf() < a.bavardage * 0.3:
			start_talk(a, o)
			return true
		if d < SimTuning.GREET_DISTANCE and rng.randf() < a.bavardage * 0.5:
			_say(a, now, "salut", {"nom": o.nom})
			_note(o, now, "repond", a.last_said, a.id)
			meet(a, o)
	return false


## a and o stop, face each other and talk: 2 to 6 lines, one every TALK_LINE_EVERY game minutes, in turn.
func start_talk(a: Adventurer, o: Adventurer) -> void:
	var now := state.clock.minutes
	for p in [[a, o], [o, a]]:
		var x: Adventurer = p[0]
		var y: Adventurer = p[1]
		x.activity = "talk"
		x.activity_since = now
		x.talk_with = y.id
		x.path = PackedVector2Array()
		x.moving = false
		x.run = false
		x.dir = _facing(y.pos - x.pos)
	meet(a, o)
	_talks.append({"a": a, "b": o, "n": rng.randi_range(2, 6), "i": 0, "next": now, "asked": ""})


## The id of the adventurer who started the conversation id is in, or -1.
func talk_starter(id: int) -> int:
	for t in _talks:
		if t["a"].id == id or t["b"].id == id:
			return t["a"].id
	return -1


func _talk_tick(now: float) -> void:
	for t in _talks.duplicate():
		if now < t["next"]:
			continue
		var i: int = t["i"]
		var speaker: Adventurer = t["a"] if i % 2 == 0 else t["b"]
		var other: Adventurer = t["b"] if i % 2 == 0 else t["a"]
		var topic := "salut"
		var vars := {"nom": other.nom}
		if i == t["n"] - 1 and i > 0:
			topic = "au_revoir"
		elif i > 0:
			if t["asked"] != "":
				var yes := rng.randf() < 0.25
				topic = "reponse_oui" if yes else "reponse_non"
				vars["lieu"] = place_of(speaker.pos)
				t["asked"] = ""
			else:
				var q := _question_topic(speaker)
				if q != "":
					topic = q
					t["asked"] = q
				else:
					var remark := _decor_remark(speaker)
					topic = remark[0]
					vars.merge(remark[1])
		var line := _say(speaker, now, topic, vars)
		_note(other, now, "repond", line, speaker.id)
		t["i"] = i + 1
		t["next"] = now + SimTuning.TALK_LINE_EVERY
		if t["i"] >= t["n"]:
			_end_talk(t, now)


func _end_talk(t: Dictionary, now: float) -> void:
	_talks.erase(t)
	for x in [t["a"], t["b"]]:
		if x.online and x.activity == "talk":
			x.talk_with = -1
			_idle(x, now)


## question_<x> for the speaker's latest complaint about something to find, or "".
func _question_topic(a: Adventurer) -> String:
	var key := _latest_complaint(a)
	match key:
		"recolte":
			return "question_recolte"
		"monstres":
			return "question_monstres"
		"quetes":
			return "question_quetes"
	return ""


## [topic, vars] of a word on the decor around a.
func _decor_remark(a: Adventurer) -> Array:
	var near := DecorSense.around(a.pos, 160.0, world, decor_registry)
	if near["count"] < 5:
		return ["decor_vide", {}]
	var def := decor_registry.get_def(near["dominant_type"])
	var topic := "decor_dense"
	if near["dominant_family"] == "roches":
		topic = "decor_rochers"
	elif near["dominant_family"] == "vegetation":
		topic = "decor_vegetation"
	return [topic, {"decor": def.pluriel if def != null else "arbres"}]


static func _latest_complaint(a: Adventurer) -> String:
	var best := ""
	var best_t := -INF
	for k in a.plaintes:
		var times: Array = a.plaintes[k]
		if not times.is_empty() and float(times[times.size() - 1]) > best_t:
			best_t = float(times[times.size() - 1])
			best = k
	return best


## Both sides update their relation, note the meeting and feel it (ADR-0017 §4).
func meet(a: Adventurer, o: Adventurer) -> void:
	var now := state.clock.minutes
	for p in [[a, o], [o, a]]:
		var x: Adventurer = p[0]
		var y: Adventurer = p[1]
		var rel: Relation = x.relations.get(y.id)
		if rel == null:
			rel = Relation.new()
			rel.other = y.id
			x.relations[y.id] = rel
		var was_friend := rel.affinite >= SimTuning.FRIEND
		var delta := affinity_delta(x, y)
		rel.affinite = clampf(rel.affinite + delta, -1.0, 1.0)
		rel.rencontres += 1
		rel.derniere = now
		_note(x, now, "rencontre", "", y.id, rel.rencontres)
		if was_friend:
			_mood(x, SimTuning.MOOD_FRIEND)
		elif delta > 0.0:
			_mood(x, SimTuning.MOOD_GOOD_TALK)
		if rel.affinite < SimTuning.FROISSE:
			_mood(x, SimTuning.MOOD_BAD_MEETING)


## How much x likes y more after a meeting.
func affinity_delta(x: Adventurer, y: Adventurer) -> float:
	var d := 0.08 * (_similarity(x.penchants, y.penchants) - 0.3)
	var cx := _latest_complaint(x)
	if cx != "" and cx == _latest_complaint(y):
		d += 0.10
	var E := Adventurer.Caractere.ENJOUE
	var R := Adventurer.Caractere.RONCHON
	if x.caractere == E and y.caractere == E:
		d += 0.05
	elif x.caractere == R and y.caractere == R:
		d += 0.03
	elif x.caractere == R and y.caractere == E:
		d -= 0.06
	elif x.caractere == E and y.caractere == R:
		d -= 0.03
	return d + rng.randf_range(-0.03, 0.03)


static func _similarity(u: PackedFloat32Array, v: PackedFloat32Array) -> float:
	var dot := 0.0
	var nu := 0.0
	var nv := 0.0
	for i in mini(u.size(), v.size()):
		dot += u[i] * v[i]
		nu += u[i] * u[i]
		nv += v[i] * v[i]
	if nu <= 0.0 or nv <= 0.0:
		return 0.0
	return dot / sqrt(nu * nv)


# --- Departures, returns, races -----------------------------------------------------------------------------

## After a session: counts a bad one (mood under 40 or a search given up), then may make it leave the game
## (ADR-0017 §4). True when it left.
func after_session(a: Adventurer, now: float) -> bool:
	if a.humeur < SimTuning.MOOD_BAD_SESSION or a.session_renounced:
		a.mauvaises_sessions += 1
	else:
		a.mauvaises_sessions = 0
	if rng.randf() >= departure_chance(a):
		return false
	var reason := departure_reason(a, now)
	var text: String = Activities.COMPLAINT_TEXTS.get(reason, reason)
	if a.status == Adventurer.Status.REVENU:
		_leave(a, now, reason, "Repart : toujours %s" % text)
	else:
		_leave(a, now, reason, "Quitte le jeu : %s" % text)
	return true


func departure_chance(a: Adventurer) -> float:
	var p := clampf((SimTuning.MOOD_BAD_SESSION - a.humeur) / SimTuning.MOOD_BAD_SESSION, 0.0, 1.0) \
		* (0.25 + 0.25 * a.mauvaises_sessions)
	if a.status == Adventurer.Status.REVENU:
		p *= 2.0
	return minf(p, 1.0)


## The most frequent complaint of the last 3 game days (the latest on a tie), or « tour ».
func departure_reason(a: Adventurer, now: float) -> String:
	var best := ""
	var best_n := 0
	var best_t := -INF
	for k in a.plaintes:
		var n := 0
		var last := -INF
		for t in a.plaintes[k]:
			if now - float(t) <= REASON_WINDOW:
				n += 1
				last = maxf(last, float(t))
		if n > best_n or (n == best_n and n > 0 and last > best_t):
			best = k
			best_n = n
			best_t = last
	return best if best != "" else "tour"


func _leave(a: Adventurer, now: float, reason: String, text: String) -> void:
	a.status = Adventurer.Status.PARTI
	a.online = false
	a.depart = {"t": now, "raison": reason, "changes": state.world_changes}
	_note(a, now, "depart", text)
	status_changed.emit(a.id)
	progressed.emit()


## At noon: a player who left may come back to see whether the game changed (never one whose race was removed).
func check_returns(now: float) -> void:
	for a in state.adventurers:
		if a.status != Adventurer.Status.PARTI or a.depart.get("raison", "") == "race":
			continue
		if a.retours >= SimTuning.RETURN_MAX:
			continue
		var days := int((now - float(a.depart.get("t", now))) / GameClock.MINUTES_PER_DAY)
		if days < SimTuning.RETURN_MIN_DAYS:
			continue
		var changes := state.world_changes - int(a.depart.get("changes", 0))
		var p := minf(SimTuning.RETURN_CAP, 0.03 * (days - 2) + 0.02 * changes)
		if a.retours >= 1:
			p *= 0.5
		if rng.randf() < p:
			a.status = Adventurer.Status.REVENU
			a.retours += 1
			a.mauvaises_sessions = 0
			a.humeur = maxf(a.humeur, RETURN_MOOD)
			_note(a, now, "retour", "Revient voir si le jeu a changé, après %d jours" % days)
			status_changed.emit(a.id)
			progressed.emit()


## Before a race is removed: its players leave for good, keeping the race as it was (ADR-0017 §4).
func on_race_removing(race: RaceDef) -> void:
	var now := state.clock.minutes
	var snapshot := race.to_dict()
	for a in state.adventurers:
		if a.race_id != race.id:
			continue
		if a.status == Adventurer.Status.PARTI and a.depart.get("raison", "") == "race":
			continue
		if a.online:
			_disconnect(a, now, "", false)
		a.race_snapshot = snapshot.duplicate(true)
		_leave(a, now, "race", "Quitte le jeu : %s" % Activities.COMPLAINT_TEXTS["race"])


## Players of the race who have not left.
func race_player_count(race_id: int) -> int:
	var n := 0
	for a in state.adventurers:
		if a.race_id == race_id and a.status != Adventurer.Status.PARTI:
			n += 1
	return n


# --- Speech, thoughts, journal -----------------------------------------------------------------------------

func _note(a: Adventurer, now: float, kind: String, text := "", other := -1, times := 0) -> void:
	a.journal.append(JournalEntry.make(now, kind, text, other, times))


func _say(a: Adventurer, now: float, topic: String, vars: Dictionary) -> String:
	var line := _pick(a, now, topic, vars)
	_note(a, now, "dit", line)
	bubble.emit(a.id, "parole", line)
	return line


func _think_aloud(a: Adventurer, now: float, topic: String, vars: Dictionary) -> void:
	var line := _pick(a, now, topic, vars)
	_note(a, now, "pense", line)
	bubble.emit(a.id, "pensee", line)


## A phrase that is neither the speaker's last one nor said within RECENT_RADIUS in the last RECENT_MINUTES.
func _pick(a: Adventurer, now: float, topic: String, vars: Dictionary) -> String:
	var avoid := PackedStringArray([a.last_said])
	var kept: Array = []
	for r in _recent:
		if now - r[0] <= RECENT_MINUTES:
			kept.append(r)
			if (r[1] as Vector2).distance_to(a.pos) < RECENT_RADIUS:
				avoid.append(r[2])
	_recent = kept
	var line := phrases.pick(topic, a.caractere, rng, vars, avoid)
	a.last_said = line
	_recent.append([now, a.pos, line])
	return line


func _emote(a: Adventurer, id: String) -> void:
	bubble.emit(a.id, "emote", id)


func _complain(a: Adventurer, now: float, key: String) -> void:
	var times: Array = a.plaintes.get(key, [])
	times.append(now)
	while times.size() > MAX_COMPLAINTS:
		times.pop_front()
	a.plaintes[key] = times


func _mood(a: Adventurer, delta: float) -> void:
	a.humeur = clampf(a.humeur + delta, 0.0, 100.0)


func _walk_to(a: Adventurer, to: Vector2) -> bool:
	a.path = _nav.find_path(a.pos, to)
	a.target = to
	a.moving = not a.path.is_empty()
	return a.moving


# --- Movement ---------------------------------------------------------------------------------------------

func _move(real_delta: float) -> void:
	if _nav.revision != _nav_rev:
		_nav_rev = _nav.revision
		_repair_paths()
	var now := state.clock.minutes
	var walkers: Array[Adventurer] = []
	for a in state.adventurers:
		if not a.online or a.path.is_empty():
			a.moving = false
			continue
		var budget := (SimTuning.RUN_SPEED if a.run else SimTuning.WALK_SPEED) * real_delta
		while budget > 0.0 and not a.path.is_empty():
			# Walks to the waypoint shifted sideways by its lane; the last one is reached exactly.
			var next := _lane_point(a, a.path[0], now)
			var d := a.pos.distance_to(next)
			var step_dir := next - a.pos
			var from := a.pos
			if d <= budget:
				a.pos = next
				a.path.remove_at(0)
				budget -= d
			else:
				a.pos += step_dir / d * budget
				budget = 0.0
			_wear_step(from, a.pos, now)
			if step_dir.length_squared() > 0.0001:
				a.dir = _facing(step_dir)
		a.moving = not a.path.is_empty()
		if a.moving:
			walkers.append(a)
		else:
			a.run = false
	_separate(walkers, real_delta)


## The waypoint shifted perpendicular to the walk by lane × half corridor; halved, then cancelled, when the shifted
## point or the way to it is full (ADR-0020 §6).
func _lane_point(a: Adventurer, p: Vector2, now: float) -> Vector2:
	var d := p - a.pos
	if d.length_squared() < 1.0:
		return p
	if a.lane_key != a.path.size() or a.lane_hw < 0.0:
		a.lane_key = a.path.size()
		var hw := world_half_path(p)
		a.lane_hw = hw * SimTuning.LANE_ON_PATH if hw > 0.0 else SimTuning.LANE_FREE
	var lane := clampf(a.lane + 0.25 * sin(now / 47.0 + a.lane_phase), -1.0, 1.0)
	var side := d.normalized().orthogonal() * lane * a.lane_hw
	if a.path.size() == 1:
		# the lane fades over the last LANE_FADE units: the goal itself is reached exactly
		side *= clampf((d.length() - LANE_FADE) / LANE_FADE, 0.0, 1.0)
		if side == Vector2.ZERO:
			return p
	for k in 2:
		var q := p + side
		if _nav.is_free(q) and _nav.segment_clear(a.pos, q):
			return q
		side *= 0.5
	return p


## Half width of the path under p, 0 off the paths.
func world_half_path(p: Vector2) -> float:
	if _space == null or not _nav.is_path(p):
		return 0.0
	return _space.path_half_width_at(p)


## Wear left by a step from a to b: spread every wear cell along it, none on water, a drawn path or a bridge.
func _wear_step(a: Vector2, b: Vector2, now: float) -> void:
	var length := a.distance_to(b)
	if length <= 0.0:
		return
	var n := maxi(1, ceili(length / WearMap.CELL))
	var amount := SimTuning.WEAR_PER_UNIT * length / n
	for k in n:
		var p := a.lerp(b, (k + 1.0) / n)
		if _nav.is_path(p) or not _nav.is_free(p):
			continue
		state.wear.deposit(p, amount, now)
		_nav.wear_stepped(p, now)


## Walkers closer than SEPARATION push each other aside, perpendicular to their walk, at most half their step,
## never into a full cell (ADR-0020 §6).
func _separate(walkers: Array[Adventurer], real_delta: float) -> void:
	if walkers.size() < 2:
		return
	var grid := {}
	for a in walkers:
		var c := Vector2i((a.pos / SimTuning.SEPARATION_CELL).floor())
		if not grid.has(c):
			grid[c] = []
		grid[c].append(a)
	for a in walkers:
		var c := Vector2i((a.pos / SimTuning.SEPARATION_CELL).floor())
		var ahead := a.path[0] - a.pos
		if ahead.length_squared() < 0.0001:
			continue
		var perp := ahead.normalized().orthogonal()
		var push := 0.0
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				for o in grid.get(c + Vector2i(dx, dy), []):
					if o == a:
						continue
					var gap: Vector2 = a.pos - o.pos
					var dist: float = gap.length()
					if dist >= SimTuning.SEPARATION:
						continue
					var side := signf(gap.dot(perp))
					if side == 0.0:
						side = 1.0 if a.id > o.id else -1.0
					push += side * (SimTuning.SEPARATION - dist) * 0.5
		if push == 0.0:
			continue
		var cap := 0.5 * (SimTuning.RUN_SPEED if a.run else SimTuning.WALK_SPEED) * real_delta
		var q := a.pos + perp * clampf(push, -cap, cap)
		if _nav.is_free(q) and _nav.segment_clear(a.pos, q):
			a.pos = q


static func _facing(v: Vector2) -> int:
	if absf(v.x) > absf(v.y):
		return CharacterModel.Dir.PROFIL if v.x > 0.0 else CharacterModel.Dir.PROFIL_G
	return CharacterModel.Dir.FACE if v.y > 0.0 else CharacterModel.Dir.DOS


## After a change of the grid: pushes out the feet that ended in a full cell and re-plans the paths that now cross one.
func _repair_paths() -> void:
	for a in state.adventurers:
		if not a.online:
			continue
		if not _nav.is_free(a.pos):
			a.pos = _nav.nearest_free(a.pos)
		if a.path.is_empty():
			continue
		var from := a.pos
		for p in a.path:
			if not _nav.segment_clear(from, p):
				_walk_to(a, a.path[a.path.size() - 1])
				break
			from = p


# --- World changes ----------------------------------------------------------------------------------------

## The ground rose or was dug (ADR-0022 §7): nobody stays on the water, nor the arrival point.
func _on_ground_moved(_area: Rect2) -> void:
	if not state.opened:
		return
	_dry_arrival()
	_nav_rev = _nav.revision
	_repair_paths()


func _dry_arrival() -> void:
	if state.arrival != Vector2.INF and HeightMath.is_water(world, state.arrival):
		state.arrival = _nav.nearest_free(state.arrival)


func _index_decor() -> void:
	_decor_cells.clear()
	for l in world.layers:
		for it in l.decor.all():
			_decor_cells[it.id] = PlaceNamer.cell_of(it.pos)


func _mark_place(c: Vector2i) -> void:
	state.place_changed[c] = state.clock.minutes


func _on_decor_changed(layer_id: int, id: int) -> void:
	if _decor_cells.has(id):
		_mark_place(_decor_cells[id])
		_decor_cells.erase(id)
	var l := world.layer_by_id(layer_id)
	var it := l.decor.get_item(id) if l != null else null
	if it != null:
		var c := PlaceNamer.cell_of(it.pos)
		_decor_cells[id] = c
		_mark_place(c)
	state.world_changes += 1


func _on_layers_changed() -> void:
	_index_decor()


func _on_chunk_unlocked(c: Vector2i) -> void:
	var per := int(WorldData.CHUNK_SIZE / SimTuning.PLACE_CELL)
	for y in per:
		for x in per:
			_mark_place(c * per + Vector2i(x, y))
	state.chunks_unlocked[c] = state.clock.minutes
	state.world_changes += 1


## Painting counts as one change per chunk and per game minute.
func _on_chunk_painted(_layer_id: int, c: Vector2i) -> void:
	var minute := int(state.clock.minutes)
	if int(_painted.get(c, -1)) == minute:
		return
	_painted[c] = minute
	state.world_changes += 1
