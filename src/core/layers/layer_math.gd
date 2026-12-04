class_name LayerMath
extends RefCounted
## Layer combine and merge on the CPU (ADR-0013, details palettes ADR-0014): the reference the GPU compositor is
## checked against, the merge of two layers, and the fallback. Rules, from bottom to top, starting from 100 %
## vierge: a = o × (1 − t); result = result × (1 − a) + o × weights; details × (1 − a), then max with o × details,
## kind by kind. The stroke trace comes from the layer giving the max of a kind that follows the stroke.

const N := WorldData.TEXELS_PER_CHUNK
const SLATE := GroundTypeRegistry.DEFAULT_GROUND_ID
const MAX_TYPES := ChunkData.MAX_PALETTE
const MAX_DETAILS := DetailChunk.MAX_SLOTS


## The combined chunk at c: {"palette": vierge then the most present types (8 at most),
## "bytes": Array[PackedByteArray] (2), "dropped": the types left out, least present first,
## "detail_palette": the most present detail kinds (8 at most), "details": PackedByteArray (DetailChunk.BYTES),
## "details_dropped", "trace": PackedByteArray (256² × 4, empty when no layer has a trace)}.
static func composite(world: WorldData, c: Vector2i, directional := PackedStringArray()) -> Dictionary:
	var visible: Array[LayerData] = []
	for l in world.layers:
		if world.layer_visible(l):
			visible.append(l)
	return composite_layers(visible, c, directional)


## Same as composite, over the given layers only (bottom to top; visibility is not checked).
static func composite_layers(all_layers: Array[LayerData], c: Vector2i, directional := PackedStringArray()) -> Dictionary:
	var layers: Array[LayerData] = []
	for l in all_layers:
		if l.has_chunk(c):
			layers.append(l)
	var ids := PackedStringArray([SLATE])
	for l in layers:
		for id in l.get_chunk(c).palette:
			if id != ChunkData.TRANSPARENT and not ids.has(id):
				ids.append(id)
	var tcount := ids.size()
	var acc := PackedFloat32Array()
	acc.resize(N * N * tcount)
	for p in N * N:
		acc[p * tcount] = 1.0
	var st := _DetailState.new(_detail_ids(layers, c), directional)
	for l in layers:
		_apply_layer(l, c, ids, acc, st)
	# Palette: vierge first, then by presence.
	var presence := PackedFloat32Array()
	presence.resize(tcount)
	for p in N * N:
		var base := p * tcount
		for j in tcount:
			presence[j] += acc[base + j]
	var order: Array[int] = []
	for j in range(1, tcount):
		order.append(j)
	order.sort_custom(func(a: int, b: int): return presence[a] > presence[b] or (presence[a] == presence[b] and a < b))
	var kept: Array[int] = [0]
	var dropped := PackedStringArray()
	for i in order.size():
		if i < MAX_TYPES - 1:
			kept.append(order[i])
	for i in range(order.size() - 1, MAX_TYPES - 2, -1):
		dropped.append(ids[order[i]])
	var palette := PackedStringArray()
	for j in kept:
		palette.append(ids[j])
	var det := st.encode(MAX_DETAILS)
	return {"palette": palette, "bytes": _quantize(acc, tcount, kept), "dropped": dropped,
		"detail_palette": det["palette"], "details": det["bytes"], "details_dropped": det["dropped"],
		"trace": st.trace if st.has_trace else PackedByteArray()}


