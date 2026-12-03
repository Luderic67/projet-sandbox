extends Node
## Assembles the session, the world view, the camera and the UI.
## Debug: `-- --screenshot=<path>` saves a screenshot after startup then quits.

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


func _handle_screenshot_arg() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			var path := arg.trim_prefix("--screenshot=")
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(path)
			get_tree().quit()
