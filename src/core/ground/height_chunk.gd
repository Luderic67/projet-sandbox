class_name HeightChunk
extends RefCounted
## The height of the ground of one chunk (ADR-0022 §1): 256² values, one byte per ground texel (HeightMath scale).
## Also gives the height at the centre of each 16-unit cell, from which the water bodies and the navigation read
## which cells are wet.

const N := WorldData.TEXELS_PER_CHUNK
const CELL := 16
const CELLS := WorldData.CHUNK_SIZE / CELL

var coord := Vector2i.ZERO
## Row-major. After writing in it directly, call touch().
var data := PackedByteArray()

var _cells := PackedByteArray() # heights at the cell centres, empty when out of date
var _runs := [] # wet runs per row: [y, x0, x1 (excluded)], empty when out of date
var _runs_ok := false


static func create(c: Vector2i, fill: int) -> HeightChunk:
	var h := HeightChunk.new()
	h.coord = c
	h.data.resize(N * N)
	h.data.fill(fill)
	return h


static func from_bytes(c: Vector2i, bytes: PackedByteArray) -> HeightChunk:
	var h := HeightChunk.new()
	h.coord = c
	h.data = bytes.duplicate()
	return h


## An independent copy.
func bytes() -> PackedByteArray:
	return data.duplicate()


func value(tx: int, ty: int) -> int:
	return data[ty * N + tx]


func image() -> Image:
	return Image.create_from_data(N, N, false, Image.FORMAT_L8, data)


func touch() -> void:
	_cells = PackedByteArray()
	_runs_ok = false


## 64² heights at the centres of the cells. A centre is a corner shared by four texels: they are averaged.
func cells() -> PackedByteArray:
	if _cells.is_empty():
		if data.count(data[0]) == data.size():
			_cells.resize(CELLS * CELLS)
			_cells.fill(data[0])
		else:
			var img := Image.create_empty(N, N, false, Image.FORMAT_L8)
			# The centre lies between texels 1 and 2 of its cell: shifted by one, they fall in the same half-size pixel,
			# the odd one, which is the one the nearest resize reads.
			img.blit_rect(image(), Rect2i(0, 0, N - 1, N - 1), Vector2i.ONE)
			img.shrink_x2()
			img.resize(CELLS, CELLS, Image.INTERPOLATE_NEAREST)
			_cells = img.get_data()
	return _cells


## The wet cells (height below SEA), as runs [y, x0, x1] with x1 excluded, row by row.
func wet_runs() -> Array:
	if _runs_ok:
		return _runs
	_runs = []
	var h := cells()
	var n := CELLS
	if h.count(h[0]) == h.size():
		if h[0] < HeightMath.SEA:
			for y in n:
				_runs.append([y, 0, n])
	else:
		for y in n:
			var start := -1
			var row := y * n
			for x in n:
				if h[row + x] < HeightMath.SEA:
					if start < 0:
						start = x
				elif start >= 0:
					_runs.append([y, start, x])
					start = -1
			if start >= 0:
				_runs.append([y, start, n])
	_runs_ok = true
	return _runs
