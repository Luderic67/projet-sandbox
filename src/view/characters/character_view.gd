class_name CharacterView
extends Node2D
## Shows groups of individuals (ADR-0016 §3) with two MultiMeshInstance2D shared by all: the ground marks (shadows,
## group rings) under every body, then every part of every body. Individuals are ordered by the y of their foot, then
## by group id × 4 + member; the parts of one individual follow figure() of the mockup. Each instance is a quad of
## CharacterAtlas.UNITS units centred on the part's anchor; its transform only scales, squashes, mirrors and moves,
## and character.gdshader animates it. Changes mark the view; it is rebuilt once per frame (_flush).
## With set_occlusion, the bodies are cut in runs between which the decor elements standing in front of them are drawn
## again (OcclusionPlanner, ADR-0017 §5); the run nodes come from a pool and are reused.

const SHADER := preload("res://src/view/shaders/character.gdshader")
const FLOATS := 16 # Transform2D (8), colour (4), custom (4)
const SEG_SOL := 0
const SEG_JAMBE_G := 1
const SEG_JAMBE_D := 2
const SEG_CORPS := 3
const SEG_TETE := 4
const SEG_YEUX := 5
const D := CharacterModel.Dir
const RING_COLOR := Color.WHITE # the ring's colour is drawn in the atlas (dessus)

var _parts: RacePartRegistry
var _atlas: CharacterAtlas
var _races := {} # id -> RaceDef
var _looks := {} # Vector2i(race_id, graine) -> IndividualLook
var _groups: Array[CharacterGroup] = []
var _dirty := true
var _material := ShaderMaterial.new()
var _marks := MultiMeshInstance2D.new()
var _bodies := MultiMeshInstance2D.new()
var _body_buffer := PackedFloat32Array()
var _mark_buffer := PackedFloat32Array()
var _body_names := PackedStringArray()
var _mark_names := PackedStringArray()
var _body_segments := PackedInt32Array()
var _blink := true
var _decor_view: DecorView
var _world: WorldData
var _ranges := PackedInt32Array() # per individual in drawing order: its first body instance (plus the end)
var _bodies_info: Array[Dictionary] = [] # per individual: {key_y, rect}
var _segments: Array[Dictionary] = []
var _body_pool: Array[MultiMeshInstance2D] = []
var _decor_pool: Array[MultiMeshInstance2D] = []


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material.shader = SHADER
	for mmi: MultiMeshInstance2D in [_marks, _bodies]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _quad(CharacterAtlas.UNITS)
		mmi.multimesh = mm
		mmi.material = _material
		add_child(mmi)
	_body_pool.append(_bodies)


func _process(_delta: float) -> void:
	var b := blink_for_zoom(get_global_transform_with_canvas().get_scale().x)
	if b != _blink:
		_blink = b
		_material.set_shader_parameter("blink", b)
	if _dirty:
		_flush()


## True when the eyes may blink at this screen scale (not when zoomed far out).
static func blink_for_zoom(z: float) -> bool:
	return z >= 0.5


func bind(parts: RacePartRegistry, atlas: CharacterAtlas) -> void:
	_parts = parts
	if _atlas != atlas:
		if _atlas != null and _atlas.built.is_connected(_on_atlas_built):
			_atlas.built.disconnect(_on_atlas_built)
		_atlas = atlas
		_atlas.built.connect(_on_atlas_built)
	_on_atlas_built()
	mark_dirty()


## Characters then pass behind the elements of decor_view standing in front of them.
func set_occlusion(decor_view: DecorView, world: WorldData) -> void:
	_decor_view = decor_view
	_world = world
	mark_dirty()


## The runs drawn: {kind: "corps", from, to} (individuals in drawing order) or {kind: "decor", items}.
func segments() -> Array[Dictionary]:
	if _dirty:
		_flush()
	return _segments


func set_races(races: Array[RaceDef]) -> void:
	_races.clear()
	for r in races:
		_races[r.id] = r
	_looks.clear()
	mark_dirty()


