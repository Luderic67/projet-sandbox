extends Node
## Assembles the session, the world view, the camera and the UI.
## Debug: `-- --screenshot=<path>` saves a screenshot after startup then quits;
## `-- --unlock-all` first unlocks every chunk (like F9) and prints the measured frame rate;
## `-- --bench-stroke` (debug builds) times fast strokes with the big brush, then quits.

var session: WorldSession
var world_view: WorldView
var camera: CameraController


func _ready() -> void:
	session = WorldSession.new()
	world_view = WorldView.new()
	add_child(world_view)
	camera = CameraController.new()
	add_child(camera)
	camera.make_current()
	session.world_replaced.connect(_on_world_replaced)
	session.new_world("Nouveau monde", "")
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := EditorUI.new()
	layer.add_child(ui)
	ui.setup(session, world_view, camera)
	_handle_screenshot_arg()


func _on_world_replaced(world: WorldData) -> void:
	world_view.bind_world(world, session.registry)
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
	_demo_stroke("terre", 300.0, 0.2, 0.7, [Vector2(7.05, 6.4), Vector2(7.3, 6.55), Vector2(7.2, 6.75)], o)
	_demo_stroke("roche", 220.0, 0.5, 0.8, [Vector2(7.6, 7.25), Vector2(7.75, 7.4)], o)
	session.generate_at(Vector2(5.5, 6.5) * o)


func _demo_stroke(id: String, diameter: float, hardness: float, strength: float, pts: Array, scale_units: float) -> void:
	for pass_i in 3:
		session.begin_stroke(GroundBrush.Mode.PAINT, id, diameter, hardness, strength)
		for p in pts:
			session.stroke_to(p * scale_units + Vector2(pass_i * 23.0, pass_i * -17.0))
		session.end_stroke()


## Debug: a fast stroke across the start area at a fixed speed; prints where each frame's time went.
func _bench_stroke(diameter: float, speed: float, mode: int) -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var pts := [Vector2(6.1, 6.1), Vector2(9.9, 6.4), Vector2(6.2, 7.6), Vector2(9.8, 8.2), Vector2(6.3, 9.8)]
	session.begin_stroke(mode, "terre", diameter, 0.3, 0.5)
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
		session.execute(UnlockAllCommand.new(session.world, GroundTypeRegistry.DEFAULT_GROUND_ID))
		camera.frame_rect(session.world.world_rect())
	if OS.is_debug_build() and "--demo-paint" in args:
		_demo_paint()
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
