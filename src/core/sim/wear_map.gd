class_name WearMap
extends RefCounted
## How worn the ground is by the adventurers' steps (ADR-0020 §2): per chunk, a grid of PER_CHUNK² cells of CELL
## world units, each keeping a value and the game minute it was last written. The value read at minute `now` is
## v · exp(−(now − t) / WEAR_TAU): the decay is lazy, nothing walks the map to lower it.

## A chunk got wear (created or changed).
signal chunk_worn(c: Vector2i)

const CELL := 8.0
const PER_CHUNK := 128

var _v := {} # Vector2i chunk -> PackedFloat32Array
var _t := {} # Vector2i chunk -> PackedFloat32Array
var _worn := {} # Vector2i global cell -> true, cells that may hold wear


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


static func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


func has_chunk(c: Vector2i) -> bool:
	return _v.has(c)


func chunk_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_v.keys())
	return out


func value_at(p: Vector2, now: float) -> float:
	return cell_value(cell_of(p), now)


func cell_value(cell: Vector2i, now: float) -> float:
	var c := Vector2i(floori(float(cell.x) / PER_CHUNK), floori(float(cell.y) / PER_CHUNK))
	var v: PackedFloat32Array = _v.get(c, PackedFloat32Array())
	if v.is_empty():
		return 0.0
	var i := _index(cell, c)
	var val := v[i]
	if val <= 0.0:
		return 0.0
	return val * exp(-maxf(0.0, now - _t[c][i]) / SimTuning.WEAR_TAU)


## Adds amount under p (half of it on the four neighbour cells), capped at 1.
func deposit(p: Vector2, amount: float, now: float) -> void:
	var cell := cell_of(p)
	var touched := {}
	_add(cell, amount, now, touched)
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		_add(cell + d, amount * 0.5, now, touched)
	for c in touched:
		chunk_worn.emit(c)


## Raw (value, minute) of a cell, for the eraser's command.
func raw(cell: Vector2i) -> Vector2:
	var c := _chunk_of_cell(cell)
	if not _v.has(c):
		return Vector2.ZERO
	var i := _index(cell, c)
	return Vector2(_v[c][i], _t[c][i])


func set_raw(cell: Vector2i, r: Vector2) -> void:
	var c := _chunk_of_cell(cell)
	_ensure(c)
	var i := _index(cell, c)
	_v[c][i] = r.x
	_t[c][i] = r.y
	if r.x > 0.0:
		_worn[cell] = true
	chunk_worn.emit(c)


## Clears the cells whose centre is within radius of center. Returns cell -> [raw before, raw after].
func erase_disc(center: Vector2, radius: float, now: float) -> Dictionary:
	var out := {}
	var a := cell_of(center - Vector2.ONE * radius)
	var b := cell_of(center + Vector2.ONE * radius)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var cell := Vector2i(x, y)
			if cell_center(cell).distance_to(center) > radius or cell_value(cell, now) <= 0.0:
				continue
			out[cell] = [raw(cell), Vector2(0.0, now)]
			set_raw(cell, Vector2(0.0, now))
	return out


## Cells still worn at now (above WEAR_FORGET); the others leave the index.
func worn_cells(now: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in _worn.keys():
		if cell_value(cell, now) > SimTuning.WEAR_FORGET:
			out.append(cell)
		else:
			_worn.erase(cell)
	return out


## L8 bytes (PER_CHUNK², rows first) of the wear at now; zeros for a chunk without wear.
func chunk_values(c: Vector2i, now: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(PER_CHUNK * PER_CHUNK)
	if not _v.has(c):
		return out
	var v: PackedFloat32Array = _v[c]
	var t: PackedFloat32Array = _t[c]
	for i in v.size():
		if v[i] > 0.0:
			out[i] = clampi(roundi(255.0 * v[i] * exp(-maxf(0.0, now - t[i]) / SimTuning.WEAR_TAU)), 0, 255)
	return out


## Sets the chunk from bytes written by chunk_values, as of minute now.
func load_chunk(c: Vector2i, bytes: PackedByteArray, now: float) -> void:
	_ensure(c)
	var v: PackedFloat32Array = _v[c]
	var t: PackedFloat32Array = _t[c]
	for i in mini(bytes.size(), v.size()):
		v[i] = bytes[i] / 255.0
		t[i] = now
		if bytes[i] > 0:
			_worn[Vector2i(c.x * PER_CHUNK + i % PER_CHUNK, c.y * PER_CHUNK + i / PER_CHUNK)] = true
	_v[c] = v
	_t[c] = t


func clear() -> void:
	_v.clear()
	_t.clear()
	_worn.clear()


func _add(cell: Vector2i, amount: float, now: float, touched: Dictionary) -> void:
	var c := _chunk_of_cell(cell)
	_ensure(c)
	var i := _index(cell, c)
	var cur := cell_value(cell, now)
	_v[c][i] = minf(1.0, cur + amount)
	_t[c][i] = now
	_worn[cell] = true
	touched[c] = true


func _ensure(c: Vector2i) -> void:
	if _v.has(c):
		return
	var v := PackedFloat32Array()
	v.resize(PER_CHUNK * PER_CHUNK)
	var t := PackedFloat32Array()
	t.resize(PER_CHUNK * PER_CHUNK)
	_v[c] = v
	_t[c] = t


static func _chunk_of_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / PER_CHUNK), floori(float(cell.y) / PER_CHUNK))


static func _index(cell: Vector2i, c: Vector2i) -> int:
	return (cell.y - c.y * PER_CHUNK) * PER_CHUNK + (cell.x - c.x * PER_CHUNK)
