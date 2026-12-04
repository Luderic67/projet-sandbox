class_name ChunkSnapshot
extends RefCounted
## A rectangle of a layer chunk's weights, kept as compressed PNG, plus its palette and status (ADR-0011),
## or the absence of the chunk from its layer (ADR-0013).

var coord: Vector2i
var rect: Rect2i
var existed := true
var png0 := PackedByteArray()
var png1 := PackedByteArray()
var palette := PackedStringArray()
var genere_intact := false
## The layer had a details image for this chunk; details_png is its rectangle.
var had_details := false
var details_png := PackedByteArray()


static func capture(chunk: ChunkData, p_rect: Rect2i, details: Image = null) -> ChunkSnapshot:
	var s := ChunkSnapshot.new()
	s.coord = chunk.coord
	s.rect = p_rect
	s.palette = chunk.palette.duplicate()
	s.genere_intact = chunk.genere_intact
	if p_rect.has_area():
		s.png0 = chunk.ground[0].get_region(p_rect).save_png_to_buffer()
		s.png1 = chunk.ground[1].get_region(p_rect).save_png_to_buffer()
	s.had_details = details != null
	if details != null and p_rect.has_area():
		s.details_png = details.get_region(p_rect).save_png_to_buffer()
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
			var img := Image.new()
			img.load_png_from_buffer(png0 if i == 0 else png1)
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			chunk.ground[i].blit_rect(img, Rect2i(Vector2i.ZERO, rect.size), rect.position)
	chunk.palette = palette.duplicate()
	chunk.genere_intact = genere_intact
	_restore_details(layer)


func byte_size() -> int:
	return png0.size() + png1.size() + details_png.size() + 64


## Details: removed when the layer had none; otherwise the rectangle is put back (a missing image is
## created empty: outside the rectangle the details did not change).
func _restore_details(layer: LayerData) -> void:
	if not had_details:
		layer.set_details(coord, null)
		return
	var img := layer.get_details(coord)
	if img == null:
		var n := WorldData.TEXELS_PER_CHUNK
		img = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		layer.set_details(coord, img)
	if rect.has_area() and not details_png.is_empty():
		var part := Image.new()
		part.load_png_from_buffer(details_png)
		if part.get_format() != Image.FORMAT_RGBA8:
			part.convert(Image.FORMAT_RGBA8)
		img.blit_rect(part, Rect2i(Vector2i.ZERO, rect.size), rect.position)
