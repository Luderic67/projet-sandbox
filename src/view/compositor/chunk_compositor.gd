class_name ChunkCompositor
extends Node
## Combines the layers of each unlocked chunk on the GPU (ADR-0013): every layer chunk is a slice of the
## chunk's texture arrays (weights with a 1-texel border from the same layer, details), and one render pass
## per chunk writes the combined result (258 × 1290, 5 bands) that ChunkView displays. Never read back by the
## game. Painting re-sends one slice and re-renders one chunk; hiding, reordering or changing the opacity only
## changes uniforms.

## A chunk's result has been re-rendered (its palette may have changed).
signal composited(c: Vector2i)
## A short message for the player.
signal notice(text: String)

const SHADER := preload("res://src/view/shaders/layer_composite.gdshader")
const SIZE := GroundTextureBuilder.SIZE
## Measured by the prototype (ADR-0013, « Mesures du prototype »).
const RENDERS_PER_FRAME := 32
const MAX_SLICES := CompositePlan.MAX_SLICES_PER_PASS
const MSG_TOO_MANY_TYPES := "Un bloc mêle plus de 8 types de sol à travers ses calques : les moins présents ne sont pas affichés."
const MSG_TOO_MANY_DETAILS := "Un bloc mêle plus de 8 sortes de détails à travers ses calques : les moins présentes ne sont pas affichées."
const BANDS := 5
## GPU memory kept for the slices (ADR-0013, « Mesures »): beyond it, the arrays of the chunks used least
## recently, off-screen ones first, are released after their render; they are rebuilt at their next render.
const SLICE_BUDGET_BYTES := 768 * 1024 * 1024

static var _warned := false # once per game session
static var _warned_details := false
static var _empty: Texture2DArray

var _world: WorldData
## Ids of the detail kinds that follow the stroke (their trace is combined with them).
var directional := PackedStringArray()
var _chunks: Dictionary = {} # Vector2i -> ChunkState
var _pending: Dictionary = {} # Vector2i -> bool (texture arrays must be rebuilt)
var _view_rect := Rect2()
var slice_budget_bytes := SLICE_BUDGET_BYTES
var _slice_bytes := 0 # held by the texture arrays of all chunks
var _frame := 0
## Pre-combinations computed (diagnostics and tests).
var prebake_count := 0


class ChunkState:
	var vp: SubViewport
	var mat: ShaderMaterial
	var ids := PackedInt32Array() # layers with a chunk here, in the order of the g0 array
	var g1_ids := PackedInt32Array()
	var det_ids := PackedInt32Array()
	var trace_ids := PackedInt32Array()
	var detail_palette := PackedStringArray()
	var built := false
	var palette := PackedStringArray([CompositePlan.SLATE])
	var sigs: Dictionary = {} # layer id -> edge signature of its chunk here
	var estimates: Dictionary = {} # layer id -> presence estimate of its chunk here (CompositePlan.build)
	var bytes := 0 # held by its texture arrays
	var used := 0 # frame of its last render
	var prebake_key := "" # bottom layers (ids, opacities) of the kept pre-combined slice
	var prebake_ids := PackedInt32Array()
	var prebake: Dictionary = {}


func bind(world: WorldData) -> void:
	for c in _chunks.keys():
		release(c)
	_pending.clear()
	_world = world


## Asks for the chunk's result to be rendered again; layers_dirty rebuilds its texture arrays.
func request(c: Vector2i, layers_dirty := false) -> void:
	if not _chunks.has(c):
		return
	_pending[c] = _pending.get(c, false) or layers_dirty


## The combined result of c (258 × 1290): bands of weights 0-3, weights 4-7, details 0-3, details 4-7, trace.
func result_texture(c: Vector2i) -> Texture2D:
	return _ensure(c).vp.get_texture()


## The combined details palette of c (8 kinds at most).
func result_detail_palette(c: Vector2i) -> PackedStringArray:
	return _chunks[c].detail_palette if _chunks.has(c) else PackedStringArray()


func result_palette(c: Vector2i) -> PackedStringArray:
	return _chunks[c].palette if _chunks.has(c) else PackedStringArray([CompositePlan.SLATE])


