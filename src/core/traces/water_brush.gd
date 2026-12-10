class_name WaterBrush
extends RefCounted
## Paints or removes lake coverage on one layer with a soft round brush (ADR-0020 §2). Changes the chunks live and
## keeps their bytes from before the stroke for the WaterEditCommand.

## The soft edge covers the outer quarter of the radius.
const SOFT := 0.75

var _layer: LayerData
var _radius := 0.0
var _erase := false
var _last := Vector2.INF
var _before := {} # Vector2i -> PackedByteArray, or null for a chunk without water
var _touched := {} # Vector2i -> Rect2, what the dabs of the current stroke_to() changed in the chunk


func _init(layer: LayerData, size: float, erase: bool) -> void:
	_layer = layer
	_radius = size * 0.5
	_erase = erase


func stroke_to(p: Vector2) -> void:
	if _last == Vector2.INF:
		_dab(p)
	else:
		var step := maxf(_radius * 0.25, WorldData.TEXEL_SIZE)
		var d := _last.distance_to(p)
		var n := ceili(d / step)
		for i in range(1, n + 1):
			_dab(_last.lerp(p, float(i) / n))
	_last = p
	# One signal per chunk and per move, for the brushed area only: the navigation and the water view refresh
	# that area, not the whole chunk.
	var touched := _touched
	_touched = {}
	for c in touched:
		_layer.chunk_water_changed.emit(c, touched[c])


func finish() -> WaterEditCommand:
	var after := {}
	for c in _before:
		var w := _layer.get_water(c)
		if w != null and w.is_empty():
			_layer.set_water(c, null)
			w = null
		after[c] = w.bytes() if w != null else null
	var label := "Retirer de l'eau" if _erase else "Peindre un lac"
	var cmd := WaterEditCommand.new(_layer, label, _before, after)
	return null if cmd.is_empty() else cmd


func _dab(center: Vector2) -> void:
	var r := Rect2(center, Vector2.ZERO).grow(_radius)
	var a := WorldData.chunk_coord_at(r.position)
	var b := WorldData.chunk_coord_at(r.end)
	for cy in range(a.y, b.y + 1):
		for cx in range(a.x, b.x + 1):
			_dab_chunk(Vector2i(cx, cy), center)


func _dab_chunk(c: Vector2i, center: Vector2) -> void:
	if not _layer.is_unlocked(c):
		return
	var w := _layer.get_water(c)
	if w == null and _erase:
		return
	if not _before.has(c):
		_before[c] = w.bytes() if w != null else null
	if w == null:
		w = WaterChunk.create(c)
		_layer.set_water(c, w, false)
	var ts := WorldData.TEXEL_SIZE
	var origin := Vector2(c) * WorldData.CHUNK_SIZE
	var t0 := w.texel_of(center - Vector2.ONE * _radius)
	var t1 := w.texel_of(center + Vector2.ONE * _radius)
	var img := w.image
	var inner := _radius * SOFT
	for ty in range(maxi(t0.y, 0), mini(t1.y, WaterChunk.N - 1) + 1):
		for tx in range(maxi(t0.x, 0), mini(t1.x, WaterChunk.N - 1) + 1):
			var p := origin + (Vector2(tx, ty) + Vector2(0.5, 0.5)) * ts
			var d := p.distance_to(center)
			if d >= _radius:
				continue
			var v := 1.0 - smoothstep(inner, _radius, d)
			var old := img.get_pixel(tx, ty).r
			var nv := old * (1.0 - v) if _erase else maxf(old, v)
			if nv != old:
				img.set_pixel(tx, ty, Color(nv, nv, nv))
	var chunk := Rect2(origin, Vector2.ONE * WorldData.CHUNK_SIZE)
	var area := Rect2(center, Vector2.ZERO).grow(_radius).intersection(chunk)
	_touched[c] = _touched[c].merge(area) if _touched.has(c) else area
