class_name RadarChart
extends Control
## The five wishes of an adventurer on a radar (maquette aventuriers-fiche.html): three guide rings, the race's mean
## dashed, the adventurer's shape filled with the colour of its main wish, the wish names around.

const RADIUS := 62.0
const ANGLES := [-90.0, -18.0, 54.0, 126.0, 198.0]
const RINGS := 3
const TOP := 24.0 # room above the top branch for its name
const MIN_DRAWN := 0.06 # a zero still shows as a small point of the star
const RING_COLOR := Color(233 / 255.0, 238 / 255.0, 243 / 255.0, 0.12)
const AVG_COLOR := Color(233 / 255.0, 238 / 255.0, 243 / 255.0, 0.45)
const LABEL_SIZE := 11

var _v := PackedFloat32Array([0, 0, 0, 0, 0])
var _avg := PackedFloat32Array()
var _color := SimTheme.FROST


func _init() -> void:
	custom_minimum_size = Vector2(300, 170)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(v: PackedFloat32Array, avg: PackedFloat32Array, color: Color) -> void:
	_v = v
	_avg = avg
	_color = color
	queue_redraw()


func center() -> Vector2:
	return Vector2(size.x / 2.0, TOP + RADIUS)


## Where value v (0..1) of branch i lies.
func point(i: int, v: float) -> Vector2:
	return center() + Vector2.from_angle(deg_to_rad(ANGLES[i])) * RADIUS * v


func _shape(values: PackedFloat32Array, floor_v: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in ANGLES.size():
		pts.append(point(i, maxf(floor_v, clampf(values[i] if i < values.size() else 0.0, 0.0, 1.0))))
	return pts


func _draw() -> void:
	for k in range(1, RINGS + 1):
		var ring := _shape(PackedFloat32Array([1, 1, 1, 1, 1]), 0.0)
		for i in ring.size():
			ring[i] = center() + (ring[i] - center()) * k / float(RINGS)
		ring.append(ring[0])
		draw_polyline(ring, RING_COLOR, 1.0, true)
	for i in ANGLES.size():
		draw_line(center(), point(i, 1.0), RING_COLOR, 1.0, true)
	if _avg.size() == ANGLES.size():
		var avg := _shape(_avg, 0.0)
		for i in avg.size():
			draw_dashed_line(avg[i], avg[(i + 1) % avg.size()], AVG_COLOR, 1.2, 3.0, true, true)
	var shape := _shape(_v, MIN_DRAWN)
	draw_colored_polygon(shape, Color(_color, 0.28))
	shape.append(shape[0])
	draw_polyline(shape, SimTheme.FROST, 1.6, true)
	var font := SimTheme.font()
	for i in ANGLES.size():
		var name: String = Adventurer.WISH_NAMES[Adventurer.WISHES[i]]
		var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
		var p := point(i, 1.0) + Vector2.from_angle(deg_to_rad(ANGLES[i])) * 10.0
		var at := Vector2(p.x - w / 2.0, p.y + 4.0)
		match i:
			0: at.y = p.y - 2.0
			1: at.x = p.x
			4: at.x = p.x - w
			_: at.y = p.y + 10.0
		draw_string(font, at, name, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, SimTheme.FROST_2)
