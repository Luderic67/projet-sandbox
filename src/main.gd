extends Node
## Assembles the session, the world view, the camera and the UI.
## Debug: `-- --screenshot=<path>` saves a screenshot after startup then quits;
## `-- --unlock-all` first unlocks every chunk (like F9) and prints the measured frame rate;
## `-- --bench-stroke` (debug builds) times fast strokes with the big brush, then quits;
## `-- --bench-layers` (debug builds) measures painting, hiding, display and memory with many layers, then quits;
## `-- --check-composite` (debug builds) compares the GPU layer combination with LayerMath, then quits.
## `-- --bench-details` (debug builds) measures the display of the 11 grounds and of the worst case of ADR-0014 §8
## at 300 % without vsync, and the biggest brush painting a detail that follows the stroke, then quits.
## `-- --demo-layers` (debug builds) builds the layers mockup scene: grass, a dirt path, details, a regular band.
## `-- --demo-grounds` (debug builds) paints one patch of each ground type.
## `-- --demo-details` (debug builds) paints one patch of each detail kind on 6 different grounds.
## `-- --demo-decor` (debug builds) places the 3 shapes of each decor type on grass, then each type recoloured.
## `-- --bench-decor` (debug builds) measures a dense forest on 16 then 64 blocks (ADR-0015, task 12), then quits.
## `-- --bench-races` (debug builds) measures 500 then 2000 walking individuals of the 4 example races, in place then
## moving, at 100 % and zoomed out (ADR-0016 §6), then quits.
## `-- --demo-races` (debug builds) places a crowd of each example race and a row of the 4 directions × 4 races.
## `-- --tab=races` (debug builds) opens on the race editor.
## `-- --dialog=nouveau|charger` (debug builds) opens a window, `-- --menu=monde` the world menu, `-- --notice=<texte>` adds a message (for screenshots).
## `-- --debug-panel` (debug builds) opens the debug panel.
## `-- --demo-adventurers` (debug builds) plants a forest around the arrival point, signs up 12 adventurers at 18:00
## and follows the first one who connects.
## `-- --demo-brume` (debug builds) plants a forest along the edge of the starting terrain, signs up 8 adventurers
## and places the camera on a corner, for the border of the world (ADR-0021 §7).
## `-- --demo-iles` (debug builds) runs the default map (islands, sea, lake, marsh, rivers) with 8 adventurers from 18:00;
## `-- --pick-water=x,y` then chooses the water at that place with the Eau tool (ADR-0022 §10).
## `-- --bench-iles` (debug builds) measures 16 blocks of animated water at the maximum zoom out, a step of the height
## brush at its largest and the search of the water bodies (ADR-0022 §10), then quits.
## `-- --bench-brume` (debug builds) measures the border of the world (void, fog, clouds) on 16 then 256 blocks, at the
## maximum zoom out, with and without it (ADR-0021 §7), then quits.
## `-- --bench-interface` (debug builds) measures the frame time with the glass panels, with and without blur (ADR-0019
## §1, task 3), then quits.
## `-- --bench-adventurers` (debug builds) measures 12 then 300 adventurers online in a dense forest (ADR-0017 §7),
## then quits.
## `-- --bench-traces` (debug builds) measures a handle drag among 50 rivers and paths, the paths of the adventurers
## and 300 adventurers walking among them (ADR-0020), then quits.
## `-- --advance-sim=<minutes>` (debug builds) runs the adventurers ahead by that many real seconds × 2 steps of 0.5 s;
## `-- --focus=x,y,zoom` places the camera (world units, zoom factor) before the screenshot.

var session: WorldSession
var world_view: WorldView
var camera: CameraController
var _ui: EditorUI
## The adventurers live (not in the debug demos and measures, which start from a blank world).
var _simulate := false


func _exit_tree() -> void:
	SimTheme.release() # the interface's static fonts, before the text server goes
	Icons.release() # the cached icon textures, for the same reason


func _ready() -> void:
	session = WorldSession.new()
	world_view = WorldView.new()
	add_child(world_view)
	camera = CameraController.new()
	add_child(camera)
	camera.make_current()
	session.world_replaced.connect(_on_world_replaced)
	# The debug demos and measures start from a world without layers.
	var debug_args := ["--check-composite", "--bench-stroke", "--bench-layers", "--demo-paint", "--demo-layers", "--demo-grounds",
			"--demo-details", "--bench-details", "--demo-decor", "--bench-decor", "--bench-races", "--demo-water", "--demo-trails", "--bench-traces",
			"--bench-brume", "--bench-iles"]
	var blank := false
	for a in OS.get_cmdline_user_args():
		blank = blank or a in debug_args
	session.new_world("Nouveau monde", "", WorldSession.Template.TERRE if blank else WorldSession.Template.EXEMPLE)
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := EditorUI.new()
	layer.add_child(ui)
	ui.setup(session, world_view, camera)
	_ui = ui
	world_view.bind_session(session)
	_simulate = not blank
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tool=") and OS.is_debug_build(): # debug: opens on a tool (EditorUI.Tool index)
			ui._set_tool(a.trim_prefix("--tool=").to_int())
		if a == "--tab=races" and OS.is_debug_build(): # debug: opens on the race editor
			ui.set_view(EditorUI.View.RACES)
		if a == "--dialog=nouveau" and OS.is_debug_build(): # debug: opens « Nouveau monde »
			ui._open_new_dialog()
		if a == "--dialog=charger" and OS.is_debug_build(): # debug: opens « Charger un monde »
			ui._open_load_dialog()
		if a == "--menu=monde" and OS.is_debug_build(): # debug: opens the world menu
			ui._world_menu.set_deferred("menu_open", true)
		if a.begins_with("--notice=") and OS.is_debug_build(): # debug: an error message under the clock
			ui.notices.push(Notices.Kind.ERROR, a.trim_prefix("--notice="))
		if a == "--debug-panel" and OS.is_debug_build(): # debug: opens the debug panel (ADR-0018)
			ui.toggle_debug()
	_handle_screenshot_arg()


func _process(delta: float) -> void:
	if _simulate:
		session.step_simulation(delta)


func _on_world_replaced(world: WorldData) -> void:
	world_view.bind_world(world, session.registry, session.detail_registry, session.decor_registry, session.race_parts)
	camera.frame_rect(_unlocked_rect(world))


static func _unlocked_rect(world: WorldData) -> Rect2:
	var coords := world.unlocked_coords()
	if coords.is_empty():
		return world.world_rect()
	var size := float(WorldData.CHUNK_SIZE)
	var r := Rect2(Vector2(coords[0]) * size, Vector2(size, size))
	for c in coords:
		r = r.merge(Rect2(Vector2(c) * size, Vector2(size, size)))
	return r


## Debug: paints a meadow across (6,6), (7,6), (7,7), a dirt patch, a rock outcrop, then generates (5,6).
func _demo_paint() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	_demo_stroke("herbe", 512.0, 0.3, 0.9, [Vector2(6.3, 6.3), Vector2(7.7, 6.3), Vector2(7.7, 7.7), Vector2(7.2, 7.7),
			Vector2(7.2, 6.6), Vector2(6.3, 6.6)], o)
	_demo_stroke("herbe", 400.0, 0.1, 0.9, [Vector2(6.2, 6.5), Vector2(7.5, 6.45), Vector2(7.45, 7.6)], o)
	_demo_stroke("terre_battue", 300.0, 0.2, 0.7, [Vector2(7.05, 6.4), Vector2(7.3, 6.55), Vector2(7.2, 6.75)], o)
	_demo_stroke("roche", 220.0, 0.5, 0.8, [Vector2(7.6, 7.25), Vector2(7.75, 7.4)], o)
	session.generate_at(Vector2(5.5, 6.5) * o)