## lo and hi (hi just above lo) merged into one layer chunk of opacity 1 that looks the same:
## {"palette" (transparent first, unless one layer chunk is copied as is), "bytes", "details" (DetailChunk or
## null)}, or {} when it would need more than 8 ground types, {"refused_details": true} more than 8 detail
## kinds. An absent chunk counts as fully transparent.
static func merge(lo: LayerData, hi: LayerData, c: Vector2i, directional := PackedStringArray()) -> Dictionary:
	# Only one layer here, fully opaque: the merge is that chunk as it is.
	for pair in [[lo, hi], [hi, lo]]:
		var one: LayerData = pair[0]
		if one.has_chunk(c) and not (pair[1] as LayerData).has_chunk(c) and one.opacity >= 1.0:
			var ch := one.get_chunk(c)
			var d := one.get_details(c)
			return {"palette": ch.palette.duplicate(), "bytes": ch.read_bytes(),
				"details": d.duplicate_chunk() if d != null else null}
	var ids := PackedStringArray([ChunkData.TRANSPARENT])
	var layers: Array[LayerData] = []
	for l in [lo, hi]:
		var ch: ChunkData = l.get_chunk(c)
		if ch == null:
			continue
		layers.append(l)
		for s in ch.palette.size():
			var id := ch.palette[s]
			if id != ChunkData.TRANSPARENT and not ids.has(id) and _present(ch, s):
				ids.append(id)
	if ids.size() > MAX_TYPES:
		return {}
	var det_ids := _detail_ids(layers, c)
	if det_ids.size() > MAX_DETAILS:
		return {"refused_details": true}
	var tcount := ids.size()
	# Start fully transparent; the same rules as composite, with "transparent" playing the slate.
	var acc := PackedFloat32Array()
	acc.resize(N * N * tcount)
	for p in N * N:
		acc[p * tcount] = 1.0
	var st := _DetailState.new(det_ids, directional)
	for l in layers:
		_apply_layer(l, c, ids, acc, st)
	var kept: Array[int] = []
	for j in tcount:
		kept.append(j)
	var details: DetailChunk = null
	if not det_ids.is_empty():
		var det := st.encode(MAX_DETAILS)
		var tr: Image = null
		if st.has_trace:
			tr = Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, st.trace)
		details = DetailChunk.from_bytes(det["palette"], det["bytes"], tr)
	return {"palette": ids, "bytes": _quantize(acc, tcount, kept), "details": details}


## Detail ids present (non-zero somewhere) in the layers' chunks at c, in order of first appearance.
static func _detail_ids(layers: Array[LayerData], c: Vector2i) -> PackedStringArray:
	var out := PackedStringArray()
	for l in layers:
		var d := l.get_details(c)
		if d == null:
			continue
		var bytes := d.image.get_data()
		for s in d.palette.size():
			if not out.has(d.palette[s]) and DetailChunk.slot_used_in(bytes, s):
				out.append(d.palette[s])
	return out


## Combined details while the layers are applied: densities (0..1) and distribution bits per texel and kind,
## the best value of a kind that follows the stroke per texel, and the trace taken from that layer.
class _DetailState:
	var ids: PackedStringArray
	var dir_mask := PackedByteArray() # 1 for the ids that follow the stroke
	var det := PackedFloat32Array()
	var reg := PackedByteArray()
	var best := PackedFloat32Array()
	var trace := PackedByteArray()
	var has_trace := false

	func _init(p_ids: PackedStringArray, directional: PackedStringArray) -> void:
		ids = p_ids
		dir_mask.resize(ids.size())
		for j in ids.size():
			dir_mask[j] = 1 if directional.has(ids[j]) else 0
		det.resize(N * N * ids.size())
		reg.resize(N * N * ids.size())
		best.resize(N * N)
		trace.resize(N * N * 4)

	## {"palette", "bytes" (DetailChunk.BYTES), "dropped" (least present first)} keeping the `most` most present.
	func encode(most: int) -> Dictionary:
		var k := ids.size()
		var d := det
		var r := reg
		var presence := PackedFloat32Array()
		presence.resize(k)
		for p in N * N:
			for j in k:
				presence[j] += d[p * k + j]
		var order: Array[int] = []
		for j in k:
			order.append(j)
		order.sort_custom(func(a: int, b: int): return presence[a] > presence[b] or (presence[a] == presence[b] and a < b))
		var kept: Array[int] = []
		var dropped := PackedStringArray()
		for i in order.size():
			if i < most:
				kept.append(order[i])
		kept.sort()
		for i in range(order.size() - 1, most - 1, -1):
			dropped.append(ids[order[i]])
		var palette := PackedStringArray()
		for j in kept:
			palette.append(ids[j])
		var out := PackedByteArray()
		out.resize(DetailChunk.BYTES)
		var ooff := PackedInt32Array()
		for i in kept.size():
			ooff.append((i & 3) + (i >> 2) * DetailChunk.BAND_BYTES)
		for p in N * N:
			for i in kept.size():
				var j := kept[i]
				var v := roundi(d[p * k + j] * 127.0)
				if v > 0:
					out[p * 4 + ooff[i]] = (v << 1) | r[p * k + j]
		return {"palette": palette, "bytes": out, "dropped": dropped}


