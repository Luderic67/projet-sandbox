class_name LineIcons
extends RefCounted
## The emotes of the adventurers' bubbles, drawn with strokes in a 24 × 24 design box. The interface's icons are
## Keyline icons (Icons). An unknown id draws nothing.

const IDS := ["content", "surpris", "perdu", "ennui", "fache", "reflechit"]


static func has(id: String) -> bool:
	return id in IDS


static func draw(canvas: CanvasItem, id: String, rect: Rect2, color: Color, width := 1.6) -> void:
	if not has(id):
		return
	var p := _Pen.new(canvas, rect, color, width)
	match id:
		"content":
			p.arc(Vector2(8.5, 11), 1.8, PI, TAU)
			p.arc(Vector2(15.5, 11), 1.8, PI, TAU)
			p.arc(Vector2(12, 13), 4.5, deg_to_rad(25), deg_to_rad(155))
		"surpris":
			p.dot(Vector2(8.5, 9), 1.2)
			p.dot(Vector2(15.5, 9), 1.2)
			p.circle(Vector2(12, 15.5), 2.6)
		"perdu":
			p.arc(Vector2(12, 8.5), 3.6, PI, TAU + 0.6)
			p.line([Vector2(14.9, 10.6), Vector2(12, 13), Vector2(12, 15)])
			p.dot(Vector2(12, 18.5), 1.1)
		"ennui":
			p.line([Vector2(6.5, 10), Vector2(10.5, 10)])
			p.line([Vector2(13.5, 10), Vector2(17.5, 10)])
			p.line([Vector2(9, 16), Vector2(15, 16)])
		"fache":
			p.line([Vector2(6.5, 7.5), Vector2(10.5, 9.5)])
			p.line([Vector2(17.5, 7.5), Vector2(13.5, 9.5)])
			p.dot(Vector2(9, 12), 1.1)
			p.dot(Vector2(15, 12), 1.1)
			p.arc(Vector2(12, 20), 4.2, deg_to_rad(215), deg_to_rad(325))
		"reflechit":
			p.dot(Vector2(7, 12), 1.4)
			p.dot(Vector2(12, 12), 1.4)
			p.dot(Vector2(17, 12), 1.4)


## Strokes in the 24 × 24 design box, mapped onto a rect.
class _Pen:
	var canvas: CanvasItem
	var origin: Vector2
	var k: Vector2
	var color: Color
	var width: float

	func _init(c: CanvasItem, rect: Rect2, col: Color, w: float) -> void:
		canvas = c
		origin = rect.position
		k = rect.size / 24.0
		color = col
		width = w

	func _at(p: Vector2) -> Vector2:
		return origin + p * k

	func line(points: Array) -> void:
		var pts := PackedVector2Array()
		for q in points:
			pts.append(_at(q))
		canvas.draw_polyline(pts, color, width, true)

	func arc(c: Vector2, r: float, from: float, to: float) -> void:
		canvas.draw_arc(_at(c), r * k.x, from, to, maxi(8, int(absf(to - from) * 8.0)), color, width, true)

	func circle(c: Vector2, r: float) -> void:
		canvas.draw_arc(_at(c), r * k.x, 0.0, TAU, 32, color, width, true)

	func dot(c: Vector2, r: float) -> void:
		canvas.draw_circle(_at(c), r * k.x, color, true, -1.0, true)