func set_groups(groups: Array[CharacterGroup]) -> void:
	_groups = groups.duplicate()
	mark_dirty()


func groups() -> Array[CharacterGroup]:
	return _groups


func mark_dirty() -> void:
	_dirty = true


func has_race(race_id: int) -> bool:
	return _races.has(race_id)


## The mark above the head of member member of group, in the view's coordinates.
func head_anchor(group: CharacterGroup, member: int) -> Vector2:
	var race: RaceDef = _races.get(group.members[member].x)
	if race == null:
		return group.foot
	var off := _offsets(group)
	return group.foot + off[member] + RaceRoller.head_anchor(race, _look(group.members[member])) * group.display_scale


## The body instances, in drawing order: {dessin, segment, transform, color, custom}.
func body_instances() -> Array[Dictionary]:
	if _dirty:
		_flush()
	return _instances(_body_buffer, _body_names, _body_segments)


## The ground instances (rings and shadows), in drawing order.
func mark_instances() -> Array[Dictionary]:
	if _dirty:
		_flush()
	return _instances(_mark_buffer, _mark_names, PackedInt32Array())


func _instances(buffer: PackedFloat32Array, names: PackedStringArray, segments: PackedInt32Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in names.size():
		var b := buffer.slice(i * FLOATS, (i + 1) * FLOATS)
		out.append({
			"dessin": names[i],
			"segment": segments[i] if i < segments.size() else SEG_SOL,
			"transform": Transform2D(Vector2(b[0], b[4]), Vector2(b[1], b[5]), Vector2(b[3], b[7])),
			"color": Color(b[8], b[9], b[10], b[11]),
			"custom": Color(b[12], b[13], b[14], b[15]),
		})
	return out


func _on_atlas_built() -> void:
	if _atlas == null:
		return
	var tex := _atlas.textures()
	if tex.size() == 3:
		_material.set_shader_parameter("dessous_tex", tex[0])
		_material.set_shader_parameter("dessus_tex", tex[2])
		_marks.texture = tex[1]
		for n in _body_pool:
			n.texture = tex[1]
	var size := _atlas.size()
	_material.set_shader_parameter("columns", CharacterAtlas.COLUMNS)
	_material.set_shader_parameter("cell_uv", Vector2(CharacterAtlas.CELL / size.x, CharacterAtlas.CELL / size.y))
	_material.set_shader_parameter("closed_cell", maxi(0, _atlas.cell("corps_yeux_fermes")))


func _look(member: Vector2i) -> IndividualLook:
	var l: IndividualLook = _looks.get(member)
	if l == null:
		l = RaceRoller.look(_races[member.x], member.y, _parts)
		_looks[member] = l
	return l


## The members' offsets from the group's foot, in view units.
func _offsets(g: CharacterGroup) -> PackedVector2Array:
	var spread := 0.0
	for m in g.members:
		var r: RaceDef = _races.get(m.x)
		if r != null:
			spread = maxf(spread, r.taille * r.carrure)
	var off := GroupFormation.offsets(g.members.size(), g.dir, maxf(spread, 0.01) * g.display_scale)
	return off


## Rebuilds both buffers: every individual sorted by the y of its foot, then by group id × 4 + member.
func _flush() -> void:
	_dirty = false
	_body_buffer = PackedFloat32Array()
	_mark_buffer = PackedFloat32Array()
	_body_names = PackedStringArray()
	_mark_names = PackedStringArray()
	_body_segments = PackedInt32Array()
	_ranges = PackedInt32Array()
	_bodies_info.clear()
	if _parts == null or _atlas == null:
		_upload()
		return
	var entries := [] # [foot, group, member index]
	var sorted_groups := _groups.duplicate()
	sorted_groups.sort_custom(func(a: CharacterGroup, b: CharacterGroup) -> bool:
		return a.foot.y < b.foot.y or (a.foot.y == b.foot.y and a.id < b.id))
	for g: CharacterGroup in sorted_groups:
		var off := _offsets(g)
		var n := 0
		for i in g.members.size():
			if _races.has(g.members[i].x):
				entries.append([g.foot + off[i], g, i])
				n += 1
		if n == 0:
			continue
		if g.members.size() > 1 or g.ring_forced:
			_add_ring(g)
		for i in g.members.size():
			if _races.has(g.members[i].x):
				_add_shadow(g, i, g.foot + off[i])
	entries.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0].y != b[0].y:
			return a[0].y < b[0].y
		return a[1].id * 4 + a[2] < b[1].id * 4 + b[2])
	for e in entries:
		_ranges.append(_body_names.size())
		_add_individual(e[1], e[2], e[0])
		_bodies_info.append({"key_y": e[0].y, "rect": _body_rect(e[1], e[2], e[0])})
	_ranges.append(_body_names.size())
	_upload()


