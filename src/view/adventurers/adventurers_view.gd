class_name AdventurersView
extends Node2D
## The adventurers on the map (ADR-0017 §5): turns those online into one-member CharacterGroups (id 100000 + their
## id) for CharacterView, finds the one under the cursor, rings the selected one, writes the name of the hovered one
## above its head and marks the arrival point on the ground (under the characters).

const GROUP_BASE := 100000
const ARRIVAL_COLOR := Color(1, 1, 1, 0.35)
const ARRIVAL_RADII := [10.0, 16.0]
const NAME_SIZE := 13
const NAME_COLOR := Color("#fbfaf6")
const NAME_SHADOW := Color(0.04, 0.06, 0.08, 0.75)
const PICK_HALF_WIDTH := 8.0

## The selected adventurer's id (ringed), -1 when none.
var selected := -1:
	set(v):
		selected = v
		queue_redraw()
## The hovered adventurer's id (its name is shown), -1 when none.
var hovered := -1:
	set(v):
		if hovered != v:
			hovered = v
			_names.queue_redraw()

var _session: WorldSession
var _characters: CharacterView
var _names := _Names.new()


func _init() -> void:
	z_index = 8 # under the characters (9), above the ground and the decor
	_names.view = self
	_names.z_index = 3 # relative: above the characters
	add_child(_names)


func bind(session: WorldSession, characters: CharacterView) -> void:
	_session = session
	_characters = characters
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()
	if hovered >= 0:
		_names.queue_redraw()


## The groups of the adventurers online, in id order.
func build_groups() -> Array[CharacterGroup]:
	var out: Array[CharacterGroup] = []
	if _session == null or _session.world == null:
		return out
	var paused := _session.world.sim.clock.paused
	for a in _session.world.sim.adventurers:
		if not a.online or _session.world.race_by_id(a.race_id) == null:
			continue
		var anim := CharacterModel.Anim.REPOS
		if not paused and a.moving and a.activity != "talk":
			anim = CharacterModel.Anim.COURSE if a.run else CharacterModel.Anim.MARCHE
		var g := CharacterGroup.make(GROUP_BASE + a.id, a.pos, a.dir, [Vector2i(a.race_id, a.graine)], anim)
		g.ring_forced = a.id == selected
		out.append(g)
	return out


## The adventurer online under world_pos: its body, or its foot within min_radius; the front-most one wins. -1 if none.
func pick(world_pos: Vector2, min_radius: float) -> int:
	if _session == null:
		return -1
	var best := -1
	var best_y := -INF
	for a in _session.world.sim.adventurers:
		if not a.online:
			continue
		var race := _session.world.race_by_id(a.race_id)
		if race == null:
			continue
		var hit := a.pos.distance_to(world_pos) <= min_radius
		if not hit:
			var top := RaceRoller.head_anchor(race, RaceRoller.look(race, a.graine, _session.race_parts)).y
			var half := PICK_HALF_WIDTH * race.carrure * race.taille
			hit = Rect2(a.pos.x - half, a.pos.y + top, half * 2.0, -top + 3.0).has_point(world_pos)
		if hit and a.pos.y > best_y:
			best = a.id
			best_y = a.pos.y
	return best


## The world position of the top of an online adventurer's head; Vector2.INF when it is not on the map.
func head_of(id: int) -> Vector2:
	if _session == null or _session.world == null:
		return Vector2.INF
	var a := _session.world.sim.by_id(id)
	if a == null or not a.online:
		return Vector2.INF
	var race := _session.world.race_by_id(a.race_id)
	if race == null:
		return Vector2.INF
	return a.pos + RaceRoller.head_anchor(race, RaceRoller.look(race, a.graine, _session.race_parts))


func _draw() -> void:
	if _session == null or _session.world == null:
		return
	var arrival := _session.world.sim.arrival
	if arrival == Vector2.INF:
		return
	for r in ARRIVAL_RADII:
		draw_arc(arrival, r, 0.0, TAU, 40, ARRIVAL_COLOR, 1.5, true)


func _zoom() -> float:
	var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
	return cam.zoom.x if cam != null else 1.0


class _Names:
	extends Node2D

	var view: AdventurersView

	func _draw() -> void:
		var s := view._session
		if s == null or view.hovered < 0 or view._characters == null:
			return
		var a := s.world.sim.by_id(view.hovered)
		if a == null or not a.online:
			return
		var race := s.world.race_by_id(a.race_id)
		if race == null:
			return
		var top := RaceRoller.head_anchor(race, RaceRoller.look(race, a.graine, s.race_parts))
		var k := 1.0 / maxf(view._zoom(), 0.05)
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(a.nom, HORIZONTAL_ALIGNMENT_CENTER, -1, NAME_SIZE).x
		draw_set_transform(a.pos + top + Vector2(0, -4.0 * k), 0.0, Vector2(k, k))
		draw_string(font, Vector2(-w / 2.0 + 1.0, 1.0), a.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, NAME_SHADOW)
		draw_string(font, Vector2(-w / 2.0, 0.0), a.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, NAME_COLOR)
