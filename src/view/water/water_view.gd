class_name WaterView
extends Node2D
## The water on the map (ADR-0022 §5): one square per chunk that holds water, drawn by the water shader from the
## height of the ground, the labels of the water bodies and the rivers. The animation is all in the shader; here, only
## what changed is sent again, once per frame. A chunk of firm ground without a river has no square at all.

const SHADER := preload("res://src/view/shaders/water.gdshader")
const CELLS := HeightChunk.CELLS
const MAX_BODIES := 63 ## per chunk, as many as the shader's table holds

## Rivers and labels redone (tests, debugging).
var river_count := 0
var label_count := 0

var _world: WorldData
var _space: TraceSpace
var _bodies: WaterBodies
var _heights: HeightTextures
var _tiles := {} # Vector2i -> _Tile
var _dirty_rivers := {} # Vector2i -> true
var _bodies_version := -1
var _stale := true
var _visible_sig := ""
var _selected := Vector2.INF # a point of the chosen water
var _grid := false

static var _noise: ImageTexture
static var _white: ImageTexture


class _Tile:
	var sprite: Sprite2D
	var mat: ShaderMaterial
	var dressing: MarshDressing
	var river := false
	var parts := [] # the labels this tile was made from: its own chunk and the 4 around
	var refs := [] # [chunk, label] of each entry of its table
	var info := PackedVector4Array()


func bind(world: WorldData, space: TraceSpace, bodies: WaterBodies, heights: HeightTextures) -> void:
	if _space != null:
		_space.changed.disconnect(_on_traces)
		_world.layers_changed.disconnect(_on_layers_changed)
		_world.height_changed.disconnect(_on_height)
		_world.chunk_unlocked.disconnect(_on_lock)
		_world.chunk_locked.disconnect(_on_lock)
		_world.water_choices_changed.disconnect(_mark)
	_world = world
	_space = space
	_bodies = bodies
	_heights = heights
	_space.changed.connect(_on_traces)
	_world.layers_changed.connect(_on_layers_changed)
	_world.height_changed.connect(_on_height)
	_world.chunk_unlocked.connect(_on_lock)
	_world.chunk_locked.connect(_on_lock)
	_world.water_choices_changed.connect(_mark)
	for c in _tiles.keys():
		_drop(c)
	_selected = Vector2.INF
	_visible_sig = _visible_signature()
	_redo_rivers()
	flush()


## Null when the chunk shows no water.
func sprite_of(c: Vector2i) -> Sprite2D:
	return (_tiles[c] as _Tile).sprite if _tiles.has(c) else null


func dressing_of(c: Vector2i) -> MarshDressing:
	return (_tiles[c] as _Tile).dressing if _tiles.has(c) else null


## Type, colour and choice of each water body of the chunk, as the shader gets them.
func table_of(c: Vector2i) -> PackedVector4Array:
	return (_tiles[c] as _Tile).info if _tiles.has(c) else PackedVector4Array()


## Lights the shores of the whole water under p; Vector2.INF for none.
func select(p: Vector2) -> void:
	_selected = p
	_mark()


func set_grid(on: bool) -> void:
	_grid = on
	for t in _tiles.values():
		t.mat.set_shader_parameter("grid_on", on)


func _process(_delta: float) -> void:
	if _stale or not _dirty_rivers.is_empty():
		flush()


func flush() -> void:
	if _world == null:
		return
	_stale = false
	_bodies.refresh()
	for c in _tiles.keys():
		if not _world.is_unlocked(c):
			_drop(c)
	for c in _dirty_rivers:
		if _world.is_unlocked(c):
			_redo_river(c)
	_dirty_rivers.clear()
	for c in _world.unlocked_coords():
		var wet := not _bodies.ids_of(c).is_empty()
		var tile: _Tile = _tiles.get(c)
		if not wet and (tile == null or not tile.river):
			if tile != null:
				_drop(c)
			continue
		if tile == null:
			tile = _add(c)
		_redo_labels(c, tile)
		_redo_table(c, tile)


