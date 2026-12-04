class_name WorldLoadResult
extends RefCounted
## Result of WorldSerializer.load_world: a world, or an error message; plus non-blocking warnings.

var world: WorldData = null
var error := ""
var warnings: PackedStringArray = []
## The layer active when the world was saved (-1: none).
var active_layer_id := -1


static func failed(message: String) -> WorldLoadResult:
	var r := WorldLoadResult.new()
	r.error = message
	return r
