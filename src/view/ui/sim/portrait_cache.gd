class_name PortraitCache
extends Node
## Portraits of the adventurers for the sheet and the relations: a front view at rest, head and shoulders, rendered in
## a small SubViewport per adventurer and kept by (id, race revision). A player whose race was removed is drawn from
## the race as it was (race_snapshot). Empty textures in headless.

const SIZE := Vector2i(54, 54)
const SCALE := 3.0
const HEAD_TOP := 4.0 # px between the top of the head and the top of the portrait
const MAX_KEPT := 24
const RENDER_FRAMES := 4 # a single UPDATE_ONCE right after the view is built drew nothing: render a few frames

var _cache := {} # adventurer id -> {key, viewport, view}
var _order: Array[int] = []
var _empty: Texture2D


func portrait(a: Adventurer, races: Dictionary, parts: RacePartRegistry, atlas: CharacterAtlas) -> Texture2D:
	var race: RaceDef = races.get(a.race_id)
	if race == null and not a.race_snapshot.is_empty():
		race = RaceDef.from_dict(a.race_snapshot)
	if race == null or atlas == null or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return _blank()
	var key := "%d|%d|%d" % [race.id, race.revision, a.graine]
	var p: Dictionary = _cache.get(a.id, {})
	if not p.is_empty() and p["key"] == key:
		return (p["viewport"] as SubViewport).get_texture()
	if p.is_empty():
		var vp := SubViewport.new()
		vp.size = SIZE
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var view := CharacterView.new()
		view.bind(parts, atlas)
		vp.add_child(view)
		add_child(vp)
		p = {"viewport": vp, "view": view}
		_cache[a.id] = p
		_order.append(a.id)
		if _order.size() > MAX_KEPT:
			var old: int = _order.pop_front()
			(_cache[old]["viewport"] as SubViewport).queue_free()
			_cache.erase(old)
	p["key"] = key
	var v: CharacterView = p["view"]
	v.set_races([race] as Array[RaceDef])
	var head := RaceRoller.head_anchor(race, RaceRoller.look(race, a.graine, parts)).y * SCALE
	var g := CharacterGroup.make(1, Vector2(SIZE.x / 2.0, HEAD_TOP - head), CharacterModel.Dir.FACE,
			[Vector2i(race.id, a.graine)])
	g.display_scale = SCALE
	v.set_groups([g] as Array[CharacterGroup])
	(p["viewport"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	p["until"] = Engine.get_process_frames() + RENDER_FRAMES
	return (p["viewport"] as SubViewport).get_texture()


func _process(_delta: float) -> void:
	var frame := Engine.get_process_frames()
	for p in _cache.values():
		var vp: SubViewport = p["viewport"]
		if vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS and frame > int(p.get("until", 0)):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _blank() -> Texture2D:
	if _empty == null:
		_empty = ImageTexture.create_from_image(Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8))
	return _empty
