extends Node2D
## Prototype jetable (ADR-0013, tâche 1) : mesure de la combinaison des calques par bloc sur GPU.
## Lancer : godot --path . res://prototypes/layer_composite/proto.tscn -- [--chunks=64] [--layers=20]
## Affiche les mesures puis quitte. Aucun code du jeu n'en dépend.

const SIZE := 258
const POOL := 6
const SHADER := preload("res://prototypes/layer_composite/proto_composite.gdshader")

var n_chunks := 64
var n_layers := 20
var _pool: Array = [] # [{g0, g1, det}]
var _chunks: Array = [] # [{vp, mat, g0, g1, det, opacity, det_index, remap, layers}]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chunks="):
			n_chunks = int(a.get_slice("=", 1))
		elif a.begins_with("--layers="):
			n_layers = int(a.get_slice("=", 1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	await get_tree().process_frame
	var vram0 := _vram()
	var tex0 := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	_make_pool()
	var t := Time.get_ticks_usec()
	for i in n_chunks:
		_chunks.append(_make_chunk(i, n_layers))
	print("setup %d blocs × %d calques : %.0f ms" % [n_chunks, n_layers, (Time.get_ticks_usec() - t) / 1000.0])
	for i in 4:
		await RenderingServer.frame_post_draw
	var vram1 := _vram()
	var tex1 := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	print("6. mémoire vidéo : +%.1f Mo (textures +%.1f Mo), %.2f Mo par bloc" % [
		(vram1 - vram0) / 1048576.0, (tex1 - tex0) / 1048576.0, (vram1 - vram0) / 1048576.0 / n_chunks])

	# 1. Exactitude
	var err := _compare(_chunks[0])
	print("1. exactitude (bloc 0) : écart max poids %d, alpha %d, détails %d" % [err[0], err[1], err[2]])

	# 2. Recombinaison
	var base := await _measure(func(): pass)
	var one := await _measure(func(): _update(_chunks[0]))
	var all := await _measure(func():
		for c in _chunks:
			_update(c))
	print("2. image de base %.2f ms ; recombiner 1 bloc +%.2f ms ; %d blocs +%.2f ms (%.3f ms/bloc)" % [
		base, one - base, n_chunks, all - base, (all - base) / n_chunks])

	# 3. Cacher un calque (uniformes seulement) sur tous les blocs
	var hide := await _measure(func():
		for c in _chunks:
			c.opacity[3] = 0.0
			c.mat.set_shader_parameter("opacity", c.opacity)
			_update(c))
	print("3. cacher un calque sur %d blocs : +%.2f ms" % [n_chunks, hide - base])

	# 4. Mise à jour d'une tranche
	var img: Image = _pool[1].g0
	var tu := Time.get_ticks_usec()
	_chunks[0].g0.update_layer(img, 0)
	var cpu_ms := (Time.get_ticks_usec() - tu) / 1000.0
	var upd := await _measure(func():
		_chunks[0].g0.update_layer(img, 0)
		_update(_chunks[0]))
	print("4. update_layer : %.2f ms processeur ; envoi + recombinaison d'un bloc +%.2f ms" % [cpu_ms, upd - base])

	# 5. 32 tranches
	var big := _make_chunk(999, 32)
	for i in 3:
		await RenderingServer.frame_post_draw
	var err32 := _compare(big)
	print("5. 32 tranches : compile et rend ; écart max poids %d, alpha %d, détails %d" % [err32[0], err32[1], err32[2]])
	var per := maxf((all - base) / n_chunks, 0.001)
	print("=> MAX_SLICES_PER_PASS 32 ; RENDERS_PER_FRAME ≈ %d (8 ms / %.3f ms)" % [int(8.0 / per), per])
	get_tree().quit()


func _vram() -> float:
	return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)


func _update(c: Dictionary) -> void:
	c.vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Médiane sur 7 essais du temps entre l'action et la relecture d'une image (synchronise le GPU).
func _measure(action: Callable) -> float:
	var samples: Array[float] = []
	for k in 7:
		await RenderingServer.frame_post_draw
		var t := Time.get_ticks_usec()
		action.call()
		await RenderingServer.frame_post_draw
		_chunks[0].vp.get_texture().get_image()
		samples.append((Time.get_ticks_usec() - t) / 1000.0)
	samples.sort()
	return samples[3]


func _make_pool() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in POOL:
		var b0 := PackedByteArray()
		var b1 := PackedByteArray()
		var bd := PackedByteArray()
		b0.resize(SIZE * SIZE * 4)
		b1.resize(SIZE * SIZE * 4)
		bd.resize(SIZE * SIZE * 4)
		for p in SIZE * SIZE:
			var t := 255 if rng.randi() % 3 == 0 else rng.randi_range(0, 255)
			var rest := 255 - t
			var w1 := rng.randi_range(0, rest)
			var w2 := rng.randi_range(0, rest - w1)
			var w3 := rng.randi_range(0, rest - w1 - w2)
			var w4 := rest - w1 - w2 - w3
			b0[p * 4] = t
			b0[p * 4 + 1] = w1
			b0[p * 4 + 2] = w2
			b0[p * 4 + 3] = w3
			b1[p * 4] = w4
			for ch in 4:
				bd[p * 4 + ch] = rng.randi_range(0, 255)
		_pool.append({
			"g0": Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, b0),
			"g1": Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, b1),
			"det": Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bd),
			"d0": b0, "d1": b1, "dd": bd,
		})


