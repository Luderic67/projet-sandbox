class_name ChunkSnapshot
extends RefCounted
## A rectangle of a layer chunk's weights, kept as compressed PNG, plus its palette and status (ADR-0011),
## or the absence of the chunk from its layer (ADR-0013). Also the same rectangle of the chunk's details
## (both density bands and the stroke trace) with the details palette (ADR-0014).

var coord: Vector2i
var rect: Rect2i
var existed := true
var png0 := PackedByteArray()
var png1 := PackedByteArray()
var palette := PackedStringArray()
var genere_intact := false
## The layer had details for this chunk: their palette and the rectangle of both bands and of the trace.
var had_details := false
var details_palette := PackedStringArray()
var details_png0 := PackedByteArray()
var details_png1 := PackedByteArray()
var had_trace := false
var trace_png := PackedByteArray()


static func capture(chunk: ChunkData, p_rect: Rect2i, details: DetailChunk = null) -> ChunkSnapshot:
	var s := ChunkSnapshot.new()
	s.coord = chunk.coord
	s.rect = p_rect
	s.palette = chunk.palette.duplicate()
	s.genere_intact = chunk.genere_intact
	if p_rect.has_area():
		s.png0 = chunk.ground[0].get_region(p_rect).save_png_to_buffer()
		s.png1 = chunk.ground[1].get_region(p_rect).save_png_to_buffer()
	s.had_details = details != null
	if details != null:
		s.details_palette = details.palette.duplicate()
		s.had_trace = details.trace != null
		if p_rect.has_area():
			s.details_png0 = details.image.get_region(p_rect).save_png_to_buffer()
			s.details_png1 = details.image.get_region(Rect2i(p_rect.position + Vector2i(0, DetailChunk.N), p_rect.size)) \
				.save_png_to_buffer()
			if details.trace != null:
				s.trace_png = details.trace.get_region(p_rect).save_png_to_buffer()
	return s


## The chunk is absent from the layer.
static func capture_absent(c: Vector2i) -> ChunkSnapshot:
	var s := ChunkSnapshot.new()
	s.coord = c
	s.existed = false
	return s


## Puts this state into the layer: removes the chunk, or creates it (100 % transparent) and restores the rectangle.
func restore_into(layer: LayerData) -> void:
	if not existed:
		layer.remove_chunk(coord)
		return
	var chunk := layer.get_chunk(coord)
	if chunk == null:
		chunk = ChunkData.create_blank(coord, ChunkData.TRANSPARENT)
		layer.set_chunk(chunk)
	if rect.has_area():
		for i in 2:
			chunk.ground[i].blit_rect(_load(png0 if i == 0 else png1), Rect2i(Vector2i.ZERO, rect.size), rect.position)
	chunk.palette = palette.duplicate()
	chunk.genere_intact = genere_intact
	_restore_details(layer)


func byte_size() -> int:
	return png0.size() + png1.size() + details_png0.size() + details_png1.size() + trace_png.size() + 64


## Details: removed when the layer had none; otherwise the rectangle is put back (missing images are created
## empty: outside the rectangle the details did not change).
func _restore_details(layer: LayerData) -> void:
	if not had_details:
		layer.set_details(coord, null)
		return
	var d := layer.get_details(coord)
	if d == null:
		d = DetailChunk.create()
		layer.set_details(coord, d)
	d.palette = details_palette.duplicate()
	if not had_trace:
		d.trace = null
	elif d.trace == null:
		d.trace = Image.create_empty(DetailChunk.N, DetailChunk.N, false, Image.FORMAT_RGBA8)
	if rect.has_area() and not details_png0.is_empty():
		var src := Rect2i(Vector2i.ZERO, rect.size)
		d.image.blit_rect(_load(details_png0), src, rect.position)
		d.image.blit_rect(_load(details_png1), src, rect.position + Vector2i(0, DetailChunk.N))
		if had_trace and not trace_png.is_empty():
			d.trace.blit_rect(_load(trace_png), src, rect.position)


static func _load(png: PackedByteArray) -> Image:
	var img := Image.new()
	img.load_png_from_buffer(png)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img
