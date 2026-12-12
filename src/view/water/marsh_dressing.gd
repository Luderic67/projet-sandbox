class_name MarshDressing
extends Node2D
## What grows on the marshes of one chunk (ADR-0022 §5): lily pads, some in flower, and tufts of reeds near the banks.
## Where they stand depends only on the place in the world: the same after a reload. Drawn once, and again only when
## the water under them changes.

const PAD := Color8(70, 90, 48)
const PAD_LIGHT := Color8(92, 108, 58)
const PAD_EDGE := Color(0.118, 0.157, 0.094, 0.45)
const FLOWER := Color(0.886, 0.839, 0.808, 0.9)
const REED := Color8(74, 86, 44)
const REED_DRY := Color8(120, 112, 64)
const CATTAIL := Color8(92, 64, 40)

## [position, radius, angle, shade] and [position, blades, seed].
var pads := []
var reeds := []

var _part: RefCounted
var _marsh := {}


## marsh: the labels of the chunk that are marshes.
func update_from(world: WorldData, c: Vector2i, part: RefCounted, labels: PackedInt32Array, marsh: Dictionary) -> void:
	if part == _part and marsh == _marsh:
		return
	if marsh.is_empty() and _marsh.is_empty():
		_part = part
		return
	_part = part
	_marsh = marsh
	pads = []
	reeds = []
	if not marsh.is_empty():
		var n := HeightChunk.CELLS
		for i in labels.size():
			if not marsh.has(labels[i]):
				continue
			var cell := c * n + Vector2i(i % n, i / n)
			for k in 4: # four tries per 16-unit cell
				var p := (Vector2(cell) + Vector2(_hash(cell, k * 10), _hash(cell, k * 10 + 1))) * HeightChunk.CELL
				var depth := HeightMath.SEA - HeightMath.at(world, p)
				var u := _hash(cell, k * 10 + 2)
				if depth > 4.0 and depth < 30.0 and u < 0.13:
					pads.append([p, 2.4 + _hash(cell, k * 10 + 3) * 3.4, _hash(cell, k * 10 + 4) * TAU, _hash(cell, k * 10 + 5)])
				elif depth > -1.0 and depth < 13.0 and u > 0.76:
					reeds.append([p, 4 + int(_hash(cell, k * 10 + 3) * 5.0), _hash(cell, k * 10 + 4)])
	queue_redraw()


func _draw() -> void:
	for p in pads:
		var pts := PackedVector2Array([p[0]])
		for i in 13:
			pts.append(p[0] + Vector2.from_angle(p[2] + 0.5 + i / 12.0 * (TAU - 0.5)) * p[1])
		draw_colored_polygon(pts, PAD_LIGHT if p[3] < 0.3 else PAD)
		pts.append(p[0])
		draw_polyline(pts, PAD_EDGE, 0.6, true)
		if p[3] > 0.85:
			draw_circle(p[0] + Vector2(p[1], -p[1]) * 0.2, p[1] * 0.35, FLOWER)
	for r in reeds:
		for j in r[1]:
			var a: float = -PI / 2.0 + (float(j) / r[1] - 0.5) * 1.1
			var long: float = 6.0 + fmod(r[2] * 31.0 + j * 7.0, 6.0)
			draw_line(r[0], r[0] + Vector2.from_angle(a) * long, REED_DRY if j % 3 == 0 else REED, 1.0, true)
		draw_rect(Rect2(r[0] + Vector2(-1, -10), Vector2(2, 3.8)), CATTAIL)


static func _hash(cell: Vector2i, k: int) -> float:
	return fposmod(sin(cell.x * 12.9898 + cell.y * 78.233 + k * 37.719) * 43758.5453, 1.0)
