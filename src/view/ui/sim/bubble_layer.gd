class_name BubbleLayer
extends Control
## What the adventurers say, think and feel, over their heads (ADR-0017 §5), drawn in screen space under the panels:
## speech on a paper card, a thought in a thin white outline with two dots, an emote in a small white disc.
## One bubble per adventurer (a new one replaces the old); at most MAX_TEXT text bubbles on screen, the selected and the
## followed ones first, then the closest to the centre of the screen. Text shows from a zoom of TEXT_ZOOM, emotes from
## EMOTE_ZOOM. A bubble lasts BASE_LIFE + PER_CHAR × characters seconds of real time and stands still in pause.

const MAX_TEXT := 5
const TEXT_ZOOM := 0.75
const EMOTE_ZOOM := 0.35
const BASE_LIFE := 1.6
const PER_CHAR := 0.06
const FADE := 0.25
const MAX_WIDTH := 220.0
const FONT_SIZE := 13
const PAD := Vector2(10, 5)
const RADIUS := 10.0
const THOUGHT_RADIUS := 14.0
const THOUGHT_LINE := 1.5
const THOUGHT_VEIL := Color(40 / 255.0, 45 / 255.0, 30 / 255.0, 0.22)
const TAIL := 5.0
const EMOTE_SIZE := 26.0
const GAP := 6.0 # between the head and the bubble
const SCREEN_MARGIN := 80.0
const LIFT_GAP := 3.0
const THOUGHT_PAD := Vector2(11, 4)
const THOUGHT_DOTS := 14.0 # room under a thought for its two dots

## The adventurer the camera follows, -1 when none (shown first, like the selected one).
var followed := -1

var _session: WorldSession
var _advs: AdventurersView
var _camera: Camera2D
var _sim: Simulation
var _bubbles := {} # adventurer id -> {kind, text, age, life}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(session: WorldSession, adventurers: AdventurersView, camera: Camera2D) -> void:
	_session = session
	_advs = adventurers
	_camera = camera
	if not _session.world_replaced.is_connected(_on_world_replaced):
		_session.world_replaced.connect(_on_world_replaced)
	_on_world_replaced(null)


func _on_world_replaced(_w: WorldData) -> void:
	if _sim != null and _sim.bubble.is_connected(_on_bubble):
		_sim.bubble.disconnect(_on_bubble)
	_bubbles.clear()
	_sim = _session.simulation
	if _sim != null:
		_sim.bubble.connect(_on_bubble)


func _on_bubble(id: int, kind: String, text: String) -> void:
	var chars := 0 if kind == "emote" else text.length()
	_bubbles[id] = {"kind": kind, "text": text, "age": 0.0, "life": BASE_LIFE + PER_CHAR * chars}


## Ages the bubbles by delta seconds of real time; nothing moves in pause.
func advance(delta: float) -> void:
	if _session == null or _session.world == null or _session.world.sim.clock.paused:
		return
	for id in _bubbles.keys():
		var b: Dictionary = _bubbles[id]
		b["age"] += delta
		if b["age"] >= b["life"]:
			_bubbles.erase(id)


func _process(delta: float) -> void:
	advance(delta)
	queue_redraw()


## The bubbles shown now, text ones first: {id, kind, text, screen_pos, alpha, rect}; screen_pos is the point over the
## head, rect the bubble on screen, lifted above the ones before it when they would overlap.
func visible_bubbles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _session == null or _advs == null or _camera == null:
		return out
	var zoom := _camera.zoom.x
	var screen := Rect2(Vector2.ZERO, size).grow(SCREEN_MARGIN)
	var centre := size / 2.0
	var texts: Array[Dictionary] = []
	var emotes: Array[Dictionary] = []
	for id in _bubbles:
		var b: Dictionary = _bubbles[id]
		var emote: bool = b["kind"] == "emote"
		if zoom < (EMOTE_ZOOM if emote else TEXT_ZOOM):
			continue
		var head := _advs.head_of(id)
		if head == Vector2.INF:
			continue
		var sp := to_screen(head)
		if not screen.has_point(sp):
			continue
		var age: float = b["age"]
		var e := {"id": id, "kind": b["kind"], "text": b["text"], "screen_pos": sp,
				"alpha": clampf(minf(age, b["life"] - age) / FADE, 0.0, 1.0),
				"_first": id == _advs.selected or id == followed, "_d": sp.distance_squared_to(centre)}
		(emotes if emote else texts).append(e)
	texts.sort_custom(_shown_first)
	out.append_array(texts.slice(0, MAX_TEXT))
	out.append_array(emotes)
	var placed: Array[Rect2] = []
	for e in out:
		e.erase("_first")
		e.erase("_d")
		var r := _footprint(e)
		for _i in 8:
			var lifted := false
			for p in placed:
				if r.intersects(p):
					r.position.y = p.position.y - r.size.y - LIFT_GAP
					lifted = true
			if not lifted:
				break
		e["rect"] = r
		placed.append(r)
	return out


static func _shown_first(a: Dictionary, b: Dictionary) -> bool:
	if a["_first"] != b["_first"]:
		return a["_first"]
	return a["_d"] < b["_d"]