func _add(c: Vector2i) -> _Tile:
	var t := _Tile.new()
	if _white == null:
		var img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	t.mat = ShaderMaterial.new()
	t.mat.shader = SHADER
	t.mat.set_shader_parameter("height_tex", _heights.texture_of(c))
	t.mat.set_shader_parameter("noise_tex", noise_texture())
	t.mat.set_shader_parameter("grid_on", _grid)
	_set_catalog(t.mat)
	t.sprite = Sprite2D.new()
	t.sprite.centered = false
	t.sprite.texture = _white
	t.sprite.material = t.mat
	t.sprite.scale = Vector2.ONE * WorldData.CHUNK_SIZE
	t.sprite.position = Vector2(c) * WorldData.CHUNK_SIZE
	add_child(t.sprite)
	t.dressing = MarshDressing.new()
	add_child(t.dressing)
	_tiles[c] = t
	return t


func _drop(c: Vector2i) -> void:
	var t: _Tile = _tiles[c]
	t.sprite.queue_free()
	t.dressing.queue_free()
	_tiles.erase(c)


func _set_catalog(mat: ShaderMaterial) -> void:
	var cat := _bodies.catalog()
	var anims: Array[Vector4] = []
	for id in cat.type_ids():
		anims.append(cat.anim(id))
	var deep := PackedColorArray()
	var shallow := PackedColorArray()
	for id in cat.colour_ids():
		deep.append(cat.colour(id)["profond"])
		shallow.append(cat.colour(id)["peu_profond"])
	mat.set_shader_parameter("anim", anims)
	mat.set_shader_parameter("deep", deep)
	mat.set_shader_parameter("shallow", shallow)
	mat.set_shader_parameter("river_type", cat.type_index("riviere"))


func _redo_river(c: Vector2i) -> void:
	var img := RiverRaster.image(_world, _space, _bodies.catalog(), c)
	var t: _Tile = _tiles.get(c)
	if img == null:
		if t != null and t.river:
			t.river = false
			t.mat.set_shader_parameter("has_river", false)
			t.mat.set_shader_parameter("river_tex", null)
		return
	if t == null:
		t = _add(c)
	river_count += 1
	t.river = true
	var tex := ImageTexture.create_from_image(img)
	t.mat.set_shader_parameter("river_tex", tex)
	t.mat.set_shader_parameter("has_river", true)


## The label of each 16-unit cell, dry cells along a shore taking that of the water beside them: the water drawn
## there belongs to it.
func _redo_labels(c: Vector2i, t: _Tile) -> void:
	var around := [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	var parts := []
	for d in around:
		parts.append(_bodies.part_of(c + d))
	if parts == t.parts:
		return
	t.parts = parts
	label_count += 1
	var labels := _bodies.labels_of(c)
	var count := _bodies.ids_of(c).size()
	t.refs = []
	for l in mini(count, MAX_BODIES):
		t.refs.append([c, l])
	var out := PackedByteArray()
	out.resize(CELLS * CELLS)
	if count == 1 and labels.count(0) == labels.size():
		out.fill(1)
	else:
		var extra := {}
		for y in CELLS:
			for x in CELLS:
				var i := y * CELLS + x
				var l := labels[i]
				if l >= 0:
					out[i] = mini(l + 1, MAX_BODIES)
					continue
				if x > 0 and labels[i - 1] >= 0:
					l = labels[i - 1]
				elif x < CELLS - 1 and labels[i + 1] >= 0:
					l = labels[i + 1]
				elif y > 0 and labels[i - CELLS] >= 0:
					l = labels[i - CELLS]
				elif y < CELLS - 1 and labels[i + CELLS] >= 0:
					l = labels[i + CELLS]
				elif x == 0 or y == 0 or x == CELLS - 1 or y == CELLS - 1:
					out[i] = _across(c, x, y, extra, t.refs)
				elif labels[i - CELLS - 1] >= 0:
					l = labels[i - CELLS - 1]
				elif labels[i - CELLS + 1] >= 0:
					l = labels[i - CELLS + 1]
				elif labels[i + CELLS - 1] >= 0:
					l = labels[i + CELLS - 1]
				elif labels[i + CELLS + 1] >= 0:
					l = labels[i + CELLS + 1]
				if l >= 0:
					out[i] = mini(l + 1, MAX_BODIES)
	t.mat.set_shader_parameter("label_tex",
			ImageTexture.create_from_image(Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_L8, out)))


