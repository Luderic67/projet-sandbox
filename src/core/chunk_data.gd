class_name ChunkData
extends RefCounted
## A chunk of a layer (or the combined result): a local palette of at most 8 ground types and their weights (ADR-0003).
## Channel (i % 4) of image ground[i / 4] holds the weight of palette[i]. Bytes sum to 255 per texel (ADR-0011).

const MAX_PALETTE := 8
## Reserved type of the layers (ADR-0013): the part of a texel this layer does not cover.
const TRANSPARENT := "transparent"

var coord: Vector2i
var palette: PackedStringArray = []
var ground: Array[Image] = []
## Freshly generated and never edited by a tool since (ADR-0008).
var genere_intact := false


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


## Byte offset of a texel's slot, inside the array slot / 4.
static func byte_index(tx: int, ty: int, slot: int) -> int:
	return (ty * WorldData.TEXELS_PER_CHUNK + tx) * 4 + slot % 4


func slot_of(id: String) -> int:
	return palette.find(id)


## Adds id at the end of the palette when there is room. Returns its slot, or -1 when the palette is full.
func ensure_slot(id: String) -> int:
	var s := palette.find(id)
	if s >= 0:
		return s
	if palette.size() >= MAX_PALETTE:
		return -1
	palette.append(id)
	return palette.size() - 1


## Copies of the 2 weight images' bytes.
func read_bytes() -> Array[PackedByteArray]:
	return [ground[0].get_data(), ground[1].get_data()]


func write_bytes(b: Array) -> void:
	var n := WorldData.TEXELS_PER_CHUNK
	for i in 2:
		ground[i].set_data(n, n, false, Image.FORMAT_RGBA8, b[i])


## Sum of a slot's bytes over the chunk.
func total_weight(slot: int) -> int:
	if slot < 0 or slot >= MAX_PALETTE:
		return 0
	var data := ground[slot / 4].get_data()
	var total := 0
	for i in range(slot % 4, data.size(), 4):
		total += data[i]
	return total


## True when the chunk is 100 % transparent (a layer chunk that covers nothing).
func is_blank() -> bool:
	var s := slot_of(TRANSPARENT)
	if s < 0:
		return false
	if palette.size() == 1:
		return true
	var n := WorldData.TEXELS_PER_CHUNK
	return total_weight(s) == 255 * n * n


## Removes the slots whose total weight is zero and packs the remaining channels.
## Ids in keep stay even with zero weight (types on a neighbour's facing edge, ADR-0012).
func free_unused_slots(keep := PackedStringArray()) -> void:
	var used: Array[int] = []
	for s in palette.size():
		if keep.has(palette[s]) or _slot_used(s):
			used.append(s)
	if used.size() == palette.size():
		return
	var src := read_bytes()
	var n := WorldData.TEXELS_PER_CHUNK
	var dst: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
	for i in 2:
		dst[i].resize(n * n * 4)
	var new_palette := PackedStringArray()
	for j in used.size():
		var s := used[j]
		new_palette.append(palette[s])
		_copy_channel(src[s / 4], s % 4, dst[j / 4], j % 4)
	palette = new_palette
	write_bytes(dst)


## Ids with a non-zero weight on the edge facing direction d: a row or column for a side, a texel for a corner.
func edge_types(d: Vector2i) -> PackedStringArray:
	var n := WorldData.TEXELS_PER_CHUNK
	var x0 := n - 1 if d.x > 0 else 0
	var y0 := n - 1 if d.y > 0 else 0
	var r := Rect2i(x0, y0, n if d.x == 0 else 1, n if d.y == 0 else 1)
	var out := PackedStringArray()
	for i in 2:
		var data := ground[i].get_region(r).get_data()
		for ch in 4:
			var s := i * 4 + ch
			if s >= palette.size():
				break
			for k in range(ch, data.size(), 4):
				if data[k] != 0:
					out.append(palette[s])
					break
	return out


func _slot_used(slot: int) -> bool:
	var data := ground[slot / 4].get_data()
	for i in range(slot % 4, data.size(), 4):
		if data[i] != 0:
			return true
	return false


static func _copy_channel(src: PackedByteArray, src_ch: int, dst: PackedByteArray, dst_ch: int) -> void:
	var count := src.size() / 4
	for t in count:
		dst[t * 4 + dst_ch] = src[t * 4 + src_ch]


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
	if other == null or coord != other.coord or palette != other.palette or genere_intact != other.genere_intact:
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