## Chunks in this rectangle (world units) are rendered first.
func set_view_rect(r: Rect2) -> void:
	_view_rect = r


func release(c: Vector2i) -> void:
	var st: ChunkState = _chunks.get(c)
	if st == null:
		return
	_slice_bytes -= st.bytes
	st.vp.queue_free()
	_chunks.erase(c)
	_pending.erase(c)


## The chunk of layer_id at c changed: re-sends its slice (or rebuilds the arrays when the set of layers,
## of second weight images or of details images changed) and asks for a render. True when the edges or the
## palette of that layer chunk changed: the same layer's neighbours must then re-send their borders.
func refresh_slice(layer_id: int, c: Vector2i) -> bool:
	var st: ChunkState = _chunks.get(c)
	if st == null:
		return false
	var l := _world.layer_by_id(layer_id)
	var sig := _edge_signature(l, c)
	var changed: bool = sig != st.sigs.get(layer_id, PackedByteArray())
	st.estimates.erase(layer_id)
	if st.prebake_ids.has(layer_id):
		st.prebake_key = ""
	if sig.is_empty():
		st.sigs.erase(layer_id)
	else:
		st.sigs[layer_id] = sig
	if l == null or not l.has_chunk(c):
		if st.ids.has(layer_id):
			request(c, true) # its chunk here was removed
		return changed # absent before and after: nothing to render
	if st.built and l != null and l.has_chunk(c) and _same_structure(st, c):
		_upload_slice(st, l, c)
		request(c)
	else:
		request(c, true)
	return changed


func _process(_delta: float) -> void:
	_frame += 1
	if _world == null:
		return
	_evict()
	if _pending.is_empty():
		return
	var todo: Array = _pending.keys()
	if _view_rect.has_area():
		var size := float(WorldData.CHUNK_SIZE)
		var on_screen := func(c: Vector2i) -> bool: return _view_rect.intersects(Rect2(Vector2(c) * size, Vector2(size, size)))
		todo.sort_custom(func(a: Vector2i, b: Vector2i): return on_screen.call(a) and not on_screen.call(b))
	for i in mini(todo.size(), RENDERS_PER_FRAME):
		var c: Vector2i = todo[i]
		var dirty: bool = _pending[c]
		_pending.erase(c)
		_render(c, dirty)


func _ensure(c: Vector2i) -> ChunkState:
	if _chunks.has(c):
		return _chunks[c]
	var st := ChunkState.new()
	st.vp = SubViewport.new()
	st.vp.size = Vector2i(SIZE, SIZE * BANDS)
	st.vp.transparent_bg = true
	st.vp.disable_3d = true
	st.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	st.mat = ShaderMaterial.new()
	st.mat.shader = SHADER
	var rect := ColorRect.new()
	rect.size = Vector2(SIZE, SIZE * BANDS)
	rect.material = st.mat
	st.vp.add_child(rect)
	add_child(st.vp)
	_chunks[c] = st
	for l in _world.layers:
		var sig := _edge_signature(l, c)
		if not sig.is_empty():
			st.sigs[l.id] = sig
	_pending[c] = true
	return st


func _render(c: Vector2i, dirty: bool) -> void:
	var st: ChunkState = _chunks.get(c)
	if st == null:
		return
	if dirty or not st.built or not _same_structure(st, c):
		_rebuild_arrays(st, c)
	st.used = _frame
	var plan := CompositePlan.build(_world, c, st.ids, st.estimates, directional)
	if plan.prebaked_below > 0:
		_set_prebaked(st, c, plan)
	else:
		_set_uniforms(st, plan.slices, plan.detail_dir)
	st.palette = plan.palette
	st.detail_palette = plan.detail_palette
	if not plan.detail_dropped.is_empty() and not _warned_details:
		_warned_details = true
		notice.emit(MSG_TOO_MANY_DETAILS)
	if not plan.dropped.is_empty() and not _warned:
		_warned = true
		notice.emit(MSG_TOO_MANY_TYPES)
	st.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	composited.emit(c)