func _upload() -> void:
	_segments = _plan()
	var used_bodies := 0
	var used_decor := 0
	var order := 1 # after the marks
	for seg in _segments:
		var node: MultiMeshInstance2D
		if seg["kind"] == "corps":
			node = _pooled(_body_pool, used_bodies, false)
			used_bodies += 1
			var a: int = _ranges[seg["from"]]
			var b: int = _ranges[seg["to"]]
			node.multimesh.instance_count = b - a
			if b > a:
				node.multimesh.buffer = _body_buffer.slice(a * FLOATS, b * FLOATS)
		else:
			node = _pooled(_decor_pool, used_decor, true)
			used_decor += 1
			var buf := _decor_buffer(seg["items"])
			node.multimesh.instance_count = buf.size() / FLOATS
			if buf.size() > 0:
				node.multimesh.buffer = buf
		node.visible = true
		# Godot keeps a canvas item's culling rect until it is redrawn, not when its buffer changes: without this, a
		# reused node keeps the rect of where its instances were and is culled when the view no longer meets it.
		node.queue_redraw()
		move_child(node, mini(order, get_child_count() - 1))
		order += 1
	for i in range(used_bodies, _body_pool.size()):
		_body_pool[i].multimesh.instance_count = 0
	for i in range(used_decor, _decor_pool.size()):
		_decor_pool[i].multimesh.instance_count = 0
	_marks.multimesh.instance_count = _mark_names.size()
	if _mark_names.size() > 0:
		_marks.multimesh.buffer = _mark_buffer
	_marks.queue_redraw() # the culling rect, as above


func _plan() -> Array[Dictionary]:
	if _decor_view != null:
		return OcclusionPlanner.plan(_bodies_info, _decor_view, _world)
	var out: Array[Dictionary] = []
	if not _bodies_info.is_empty():
		out.append({"kind": "corps", "from": 0, "to": _bodies_info.size()})
	return out


## The n-th node of a pool, created when missing: bodies (the character material) or decor (the decor material).
func _pooled(pool: Array[MultiMeshInstance2D], n: int, decor: bool) -> MultiMeshInstance2D:
	if n < pool.size():
		if decor:
			pool[n].texture = _decor_view.mass_texture()
		return pool[n]
	var mmi := MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	if decor:
		mm.mesh = DecorView._quad(DecorAtlas.CELL)
		mmi.material = _decor_view.item_material()
		mmi.texture = _decor_view.mass_texture()
	else:
		mm.mesh = _quad(CharacterAtlas.UNITS)
		mmi.material = _material
		mmi.texture = _bodies.texture
	mmi.multimesh = mm
	add_child(mmi)
	pool.append(mmi)
	return mmi


