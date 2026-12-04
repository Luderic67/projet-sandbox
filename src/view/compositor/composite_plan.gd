class_name CompositePlan
extends RefCounted
## How the layer slices of one chunk are combined on the GPU (ADR-0013), computed without rendering:
## the combined palette (vierge in slot 0, then the most present types, 8 at most) and, for each visible
## layer from bottom to top, where its slots go.

## Measured by the prototype (ADR-0013, « Mesures du prototype »).
const MAX_SLICES_PER_PASS := 32
const SLATE := GroundTypeRegistry.DEFAULT_GROUND_ID
const TRANSPARENT_SLOT := -1
const DROPPED_SLOT := -2
const SAMPLE_STEP := 8 # presence is estimated on 1 texel out of 8 in each direction

var palette := PackedStringArray([SLATE])
## Types left out (more than 8), least present first.
var dropped := PackedStringArray()
## Visible slices, bottom to top: {array_index, opacity, remap: PackedInt32Array(8), has_g1, g1_index,
## details_index, layer_id}.
var slices: Array[Dictionary] = []
## More than MAX_SLICES_PER_PASS slices: how many slices at the bottom are combined beforehand (LayerMath).
var prebaked_below := 0


## all_layer_ids: the order of the slices in the chunk's GPU arrays (every layer with a chunk at c, hidden
## ones included). g1 and details arrays hold, in that same order, only the layers that need them.
## estimates: layer id -> presence estimate of its chunk at c, filled when missing and used as is otherwise
## (the caller forgets an entry when that layer chunk changes): with many layers, estimating every render
## cost more than the render itself (ADR-0013, « Mesures »).
static func build(world: WorldData, c: Vector2i, all_layer_ids: PackedInt32Array, estimates := {}) -> CompositePlan:
	var p := CompositePlan.new()
	var g1_of := {}
	var det_of := {}
	for id in all_layer_ids:
		var l := world.layer_by_id(id)
		if l == null or not l.has_chunk(c):
			continue
		if needs_g1(l.get_chunk(c)):
			g1_of[id] = g1_of.size()
		if l.get_details(c) != null:
			det_of[id] = det_of.size()
	var visible: Array[LayerData] = []
	for l in world.layers:
		if l.has_chunk(c) and world.layer_visible(l) and all_layer_ids.has(l.id):
			visible.append(l)
	# Estimated presence of each type: sum over the visible layers of its weight × opacity.
	var ids: Array[String] = []
	var presence := {}
	for l in visible:
		var ch := l.get_chunk(c)
		if not estimates.has(l.id):
			estimates[l.id] = _estimate(ch)
		var est: PackedFloat32Array = estimates[l.id]
		for s in ch.palette.size():
			var id := ch.palette[s]
			if id == ChunkData.TRANSPARENT or id == SLATE:
				continue
			if not presence.has(id):
				presence[id] = 0.0
				ids.append(id)
			presence[id] += est[s] * clampf(l.opacity, 0.0, 1.0)
	var order := ids.duplicate()
	order.sort_custom(func(a: String, b: String): return presence[a] > presence[b] \
		or (presence[a] == presence[b] and ids.find(a) < ids.find(b)))
	for i in order.size():
		if i < ChunkData.MAX_PALETTE - 1:
			p.palette.append(order[i])
	for i in range(order.size() - 1, ChunkData.MAX_PALETTE - 2, -1):
		p.dropped.append(order[i])
	for l in visible:
		var ch := l.get_chunk(c)
		var remap := PackedInt32Array()
		remap.resize(ChunkData.MAX_PALETTE)
		remap.fill(DROPPED_SLOT)
		for s in ch.palette.size():
			var id := ch.palette[s]
			if id == ChunkData.TRANSPARENT:
				remap[s] = TRANSPARENT_SLOT
			else:
				var j := p.palette.find(id)
				remap[s] = j if j >= 0 else DROPPED_SLOT
		p.slices.append({
			"layer_id": l.id,
			"array_index": all_layer_ids.find(l.id),
			"opacity": clampf(l.opacity, 0.0, 1.0),
			"remap": remap,
			"has_g1": g1_of.has(l.id),
			"g1_index": g1_of.get(l.id, -1),
			"details_index": det_of.get(l.id, -1),
		})
	if p.slices.size() > MAX_SLICES_PER_PASS:
		p.prebaked_below = p.slices.size() - MAX_SLICES_PER_PASS + 1
	return p


## The second weight image holds something (palette of more than 4 entries).
static func needs_g1(ch: ChunkData) -> bool:
	return ch.palette.size() > 4


## Estimated total weight per slot (sampled grid, scaled to the whole chunk).
static func _estimate(ch: ChunkData) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(ChunkData.MAX_PALETTE)
	var n := WorldData.TEXELS_PER_CHUNK
	var k := ch.palette.size()
	for img_i in (2 if k > 4 else 1):
		var data := ch.ground[img_i].get_data()
		for y in range(SAMPLE_STEP / 2, n, SAMPLE_STEP):
			var row := y * n
			for x in range(SAMPLE_STEP / 2, n, SAMPLE_STEP):
				var base := (row + x) * 4
				for q in 4:
					out[img_i * 4 + q] += data[base + q]
	var scale := float(SAMPLE_STEP * SAMPLE_STEP)
	for s in ChunkData.MAX_PALETTE:
		out[s] *= scale
	return out