## Same layers (in any order), same second weight images and details as when the arrays were built.
func _same_structure(st: ChunkState, c: Vector2i) -> bool:
	var count := 0
	for l in _world.layers:
		if not l.has_chunk(c):
			continue
		count += 1
		if not st.ids.has(l.id):
			return false
		if CompositePlan.needs_g1(l.get_chunk(c)) != st.g1_ids.has(l.id):
			return false
		var d := l.get_details(c)
		if (d != null) != st.det_ids.has(l.id) or (d != null and d.trace != null) != st.trace_ids.has(l.id):
			return false
	return count == st.ids.size()


func _rebuild_arrays(st: ChunkState, c: Vector2i) -> void:
	# Keep the previous order for the layers still here (reordering then only changes uniforms).
	var ids := PackedInt32Array()
	for id in st.ids:
		var l := _world.layer_by_id(id)
		if l != null and l.has_chunk(c):
			ids.append(id)
	for l in _world.layers:
		if l.has_chunk(c) and not ids.has(l.id):
			ids.append(l.id)
	st.estimates.clear()
	st.ids = ids
	st.g1_ids = PackedInt32Array()
	st.det_ids = PackedInt32Array()
	st.trace_ids = PackedInt32Array()
	var g0: Array[Image] = []
	var g1: Array[Image] = []
	var det: Array[Image] = []
	var tr: Array[Image] = []
	for id in ids:
		var l := _world.layer_by_id(id)
		var imgs := GroundTextureBuilder.build(l, c)
		g0.append(imgs[0])
		if CompositePlan.needs_g1(l.get_chunk(c)):
			st.g1_ids.append(id)
			g1.append(imgs[1])
		if l.get_details(c) != null:
			st.det_ids.append(id)
			det.append(GroundTextureBuilder.build_details(l, c))
			if l.get_details(c).trace != null:
				st.trace_ids.append(id)
				tr.append(GroundTextureBuilder.build_trace(l, c))
	_set_arrays(st, g0, g1, det, tr)
	st.built = true


func _upload_slice(st: ChunkState, l: LayerData, c: Vector2i) -> void:
	var imgs := GroundTextureBuilder.build(l, c)
	(st.mat.get_shader_parameter("g0_layers") as Texture2DArray).update_layer(imgs[0], st.ids.find(l.id))
	var g := st.g1_ids.find(l.id)
	if g >= 0:
		(st.mat.get_shader_parameter("g1_layers") as Texture2DArray).update_layer(imgs[1], g)
	var d := st.det_ids.find(l.id)
	if d >= 0:
		(st.mat.get_shader_parameter("det_layers") as Texture2DArray).update_layer(GroundTextureBuilder.build_details(l, c), d)
	var t := st.trace_ids.find(l.id)
	if t >= 0:
		(st.mat.get_shader_parameter("trace_layers") as Texture2DArray).update_layer(GroundTextureBuilder.build_trace(l, c), t)


func _set_uniforms(st: ChunkState, slices: Array, detail_dir: PackedInt32Array) -> void:
	var g0_index := PackedInt32Array()
	var g1_index := PackedInt32Array()
	var det_index := PackedInt32Array()
	var trace_index := PackedInt32Array()
	var det_src := PackedInt32Array()
	var opacity := PackedFloat32Array()
	var remap := PackedInt32Array()
	for arr in [g0_index, g1_index, det_index, trace_index, opacity]:
		arr.resize(MAX_SLICES)
	g1_index.fill(-1)
	det_index.fill(-1)
	trace_index.fill(-1)
	det_src.resize(MAX_SLICES * DetailChunk.MAX_SLOTS)
	det_src.fill(-1)
	remap.resize(MAX_SLICES * ChunkData.MAX_PALETTE)
	remap.fill(CompositePlan.DROPPED_SLOT)
	for i in slices.size():
		var s: Dictionary = slices[i]
		g0_index[i] = s["array_index"]
		g1_index[i] = s["g1_index"]
		det_index[i] = s["details_index"]
		trace_index[i] = s.get("trace_index", -1)
		var ds: PackedInt32Array = s.get("det_src", PackedInt32Array())
		for k in ds.size():
			det_src[i * DetailChunk.MAX_SLOTS + k] = ds[k]
		opacity[i] = s["opacity"]
		var r: PackedInt32Array = s["remap"]
		for k in ChunkData.MAX_PALETTE:
			remap[i * ChunkData.MAX_PALETTE + k] = r[k]
	st.mat.set_shader_parameter("slice_count", slices.size())
	st.mat.set_shader_parameter("g0_index", g0_index)
	st.mat.set_shader_parameter("g1_index", g1_index)
	st.mat.set_shader_parameter("det_index", det_index)
	st.mat.set_shader_parameter("trace_index", trace_index)
	st.mat.set_shader_parameter("det_src", det_src)
	st.mat.set_shader_parameter("out_dir", detail_dir)
	var det_count := 0
	for i in slices.size():
		var ds: PackedInt32Array = slices[i].get("det_src", PackedInt32Array())
		for k in ds.size():
			if ds[k] >= 0:
				det_count = maxi(det_count, k + 1)
	st.mat.set_shader_parameter("det_count", det_count)
	st.mat.set_shader_parameter("any_dir", detail_dir.has(1))
	st.mat.set_shader_parameter("opacity", opacity)
	st.mat.set_shader_parameter("remap", remap)


