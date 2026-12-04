class_name DetailChunk
extends RefCounted
## The details of one layer chunk (ADR-0014 §4-5): a palette of at most 8 detail ids, their densities in one
## 256 × 512 RGBA8 image (rows 0-255: slots 0-3, rows 256-511: slots 4-7; byte format of DetailMath), and,
## when a detail that follows the stroke was painted, a 256 × 256 RGBA8 stroke trace.

const MAX_SLOTS := 8
const N := 256
const BAND_BYTES := N * N * 4
const BYTES := BAND_BYTES * 2

var palette := PackedStringArray()
var image: Image
var trace: Image # null when no stroke trace


static func create() -> DetailChunk:
	var d := DetailChunk.new()
	d.image = Image.create_empty(N, N * 2, false, Image.FORMAT_RGBA8)
	return d


## From the bytes of the 2 images (details0 then details1, BYTES in all).
static func from_bytes(p_palette: PackedStringArray, bytes: PackedByteArray, p_trace: Image = null) -> DetailChunk:
	var d := DetailChunk.new()
	d.palette = p_palette.duplicate()
	d.image = Image.create_from_data(N, N * 2, false, Image.FORMAT_RGBA8, bytes)
	d.trace = p_trace
	return d


func slot_of(id: String) -> int:
	return palette.find(id)


## Slot of id, added if needed; -1 when the palette already holds 8 kinds.
func ensure_slot(id: String) -> int:
	var s := palette.find(id)
	if s >= 0:
		return s
	if palette.size() >= MAX_SLOTS:
		return -1
	palette.append(id)
	return palette.size() - 1


## The slot has a non-zero density somewhere in the chunk.
func slot_used(s: int) -> bool:
	return slot_used_in(image.get_data(), s)


static func slot_used_in(bytes: PackedByteArray, s: int) -> bool:
	var base := (s & 3) + (s >> 2) * BAND_BYTES
	for i in range(base, base + BAND_BYTES, 4):
		if bytes[i] >= 2:
			return true
	return false


## Frees the slots whose density is zero everywhere and packs the others to the front (their bytes move with
## them). The trace is dropped when no kind in `directional` is left. True when the palette changed.
func free_unused(directional: PackedStringArray = PackedStringArray()) -> bool:
	var bytes := image.get_data()
	var kept: Array[int] = []
	for s in palette.size():
		if slot_used_in(bytes, s):
			kept.append(s)
	var changed := kept.size() != palette.size()
	if changed:
		var out := PackedByteArray()
		out.resize(BYTES)
		var new_palette := PackedStringArray()
		for i in kept.size():
			var s := kept[i]
			new_palette.append(palette[s])
			var src := (s & 3) + (s >> 2) * BAND_BYTES
			var dst := (i & 3) + (i >> 2) * BAND_BYTES
			for p in range(0, BAND_BYTES, 4):
				out[dst + p] = bytes[src + p]
		palette = new_palette
		image.set_data(N, N * 2, false, Image.FORMAT_RGBA8, out)
	if trace != null:
		var any := false
		for id in palette:
			any = any or directional.has(id)
		if not any:
			trace = null
	return changed


## No kind left with a density anywhere.
func is_empty() -> bool:
	var bytes := image.get_data()
	for s in palette.size():
		if slot_used_in(bytes, s):
			return false
	return true


func duplicate_chunk() -> DetailChunk:
	var d := DetailChunk.new()
	d.palette = palette.duplicate()
	d.image = image.duplicate()
	d.trace = trace.duplicate() if trace != null else null
	return d


## The image of slots 0-3 (b = 0) or 4-7 (b = 1), 256 × 256.
func band(b: int) -> Image:
	return image.get_region(Rect2i(0, b * N, N, N))
