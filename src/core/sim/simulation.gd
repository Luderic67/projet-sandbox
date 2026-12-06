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
const WANDER := 600.0
const PLAYS := {"quotidien": 1.0, "un_sur_deux": 0.5, "parfois": 0.35}

var state: SimState
var world: WorldData
var decor_registry: DecorTypeRegistry
var race_parts: RacePartRegistry
var phrases := Phrasebook.new()
var names := {}
var rng := RandomNumberGenerator.new()

var _nav := NavGrid.new()
var _nav_rev := -1
var _decor_cells := {} # decor id -> Vector2i place cell
var _slots := {} # adventurer id -> {day: Vector2(start, end) or Vector2.INF}


func setup(p_world: WorldData, p_decor_registry: DecorTypeRegistry, p_race_parts: RacePartRegistry) -> void:
	world = p_world
	state = world.sim
	decor_registry = p_decor_registry
	race_parts = p_race_parts
	names = AdventurerRoller.load_names()
	phrases.load_from_file()
	_nav.bind(world, decor_registry)
	_nav_rev = _nav.revision
	rng.seed = RaceRoller.fnv1a("%d|simulation" % world.world_seed)
	if state.opened:
		rng.state = state.rng_state
	_index_decor()
	world.layer_decor_changed.connect(_on_decor_changed)
	world.layers_changed.connect(_on_layers_changed)
	world.chunk_unlocked.connect(_on_chunk_unlocked)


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
	_schedule(now, advanced)
	_think_due(now)
	_move(real_delta)
	state.rng_state = rng.state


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
	for i in state.settings.opening_count:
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


func _disconnect(a: Adventurer, now: float, text := "") -> void:
	a.online = false
	a.moving = false
	a.path = PackedVector2Array()
	a.derniere_presence = now
	if a.status == Adventurer.Status.EN_LIGNE:
		a.status = Adventurer.Status.HORS_LIGNE
	a.journal.append(JournalEntry.make(now, "deconnexion", text))
	disconnected.emit(a.id)
	progressed.emit()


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
	a.next_think = maxf(a.next_think + SimTuning.THINK_EVERY, now)
	if a.path.is_empty():
		var to := _nav.nearest_free(a.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, WANDER))
		_walk_to(a, to)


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
	for a in state.adventurers:
		if not a.online or a.path.is_empty():
			a.moving = false
			continue
		var budget := (SimTuning.RUN_SPEED if a.run else SimTuning.WALK_SPEED) * real_delta
		while budget > 0.0 and not a.path.is_empty():
			var next := a.path[0]
			var d := a.pos.distance_to(next)
			var step_dir := next - a.pos
			if d <= budget:
				a.pos = next
				a.path.remove_at(0)
				budget -= d
			else:
				a.pos += step_dir / d * budget
				budget = 0.0
			if step_dir.length_squared() > 0.0001:
				a.dir = _facing(step_dir)
		a.moving = not a.path.is_empty()
		if not a.moving:
			a.run = false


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
	state.world_changes += 1