## More than MAX_SLICES visible slices: the bottom ones are combined beforehand on the CPU (LayerMath) into
## one opaque slice, and the arrays are rebuilt for this render only. The pre-combined slice is kept while
## the bottom layers, their order and opacities do not change (painting on top stays cheap).
func _set_prebaked(st: ChunkState, c: Vector2i, plan: CompositePlan) -> void:
	var below: Array[LayerData] = []
	var key := ""
	for i in plan.prebaked_below:
		var bl := _world.layer_by_id(plan.slices[i]["layer_id"])
		below.append(bl)
		key += "%d:%s," % [bl.id, var_to_str(bl.opacity)]
	if key != st.prebake_key:
		st.prebake = _prebake(below, c)
		st.prebake_key = key
		st.prebake_ids = PackedInt32Array(below.map(func(l: LayerData): return l.id))
		prebake_count += 1
	var palette: PackedStringArray = st.prebake["palette"]
	var remap := PackedInt32Array()
	remap.resize(ChunkData.MAX_PALETTE)
	remap.fill(CompositePlan.DROPPED_SLOT)
	for s in palette.size():
		var j := plan.palette.find(palette[s])
		remap[s] = j if j >= 0 else CompositePlan.DROPPED_SLOT
	var base_det: DetailChunk = st.prebake["details"]
	var base: Dictionary = {"array_index": 0, "g1_index": 0, "details_index": -1, "trace_index": -1, "opacity": 1.0,
		"remap": remap}
	var g0: Array[Image] = [st.prebake["g0"]]
	var g1: Array[Image] = [st.prebake["g1"]]
	var det: Array[Image] = []
	var tr: Array[Image] = []
	if base_det != null:
		base["details_index"] = 0
		base["det_src"] = CompositePlan.detail_sources(base_det.palette, plan.detail_palette)
		det.append(st.prebake["det"])
		if base_det.trace != null:
			base["trace_index"] = 0
			tr.append(st.prebake["trace"])
	var slices: Array = [base]
	for i in range(plan.prebaked_below, plan.slices.size()):
		var s: Dictionary = plan.slices[i].duplicate()
		var l := _world.layer_by_id(s["layer_id"])
		var li := GroundTextureBuilder.build(l, c)
		s["array_index"] = g0.size()
		g0.append(li[0])
		s["g1_index"] = g1.size()
		g1.append(li[1])
		if l.get_details(c) != null:
			s["details_index"] = det.size()
			det.append(GroundTextureBuilder.build_details(l, c))
			if l.get_details(c).trace != null:
				s["trace_index"] = tr.size()
				tr.append(GroundTextureBuilder.build_trace(l, c))
		slices.append(s)
	_set_arrays(st, g0, g1, det, tr)
	st.built = false # the normal arrays are rebuilt at the next render
	_set_uniforms(st, slices, plan.detail_dir)


