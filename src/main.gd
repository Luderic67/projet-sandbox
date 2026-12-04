extends Node
## Assembles the session, the world view, the camera and the UI.
## Debug: `-- --screenshot=<path>` saves a screenshot after startup then quits;
## `-- --unlock-all` first unlocks every chunk (like F9) and prints the measured frame rate.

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


func _handle_screenshot_arg() -> void:
	var args := OS.get_cmdline_user_args()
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
