class_name WorldSession
extends RefCounted
## The editing session: current world, undo history, save folder and "modified" state.
## The UI only talks to this object (ADR-0002).

signal world_replaced(world: WorldData)
signal dirty_changed(is_dirty: bool)

var registry := GroundTypeRegistry.new()
var world: WorldData
var history := CommandHistory.new()
var dir_name := ""
var is_dirty := false
var registry_errors: PackedStringArray = []

var _worlds_root: String


func _init(worlds_root := WorldSerializer.WORLDS_ROOT) -> void:
	_worlds_root = worlds_root
	registry_errors = registry.load_from_file(GroundTypeRegistry.DEFAULT_PATH)


func new_world(world_name: String, seed_text: String) -> void:
	world = WorldData.create_new(world_name, WorldData.parse_seed(seed_text), GroundTypeRegistry.DEFAULT_GROUND_ID)
	dir_name = WorldSerializer.unique_dir_name(
		WorldSerializer.sanitize_dir_name(world_name), WorldSerializer.existing_dir_names(_worlds_root))
	history.clear()
	world_replaced.emit(world)
	_set_dirty(true) # not on disk yet


## On failure, nothing changes (world, history, dirty state).
func load_world_dir(dir: String) -> WorldLoadResult:
	var r := WorldSerializer.load_world(_worlds_root.path_join(dir), registry)
	if r.world == null:
		return r
	world = r.world
	dir_name = dir
	history.clear()
	world_replaced.emit(world)
	_set_dirty(false)
	return r


func save() -> Error:
	var err := WorldSerializer.save_world(world, _worlds_root.path_join(dir_name))
	if err == OK:
		_set_dirty(false)
	return err


func execute(cmd: EditCommand) -> void:
	history.execute(cmd)
	_set_dirty(true)


func undo() -> bool:
	var done := history.undo()
	if done:
		_set_dirty(true)
	return done


func redo() -> bool:
	var done := history.redo()
	if done:
		_set_dirty(true)
	return done


## Unlocks a blank chunk at a world position. Returns false (and records nothing) if it cannot.
func unlock_at(world_pos: Vector2) -> bool:
	var c := WorldData.chunk_coord_at(world_pos)
	if not world.can_unlock(c):
		return false
	execute(UnlockChunkCommand.new(world, c, GroundTypeRegistry.DEFAULT_GROUND_ID))
	return true


func _set_dirty(value: bool) -> void:
	if is_dirty == value:
		return
	is_dirty = value
	dirty_changed.emit(value)
