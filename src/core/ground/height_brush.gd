class_name HeightBrush
extends RefCounted
## Raises the ground out of the water, or digs it, while the player holds the button (ADR-0022 §2): the longer, the
## further, and faster in the middle of the brush than at its edge. The heights are whole bytes: the part of a step
## smaller than one level is kept in a float buffer for the duration of the stroke, so that slow strokes move too.

## Levels per second in the middle of the brush: slow, medium, fast.
const SPEEDS: Array[float] = [40.0, 90.0, 180.0]
const LUT_SIZE := 512

static var _noise := PackedByteArray() # 256² tile that makes the shores irregular

var _world: WorldData
var _radius := 0.0
var _speed := 0.0
var _raise := true
var _last := Vector2.INF
var _before := {} # Vector2i -> PackedByteArray
var _rest := {} # Vector2i -> PackedFloat32Array, the part of each height below one level
var _lut := PackedFloat32Array() # brush profile by squared distance
## Union of everything the stroke touched.
var area := Rect2()


static func begin(world: WorldData, size: float, speed: float, raise: bool) -> HeightBrush:
	var b := HeightBrush.new()
	b._world = world
	b._radius = maxf(size * 0.5, WorldData.TEXEL_SIZE)
	b._speed = speed
	b._raise = raise
	b._lut.resize(LUT_SIZE + 1)
	for i in LUT_SIZE + 1:
		b._lut[i] = 1.0 - smoothstep(0.0, 1.0, sqrt(float(i) / LUT_SIZE))
	if _noise.is_empty():
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 1.0 / 11.0
		n.seed = 22
		var img := n.get_seamless_image(WorldData.TEXELS_PER_CHUNK, WorldData.TEXELS_PER_CHUNK)
		img.convert(Image.FORMAT_L8)
		_noise = img.get_data()
	return b


## Moves the brush to p over dt seconds.
func step_to(p: Vector2, dt: float) -> void:
	if dt <= 0.0:
		_last = p
		return
	var from := p if _last == Vector2.INF else _last
	var n := maxi(1, ceili(from.distance_to(p) / (_radius * 0.5)))
	var box := Rect2(from, Vector2.ZERO).expand(p).grow(_radius)
	for i in range(1, n + 1):
		_dab(from.lerp(p, float(i) / n), _speed * dt / n)
	_last = p
	area = box if area.size == Vector2.ZERO else area.merge(box)
	_world.height_changed.emit(box)


## {Vector2i: [before, after]} of the chunks that changed.
func end() -> Dictionary:
	var out := {}
	for c in _before:
		var now := _world.get_height(c).bytes()
		if now != _before[c]:
			out[c] = [_before[c], now]
	_rest.clear()
	return out


func _dab(center: Vector2, amount: float) -> void:
	var r := Rect2(center, Vector2.ZERO).grow(_radius)
	var a := WorldData.chunk_coord_at(r.position)
	var b := WorldData.chunk_coord_at(r.end)
	for cy in range(a.y, b.y + 1):
		for cx in range(a.x, b.x + 1):
			_dab_chunk(Vector2i(cx, cy), center, amount)


func _dab_chunk(c: Vector2i, center: Vector2, amount: float) -> void:
	var h := _world.get_height(c)
	if h == null:
		return
	var n := WorldData.TEXELS_PER_CHUNK
	if not _before.has(c):
		_before[c] = h.bytes()
		var zero := PackedFloat32Array()
		zero.resize(n * n)
		_rest[c] = zero
	var q := (center - Vector2(c) * WorldData.CHUNK_SIZE) / WorldData.TEXEL_SIZE # in texels of the chunk
	var rad := _radius / WorldData.TEXEL_SIZE
	var before: PackedByteArray = _before[c]
	var rest: PackedFloat32Array = _rest[c]
	var data := h.data
	var noise := _noise
	var lut := _lut
	var raise := _raise
	var k_lut := LUT_SIZE / (rad * rad)
	for ty in range(maxi(0, ceili(q.y - rad - 0.5)), mini(n - 1, floori(q.y + rad - 0.5)) + 1):
		var dy := ty + 0.5 - q.y
		var half := sqrt(maxf(rad * rad - dy * dy, 0.0))
		var row := ty * n
		for tx in range(maxi(0, ceili(q.x - half - 0.5)), mini(n - 1, floori(q.x + half - 0.5)) + 1):
			var i := row + tx
			if raise and before[i] >= HeightMath.FULL:
				continue # firm ground stays as it is
			var dx := tx + 0.5 - q.x
			var d := amount * lut[mini(int((dx * dx + dy * dy) * k_lut), LUT_SIZE)] * (0.85 + noise[i] * 0.00118)
			var v := data[i] + rest[i]
			if raise:
				v = minf(v + d, HeightMath.LAND)
			else:
				if data[i] <= HeightMath.OCEAN:
					continue
				v = maxf(v - d, HeightMath.OCEAN)
			var whole := int(v)
			data[i] = whole
			rest[i] = v - whole
	h.touch()