func _make_chunk(idx: int, layers: int) -> Dictionary:
	var g0: Array[Image] = []
	var g1: Array[Image] = []
	var det: Array[Image] = []
	var opacity := PackedFloat32Array()
	opacity.resize(32)
	var det_index := PackedInt32Array()
	det_index.resize(32)
	det_index.fill(-1)
	var remap := PackedInt32Array()
	remap.resize(256)
	remap.fill(-3)
	var pool_of: Array[int] = []
	for i in layers:
		var k := (i + idx) % POOL
		pool_of.append(k)
		g0.append(_pool[k].g0)
		g1.append(_pool[k].g1)
		opacity[i] = 0.5 + 0.5 * float((i * 7) % 5) / 4.0
		remap[i * 8] = -1
		for s in range(1, 5):
			remap[i * 8 + s] = ((k + s) % 7) + 1
		if i % 3 == 0:
			det_index[i] = det.size()
			det.append(_pool[k].det)
	var a0 := Texture2DArray.new()
	a0.create_from_images(g0)
	var a1 := Texture2DArray.new()
	a1.create_from_images(g1)
	var ad := Texture2DArray.new()
	ad.create_from_images(det)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("g0_layers", a0)
	mat.set_shader_parameter("g1_layers", a1)
	mat.set_shader_parameter("det_layers", ad)
	mat.set_shader_parameter("slice_count", layers)
	mat.set_shader_parameter("opacity", opacity)
	mat.set_shader_parameter("det_index", det_index)
	mat.set_shader_parameter("remap", remap)
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE * 3)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.size = Vector2(SIZE, SIZE * 3)
	rect.material = mat
	vp.add_child(rect)
	add_child(vp)
	var spr := Sprite2D.new()
	spr.texture = vp.get_texture()
	spr.centered = false
	spr.region_enabled = true
	spr.region_rect = Rect2(0, 0, SIZE, SIZE)
	spr.scale = Vector2(0.5, 0.5)
	spr.position = Vector2((idx % 8) * 130, (idx / 8 % 8) * 130)
	add_child(spr)
	return {"vp": vp, "mat": mat, "g0": a0, "g1": a1, "det": ad, "opacity": opacity,
		"det_index": det_index, "remap": remap, "pool_of": pool_of, "layers": layers}


## Compare le rendu GPU au calcul GDScript des mêmes règles, sur un texel sur 13.
## Renvoie [écart max poids RGB, écart max alpha, écart max détails].
func _compare(c: Dictionary) -> Array[int]:
	var img: Image = c.vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var got := img.get_data()
	var e_w := 0
	var e_a := 0
	var e_d := 0
	var p := 0
	while p < SIZE * SIZE:
		var res := PackedFloat32Array([1, 0, 0, 0, 0, 0, 0, 0])
		var det := PackedFloat32Array([0, 0, 0, 0])
		var reg := PackedInt32Array([0, 0, 0, 0])
		for i in c.layers:
			var k: int = c.pool_of[i]
			var d0: PackedByteArray = _pool[k].d0
			var d1: PackedByteArray = _pool[k].d1
			var w := PackedFloat32Array()
			for s in 4:
				w.append(d0[p * 4 + s] / 255.0)
			for s in 4:
				w.append(d1[p * 4 + s] / 255.0)
			var o: float = c.opacity[i]
			var t := 0.0
			for s in 8:
				if c.remap[i * 8 + s] == -1:
					t += w[s]
			var a := o * (1.0 - t)
			for m in 8:
				res[m] *= 1.0 - a
			for s in 8:
				var m: int = c.remap[i * 8 + s]
				if m >= 0:
					res[m] += o * w[s]
			for ch in 4:
				det[ch] *= 1.0 - a
			if c.det_index[i] >= 0:
				var dd: PackedByteArray = _pool[k].dd
				for ch in 4:
					var b := dd[p * 4 + ch]
					var dens := float(b >> 1) / 127.0 * o
					if dens > det[ch]:
						det[ch] = dens
						reg[ch] = b & 1
		var y := p / SIZE
		var x := p % SIZE
		for band in 2:
			for ch in 4:
				var exp := roundi(res[band * 4 + ch] * 255.0)
				var v := got[((band * SIZE + y) * SIZE + x) * 4 + ch]
				if ch == 3:
					e_a = maxi(e_a, absi(exp - v))
				else:
					e_w = maxi(e_w, absi(exp - v))
		for ch in 4:
			var exp := roundi(det[ch] * 127.0) * 2 + reg[ch]
			var v := got[((2 * SIZE + y) * SIZE + x) * 4 + ch]
			e_d = maxi(e_d, absi(exp - v))
		p += 13
	return [e_w, e_a, e_d]