func _demo_stroke(id: String, diameter: float, hardness: float, strength: float, pts: Array, scale_units: float) -> void:
	for pass_i in 3:
		session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, id, diameter, hardness, strength))
		for p in pts:
			session.stroke_to(p * scale_units + Vector2(pass_i * 23.0, pass_i * -17.0))
		session.end_stroke()


## Debug: a fast stroke across the start area at a fixed speed; prints where each frame's time went.
func _bench_stroke(diameter: float, speed: float, mode: int, pts: Array = [Vector2(6.1, 6.1), Vector2(9.9, 6.4),
		Vector2(6.2, 7.6), Vector2(9.8, 8.2), Vector2(6.3, 9.8)], details := PackedStringArray()) -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var settings := BrushSettings.of(mode, "terre_battue", diameter, 0.3, 0.5)
	settings.detail_ids = details
	session.begin_stroke(settings)
	var seg := 0
	var pos: Vector2 = pts[0] * o
	session.stroke_to(pos)
	var brush_us := 0
	var view_us := 0
	var worst := 0.0
	var frames := 0
	var max_pending := 0
	var refreshes0 := world_view.refresh_count
	var t0 := Time.get_ticks_usec()
	var last := t0
	while seg < pts.size() - 1:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var delta := (now - last) / 1e6
		last = now
		worst = maxf(worst, delta)
		frames += 1
		var target: Vector2 = pts[seg + 1] * o
		pos = pos.move_toward(target, speed * delta)
		if pos == target:
			seg += 1
		session.stroke_to(pos)
		var a := Time.get_ticks_usec()
		session.process_stroke()
		var b := Time.get_ticks_usec()
		world_view._process(0.0)
		view_us += Time.get_ticks_usec() - b
		brush_us += b - a
		max_pending = maxi(max_pending, session._brush.pending())
	var pending := session._brush.pending()
	var e := Time.get_ticks_usec()
	session.end_stroke()
	var end_ms := (Time.get_ticks_usec() - e) / 1000.0
	print("bench d=%d v=%d mode=%d : %d images en %.2f s, moy %.1f ms, pire %.1f ms, pinceau %.1f ms/img, vue %.1f ms/img, file max %d, reste %d, fin %.0f ms, %.1f blocs redessinés/img" % [
		diameter, speed, mode, frames, (Time.get_ticks_usec() - t0) / 1e6, (Time.get_ticks_usec() - t0) / 1000.0 / frames,
		worst * 1000.0, brush_us / 1000.0 / frames, view_us / 1000.0 / frames, max_pending, pending, end_ms, float(world_view.refresh_count - refreshes0) / frames])


func _handle_screenshot_arg() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.is_debug_build() and "--check-composite" in args:
		await _check_composite()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-layers" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_layers()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-details" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_details()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-brume" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_brume()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-iles" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_iles()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-decor" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_decor()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-races" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_races()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-interface" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_interface()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-adventurers" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_adventurers()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-traces" in args:
		await get_tree().create_timer(1.0).timeout
		await _bench_traces()
		get_tree().quit()
		return
	if OS.is_debug_build() and "--bench-stroke" in args:
		await get_tree().create_timer(1.0).timeout
		for d in [96.0, 512.0]:
			for v in [8000.0, 40000.0]:
				await _bench_stroke(d, v, GroundBrush.Mode.PAINT)
				session.undo()
		await _bench_stroke(512.0, 8000.0, GroundBrush.Mode.SMOOTH)
		get_tree().quit()
		return
	if "--unlock-all" in args:
		session.execute(UnlockAllCommand.new(session.world))
		camera.frame_rect(session.world.world_rect())
	if OS.is_debug_build() and "--demo-paint" in args:
		_demo_paint()
	if OS.is_debug_build() and "--demo-grounds" in args:
		_demo_grounds()
	if OS.is_debug_build() and "--demo-details" in args:
		_demo_details()
	if OS.is_debug_build() and "--demo-decor" in args:
		_demo_decor()
	if OS.is_debug_build() and "--demo-races" in args:
		_demo_races()
	if OS.is_debug_build() and "--demo-layers" in args:
		_demo_layers()
	if OS.is_debug_build() and "--demo-adventurers" in args:
		_demo_adventurers()
	if OS.is_debug_build() and "--demo-water" in args:
		_demo_water()
	if OS.is_debug_build() and "--demo-trails" in args:
		_demo_trails()
	if OS.is_debug_build() and "--demo-brume" in args:
		_demo_brume()
	if OS.is_debug_build() and "--demo-iles" in args:
		session.world.sim.settings.opening_count = 8
		session.world.sim.clock.minutes = GameClock.OPENING
	for arg in args:
		if arg.begins_with("--pick-water=") and OS.is_debug_build():
			var at := arg.trim_prefix("--pick-water=").split(",")
			if at.size() == 2:
				_ui._set_tool(EditorUI.Tool.WATER)
				_ui.water_panel().modes.get_button(1).button_pressed = true
				_ui.water_panel().mode_changed.emit()
				_ui._water_press(Vector2(at[0].to_float(), at[1].to_float()))
	for arg in args:
		if arg.begins_with("--advance-sim=") and OS.is_debug_build(): # debug: runs the adventurers ahead
			for i in int(arg.trim_prefix("--advance-sim=").to_float() * 2.0):
				session.step_simulation(0.5)
	for arg in args:
		if arg.begins_with("--focus="): # --focus=x,y,zoom (world units, zoom factor)
			var p := arg.trim_prefix("--focus=").split(",")
			if p.size() == 3:
				camera.position = Vector2(p[0].to_float(), p[1].to_float())
				camera.zoom = Vector2.ONE * p[2].to_float()
	for arg in args:
		if arg.begins_with("--screenshot="):
			var path := arg.trim_prefix("--screenshot=")
			await get_tree().create_timer(3.0).timeout
			print("i/s : %d" % Engine.get_frames_per_second())
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(path)
			get_tree().quit()


## Debug: 3 layers on 4 chunks (grounds, opacities, a hidden layer, details), combined on the GPU, read back
## and compared with LayerMath.composite (ADR-0013).
func _check_composite() -> void:
	var w := session.world
	var coords: Array[Vector2i] = [Vector2i(6, 6), Vector2i(7, 6), Vector2i(6, 7), Vector2i(7, 7)]
	var specs := [["terre_battue", 1.0, true], ["herbe", 0.7, true], ["roche", 0.8, false]]
	var layers: Array[LayerData] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for spec in specs:
		var l := LayerData.new(w, w.new_layer_id(), spec[0])
		l.opacity = spec[1]
		l.visible = spec[2]
		for c in coords:
			var ch := l.ensure_chunk(c)
			var s := ch.ensure_slot(spec[0])
			var s2 := ch.ensure_slot("sable_fin")
			var b := ch.read_bytes()
			var det := PackedByteArray()
			det.resize(DetailChunk.BYTES)
			for t in 256 * 256:
				var x := t % 256
				var y := t / 256
				var v := clampi(int(127.5 + 127.5 * sin((x + c.x * 256) * 0.031 + spec[1] * 5.0) * cos((y + c.y * 256) * 0.027)), 0, 255)
				var v2 := mini(rng.randi_range(0, 40), 255 - v)
				b[0][t * 4] = 255 - v - v2
				b[s / 4][t * 4 + s % 4] = v
				b[s2 / 4][t * 4 + s2 % 4] = v2
				det[t * 4 + 1] = DetailMath.encode(rng.randi_range(0, 127), rng.randf() < 0.5)
			ch.write_bytes(b)
			if spec[0] == "herbe":
				l.set_details(c, DetailChunk.from_bytes(PackedStringArray(["petites_herbes", "fleurs"]), det))
		layers.append(l)
	w.set_stack(layers, [] as Array[LayerFolder])
	for i in 10:
		await RenderingServer.frame_post_draw
	var worst := 0
	var worst_at := Vector2i.ZERO
	for c in coords:
		var got := world_view._compositor.result_texture(c).get_image()
		got.convert(Image.FORMAT_RGBA8)
		var data := got.get_data()
		var gpu_palette := world_view._compositor.result_palette(c)
		var ref := LayerMath.composite(w, c)
		var ref_palette: PackedStringArray = ref["palette"]
		var ref_bytes: Array = ref["bytes"]
		var ref_det: PackedByteArray = ref["details"]
		for t in range(0, 256 * 256, 7):
			var x := t % 256 + 1
			var y := t / 256 + 1
			for j in ref_palette.size():
				var g := gpu_palette.find(ref_palette[j])
				var expected: int = ref_bytes[j / 4][t * 4 + j % 4]
				var v := 0 if g < 0 else data[((g / 4 * 258 + y) * 258 + x) * 4 + g % 4]
				if absi(v - expected) > worst:
					worst = absi(v - expected)
					worst_at = c
			var gpu_det := world_view._compositor.result_detail_palette(c)
			var ref_det_palette: PackedStringArray = ref["detail_palette"]
			for j in ref_det_palette.size():
				var g := gpu_det.find(ref_det_palette[j])
				var v := 0 if g < 0 else data[(((2 + g / 4) * 258 + y) * 258 + x) * 4 + g % 4]
				var d := absi(v - ref_det[DetailMath.index(t, j)])
				if d > worst:
					worst = d
					worst_at = c
	if worst <= 2:
		print("composite OK (écart max %d)" % worst)
	else:
		print("composite KO (écart max %d au bloc (%d, %d))" % [worst, worst_at.x, worst_at.y])


