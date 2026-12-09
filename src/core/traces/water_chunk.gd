class_name WaterChunk
extends RefCounted
## The lakes of one layer on one chunk (ADR-0020 §2): L8 coverage, one texel per 4 world units (the ground grid).

const N := WorldData.TEXELS_PER_CHUNK

var coord := Vector2i.ZERO
var image: Image


static func create(c: Vector2i) -> WaterChunk:
	var w := WaterChunk.new()
	w.coord = c
	w.image = Image.create_empty(N, N, false, Image.FORMAT_L8)
	return w


static func from_bytes(c: Vector2i, bytes: PackedByteArray) -> WaterChunk:
	var w := WaterChunk.new()
	w.coord = c
	w.image = Image.create_from_data(N, N, false, Image.FORMAT_L8, bytes)
	return w


func bytes() -> PackedByteArray:
	return image.get_data()


## Coverage (0..1) under the world position p (which must lie in this chunk).
func coverage_at(p: Vector2) -> float:
	var t := texel_of(p)
	if t.x < 0 or t.y < 0 or t.x >= N or t.y >= N:
		return 0.0
	return image.get_pixel(t.x, t.y).r


func texel_of(p: Vector2) -> Vector2i:
	var local := p - Vector2(coord) * WorldData.CHUNK_SIZE
	return Vector2i(floori(local.x / WorldData.TEXEL_SIZE), floori(local.y / WorldData.TEXEL_SIZE))


func is_empty() -> bool:
	var d := image.get_data()
	return d.count(0) == d.size()