## The bottom layers combined on the CPU (LayerMath) into one opaque slice: its palette and slice images.
func _prebake(below: Array[LayerData], c: Vector2i) -> Dictionary:
	var n := WorldData.TEXELS_PER_CHUNK
	var base := LayerMath.composite_layers(below, c, directional)
	var palette: PackedStringArray = base["palette"]
	var chunk := ChunkData.from_images(c, palette,
		Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, base["bytes"][0]),
		Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, base["bytes"][1]))
	var tmp := LayerData.new(_world, -1, "")
	tmp.set_chunk(chunk)
	var details: DetailChunk = null
	var out := {"palette": palette}
	if not (base["detail_palette"] as PackedStringArray).is_empty():
		var trace: PackedByteArray = base["trace"]
		details = DetailChunk.from_bytes(base["detail_palette"], base["details"],
			Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, trace) if not trace.is_empty() else null)
		tmp.set_details(c, details)
		out["det"] = GroundTextureBuilder.build_details(tmp, c)
		if details.trace != null:
			out["trace"] = GroundTextureBuilder.build_trace(tmp, c)
	out["details"] = details
	var imgs := GroundTextureBuilder.build(tmp, c) # absent neighbours on tmp: its own edge is repeated
	out["g0"] = imgs[0]
	out["g1"] = imgs[1]
	return out


func slice_bytes() -> int:
	return _slice_bytes


func _set_arrays(st: ChunkState, g0: Array[Image], g1: Array[Image], det: Array[Image], tr: Array[Image]) -> void:
	var bytes := 0
	for imgs in [g0, g1, det, tr]:
		for img: Image in imgs:
			bytes += img.get_width() * img.get_height() * 4
	_slice_bytes += bytes - st.bytes
	st.bytes = bytes
	st.mat.set_shader_parameter("g0_layers", _array_of(g0))
	st.mat.set_shader_parameter("g1_layers", _array_of(g1))
	st.mat.set_shader_parameter("det_layers", _array_of(det))
	st.mat.set_shader_parameter("trace_layers", _array_of(tr))


## Over budget: releases the arrays of chunks drawn in an earlier frame and not waiting for a render,
## off-screen first, then the least recently rendered.
func _evict() -> void:
	if _slice_bytes <= slice_budget_bytes:
		return
	var size := float(WorldData.CHUNK_SIZE)
	var on_screen := func(c: Vector2i) -> bool:
		return _view_rect.has_area() and _view_rect.intersects(Rect2(Vector2(c) * size, Vector2(size, size)))
	var cands: Array[Vector2i] = []
	for c: Vector2i in _chunks:
		var st: ChunkState = _chunks[c]
		if st.bytes > 0 and st.used < _frame and not _pending.has(c):
			cands.append(c)
	cands.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var sa: bool = on_screen.call(a)
		var sb: bool = on_screen.call(b)
		if sa != sb:
			return not sa
		return _chunks[a].used < _chunks[b].used)
	var none: Array[Image] = []
	for c in cands:
		if _slice_bytes <= slice_budget_bytes:
			break
		var st: ChunkState = _chunks[c]
		_set_arrays(st, none, none, none, none)
		st.built = false


static func _array_of(images: Array[Image]) -> Texture2DArray:
	if images.is_empty():
		if _empty == null:
			var img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
			_empty = Texture2DArray.new()
			_empty.create_from_images([img] as Array[Image])
		return _empty
	var arr := Texture2DArray.new()
	arr.create_from_images(images)
	return arr


## Palettes and edge rows (weights and stroke trace) of the layer chunk; empty when absent. The details
## densities are not in the borders (the display reads them at the chunk's own texels only).
static func _edge_signature(l: LayerData, c: Vector2i) -> PackedByteArray:
	if l == null or not l.has_chunk(c):
		return PackedByteArray()
	var chunk := l.get_chunk(c)
	var n := WorldData.TEXELS_PER_CHUNK
	var out := ",".join(chunk.palette).to_utf8_buffer()
	var imgs: Array[Image] = [chunk.ground[0], chunk.ground[1]]
	var d := l.get_details(c)
	if d != null:
		out.append_array(("|" + ",".join(d.palette)).to_utf8_buffer())
		if d.trace != null:
			imgs.append(d.trace)
	for img in imgs:
		for r in [Rect2i(0, 0, n, 1), Rect2i(0, n - 1, n, 1), Rect2i(0, 0, 1, n), Rect2i(n - 1, 0, 1, n)]:
			out.append_array(img.get_region(r).get_data())
	out.append(imgs.size())
	return out
