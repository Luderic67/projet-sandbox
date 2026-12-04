class_name WorldSession
extends RefCounted
## The editing session: current world, undo history, save folder and "modified" state.
## The UI only talks to this object (ADR-0002).

signal world_replaced(world: WorldData)
signal dirty_changed(is_dirty: bool)
## A short message for the player (status bar).
signal notice(text: String)

enum UnlockMode { VIERGE, GENERE }

const MSG_PALETTE_FULL := "Ce bloc contient déjà 8 types de sol. Retirez-en un pour en peindre un nouveau."
const MSG_BUSY := "Une opération est en cours."

var registry := GroundTypeRegistry.new()
var world: WorldData
var history := CommandHistory.new()
var dir_name := ""
var is_dirty := false
var registry_errors: PackedStringArray = []
var unlock_mode := UnlockMode.VIERGE
var generation_rules: GenerationRules
var generator: TerrainGenerator

var _worlds_root: String
var _brush: GroundBrush
var _fill: GroundFill


func _init(worlds_root := WorldSerializer.WORLDS_ROOT) -> void:
	_worlds_root = worlds_root
	registry_errors = registry.load_from_file(GroundTypeRegistry.DEFAULT_PATH)
	generation_rules = GenerationRules.load_from_file()
	registry_errors.append_array(generation_rules.errors)


## True while a stroke or a fill is in progress: other edits, undo and save are refused.
func is_busy() -> bool:
	return _brush != null or _fill != null


func new_world(world_name: String, seed_text: String) -> void:
	if is_busy():
		return
	world = WorldData.create_new(world_name, WorldData.parse_seed(seed_text), GroundTypeRegistry.DEFAULT_GROUND_ID)
	dir_name = WorldSerializer.unique_dir_name(
		WorldSerializer.sanitize_dir_name(world_name), WorldSerializer.existing_dir_names(_worlds_root))
	generator = TerrainGenerator.new(world.world_seed, generation_rules)
	history.clear()
	world_replaced.emit(world)
	_set_dirty(true) # not on disk yet


## On failure, nothing changes (world, history, dirty state).
func load_world_dir(dir: String) -> WorldLoadResult:
	if is_busy():
		return WorldLoadResult.failed(MSG_BUSY)
	var r := WorldSerializer.load_world(_worlds_root.path_join(dir), registry)
	if r.world == null:
		return r
	world = r.world
	dir_name = dir
	generator = TerrainGenerator.new(world.world_seed, generation_rules)
	history.clear()
	world_replaced.emit(world)
	_set_dirty(false)
	return r


func save() -> Error:
	if is_busy():
		return ERR_BUSY
	var err := WorldSerializer.save_world(world, _worlds_root.path_join(dir_name))
	if err == OK:
		_set_dirty(false)
	return err


func execute(cmd: EditCommand) -> void:
	if is_busy():
		return
	history.execute(cmd)
	_set_dirty(true)


func undo() -> bool:
	if is_busy():
		return false
	var done := history.undo()
	if done:
		_set_dirty(true)
	return done


func redo() -> bool:
	if is_busy():
		return false
	var done := history.redo()
	if done:
		_set_dirty(true)
	return done


## Unlocks a chunk at a world position: blank slate, or generated terrain in GENERE mode.
## Returns false (and records nothing) if it cannot.
func unlock_at(world_pos: Vector2) -> bool:
	if is_busy():
		return false
	var c := WorldData.chunk_coord_at(world_pos)
	if not world.can_unlock(c):
		return false
	if unlock_mode == UnlockMode.GENERE:
		return generate_at(world_pos)
	var unlock := UnlockChunkCommand.new(world, c, GroundTypeRegistry.DEFAULT_GROUND_ID)
	unlock.apply()
	var parts: Array[EditCommand] = [unlock]
	var canvas := _new_canvas(unlock.label())
	canvas.note_state_changed(c) # intact neighbours refresh their bands
	var ground := canvas.finish()
	if ground != null:
		parts.append(ground)
	_push(CompositeCommand.new(parts, unlock.label()))
	return true


## Generates the chunk under the point, unlocking it first if needed (one undo step). False outside the world.
func generate_at(world_pos: Vector2) -> bool:
	if is_busy():
		return false
	var c := WorldData.chunk_coord_at(world_pos)
	if not world.in_bounds(c):
		return false
	var label := "Générer le bloc (%d, %d)" % [c.x, c.y]
	var parts: Array[EditCommand] = []
	if not world.is_unlocked(c):
		var unlock := UnlockChunkCommand.new(world, c, GroundTypeRegistry.DEFAULT_GROUND_ID)
		unlock.apply()
		parts.append(unlock)
	var canvas := _new_canvas(label)
	canvas.write_generated(c)
	var ground := canvas.finish()
	if ground != null:
		parts.append(ground)
	if parts.is_empty():
		return false
	_push(CompositeCommand.new(parts, label))
	return true


func begin_stroke(mode: int, ground_id: String, diameter: float, hardness: float, strength: float) -> void:
	if is_busy():
		return
	var label := "Adoucir"
	if mode == GroundBrush.Mode.PAINT:
		label = "Gommer" if ground_id == GroundTypeRegistry.DEFAULT_GROUND_ID else "Peindre (%s)" % ground_id
	_brush = GroundBrush.new(_new_canvas(label), mode, ground_id, diameter, hardness, strength)


func stroke_to(world_pos: Vector2) -> void:
	if _brush != null:
		_brush.stroke_to(world_pos)


func process_stroke(budget_usec := 6000) -> void:
	if _brush != null:
		_brush.process(budget_usec)


func end_stroke() -> void:
	if _brush == null:
		return
	var cmd := _brush.finish()
	_brush = null
	if cmd != null:
		_push(cmd)


func start_fill(world_pos: Vector2, ground_id: String, threshold: float) -> void:
	if is_busy():
		return
	_fill = GroundFill.new(_new_canvas("Remplir (%s)" % ground_id), world_pos, ground_id, threshold)


## Advances the fill. True when it is over (its command is then in the history).
func process_fill(budget_usec := 8000) -> bool:
	if _fill == null:
		return true
	if not _fill.step(budget_usec):
		return false
	var cmd := _fill.finish()
	_fill = null
	if cmd != null:
		_push(cmd)
	return true


func fill_progress() -> float:
	return _fill.progress() if _fill != null else 1.0


## Stops the fill: touched chunks get back their exact previous state, nothing enters the history.
func cancel_fill() -> void:
	if _fill == null:
		return
	_fill.cancel()
	_fill = null


func _new_canvas(label: String) -> GroundCanvas:
	var canvas := GroundCanvas.new(world, label)
	canvas.set_generator(generator)
	canvas.palette_full.connect(func(): notice.emit(MSG_PALETTE_FULL))
	return canvas


func _push(cmd: EditCommand) -> void:
	history.push_applied(cmd)
	_set_dirty(true)


func _set_dirty(value: bool) -> void:
	if is_dirty == value:
		return
	is_dirty = value
	dirty_changed.emit(value)
