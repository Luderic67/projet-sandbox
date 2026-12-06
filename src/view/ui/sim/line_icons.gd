class_name LineIcons
extends RefCounted
## Line icons of the adventurers' interface, drawn with strokes in a 24 × 24 design box (the mockups' SVG icons), plus
## the emotes. An unknown id draws nothing.

const IDS := ["sprout", "pin", "flag", "meet", "sword", "clock", "mood", "cal", "star", "coin", "camera", "close",
		"search", "sliders", "chev", "up", "down", "logout", "sun", "moon", "pause", "play", "people",
		"content", "surpris", "perdu", "ennui", "fache", "reflechit"]


static func has(id: String) -> bool:
	return id in IDS


static func draw(canvas: CanvasItem, id: String, rect: Rect2, color: Color, width := 1.6) -> void:
	if not has(id):
		return
	var p := _Pen.new(canvas, rect, color, width)
	match id:
		"sprout":
			p.line([Vector2(12, 21), Vector2(12, 11)])
			p.line([Vector2(12, 13), Vector2(8, 12.5), Vector2(5, 10), Vector2(4.5, 6.5), Vector2(8, 6.5),
					Vector2(11, 9), Vector2(12, 13)])
			p.line([Vector2(12, 11), Vector2(13.5, 7), Vector2(17, 4.5), Vector2(20, 4.5), Vector2(19.5, 8),
					Vector2(16.5, 10.5), Vector2(12, 11)])
		"pin":
			p.arc(Vector2(12, 10), 6.5, deg_to_rad(150), deg_to_rad(390))
			p.line([Vector2(6.4, 13.2), Vector2(12, 21), Vector2(17.6, 13.2)])
			p.circle(Vector2(12, 10), 2.2)
		"flag":
			p.line([Vector2(6, 21), Vector2(6, 4)])
			p.line([Vector2(6, 4), Vector2(18, 4), Vector2(15, 8), Vector2(18, 12), Vector2(6, 12)])
		"meet":
			p.circle(Vector2(8, 8), 3)
			p.circle(Vector2(16, 8), 3)
			p.arc(Vector2(8, 19), 5, PI, TAU)
			p.arc(Vector2(16, 19), 5, PI, TAU)
		"sword":
			p.line([Vector2(7, 17), Vector2(18, 6), Vector2(20, 4), Vector2(19, 7), Vector2(8, 18)])
			p.line([Vector2(5, 13), Vector2(11, 19)])
			p.line([Vector2(7.5, 16.5), Vector2(4, 20)])
		"clock":
			p.circle(Vector2(12, 12), 8.5)
			p.line([Vector2(12, 7), Vector2(12, 12), Vector2(15.5, 14)])
		"mood":
			p.circle(Vector2(12, 12), 8.5)
			p.dot(Vector2(9, 10), 1.0)
			p.dot(Vector2(15, 10), 1.0)
			p.arc(Vector2(12, 12.5), 4, deg_to_rad(30), deg_to_rad(150))
		"cal":
			p.line([Vector2(4, 6), Vector2(20, 6), Vector2(20, 20), Vector2(4, 20), Vector2(4, 6)])
			p.line([Vector2(4, 10), Vector2(20, 10)])
			p.line([Vector2(8, 3.5), Vector2(8, 7.5)])
			p.line([Vector2(16, 3.5), Vector2(16, 7.5)])
		"star":
			var pts: Array = []
			for i in 11:
				var r := 8.5 if i % 2 == 0 else 3.8
				var ang := -PI / 2.0 + i * PI / 5.0
				pts.append(Vector2(12, 12.6) + Vector2(cos(ang), sin(ang)) * r)
			p.line(pts)
		"coin":
			p.circle(Vector2(12, 12), 8.5)
			p.circle(Vector2(12, 12), 5)
		"camera":
			p.line([Vector2(3, 8), Vector2(8, 8), Vector2(9.5, 5), Vector2(14.5, 5), Vector2(16, 8), Vector2(21, 8),
					Vector2(21, 19), Vector2(3, 19), Vector2(3, 8)])
			p.circle(Vector2(12, 13.5), 3.5)
		"close":
			p.line([Vector2(6, 6), Vector2(18, 18)])
			p.line([Vector2(18, 6), Vector2(6, 18)])
		"search":
			p.circle(Vector2(10.5, 10.5), 6)
			p.line([Vector2(15, 15), Vector2(20, 20)])
		"sliders":
			p.line([Vector2(4, 7), Vector2(7, 7)])
			p.line([Vector2(11, 7), Vector2(20, 7)])
			p.circle(Vector2(9, 7), 2)
			p.line([Vector2(4, 17), Vector2(13, 17)])
			p.line([Vector2(17, 17), Vector2(20, 17)])
			p.circle(Vector2(15, 17), 2)
		"chev":
			p.line([Vector2(9, 6), Vector2(15, 12), Vector2(9, 18)])
		"up":
			p.line([Vector2(6, 15), Vector2(12, 9), Vector2(18, 15)])
		"down":
			p.line([Vector2(6, 9), Vector2(12, 15), Vector2(18, 9)])
		"logout":
			p.line([Vector2(10, 4), Vector2(5, 4), Vector2(5, 20), Vector2(10, 20)])
			p.line([Vector2(10, 12), Vector2(20, 12)])
			p.line([Vector2(16, 8), Vector2(20, 12), Vector2(16, 16)])
		"sun":
			p.circle(Vector2(12, 12), 4)
			for i in 8:
				var d := Vector2.RIGHT.rotated(i * PI / 4.0)
				p.line([Vector2(12, 12) + d * 7, Vector2(12, 12) + d * 9.5])
		"moon":
			p.arc(Vector2(12, 12), 8, deg_to_rad(45), deg_to_rad(315))
			p.arc(Vector2(21, 12), 6.57, deg_to_rad(120.5), deg_to_rad(239.5))
		"pause":
			p.line([Vector2(9, 6), Vector2(9, 18)])
			p.line([Vector2(15, 6), Vector2(15, 18)])
		"play":
			p.line([Vector2(8, 5), Vector2(19, 12), Vector2(8, 19), Vector2(8, 5)])
		"people":
			p.circle(Vector2(12, 7.5), 3)
			p.arc(Vector2(12, 19), 6, PI, TAU)
			p.circle(Vector2(5, 10), 2)
			p.circle(Vector2(19, 10), 2)
			p.arc(Vector2(5, 18.5), 3.5, PI * 1.05, PI * 1.6)
			p.arc(Vector2(19, 18.5), 3.5, PI * 1.4, PI * 1.95)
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