## The instances of the decor elements drawn again over the characters, with the opacity of their layer.
func _decor_buffer(items: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for e in items:
		var inst := _decor_view.item_instance(e["layer_id"], e["id"])
		if inst.is_empty():
			continue
		var l := _world.layer_by_id(e["layer_id"])
		var t: Transform2D = inst["transform"]
		var c: Color = inst["color"]
		var uv: Rect2 = inst["uv"]
		out.append_array(PackedFloat32Array([t.x.x, t.y.x, 0.0, t.origin.x, t.x.y, t.y.y, 0.0, t.origin.y,
			c.r, c.g, c.b, c.a * (l.opacity if l != null else 1.0), uv.position.x, uv.position.y, uv.size.x, uv.size.y]))
	return out


## The box an individual covers, from a little under its foot to the top of its head.
func _body_rect(g: CharacterGroup, i: int, foot: Vector2) -> Rect2:
	var race: RaceDef = _races[g.members[i].x]
	var look := _look(g.members[i])
	var w := race.taille * look.size * g.display_scale
	var half := CharacterModel.BODY_W * maxf(1.0, race.carrure) * w
	var top := RaceRoller.head_anchor(race, look).y * g.display_scale
	return Rect2(foot.x - half, foot.y + top, half * 2.0, -top + 2.0 * w)


func _add_ring(g: CharacterGroup) -> void:
	var spread := 0.0
	for m in g.members:
		var r: RaceDef = _races.get(m.x)
		if r != null:
			spread = maxf(spread, r.taille * r.carrure)
	var rect := GroupFormation.ring(g.members.size(), g.dir, spread * g.display_scale)
	var k := rect.size / 2.0 / CharacterPainter.RING_R
	_push_mark("sol_anneau", Transform2D(Vector2(k.x, 0), Vector2(0, k.y), g.foot + rect.get_center()), Color(1, 1, 1, g.alpha))


func _add_shadow(g: CharacterGroup, i: int, foot: Vector2) -> void:
	var race: RaceDef = _races[g.members[i].x]
	var s := g.display_scale
	_push_mark("sol_ombre", Transform2D(Vector2(s * race.carrure, 0), Vector2(0, s), foot + Vector2(s, 0)), Color(1, 1, 1, g.alpha))


func _push_mark(dessin: String, t: Transform2D, c: Color) -> void:
	var cell := _atlas.cell(dessin)
	if cell < 0:
		return
	_mark_buffer.append_array(PackedFloat32Array([t.x.x, t.y.x, 0.0, t.origin.x, t.x.y, t.y.y, 0.0, t.origin.y,
		c.r, c.g, c.b, c.a, float(cell), 0.0, 1.0, 1.0]))
	_mark_names.append(dessin)


## Every part of one individual standing at foot, in the order of figure().
func _add_individual(g: CharacterGroup, i: int, foot: Vector2) -> void:
	var race: RaceDef = _races[g.members[i].x]
	var look := _look(g.members[i])
	var w := race.taille * look.size * g.display_scale
	var mirror := g.dir == D.PROFIL_G
	var m := -1.0 if mirror else 1.0
	var prof := g.dir == D.PROFIL or g.dir == D.PROFIL_G
	var back := g.dir == D.DOS
	var base := 1024.0 if mirror else 0.0
	var ctx := [foot, w, m, base, custom_y(look, g.anim), Color(1, 1, 1, g.alpha)]
	var body := CharacterPainter.BODY_ANCHOR
	var one := Vector2.ONE
	var bw := (CharacterModel.BODY_W_PROFIL if prof else CharacterModel.BODY_W) * race.carrure
	var hy := CharacterModel.HEAD_Y
	var tete := race.tete
	var head := func(offset: Vector2) -> Vector2: return Vector2(0, hy) + offset * tete
	var face_off := Vector2(2.4, 0) if prof else Vector2.ZERO
	var face_k := Vector2(0.55 if prof else 1.0, 1.0) * tete
	var head_k := Vector2(tete, tete)
	if not back:
		_part(ctx, look, "ailes", SEG_CORPS, body, one, 1.0)
		_part(ctx, look, "queue", SEG_CORPS, body, Vector2(-1, 1) if prof else one, 1.0)
	var lx := [-0.7, 1.1] if prof else [-bw / 2 + 2.7, bw / 2 - 2.7]
	_body(ctx, "corps_jambe", SEG_JAMBE_G, body + Vector2(lx[0], 0), one, 1.0, look.tenue)
	_body(ctx, "corps_jambe", SEG_JAMBE_D, body + Vector2(lx[1], 0), one, 1.0, look.tenue)
	_body(ctx, "corps_torse_dos" if back else "corps_torse", SEG_CORPS, body,
		Vector2(bw / CharacterModel.BODY_W, 1), 1.0, look.tenue)
	if prof:
		_part(ctx, look, "oreilles", SEG_TETE, head.call(Vector2(-1.6, 0)), Vector2(0.5, 1) * tete, tete)
	else:
		_part(ctx, look, "oreilles", SEG_TETE, head.call(Vector2.ZERO), head_k, tete)
	_body(ctx, "corps_tete_dos" if back else "corps_tete", SEG_TETE, head.call(Vector2.ZERO), head_k, tete, look.peau)
	if back:
		var hair: String = look.variants.get("coiffure", "")
		if CharacterPainter.BACK.has(hair):
			_body(ctx, CharacterPainter.BACK[hair], SEG_TETE, head.call(Vector2.ZERO), head_k, tete, look.cheveux)
		_part(ctx, look, "cornes", SEG_TETE, head.call(Vector2.ZERO), head_k, tete)
		_part(ctx, look, "ailes", SEG_CORPS, body, one, 1.0)
		_part(ctx, look, "queue", SEG_CORPS, body + Vector2(-9.5, 0), one, 1.0)
		return
	var fp: Vector2 = head.call(face_off)
	_part(ctx, look, "motifs", SEG_TETE, fp, face_k, tete)
	_body(ctx, "corps_joues", SEG_TETE, fp, face_k, tete, Color.WHITE)
	_part(ctx, look, "yeux", SEG_YEUX, fp, face_k, tete)
	_part(ctx, look, "nez", SEG_TETE, fp, face_k, tete)
	_part(ctx, look, "pilosite", SEG_TETE, fp, face_k, tete)
	_part(ctx, look, "bouche", SEG_TETE, fp, face_k, tete)
	_part(ctx, look, "coiffure", SEG_TETE, head.call(Vector2(-0.8, 0) if prof else Vector2.ZERO), head_k, tete)
	_part(ctx, look, "cornes", SEG_TETE, head.call(Vector2.ZERO), head_k, tete)


## INSTANCE_CUSTOM.y of an individual: its phase and blink period in 16 steps each, and the animation.
static func custom_y(look: IndividualLook, anim: int) -> float:
	var phase_q := clampi(int(look.phase * 16.0), 0, 15)
	var period_q := clampi(roundi((look.blink_period - 2.5) / 3.5 * 15.0), 0, 15)
	return float(phase_q + 16 * period_q + 256 * anim)


## A catalogue part, in the colour its variant takes.
func _part(ctx: Array, look: IndividualLook, part: String, seg: int, t: Vector2, k: Vector2, ky: float) -> void:
	var v := _parts.variant(part, look.variants.get(part, ""))
	if v.is_empty() or v["dessin"].is_empty():
		return
	var c := Color.WHITE
	match v["couleur"]:
		"peau": c = look.peau
		"cheveux": c = look.cheveux
		"tenue": c = look.tenue
	_body(ctx, v["dessin"], seg, t, k, ky, c)


## One body instance: drawing dessin, anchored at t (character units from the foot), scaled by k.
func _body(ctx: Array, dessin: String, seg: int, t: Vector2, k: Vector2, ky: float, c: Color) -> void:
	var cell := _atlas.cell(dessin)
	if cell < 0:
		return
	var foot: Vector2 = ctx[0]
	var w: float = ctx[1]
	var m: float = ctx[2]
	var origin := foot + Vector2(m * w * t.x, w * t.y)
	var sx := m * w * k.x
	var sy := w * k.y
	var x: float = ctx[3] + cell + 128.0 * seg
	var a: Color = ctx[5]
	_body_buffer.append_array(PackedFloat32Array([sx, 0.0, 0.0, origin.x, 0.0, sy, 0.0, origin.y,
		c.r, c.g, c.b, a.a, x, ctx[4], 1.0 / ky, m * sy / sx]))
	_body_names.append(dessin)
	_body_segments.append(seg)


## A square of side size centred on the origin, UV 0..1.
static func _quad(size: float) -> ArrayMesh:
	var h := size / 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