## Entry of the water just across the border of the chunk, 0 when there is none.
func _across(c: Vector2i, x: int, y: int, extra: Dictionary, refs: Array) -> int:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var q := Vector2i(x, y) + d
		if q.x >= 0 and q.y >= 0 and q.x < CELLS and q.y < CELLS:
			continue
		var labels := _bodies.labels_of(c + d)
		if labels.is_empty():
			continue
		var l := labels[posmod(q.y, CELLS) * CELLS + posmod(q.x, CELLS)]
		if l < 0:
			continue
		var key := [c + d, l]
		if not extra.has(key):
			if refs.size() >= MAX_BODIES:
				return 0
			refs.append(key)
			extra[key] = refs.size()
		return extra[key]
	return 0


func _redo_table(c: Vector2i, t: _Tile) -> void:
	var cat := _bodies.catalog()
	var chosen := _bodies.body_at(_selected) if _selected != Vector2.INF else -1
	var info := PackedVector4Array()
	var lake := cat.type_index(WaterBodies.LAKE_TYPE)
	info.append(Vector4(lake, cat.colour_index(cat.default_colour(WaterBodies.LAKE_TYPE)), 0, 0))
	for r in t.refs:
		var id := _bodies.ids_of(r[0])[r[1]]
		info.append(Vector4(cat.type_index(_bodies.type_of(id)), cat.colour_index(_bodies.colour_of(id)),
				1.0 if id == chosen else 0.0, 0))
	if info != t.info:
		t.info = info
		t.mat.set_shader_parameter("info", info)
	var marsh := cat.type_index("marais")
	var local := {}
	for i in _bodies.ids_of(c).size():
		if cat.type_index(_bodies.type_of(_bodies.ids_of(c)[i])) == marsh:
			local[i] = true
	t.dressing.update_from(_world, c, _bodies.part_of(c), _bodies.labels_of(c), local)


func _mark() -> void:
	_stale = true


func _on_height(_area: Rect2) -> void:
	_stale = true


func _on_lock(_c: Vector2i) -> void:
	_stale = true
	_redo_rivers()


func _redo_rivers() -> void:
	for c in _world.unlocked_coords():
		if (_tiles.has(c) and _tiles[c].river) or not RiverRaster.rivers_of(_world, _space, c).is_empty():
			_dirty_rivers[c] = true


func _on_traces(r: Rect2) -> void:
	var a := r.grow(RiverRaster.BORDER * WorldData.TEXEL_SIZE + RiverRaster.BANK)
	var lo := WorldData.chunk_coord_at(a.position)
	var hi := WorldData.chunk_coord_at(a.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			_dirty_rivers[Vector2i(x, y)] = true


func _on_layers_changed() -> void:
	var sig := _visible_signature()
	if sig != _visible_sig:
		_visible_sig = sig
		_redo_rivers()


func _visible_signature() -> String:
	var parts := PackedStringArray()
	for l in _world.layers:
		parts.append("%d%s" % [l.id, "v" if _world.layer_visible(l) else "h"])
	return ",".join(parts)


## Tileable value noise, one size of blob per channel, in pixels of the mockup (ile.js): R 75, G 22, B 5, A 14.
static func noise_texture() -> ImageTexture:
	if _noise != null:
		return _noise
	var n := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var planes: Array[PackedByteArray] = []
	for cells in [4, 12, 52, 18]:
		var small := Image.create_empty(cells + 4, cells + 4, false, Image.FORMAT_L8)
		for y in cells:
			for x in cells:
				var v := rng.randf()
				for oy in [y - cells, y, y + cells]:
					for ox in [x - cells, x, x + cells]:
						if ox >= -2 and oy >= -2 and ox < cells + 2 and oy < cells + 2:
							small.set_pixel(ox + 2, oy + 2, Color(v, v, v))
		# Enlarged with its margin, so that the tile closes on itself.
		var full := roundi(float(n) * (cells + 4) / cells)
		small.resize(full, full, Image.INTERPOLATE_CUBIC)
		var m := roundi(float(n) * 2 / cells)
		planes.append(small.get_region(Rect2i(m, m, n, n)).get_data())
	var data := PackedByteArray()
	data.resize(n * n * 4)
	for i in n * n:
		for k in 4:
			data[i * 4 + k] = planes[k][i]
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	_noise = ImageTexture.create_from_image(img)
	return _noise
