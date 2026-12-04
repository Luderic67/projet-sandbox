class_name LayerMath
extends RefCounted
## Layer combine and merge on the CPU (ADR-0013): the reference the GPU compositor is checked against,
## the merge of two layers, and the fallback. Rules, from bottom to top, starting from 100 % vierge:
## a = o × (1 − t); result = result × (1 − a) + o × weights; details × (1 − a), then max with o × details.

const N := WorldData.TEXELS_PER_CHUNK
const SLATE := GroundTypeRegistry.DEFAULT_GROUND_ID
const MAX_TYPES := ChunkData.MAX_PALETTE


## The combined chunk at c: {"palette": vierge then the most present types (8 at most),
## "bytes": Array[PackedByteArray] (2), "details": PackedByteArray (256² × 4), "dropped": the types left out,
## least present first}.
static func composite(world: WorldData, c: Vector2i) -> Dictionary:
	var visible: Array[LayerData] = []
	for l in world.layers:
		if world.layer_visible(l):
			visible.append(l)
	return composite_layers(visible, c)


## Same as composite, over the given layers only (bottom to top; visibility is not checked).
static func composite_layers(all_layers: Array[LayerData], c: Vector2i) -> Dictionary:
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
	var det := PackedFloat32Array()
	det.resize(N * N * 4)
	var reg := PackedByteArray()
	reg.resize(N * N * 4)
	for l in layers:
		_apply_layer(l, c, ids, acc, det, reg)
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
	var bytes := _quantize(acc, tcount, kept)
	return {"palette": palette, "bytes": bytes, "details": _encode_details(det, reg), "dropped": dropped}


## lo and hi (hi just above lo) merged into one layer chunk of opacity 1 that looks the same:
## {"palette" (transparent first, unless one layer chunk is copied as is), "bytes", "details" (empty when
## neither has details)}, or {} when it would need more than 8 palette entries. An absent chunk counts as fully transparent.
static func merge(lo: LayerData, hi: LayerData, c: Vector2i) -> Dictionary:
	# Only one layer here, fully opaque: the merge is that chunk as it is.
	for pair in [[lo, hi], [hi, lo]]:
		var one: LayerData = pair[0]
		if one.has_chunk(c) and not (pair[1] as LayerData).has_chunk(c) and one.opacity >= 1.0:
			var ch := one.get_chunk(c)
			var d := one.get_details(c)
			return {"palette": ch.palette.duplicate(), "bytes": ch.read_bytes(),
				"details": d.get_data() if d != null else PackedByteArray()}
	var ids := PackedStringArray([ChunkData.TRANSPARENT])
	for l in [lo, hi]:
		var ch: ChunkData = l.get_chunk(c)
		if ch == null:
			continue
		for s in ch.palette.size():
			var id := ch.palette[s]
			if id != ChunkData.TRANSPARENT and not ids.has(id) and _present(ch, s):
				ids.append(id)
	if ids.size() > MAX_TYPES:
		return {}
	var tcount := ids.size()
	# Start fully transparent; the same rules as composite, with "transparent" playing the slate.
	var acc := PackedFloat32Array()
	acc.resize(N * N * tcount)
	for p in N * N:
		acc[p * tcount] = 1.0
	var det := PackedFloat32Array()
	det.resize(N * N * 4)
	var reg := PackedByteArray()
	reg.resize(N * N * 4)
	var any_details := false
	for l in [lo, hi]:
		if l.has_chunk(c):
			_apply_layer(l, c, ids, acc, det, reg)
		else:
			continue
		any_details = any_details or l.get_details(c) != null
	var kept: Array[int] = []
	for j in tcount:
		kept.append(j)
	return {"palette": ids, "bytes": _quantize(acc, tcount, kept),
		"details": _encode_details(det, reg) if any_details else PackedByteArray()}


## Adds one layer chunk on top of acc (per texel, tcount floats in the order of ids) and det/reg.
static func _apply_layer(l: LayerData, c: Vector2i, ids: PackedStringArray, acc: PackedFloat32Array,
		det: PackedFloat32Array, reg: PackedByteArray) -> void:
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
	var dimg := l.get_details(c)
	var dd := dimg.get_data() if dimg != null else PackedByteArray()
	var o255 := o / 255.0
	for p in N * N:
		var t := 0.0
		if ts >= 0:
			t = (b0[p * 4 + ts] if ts < 4 else b1[p * 4 + ts - 4]) / 255.0
		if t >= 1.0 and dd.is_empty():
			continue # fully transparent texel without details: nothing changes
		var keep := 1.0 - o * (1.0 - t)
		var base := p * tcount
		for j in tcount:
			acc[base + j] *= keep
		for s in used:
			var v: int = b0[p * 4 + s] if s < 4 else b1[p * 4 + s - 4]
			if v != 0:
				acc[base + map[s]] += o255 * v
		var p4 := p * 4
		for q in 4:
			det[p4 + q] *= keep
		if not dd.is_empty():
			for q in 4:
				var byte := dd[p4 + q]
				var dens := o * float(byte >> 1) / 127.0
				if dens > det[p4 + q]:
					det[p4 + q] = dens
					reg[p4 + q] = byte & 1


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


static func _encode_details(det: PackedFloat32Array, reg: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(det.size())
	for i in det.size():
		out[i] = (roundi(det[i] * 127.0) << 1) | reg[i]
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
