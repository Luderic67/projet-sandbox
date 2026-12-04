class_name ChunkSnapshot
extends RefCounted
## A rectangle of a chunk's weights, kept as compressed PNG, plus its palette and status (ADR-0011).

var coord: Vector2i
var rect: Rect2i
var png0 := PackedByteArray()
var png1 := PackedByteArray()
var palette := PackedStringArray()
var genere_intact := false


static func capture(chunk: ChunkData, p_rect: Rect2i) -> ChunkSnapshot:
	var s := ChunkSnapshot.new()
	s.coord = chunk.coord
	s.rect = p_rect
	s.palette = chunk.palette.duplicate()
	s.genere_intact = chunk.genere_intact
	if p_rect.has_area():
		s.png0 = chunk.ground[0].get_region(p_rect).save_png_to_buffer()
		s.png1 = chunk.ground[1].get_region(p_rect).save_png_to_buffer()
	return s


func restore(chunk: ChunkData) -> void:
	if rect.has_area():
		for i in 2:
			var img := Image.new()
			img.load_png_from_buffer(png0 if i == 0 else png1)
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			chunk.ground[i].blit_rect(img, Rect2i(Vector2i.ZERO, rect.size), rect.position)
	chunk.palette = palette.duplicate()
	chunk.genere_intact = genere_intact


func byte_size() -> int:
	return png0.size() + png1.size() + 64
