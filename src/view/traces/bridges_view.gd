class_name BridgesView
extends Node2D
## The bridges (ADR-0020 §4.5), drawn by code above the water: slabs and parapets for stone, planks and rails for
## wood. Only the bridges of paths on visible layers are drawn.

const STONE := Color("#8a8478")
const STONE_DARK := Color("#5f5a52")
const STONE_LIGHT := Color("#a39d90")
const WOOD := Color("#7a5a3a")
const WOOD_DARK := Color("#4f3a26")
const SHADOW := Color(0, 0, 0, 0.28)

## The bridges drawn.
var shown: Array[Bridge] = []

var _world: WorldData
var _space: TraceSpace
var _dirty := false


func bind(world: WorldData, space: TraceSpace) -> void:
	if _space != null and _space.changed.is_connected(_on_changed):
		_space.changed.disconnect(_on_changed)
		_world.layers_changed.disconnect(_on_layers)
	_world = world
	_space = space
	_space.changed.connect(_on_changed)
	_world.layers_changed.connect(_on_layers)
	refresh()


func refresh() -> void:
	_dirty = false
	shown.clear()
	if _world != null:
		for b in _space.bridges():
			var l := _world.layer_by_id(b.path_key.x)
			# Not on a locked chunk (spec): it shows when the chunk is unlocked.
			if l != null and l.visible and _world.is_unlocked(WorldData.chunk_coord_at(b.pos)):
				shown.append(b)
	queue_redraw()


func _process(_delta: float) -> void:
	if _dirty:
		refresh()


func _on_changed(_r: Rect2) -> void:
	_dirty = true


func _on_layers() -> void:
	_dirty = true


func _draw() -> void:
	for b in shown:
		draw_set_transform(b.pos, b.angle, Vector2.ONE)
		var hl := b.length * 0.5
		var hw := b.width * 0.5
		draw_rect(Rect2(-hl + 3, -hw + 4, b.length, b.width), SHADOW)
		if b.style == "pierre":
			_draw_stone(hl, hw)
		else:
			_draw_planks(hl, hw)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_stone(hl: float, hw: float) -> void:
	draw_rect(Rect2(-hl, -hw, hl * 2.0, hw * 2.0), STONE)
	var x := -hl
	var k := 0
	while x < hl:
		var w := minf(9.0 + (k % 3) * 2.0, hl - x)
		draw_rect(Rect2(x + 0.5, -hw + 5, w - 1.0, hw * 2.0 - 10), STONE_LIGHT if k % 2 == 0 else STONE)
		x += w
		k += 1
	for side in [-1.0, 1.0]:
		var y: float = (hw - 2.5) * side
		draw_rect(Rect2(-hl, y - 2.5, hl * 2.0, 5.0), STONE_DARK)
		draw_rect(Rect2(-hl, y - 2.5, hl * 2.0, 1.2), STONE_LIGHT)


func _draw_planks(hl: float, hw: float) -> void:
	var x := -hl
	var k := 0
	while x < hl:
		var w := minf(4.0, hl - x)
		draw_rect(Rect2(x, -hw + 2, w - 0.6, hw * 2.0 - 4), WOOD if k % 3 != 1 else WOOD.darkened(0.12))
		x += w
		k += 1
	for side in [-1.0, 1.0]:
		var y: float = (hw - 1.5) * side
		draw_line(Vector2(-hl, y), Vector2(hl, y), WOOD_DARK, 2.0)
		var px := -hl
		while px <= hl:
			draw_circle(Vector2(px, y), 1.6, WOOD_DARK)
			px += 12.0