## Debug: the scene of the layers mockup. « Terrain » in grass, « Chemins » with a dirt path, « Fleurs » with
## sprigs, flowers and pebbles in their natural patches, plus a band in regular distribution.
func _demo_layers() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	session.add_layer("Terrain")
	_demo_fill(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe"), Vector2(6.5, 6.5) * o)
	session.add_layer("Chemins")
	for pass_i in 3:
		session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "terre_battue", 150.0, 0.45, 0.9))
		for p in [Vector2(6.1, 7.3), Vector2(6.6, 7.05), Vector2(7.0, 7.2), Vector2(7.4, 7.0), Vector2(7.9, 6.6), Vector2(8.4, 6.5)]:
			session.stroke_to(p * o + Vector2(pass_i * 9.0, pass_i * -6.0))
		session.end_stroke()
	session.add_layer("Fleurs")
	var nat := BrushSettings.of(GroundBrush.Mode.PAINT, "", 96.0, 0.3, 0.8)
	nat.detail_ids = PackedStringArray(["petites_herbes", "fleurs", "cailloux"])
	_demo_fill(nat, Vector2(6.5, 6.5) * o)
	var band := BrushSettings.of(GroundBrush.Mode.PAINT, "", 200.0, 0.8, 1.0)
	band.detail_ids = PackedStringArray(["petites_herbes", "fleurs", "cailloux"])
	band.regular = true
	session.begin_stroke(band)
	session.stroke_to(Vector2(6.2, 7.75) * o)
	session.stroke_to(Vector2(8.8, 7.75) * o)
	session.end_stroke()


## Debug: one patch of each of the 11 painted grounds of palier 1c (ADR-0014), on one layer.
func _demo_grounds() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	session.add_layer("Sols")
	var ids := session.registry.ids()
	ids.remove_at(ids.find(GroundTypeRegistry.DEFAULT_GROUND_ID))
	for i in ids.size():
		var c := Vector2(6.25 * o + (i % 4) * 720.0, 6.3 * o + (i / 4) * 820.0)
		for pass_i in 2:
			session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, ids[i], 520.0, 0.75, 1.0))
			session.stroke_to(c - Vector2(0, 230))
			session.stroke_to(c + Vector2(0, 230))
			session.end_stroke()


## Debug: one patch of each of the 22 detail kinds (ADR-0014), 4 per block, on 6 blocks of different grounds so
## the marks show how each ground receives them. Kinds that follow the stroke are painted along a stroke.
func _demo_details() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var grounds := ["herbe", "terre_battue", "sable_fin", "boue_retournee", "neige_poudreuse", "terre_craquelee"]
	session.add_layer("Sols")
	for b in grounds.size():
		var origin := Vector2(6 + b % 3, 6 + b / 3) * o
		for row in 3:
			session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, grounds[b], 512.0, 1.0, 1.0))
			session.stroke_to(origin + Vector2(80, 180 + row * 330))
			session.stroke_to(origin + Vector2(o - 80, 180 + row * 330))
			session.end_stroke()
	session.add_layer("Détails")
	var defs := session.detail_registry.defs()
	for i in defs.size():
		var b := i / 4
		var origin := Vector2(6 + b % 3, 6 + b / 3) * o
		var c := origin + Vector2(256 + (i % 2) * 512, 256 + (i % 4) / 2 * 512)
		var s := BrushSettings.of(GroundBrush.Mode.PAINT, "", 300.0, 0.7, 1.0)
		s.detail_ids = PackedStringArray([defs[i].id])
		session.begin_stroke(s)
		if defs[i].suit_le_trait:
			for k in 9:
				session.stroke_to(c + Vector2(-180 + k * 45, sin(k * 0.6) * 60))
		else:
			session.stroke_to(c + Vector2(-40, 0))
			session.stroke_to(c + Vector2(40, 0))
		session.end_stroke()


## Debug: the decor catalogue in game (ADR-0015 §4): rows of 4 per type (its 3 shapes, then shape 0 recoloured),
## 5 types per row, on grass. Origin: the top-left unlocked chunk.
func _demo_decor() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var top_left := Vector2i(99, 99)
	for c in session.world.unlocked_coords():
		top_left = Vector2i(mini(top_left.x, c.x), mini(top_left.y, c.y))
	var origin := Vector2(top_left) * o
	session.add_layer("Sol")
	for row in 4:
		session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 512.0, 1.0, 1.0))
		session.stroke_to(origin + Vector2(80, 200 + row * 512))
		session.stroke_to(origin + Vector2(2 * o - 80, 200 + row * 512))
		session.end_stroke()
	session.add_layer("Décors")
	var defs := session.decor_registry.defs()
	var tints := [Color("#a0522d"), Color("#6a4c8a"), Color("#b8a040"), Color("#40708a")]
	for t in defs.size():
		var cell := origin + Vector2(70 + (t % 5) * 300, 90 + (t / 5) * 150)
		for k in 4:
			var it := DecorItem.new()
			it.type_id = defs[t].id
			it.forme = k % 3
			if k == 3:
				it.naturelle = false
				it.couleur = tints[t % tints.size()]
			session.place_decor(it, cell + Vector2(k * 70, 0))


## Debug: a crowd of each example race around the centre of the unlocked area, and above them a row of single
## individuals: the 4 directions of each of the 4 races. Prints where to look.
func _demo_races() -> void:
	var r := _unlocked_rect(session.world)
	var c := r.get_center()
	var ids := session.world.races.map(func(x: RaceDef): return x.id)
	for i in mini(4, ids.size()):
		world_view.place_mannequin(c + Vector2((i % 2) * 520 - 260, (i / 2) * 460 - 120), ids[i], true)
	var row := c + Vector2(-240, -520)
	for i in mini(4, ids.size()):
		for d in 4:
			world_view._mannequins.add(row + Vector2(d * 34 + i * 150, 0), ids[i], 1, d)
	world_view.character_view().set_groups(world_view._mannequins.groups)
	print("demo-races : foules autour de %s, rangée en %s" % [c, row])


