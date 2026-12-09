class_name WearView
extends Node2D
## The natural trails (ADR-0020 §4.2): one Sprite2D per worn chunk, an L8 texture of 128² baked from the WearMap
## at the current game minute, drawn as packed earth with ragged edges. A chunk is baked again at most once per
## real second after it received steps, and every chunk once per game hour for the regrowth; at most
## MAX_PER_FRAME chunks per frame.

const SHADER := preload("res://src/view/shaders/wear.gdshader")
const MAX_PER_FRAME := 4
const MIN_INTERVAL_MS := 1000

## Debug « Montrer l'usure »: the wear in colours instead of earth.
var show_heat := false:
	set(v):
		show_heat = v
		_material.set_shader_parameter("show_heat", v)

var _world: WorldData
var _wear: WearMap
var _sprites := {} # Vector2i -> Sprite2D
var _pending := {} # Vector2i -> true
var _last_bake := {} # Vector2i -> msec
var _material := ShaderMaterial.new()
var _hour := -1


func _init() -> void:
	_material.shader = SHADER


func bind(world: WorldData) -> void:
	if _wear != null and _wear.chunk_worn.is_connected(_on_worn):
		_wear.chunk_worn.disconnect(_on_worn)
	for s in _sprites.values():
		s.queue_free()
	_sprites.clear()
	_last_bake.clear()
	_pending.clear()
	_world = world
	_wear = world.sim.wear
	_wear.chunk_worn.connect(_on_worn)
	_hour = int(world.sim.clock.minutes / 60.0)
	for c in _wear.chunk_coords():
		_pending[c] = true


func sprite_of(c: Vector2i) -> Sprite2D:
	return _sprites.get(c)


func material_of() -> ShaderMaterial:
	return _material


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())


## Bakes the chunks that are due at the real time now_ms; returns how many.
func tick(now_ms: int) -> int:
	if _world == null:
		return 0
	# Each world might have been given a new simulation state (a load): follow it.
	if _world.sim.wear != _wear:
		bind(_world)
	var hour := int(_world.sim.clock.minutes / 60.0)
	if hour != _hour:
		_hour = hour
		for c in _sprites:
			_pending[c] = true
	var done := 0
	for c in _pending.keys():
		if done >= MAX_PER_FRAME:
			break
		if _last_bake.has(c) and now_ms - int(_last_bake[c]) < MIN_INTERVAL_MS:
			continue
		_pending.erase(c)
		_last_bake[c] = now_ms
		_bake(c)
		done += 1
	return done


func _bake(c: Vector2i) -> void:
	var bytes := _wear.chunk_values(c, _world.sim.clock.minutes)
	var sprite: Sprite2D = _sprites.get(c)
	if bytes.count(0) == bytes.size():
		if sprite != null:
			sprite.queue_free()
			_sprites.erase(c)
		return
	var n := WearMap.PER_CHUNK
	var img := Image.create_from_data(n, n, false, Image.FORMAT_L8, bytes)
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.material = _material
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.scale = Vector2.ONE * WearMap.CELL
		sprite.position = Vector2(c) * WorldData.CHUNK_SIZE
		add_child(sprite)
		_sprites[c] = sprite
	sprite.texture = ImageTexture.create_from_image(img)


func _on_worn(c: Vector2i) -> void:
	_pending[c] = true
