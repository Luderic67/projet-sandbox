class_name ChunkData
extends RefCounted
## An unlocked chunk: a local palette of at most 8 ground types and their weights (ADR-0003).
## Channel (i % 4) of image ground[i / 4] holds the weight of palette[i].

const MAX_PALETTE := 8

var coord: Vector2i
var palette: PackedStringArray = []
var ground: Array[Image] = []


static func create_blank(c: Vector2i, ground_id: String) -> ChunkData:
	var chunk := ChunkData.new()
	chunk.coord = c
	chunk.palette = PackedStringArray([ground_id])
	chunk.ground = [_new_image(Color(1, 0, 0, 0)), _new_image(Color(0, 0, 0, 0))]
	return chunk


## Builds a chunk from loaded data (no validation beyond sizes, done by the loader).
static func from_images(c: Vector2i, p_palette: PackedStringArray, g0: Image, g1: Image) -> ChunkData:
	var chunk := ChunkData.new()
	chunk.coord = c
	chunk.palette = p_palette
	chunk.ground = [g0, g1]
	return chunk


func weights_at(tx: int, ty: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(MAX_PALETTE)
	for img_index in 2:
		var px := ground[img_index].get_pixel(tx, ty)
		out[img_index * 4 + 0] = px.r
		out[img_index * 4 + 1] = px.g
		out[img_index * 4 + 2] = px.b
		out[img_index * 4 + 3] = px.a
	return out


func is_equal(other: ChunkData) -> bool:
	if other == null or coord != other.coord or palette != other.palette:
		return false
	for i in 2:
		if ground[i].get_data() != other.ground[i].get_data():
			return false
	return true


static func _new_image(fill: Color) -> Image:
	var n := WorldData.TEXELS_PER_CHUNK
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	return img