## Debug: 500 then 2000 individuals of the example races, in groups of 1 to 3, walking, all on screen: in place (the
## shader alone), then moving (every foot each frame, the view rebuilt each frame), at 100 % and zoomed out.
func _bench_races() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var view := world_view.character_view()
	var screen := get_viewport().get_visible_rect().size
	for i in 5:
		await RenderingServer.frame_post_draw
	print("bench-races mémoire vidéo au départ (atlas compris) : %.1f Mo, textures %.1f Mo" % [
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	var ids := session.world.races.map(func(x: RaceDef): return x.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for total: int in [500, 2000]:
		for zoom: float in [1.0, 0.25]:
			var area := Rect2(Vector2(20, 40), (screen - Vector2(40, 60))) # on screen, in screen pixels
			var groups: Array[CharacterGroup] = []
			var placed := 0
			var id := 1
			while placed < total:
				var n := mini(total - placed, rng.randi_range(1, 3))
				var members := []
				var race: int = ids[rng.randi() % ids.size()]
				for k in n:
					members.append(Vector2i(race, rng.randi()))
				var foot := (area.position + Vector2(rng.randf(), rng.randf()) * area.size) / zoom
				groups.append(CharacterGroup.make(id, foot, rng.randi() % 4, members, CharacterModel.Anim.MARCHE))
				id += 1
				placed += n
			camera.zoom = Vector2.ONE * zoom
			camera.position = screen / 2.0 / zoom
			var t0 := Time.get_ticks_usec()
			view.set_groups(groups)
			view._flush()
			var flush_ms := (Time.get_ticks_usec() - t0) / 1000.0
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var still := await _bench_fps(2.0)
			# Moving: every foot moves each frame, so the view rebuilds each frame.
			var t_move := Time.get_ticks_usec()
			var frames := 0
			var last := t_move
			var worst := 0.0
			var rebuild_us := 0
			while Time.get_ticks_usec() - t_move < 2e6:
				for g in groups:
					g.foot.x += 0.5 / zoom
				var tb := Time.get_ticks_usec()
				view.mark_dirty()
				view._flush()
				rebuild_us += Time.get_ticks_usec() - tb
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				worst = maxf(worst, (now - last) / 1000.0)
				last = now
				frames += 1
			var moving := frames / ((Time.get_ticks_usec() - t_move) / 1e6)
			print("bench-races %d individus à %d %% : %d instances, reconstruction %.1f ms ; en place %.0f i/s (pire %.1f ms) ; en déplacement %.0f i/s (pire %.1f ms, reconstruction %.1f ms/img) ; mémoire vidéo %.1f Mo" % [
				total, roundi(zoom * 100.0), view.body_instances().size() + view.mark_instances().size(), flush_ms,
				still[0], still[1], moving, worst, rebuild_us / 1000.0 / frames,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	view.set_groups([] as Array[CharacterGroup])


# --- Adventurers (ADR-0017 §7) ---------------------------------------------------

## Debug: a ring of forest around the arrival point (a clearing in the middle), 12 adventurers from 18:00 on the
## first day; the camera follows the first one who connects, with its sheet open.
## Debug: the water mockup (ADR-0020): a winding river into a lake, a road over a stone bridge, a footpath over a
## plank bridge, a few trees, on grass.
func _demo_water() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var top_left := Vector2i(99, 99)
	for c in session.world.unlocked_coords():
		top_left = Vector2i(mini(top_left.x, c.x), mini(top_left.y, c.y))
	var g := Vector2(top_left) * o
	session.add_layer("Sol")
	for row in 9:
		session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 512.0, 1.0, 1.0))
		session.stroke_to(g + Vector2(80, 150 + row * 340))
		session.stroke_to(g + Vector2(3 * o - 80, 150 + row * 340))
		session.end_stroke()
	session.add_layer("Eau et chemins")
	var river_layer := session.active_layer_id
	var river := session.new_trace("riviere", g + Vector2(200, 700))
	for p in [Vector2(900, 1000), Vector2(1500, 900), Vector2(2000, 1300), Vector2(2250, 1900)]:
		session.add_trace_point(river, g + p)
	_dig([g + Vector2(2250, 2000), g + Vector2(2450, 2150), g + Vector2(2300, 2350)], 560)
	var road := session.new_trace("route", g + Vector2(1200, 300))
	for p in [Vector2(1300, 1000), Vector2(1150, 1700), Vector2(1400, 2600)]:
		session.add_trace_point(road, g + p)
	var path := session.new_trace("sentier", g + Vector2(2700, 700))
	for p in [Vector2(2000, 1000), Vector2(1700, 1500), Vector2(1165, 1760)]:
		session.add_trace_point(path, g + p)
	session.add_layer("Arbres")
	var trees := DecorSettings.of(PackedStringArray(["chene", "bouleau", "sapin", "buisson"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 160:
		var p := g + Vector2(rng.randf_range(100, 3 * o - 100), rng.randf_range(100, 3 * o - 100))
		session.place_decor(session.next_decor(trees), p)
	camera.position = g + Vector2(1350, 1150)
	camera.zoom = Vector2.ONE * 0.75
	# The river layer active and the river chosen, its third point too: --tool=11 (Rivière) shows its handles.
	session.set_active_layer(river_layer)
	session.select_trace(river)
	_ui.choose_trace_point(2)


## Debug: natural trails (ADR-0020 §6): grass around the arrival point, four spots worth a walk (a forest, rocks,
## bushes, a pond), 12 adventurers from 18:00. Run it ahead with --advance-sim to see the trails form;
## --wear-heat shows the wear in colours.
func _demo_trails() -> void:
	var centre := Vector2.ONE * (WorldData.MAX_CHUNKS / 2.0) * WorldData.CHUNK_SIZE
	session.add_layer("Sol")
	for row in 12:
		session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 512.0, 1.0, 1.0))
		session.stroke_to(centre + Vector2(-1950, -1900 + row * 340))
		session.stroke_to(centre + Vector2(1950, -1900 + row * 340))
		session.end_stroke()
	session.add_layer("Coins")
	session.decor_seed(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var spots := [[Vector2(900, -700), ["chene", "bouleau", "sapin"]], [Vector2(-950, -500), ["rocher", "rocher_moussu"]],
			[Vector2(-700, 850), ["buisson"]], [Vector2(950, 800), ["sapin", "pin"]]]
	for spot in spots:
		var kinds := DecorSettings.of(PackedStringArray(spot[1]))
		for i in 26:
			var p: Vector2 = centre + spot[0] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60, 330)
			session.place_decor(session.next_decor(kinds), p)
	_dig([centre + Vector2(150, 1350)], 420)
	var sim := session.world.sim
	sim.settings.opening_count = 12
	sim.clock.minutes = GameClock.OPENING
	_simulate = true
	if "--wear-heat" in OS.get_cmdline_user_args():
		world_view.wear.show_heat = true
	camera.position = centre
	camera.zoom = Vector2.ONE * 0.45


## Digs a lake through the points, deep whatever the speed of the machine.
func _dig(points: Array, size: float) -> void:
	session.begin_dig(size, 2)
	for p in points:
		session.dig_to(p)
		for i in 10:
			session.hold_stroke(0.1)
	session.end_dig()


func _demo_adventurers() -> void:
	var centre := Vector2.ONE * (WorldData.MAX_CHUNKS / 2.0) * WorldData.CHUNK_SIZE
	session.decor_seed(7)
	session.set_active_layer(session.add_layer("Forêt"))
	var forest := DecorSettings.of(PackedStringArray(["chene", "bouleau", "sapin", "buisson", "rocher"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var y := -1100.0
	while y <= 1100.0:
		var x := -1100.0
		while x <= 1100.0:
			var p := Vector2(x, y) + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-30.0, 30.0))
			if p.length() > 380.0 and p.length() < 1100.0 and rng.randf() < 0.75:
				session.place_decor(session.next_decor(forest), centre + p)
			x += 90.0
		y += 90.0
	var sim := session.world.sim
	sim.settings.opening_count = 12
	sim.clock.minutes = GameClock.OPENING
	session.simulation.connected.connect(func(id: int):
		_ui.open_sheet(id)
		_ui.sheet().locate_pressed.emit(id), CONNECT_ONE_SHOT)
	camera.position = centre
	camera.zoom = Vector2.ONE


## Debug: a band of forest along the edge of the unlocked terrain, some of it overflowing onto the locked chunks,
## 8 adventurers from 18:00 on the first day, the camera on the top-left corner (ADR-0021 §7).
func _demo_brume() -> void:
	var w := session.world
	session.decor_seed(11)
	session.set_active_layer(session.add_layer("Lisière"))
	var forest := DecorSettings.of(PackedStringArray(["chene", "bouleau", "sapin", "buisson", "rocher"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var size := float(WorldData.CHUNK_SIZE)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for c in w.unlocked_coords():
		lo = lo.min(Vector2(c) * size)
		hi = hi.max(Vector2(c + Vector2i.ONE) * size)
	var y := lo.y + 40.0
	while y < hi.y:
		var x := lo.x + 40.0
		while x < hi.x:
			var p := Vector2(x, y) + Vector2(rng.randf_range(-35.0, 35.0), rng.randf_range(-35.0, 35.0))
			var edge := minf(minf(p.x - lo.x, hi.x - p.x), minf(p.y - lo.y, hi.y - p.y))
			if edge < 520.0 and rng.randf() < 0.7 - edge / 1000.0:
				session.place_decor(session.next_decor(forest), p)
			x += 95.0
		y += 95.0
	var sim := w.sim
	sim.settings.opening_count = 8
	sim.clock.minutes = GameClock.OPENING
	camera.position = lo + Vector2(700, 450)
	camera.zoom = Vector2.ONE * 0.6


## Debug: 16 blocks of sea on screen with the water and without, then the cost of the height brush and of the search
## of the water bodies (ADR-0022 §10).
func _bench_iles() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_simulate = false
	var o := float(WorldData.CHUNK_SIZE)
	session.new_world("bench", "1", WorldSession.Template.VIERGE)
	for y in 4:
		for x in 4:
			if not session.world.is_unlocked(Vector2i(6 + x, 6 + y)):
				session.execute(UnlockChunkCommand.new(session.world, Vector2i(6 + x, 6 + y)))
	camera.position = Vector2(8, 8) * o
	camera.zoom = Vector2.ONE * CameraMath.ZOOM_MIN
	var res := {}
	for on: bool in [true, false]:
		world_view.water.visible = on
		await _bench_idle()
		res[on] = await _bench_fps(3.0)
	world_view.water.visible = true
	camera.zoom = Vector2.ONE * 0.45
	await _bench_idle()
	var near := await _bench_fps(3.0)
	print("bench-iles 16 blocs de mer, dézoom maximum : avec l'eau %.0f i/s (pire %.1f ms), sans %.0f i/s (pire %.1f ms) ; l'eau plein écran à 45 %% : %.0f i/s (pire %.1f ms)" % [
		res[true][0], res[true][1], res[false][0], res[false][1], near[0], near[1]])
	session.set_active_layer(session.add_layer("Sol"))
	session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", GroundBrush.MAX_DIAMETER, 0.3, 0.9))
	session.stroke_to(Vector2(7.5, 7.5) * o)
	var steps: Array[float] = []
	for i in 60:
		await get_tree().process_frame
		var t := Time.get_ticks_usec()
		session.stroke_to(Vector2(7.5, 7.5) * o + Vector2(i * 16.0, i * 10.0))
		session.hold_stroke(1.0 / 60.0)
		steps.append((Time.get_ticks_usec() - t) / 1000.0)
	var t1 := Time.get_ticks_usec()
	session.end_stroke()
	var end_ms := (Time.get_ticks_usec() - t1) / 1000.0
	t1 = Time.get_ticks_usec()
	var bodies := WaterBodies.new()
	bodies.bind(session.world, session.water_catalog)
	bodies.refresh()
	var all_ms := (Time.get_ticks_usec() - t1) / 1000.0
	print("bench-iles pinceau de hauteur %d : pas moyen %.1f ms, pire %.1f ms, fin du coup %.0f ms ; étendues de 16 blocs %.0f ms" % [
		int(GroundBrush.MAX_DIAMETER), steps.reduce(func(a, b): return a + b) / steps.size(), steps.max(), end_ms, all_ms])


## Debug: frames per second at the maximum zoom out (12.5 %) with the border shaders on, then off, with a dense
## forest on the 4 × 4 starting blocks, then with the 256 blocks unlocked (ADR-0021 §7).
func _bench_brume() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var o := float(WorldData.CHUNK_SIZE)
	session.decor_seed(1)
	for y in 4:
		for x in 4:
			var c := Vector2i(6 + x, 6 + y)
			if not session.world.is_unlocked(c):
				session.execute(UnlockChunkCommand.new(session.world, c))
	var area := Rect2(Vector2(6, 6) * o, Vector2(4, 4) * o)
	session.set_active_layer(session.add_layer("Forêt"))
	var forest := DecorSettings.of(PackedStringArray(["chene", "bouleau", "sapin", "buisson", "rocher"]))
	forest.diametre = 512.0
	forest.densite = 1.0
	forest.espacement = 40.0
	session.begin_decor_stroke(forest)
	var row := area.position.y + 180.0
	var k := 0
	while row < area.end.y:
		session.decor_stroke_to(Vector2(area.position.x + 180.0 if k % 2 == 0 else area.end.x - 180.0, row))
		session.decor_stroke_to(Vector2(area.end.x - 180.0 if k % 2 == 0 else area.position.x + 180.0, row))
		row += 360.0
		k += 1
	session.end_decor_stroke()
	camera.position = session.world.world_rect().get_center()
	camera.zoom = Vector2.ONE * CameraMath.ZOOM_MIN
	for blocks: int in [16, 256]:
		if blocks == 256:
			for y in WorldData.MAX_CHUNKS:
				for x in WorldData.MAX_CHUNKS:
					if not session.world.is_unlocked(Vector2i(x, y)):
						session.world.unlock_chunk(Vector2i(x, y))
		var res := {}
		for on: bool in [true, false]:
			world_view.set_border_enabled(on)
			await _bench_idle()
			res[on] = await _bench_fps(3.0)
		world_view.set_border_enabled(true)
		print("bench-brume %d blocs, dézoom maximum : avec la bordure %.0f i/s (pire %.1f ms), sans %.0f i/s (pire %.1f ms), perte %.1f %%" % [
			blocks, res[true][0], res[true][1], res[false][0], res[false][1], (1.0 - res[true][0] / res[false][0]) * 100.0])


## Debug: 12 then 300 adventurers online in a dense forest on the 4 × 4 starting blocks, at 100 % and zoomed out to
## the 4 blocks: frames per second (worst frame) with the simulation stepping, then on the side the ms of
## Simulation.step, of the view rebuild (groups, CharacterView._flush with its occluders) and of OcclusionPlanner.plan.
## ADR-0020 measures: 50 traces (25 rivers, 25 paths) on 4 × 4 blocks; one handle dragged over 60 steps (the session,
## then the water and paths views redrawn); A* paths between random places; 300 adventurers walking for 3 s.
func _bench_traces() -> void:
	_simulate = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var o := float(WorldData.CHUNK_SIZE)
	var area := Rect2(Vector2(6, 6) * o, Vector2(4, 4) * o)
	for y in 4:
		for x in 4:
			var c := Vector2i(6 + x, 6 + y)
			if not session.world.is_unlocked(c):
				session.execute(UnlockChunkCommand.new(session.world, c))
	session.set_active_layer(session.add_layer("Eau et chemins"))
	session.clear_decor = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids: Array[int] = []
	for i in 50:
		var type := "riviere" if i % 2 == 0 else ("route" if i % 4 == 1 else "sentier")
		var p := area.position + Vector2(rng.randf_range(200, area.size.x - 200), rng.randf_range(200, area.size.y - 200))
		var id := session.new_trace(type, p)
		for k in 4:
			p = (p + Vector2.from_angle(rng.randf() * TAU) * 400.0).clamp(area.position + Vector2.ONE * 100.0,
					area.end - Vector2.ONE * 100.0)
			session.add_trace_point(id, p)
		ids.append(id)
	world_view.water.flush()
	world_view.paths.flush()
	camera.position = area.get_center()
	camera.zoom = Vector2.ONE * 0.5
	await _bench_idle()
	# A handle dragged: the session's part, then the views'.
	var river: Trace = session.active_layer().traces.get_trace(ids[0])
	var start: Vector2 = river.points[2].pos
	session.begin_trace_drag(ids[0], 2, TraceDrag.POINT)
	var sess_us := 0
	var view_us := 0
	var paths_us := 0
	var worst_view := 0.0
	var chunks := 0
	for i in 60:
		var s0 := Time.get_ticks_usec()
		session.trace_drag_to(start + Vector2(cos(i * 0.2), sin(i * 0.2)) * 160.0)
		var s1 := Time.get_ticks_usec()
		world_view.water.flush()
		chunks += world_view.water.last_rastered.size()
		var s2 := Time.get_ticks_usec()
		world_view.paths.flush()
		paths_us += Time.get_ticks_usec() - s2
		sess_us += s1 - s0
		view_us += s2 - s1
		worst_view = maxf(worst_view, (s2 - s1) / 1000.0)
	var e0 := Time.get_ticks_usec()
	session.end_trace_drag()
	var end_ms := (Time.get_ticks_usec() - e0) / 1000.0
	print("bench-traces glisser un point (50 tracés) : session %.2f ms/pas ; eau %.2f ms/pas (pire %.1f ms, %.1f blocs) ; chemins %.2f ms/pas ; fin du glisser %.1f ms" % [
		sess_us / 1000.0 / 60.0, view_us / 1000.0 / 60.0, worst_view, chunks / 60.0, paths_us / 1000.0 / 60.0, end_ms])
	# A* among the traces.
	var state := session.world.sim
	state.settings.debug_override_count = 300
	session.step_simulation(0.016)
	var nav: NavGrid = session.simulation._nav
	var a0 := Time.get_ticks_usec()
	var found := 0
	for i in 200:
		var a := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
		var b := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
		if not nav.find_path(nav.nearest_free(a), nav.nearest_free(b)).is_empty():
			found += 1
	print("bench-traces A* : %.2f ms par chemin (%d trouvés sur 200, à travers 4 × 4 blocs)" % [
		(Time.get_ticks_usec() - a0) / 1000.0 / 200.0, found])
	# 300 adventurers walking among the traces.
	session.simulation.debug_connect_all()
	await _bench_idle()
	var t0 := Time.get_ticks_usec()
	var last := t0
	var frames := 0
	var worst := 0.0
	var sim_us := 0
	while Time.get_ticks_usec() - t0 < 3e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		var s0 := Time.get_ticks_usec()
		session.step_simulation((now - last) / 1e6)
		sim_us += Time.get_ticks_usec() - s0
		last = now
		frames += 1
	print("bench-traces %d en ligne parmi 50 tracés : %.0f i/s (pire %.1f ms) ; simulation %.2f ms/img" % [
		state.online().size(), frames / ((Time.get_ticks_usec() - t0) / 1e6), worst, sim_us / 1000.0 / maxf(frames, 1)])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func _bench_adventurers() -> void:
	_simulate = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var o := float(WorldData.CHUNK_SIZE)
	var area := Rect2(Vector2(6, 6) * o, Vector2(4, 4) * o)
	for y in 4:
		for x in 4:
			var c := Vector2i(6 + x, 6 + y)
			if not session.world.is_unlocked(c):
				session.execute(UnlockChunkCommand.new(session.world, c))
	session.decor_seed(1)
	session.set_active_layer(session.add_layer("Forêt"))
	var forest := DecorSettings.of(PackedStringArray(["chene", "bouleau", "sapin", "buisson", "rocher"]))
	forest.diametre = 512.0
	forest.densite = 1.0
	forest.espacement = 40.0
	session.begin_decor_stroke(forest)
	var row := area.position.y + 180.0
	var k := 0
	while row < area.end.y:
		session.decor_stroke_to(Vector2(area.position.x + 180.0 if k % 2 == 0 else area.end.x - 180.0, row))
		session.decor_stroke_to(Vector2(area.end.x - 180.0 if k % 2 == 0 else area.position.x + 180.0, row))
		row += 360.0
		k += 1
	session.end_decor_stroke()
	var decor := 0
	for l in session.world.layers:
		decor += l.decor.count()
	var view := world_view.character_view()
	var screen := get_viewport().get_visible_rect().size
	var state := session.world.sim
	for total: int in [12, 300]:
		state.adventurers.clear()
		state.opened = false
		state.settings.debug_override_count = total
		session.step_simulation(0.016)
		session.simulation.debug_connect_all()
		for zoom: float in [1.0, screen.y / area.size.y]:
			camera.position = area.get_center()
			camera.zoom = Vector2.ONE * zoom
			await _bench_idle()
			var t0 := Time.get_ticks_usec()
			var last := t0
			var frames := 0
			var worst := 0.0
			var sim_us := 0
			while Time.get_ticks_usec() - t0 < 3e6:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				worst = maxf(worst, (now - last) / 1000.0)
				var s0 := Time.get_ticks_usec()
				session.step_simulation((now - last) / 1e6)
				sim_us += Time.get_ticks_usec() - s0
				last = now
				frames += 1
			var fps := frames / ((Time.get_ticks_usec() - t0) / 1e6)
			var v0 := Time.get_ticks_usec()
			for i in 20:
				world_view._adventurer_groups = world_view.adventurers.build_groups()
				world_view._refresh_groups()
				view._flush()
			var view_ms := (Time.get_ticks_usec() - v0) / 1000.0 / 20.0
			var p0 := Time.get_ticks_usec()
			for i in 20:
				OcclusionPlanner.plan(view._bodies_info, view._decor_view, session.world)
			var plan_ms := (Time.get_ticks_usec() - p0) / 1000.0 / 20.0
			print("bench-adventurers %d inscrits, %d en ligne, %d décors, à %d %% : %.0f i/s (pire %.1f ms) ; simulation %.2f ms/img ; vue %.2f ms (dont occultants %.2f ms, %d tronçons)" % [
				total, state.online().size(), decor, roundi(zoom * 100.0), fps, worst, sim_us / 1000.0 / maxf(frames, 1),
				view_ms, plan_ms, view._segments.size()])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)



## Frame time (CPU and GPU) of the map with 12 adventurers, alone, then under five glass panels (rail, settings,
## layers, dock, clock) without and with blur (ADR-0019 §1: the blur stays only if it costs at most +1 ms).
func _bench_interface() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_ui.visible = false
	var state := session.world.sim
	state.settings.debug_override_count = 12
	session.step_simulation(0.016)
	session.simulation.debug_connect_all()
	var screen := get_viewport().get_visible_rect().size
	var rects := [Rect2(12, 80, 56, 520), Rect2(76, 80, 260, 420), Rect2(screen.x - 292, 80, 280, 460),
			Rect2(screen.x / 2 - 150, screen.y - 76, 300, 56), Rect2(screen.x / 2 - 110, 12, 220, 40)]
	for mode in ["carte seule", "verre sans flou", "verre avec flou"]:
		var layer := CanvasLayer.new()
		add_child(layer)
		if mode != "carte seule":
			GlassPanel.blur_enabled = mode == "verre avec flou"
			for r: Rect2 in rects:
				var p := GlassPanel.new()
				p.position = r.position
				p.size = r.size
				layer.add_child(p)
		await _bench_idle()
		for i in 30:
			await RenderingServer.frame_post_draw
		var t0 := Time.get_ticks_usec()
		var frames := 0
		var gpu := 0.0
		var cpu := 0.0
		while Time.get_ticks_usec() - t0 < 4e6:
			await RenderingServer.frame_post_draw
			session.step_simulation(0.016)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			frames += 1
		var wall := (Time.get_ticks_usec() - t0) / 1000.0 / frames
		print("bench-interface %s : %.2f ms/img (rendu CPU %.2f ms, GPU %.2f ms) sur %d images" % [
				mode, wall, cpu / frames, gpu / frames, frames])
		layer.free()
	GlassPanel.blur_enabled = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func _demo_fill(settings: BrushSettings, pos: Vector2) -> void:
	session.start_fill(pos, settings, 0.5)
	while not session.process_fill(1_000_000):
		pass


# --- Ground and detail measures (ADR-0014 §8) -----------------------------------

## Debug: frames per second at 300 % (vsync off) on a block of each ground, then on the worst case (4 grounds
## mixed, 8 detail kinds of which 3 follow the stroke), then the biggest brush painting steps.
func _bench_details() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var ids := session.registry.ids()
	ids.remove_at(ids.find(GroundTypeRegistry.DEFAULT_GROUND_ID))
	session.add_layer("Sols")
	for i in ids.size():
		var origin := Vector2(6 + i % 4, 6 + i / 4) * o
		for row in 3:
			session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, ids[i], 512.0, 1.0, 1.0))
			session.stroke_to(origin + Vector2(60, 170 + row * 340))
			session.stroke_to(origin + Vector2(o - 60, 170 + row * 340))
			session.end_stroke()
	camera.zoom = Vector2.ONE * 3.0
	var line := ""
	for i in ids.size():
		camera.position = (Vector2(6 + i % 4, 6 + i / 4) + Vector2(0.5, 0.5)) * o
		await _bench_idle()
		var r := await _bench_fps(1.0)
		line += "%s %.0f, " % [ids[i], r[0]]
	print("bench-details sols au zoom 300 %% (i/s) : %s" % line)
	# Worst case in block (9, 8): 4 grounds mixed, 8 detail kinds, 3 of them following the stroke.
	var c := Vector2(9.5, 8.5) * o
	session.add_layer("Pire cas")
	session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "herbe", 512.0, 1.0, 1.0))
	session.stroke_to(c)
	session.end_stroke()
	for g in [["terre_battue", Vector2(-1, -1)], ["boue_retournee", Vector2(1, -1)], ["neige_poudreuse", Vector2(0, 1)]]:
		session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, g[0], 512.0, 0.0, 0.5))
		session.stroke_to(c + g[1] * 120.0)
		session.stroke_to(c + g[1] * 40.0)
		session.end_stroke()
	for kinds in [["pas", "sabots", "ornieres", "flaques"], ["petites_herbes", "fleurs", "cailloux", "feuilles"]]:
		var b := BrushSettings.of(GroundBrush.Mode.PAINT, "", 512.0, 1.0, 1.0)
		b.detail_ids = PackedStringArray(kinds)
		session.begin_stroke(b)
		for k in 9:
			session.stroke_to(c + Vector2(-400 + k * 100, sin(k * 0.8) * 60))
		session.end_stroke()
	camera.position = c
	await _bench_idle()
	var worst := await _bench_fps(3.0)
	print("bench-details pire cas au zoom 300 %% : %.0f i/s (pire image %.1f ms), palette de détails %s" % [
		worst[0], worst[1], str(world_view._compositor.result_detail_palette(Vector2i(9, 8)))])
	camera.zoom = Vector2.ONE * 0.5
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	await _bench_stroke(512.0, 8000.0, GroundBrush.Mode.PAINT, [Vector2(6.1, 6.1), Vector2(9.9, 6.4),
			Vector2(6.2, 7.6), Vector2(9.8, 8.2), Vector2(6.3, 9.8)], PackedStringArray(["pas"]))
	await _bench_stroke(512.0, 8000.0, GroundBrush.Mode.PAINT, [Vector2(6.1, 6.1), Vector2(9.9, 6.4),
			Vector2(6.2, 7.6), Vector2(9.8, 8.2), Vector2(6.3, 9.8)], PackedStringArray(["cailloux"]))
	await _bench_stroke(512.0, 8000.0, GroundBrush.Mode.PAINT)




# --- Decor measures (ADR-0015, task 12) -----------------------------------------

## Debug: a dense forest (density 1, spacing 40) on the 16 starting blocks, then on 64: frames per second zoomed out
## and at 100 % (vsync off), the time per frame of a decor brush stroke, video memory.
func _bench_decor() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 5:
		await RenderingServer.frame_post_draw
	var vram0 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	print("bench-decor mémoire vidéo au départ (atlas compris) : %.1f Mo, textures %.1f Mo" % [vram0 / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	session.decor_seed(1)
	for side: int in [4, 8]:
		var first: int = 8 - side / 2
		for y in side:
			for x in side:
				var c := Vector2i(first + x, first + y)
				if not session.world.is_unlocked(c):
					session.execute(UnlockChunkCommand.new(session.world, c))
		var area := Rect2(Vector2(first, first) * o, Vector2(side, side) * o)
		session.set_active_layer(session.add_layer("Forêt %d" % (side * side)))
		var t0 := Time.get_ticks_msec()
		var forest := DecorSettings.of(PackedStringArray(["chene", "bouleau", "sapin", "buisson", "rocher"]))
		forest.diametre = 512.0
		forest.densite = 1.0
		forest.espacement = 40.0
		session.begin_decor_stroke(forest)
		var y := area.position.y + 180.0
		var k := 0
		while y < area.end.y:
			session.decor_stroke_to(Vector2(area.position.x + 180.0 if k % 2 == 0 else area.end.x - 180.0, y))
			session.decor_stroke_to(Vector2(area.end.x - 180.0 if k % 2 == 0 else area.position.x + 180.0, y))
			y += 360.0
			k += 1
		session.end_decor_stroke()
		var total := 0
		for l in session.world.layers:
			total += l.decor.count()
		print("bench-decor %d blocs : %d éléments posés en %d ms" % [side * side, total, Time.get_ticks_msec() - t0])
		camera.position = area.get_center()
		camera.zoom = Vector2.ONE * (get_viewport().get_visible_rect().size.y / area.size.y)
		await _bench_idle()
		var far := await _bench_fps(2.0)
		camera.zoom = Vector2.ONE
		await _bench_idle()
		var near := await _bench_fps(2.0)
		print("bench-decor %d blocs : dézoomé (%d %%) %.0f i/s (pire %.1f ms), à 100 %% %.0f i/s (pire %.1f ms), mémoire vidéo %.1f Mo" % [
			side * side, roundi(get_viewport().get_visible_rect().size.y / area.size.y * 100.0), far[0], far[1],
			near[0], near[1], Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	# A stroke of the decor brush at 100 %, 2000 units per second, on a fresh layer above the forests.
	session.set_active_layer(session.add_layer("Trait"))
	var stroke := DecorSettings.of(PackedStringArray(["chene", "buisson"]))
	stroke.diametre = 512.0
	stroke.densite = 1.0
	var start := Vector2(5.2, 8.5) * o
	session.begin_decor_stroke(stroke)
	var last := Time.get_ticks_usec()
	var t_start := last
	var brush_us := 0
	var worst := 0.0
	var frames := 0
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		var p := start + Vector2((now - t_start) / 1e6 * 2000.0, 0.0)
		camera.position = p
		var b0 := Time.get_ticks_usec()
		session.decor_stroke_to(p)
		brush_us += Time.get_ticks_usec() - b0
		frames += 1
		if p.x > 10.8 * o:
			break
	session.end_decor_stroke()
	print("bench-decor trait du pinceau de décor : %.2f ms de pinceau par image, pire image %.1f ms, %d images" % [
		brush_us / 1000.0 / frames, worst, frames])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


# --- Layer measures (ADR-0013, « Mesures ») -------------------------------------

## Debug: the 4 layer scenarios of ADR-0013, one line each, on a blank world each time.
func _bench_layers() -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var grounds := ["herbe", "terre_battue", "roche", "sable_fin", "boue_retournee", "neige_poudreuse"]
	# 4. Memory (first, from a fresh process): 10 full layers on the 16 × 16 chunks, 3 of them with details.
	session.new_world("banc", "1", WorldSession.Template.TERRE)
	session.execute(UnlockAllCommand.new(session.world))
	var full := session.world.unlocked_coords()
	for i in 10:
		await get_tree().process_frame
	var ram0 := OS.get_static_memory_usage()
	var vram0 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var ten: Array[LayerData] = []
	for i in 10:
		ten.append(_bench_layer(grounds[i % grounds.size()], full, i < 3))
	session.world.set_stack(ten, [] as Array[LayerFolder])
	await _bench_idle()
	for i in 5: # releases over the slice budget happen in the next frames
		await RenderingServer.frame_post_draw
	var ram := OS.get_static_memory_usage()
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	print("bench-layers 4 mémoire (10 calques pleins, 3 avec détails dont traces sur 10 %% des blocs) : RAM %.0f Mo (+%.0f), mémoire vidéo %.0f Mo (+%.0f)" % [
		ram / 1048576.0, (ram - ram0) / 1048576.0, vram / 1048576.0, (vram - vram0) / 1048576.0])
	var t10 := await _bench_until_composited(func(): session.set_layer_visible(ten[5].id, false), full)
	print("bench-layers 4b cacher un des 10 calques (tranches libérées à reconstruire) : blocs à l'écran (%d) %.0f ms, toute la carte %.0f ms, tranches %.0f Mo" % [
		t10[2], t10[0], t10[1], world_view._compositor.slice_bytes() / 1048576.0])
	# 1. Painting on top of 20 visible layers covering the 4 × 4 starting chunks.
	session.new_world("banc", "1", WorldSession.Template.TERRE)
	var start := session.world.unlocked_coords()
	var stack: Array[LayerData] = []
	for i in 20:
		stack.append(_bench_layer(grounds[i % grounds.size()], start, i % 3 == 0))
	session.world.set_stack(stack, [] as Array[LayerFolder])
	session.set_active_layer(stack[-1].id)
	await _bench_idle()
	print("bench-layers 1 peinture (20 calques) :")
	await _bench_stroke(512.0, 8000.0, GroundBrush.Mode.PAINT, [Vector2(6.1, 6.1), Vector2(9.9, 6.4),
			Vector2(6.2, 7.6), Vector2(9.8, 8.2), Vector2(6.3, 9.8)], PackedStringArray(["cailloux"]))
	await _bench_stroke(512.0, 8000.0, GroundBrush.Mode.PAINT)
	print("bench-layers 1b peinture le long d'un bord de bloc, sur un calque neuf au-dessus des 20 :")
	session.set_active_layer(session.add_layer("Neuf"))
	await _bench_idle()
	await _bench_stroke(96.0, 4000.0, GroundBrush.Mode.PAINT, [Vector2(6.2, 7.0), Vector2(8.8, 7.0)])
	var tm := Time.get_ticks_msec()
	session.merge_layer_down(stack[-1].id)
	print("bench-layers 5 fusionner vers le bas 2 calques qui se recouvrent sur 16 blocs : %d ms" % (Time.get_ticks_msec() - tm))
	# 2. Hiding then showing a layer covering the 16 × 16 chunks.
	session.new_world("banc", "1", WorldSession.Template.TERRE)
	session.execute(UnlockAllCommand.new(session.world))
	var all := session.world.unlocked_coords()
	var big := _bench_layer("terre_battue", all, true)
	session.world.set_stack([_bench_layer("herbe", all, false), big] as Array[LayerData], [] as Array[LayerFolder])
	camera.frame_rect(_unlocked_rect(session.world).grow(-3.0 * o)) # a usual view: part of the map
	await _bench_idle()
	for v in [false, true]:
		var times := await _bench_until_composited(func(): session.set_layer_visible(big.id, v), all)
		print("bench-layers 2 %s un calque sur 16 × 16 blocs : blocs à l'écran (%d) %.0f ms, toute la carte (%d) %.0f ms" % [
			"montrer" if v else "cacher", times[2], times[0], all.size(), times[1]])
	# 3. Display of the whole map, zoomed out, with 1 then 50 layers (50 on the 4 × 4 centre, 1 everywhere).
	camera.frame_rect(session.world.world_rect())
	session.world.set_stack([_bench_layer("herbe", all, false)] as Array[LayerData], [] as Array[LayerFolder])
	await _bench_idle()
	var one := await _bench_fps(2.0)
	var many: Array[LayerData] = [_bench_layer("herbe", all, false)]
	for i in 49:
		many.append(_bench_layer(grounds[i % grounds.size()], start, i % 3 == 0))
	session.world.set_stack(many, [] as Array[LayerFolder])
	await _bench_idle()
	var fifty := await _bench_fps(2.0)
	print("bench-layers 3 affichage carte entière : 1 calque %.0f i/s (pire %.1f ms), 50 calques %.0f i/s (pire %.1f ms)" % [
		one[0], one[1], fifty[0], fifty[1]])


## A layer covering coords with one ground (86 % covering, the rest transparent), with details or not.
func _bench_layer(ground: String, coords: Array, with_details: bool) -> LayerData:
	var w := session.world
	var l := LayerData.new(w, w.new_layer_id(), "Banc %d" % w.layers.size())
	var det: DetailChunk = null
	if with_details:
		det = DetailChunk.create()
		det.palette = PackedStringArray(["petites_herbes", "fleurs", "cailloux"])
		det.image.fill_rect(Rect2i(0, 0, 256, 256), Color8(DetailMath.encode(60, false), DetailMath.encode(30, false), DetailMath.encode(20, true), 0))
	for c in coords:
		var ch := l.ensure_chunk(c)
		var s := ch.ensure_slot(ground)
		var v := [0, 0, 0, 0]
		v[0] = 35
		v[s] = 220
		var img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
		img.fill(Color8(v[0], v[1], v[2], v[3]))
		var b := ch.read_bytes()
		b[0] = img.get_data()
		ch.write_bytes(b)
		if det != null:
			var dc := det.duplicate_chunk()
			if (c.x * 7 + c.y * 3) % 10 == 0: # stroke trace on about 10 % of the chunks (ADR-0014 §8)
				dc.trace = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
				dc.trace.fill(Color8(0, 140, 200, 255))
			l.set_details(c, dc)
	return l


## Waits until no chunk waits for its render, GPU work included.
func _bench_idle() -> void:
	await RenderingServer.frame_post_draw
	while not world_view._compositor._pending.is_empty():
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


## Runs action, then measures until the on-screen chunks, then all coords, have been composited (GPU frame
## drawn). Returns [on-screen ms, all ms, on-screen chunk count].
func _bench_until_composited(action: Callable, coords: Array) -> Array:
	var done := {}
	var on_done := func(c: Vector2i): done[c] = true
	world_view._compositor.composited.connect(on_done)
	var view: Rect2 = world_view._compositor._view_rect
	var size := float(WorldData.CHUNK_SIZE)
	var on_screen := coords.filter(func(c: Vector2i): return view.intersects(Rect2(Vector2(c) * size, Vector2(size, size))))
	var t0 := Time.get_ticks_usec()
	action.call()
	var t_screen := -1.0
	while true:
		await RenderingServer.frame_post_draw
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if t_screen < 0.0 and on_screen.all(func(c): return done.has(c)):
			t_screen = ms
		if done.size() >= coords.size() or ms > 10000.0:
			world_view._compositor.composited.disconnect(on_done)
			return [t_screen, ms, on_screen.size()]
	return []


## Frames per second and worst frame (ms) over a few seconds.
func _bench_fps(seconds: float) -> Array:
	var t0 := Time.get_ticks_usec()
	var last := t0
	var frames := 0
	var worst := 0.0
	while Time.get_ticks_usec() - t0 < seconds * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	return [frames / ((Time.get_ticks_usec() - t0) / 1e6), worst]