## A world point on this layer, from the camera's centre and zoom.
func to_screen(world_pos: Vector2) -> Vector2:
	var c := _camera.get_screen_center_position() if _camera.is_inside_tree() else _camera.position
	return (world_pos - c) * _camera.zoom + size / 2.0


## The whole bubble (tail and dots included) over its head, before any lift.
func _footprint(b: Dictionary) -> Rect2:
	var at: Vector2 = b["screen_pos"] - Vector2(0, GAP)
	var s: Vector2
	match b["kind"]:
		"parole":
			s = _text_size(SimTheme.font(), b["text"]) + PAD * 2.0 + Vector2(0, TAIL)
		"pensee":
			s = _text_size(SimTheme.font(false, true), b["text"]) + THOUGHT_PAD * 2.0 + Vector2(0, THOUGHT_DOTS)
		_:
			s = Vector2(EMOTE_SIZE, EMOTE_SIZE)
	return Rect2(at - Vector2(s.x / 2.0, s.y), s)


func _draw() -> void:
	for b in visible_bubbles():
		var r: Rect2 = b["rect"]
		var at := Vector2(r.get_center().x, r.end.y) # the bottom of the bubble, lifted or not
		match b["kind"]:
			"parole":
				_draw_speech(at, b["text"], b["alpha"])
			"pensee":
				_draw_thought(at, b["text"], b["alpha"])
			"emote":
				_draw_emote(at, b["text"], b["alpha"])


func _text_size(font: Font, text: String) -> Vector2:
	var one := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	if one.x <= MAX_WIDTH:
		return one
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, MAX_WIDTH, FONT_SIZE)


func _draw_text(font: Font, top_left: Vector2, text: String, width: float, color: Color) -> void:
	draw_multiline_string(font, top_left + Vector2(0, font.get_ascent(FONT_SIZE)), text, HORIZONTAL_ALIGNMENT_CENTER,
			width, FONT_SIZE, -1, color)


func _draw_speech(at: Vector2, text: String, alpha: float) -> void:
	var font := SimTheme.font()
	var ts := _text_size(font, text)
	var r := Rect2(at - Vector2(ts.x / 2.0 + PAD.x, ts.y + PAD.y * 2.0 + TAIL), ts + PAD * 2.0)
	var box := SimTheme.paper_box(int(RADIUS))
	box.bg_color.a *= alpha
	box.shadow_color.a *= alpha
	draw_style_box(box, r)
	var paper := Color(SimTheme.PAPER, alpha)
	draw_colored_polygon(PackedVector2Array([Vector2(at.x - TAIL, r.end.y - 1.0), Vector2(at.x + TAIL, r.end.y - 1.0),
			Vector2(at.x, r.end.y + TAIL)]), paper)
	_draw_text(font, r.position + PAD, text, ts.x, Color(SimTheme.INK, alpha))


func _draw_thought(at: Vector2, text: String, alpha: float) -> void:
	var font := SimTheme.font(false, true)
	var ts := _text_size(font, text)
	var pad := THOUGHT_PAD
	var r := Rect2(at - Vector2(ts.x / 2.0 + pad.x, ts.y + pad.y * 2.0 + THOUGHT_DOTS), ts + pad * 2.0)
	var outline := _rounded(r, minf(THOUGHT_RADIUS, r.size.y / 2.0))
	draw_colored_polygon(outline, Color(THOUGHT_VEIL, THOUGHT_VEIL.a * alpha))
	outline.append(outline[0])
	var white := Color(1, 1, 1, 0.9 * alpha)
	draw_polyline(outline, white, THOUGHT_LINE, true)
	draw_circle(Vector2(at.x, r.end.y + 5.0), 2.0, white, true, -1.0, true)
	draw_circle(Vector2(at.x + 1.5, r.end.y + 11.0), 1.25, white, true, -1.0, true)
	_draw_text(font, r.position + pad + Vector2(0, 1), text, ts.x, Color(0, 0, 0, 0.35 * alpha))
	_draw_text(font, r.position + pad, text, ts.x, Color(1, 1, 1, alpha))


func _draw_emote(at: Vector2, id: String, alpha: float) -> void:
	var c := at - Vector2(0, EMOTE_SIZE / 2.0)
	draw_circle(c + Vector2(0, 2), EMOTE_SIZE / 2.0 + 1.0, Color(0.08, 0.1, 0.04, 0.22 * alpha), true, -1.0, true)
	draw_circle(c, EMOTE_SIZE / 2.0, Color(SimTheme.PAPER, alpha), true, -1.0, true)
	LineIcons.draw(self, id, Rect2(c - Vector2(9, 9), Vector2(18, 18)), Color(SimTheme.INK, alpha), 1.6)


## The outline of a rounded rectangle, clockwise.
static func _rounded(r: Rect2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius),
			r.position + Vector2(radius, radius), Vector2(r.end.x - radius, r.position.y + radius)]
	for i in 4:
		for s in 7:
			var ang := i * PI / 2.0 + s * PI / 12.0
			pts.append(corners[i] + Vector2(cos(ang), sin(ang)) * radius)
	return pts