## Adds one layer chunk on top of acc (per texel, tcount floats in the order of ids) and the details state.
static func _apply_layer(l: LayerData, c: Vector2i, ids: PackedStringArray, acc: PackedFloat32Array,
		st: _DetailState) -> void:
	var tcount := ids.size()
	var ch := l.get_chunk(c)
	var o := clampf(l.opacity, 0.0, 1.0)
	var b := ch.read_bytes()
	var b0: PackedByteArray = b[0]
	var b1: PackedByteArray = b[1]
	var k := ch.palette.size()
	var ts := ch.slot_of(ChunkData.TRANSPARENT)
	var map := PackedInt32Array()
	map.resize(MAX_TYPES)
	map.fill(-1)
	for s in k:
		var j := ids.find(ch.palette[s])
		if ch.palette[s] != ChunkData.TRANSPARENT and j >= 0 and _present(ch, s):
			map[s] = j
	var used: Array[int] = []
	for s in k:
		if map[s] >= 0:
			used.append(s)
	# Details of this layer: slot -> index in st.ids.
	var dk := st.ids.size()
	var dd := PackedByteArray()
	var dslots: Array[int] = []
	var dmap: Array[int] = []
	var tr := PackedByteArray()
	var d := l.get_details(c)
	if d != null:
		dd = d.image.get_data()
		for s in d.palette.size():
			var j := st.ids.find(d.palette[s])
			if j >= 0:
				dslots.append(s)
				dmap.append(j)
		if d.trace != null:
			tr = d.trace.get_data()
	var o255 := o / 255.0
	var soff := PackedInt32Array() # byte offset of each of this layer's detail slots (DetailMath.index(p, s) - p * 4)
	for s in dslots:
		soff.append((s & 3) + (s >> 2) * DetailChunk.BAND_BYTES)
	var nd := dslots.size()
	# Local references, handed back at the end: writing through st.* on every texel is slow.
	var det := st.det
	var reg := st.reg
	var best := st.best
	var trace := st.trace
	st.det = PackedFloat32Array()
	st.reg = PackedByteArray()
	st.best = PackedFloat32Array()
	st.trace = PackedByteArray()
	var dir_mask := st.dir_mask
	var has_trace := st.has_trace
	for p in N * N:
		var t := 0.0
		if ts >= 0:
			t = (b0[p * 4 + ts] if ts < 4 else b1[p * 4 + ts - 4]) / 255.0
		if t >= 1.0 and nd == 0:
			continue # fully transparent texel without details: nothing changes
		var keep := 1.0 - o * (1.0 - t)
		var base := p * tcount
		for j in tcount:
			acc[base + j] *= keep
		for s in used:
			var v: int = b0[p * 4 + s] if s < 4 else b1[p * 4 + s - 4]
			if v != 0:
				acc[base + map[s]] += o255 * v
		if dk == 0:
			continue
		var dbase := p * dk
		if keep < 1.0:
			for j in dk:
				det[dbase + j] *= keep
			best[p] *= keep
		var ldir := 0.0
		var p4 := p * 4
		for i in nd:
			var byte := dd[p4 + soff[i]]
			if byte < 2:
				continue
			var j := dmap[i]
			var dens := o * float(byte >> 1) / 127.0
			if dir_mask[j] == 1:
				ldir = maxf(ldir, dens)
			if dens > det[dbase + j]:
				det[dbase + j] = dens
				reg[dbase + j] = byte & 1
		if ldir > 0.0 and ldir >= best[p]:
			best[p] = ldir
			if not tr.is_empty():
				trace[p4] = tr[p4]
				trace[p4 + 1] = tr[p4 + 1]
				trace[p4 + 2] = tr[p4 + 2]
				trace[p4 + 3] = tr[p4 + 3]
				has_trace = true
	st.det = det
	st.reg = reg
	st.best = best
	st.trace = trace
	st.has_trace = has_trace


## Per texel, the kept entries of acc as bytes summing to 255 (largest remainder), in 2 RGBA images.
static func _quantize(acc: PackedFloat32Array, tcount: int, kept: Array[int]) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
	out[0].resize(N * N * 4)
	out[1].resize(N * N * 4)
	var w := PackedFloat32Array()
	w.resize(kept.size())
	for p in N * N:
		var base := p * tcount
		for i in kept.size():
			w[i] = acc[base + kept[i]]
		var q := WeightMath.quantize(w)
		for i in kept.size():
			out[i / 4][p * 4 + i % 4] = q[i]
	return out




## The slot has weight somewhere in the chunk (stops at the first texel found).
static func _present(ch: ChunkData, s: int) -> bool:
	if s < 0 or s >= ChunkData.MAX_PALETTE:
		return false
	var data := ch.ground[s / 4].get_data()
	for i in range(s % 4, data.size(), 4):
		if data[i] != 0:
			return true
	return false
