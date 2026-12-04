class_name WorldSession
extends RefCounted
## The editing session: current world, undo history, save folder and "modified" state.
## The UI only talks to this object (ADR-0002).

signal world_replaced(world: WorldData)
signal dirty_changed(is_dirty: bool)
## A short message for the player (status bar).
signal notice(text: String)
## The layer the tools write to changed (-1: none).
signal active_layer_changed(id: int)

enum UnlockMode { VIERGE, GENERE }

const MSG_PALETTE_FULL := "Ce bloc contient déjà 8 types de sol. Retirez-en un pour en peindre un nouveau."
const MSG_BUSY := "Une opération est en cours."
const MSG_LAYER_HIDDEN := "Ce calque est caché."
const MSG_LAYER_LOCKED := "Ce calque est verrouillé."

var registry := GroundTypeRegistry.new()
var world: WorldData
var history := CommandHistory.new()
var dir_name := ""
var is_dirty := false
var registry_errors: PackedStringArray = []
var unlock_mode := UnlockMode.VIERGE
var generation_rules: GenerationRules
var generator: TerrainGenerator
## The layer the tools write to, -1 when there is none.
var active_layer_id := -1

var _worlds_root: String
var _brush: GroundBrush
var _fill: GroundFill
## Commands applied before the stroke or fill (implicit layer creation), pushed with it as one undo step.
var _pending: Array[EditCommand] = []
var _active_index_hint := 0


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
	dir_name = WorldSerializer.unique_dir_name(
		WorldSerializer.sanitize_dir_name(world_name), WorldSerializer.existing_dir_names(_worlds_root))
	_set_world(WorldData.create_new(world_name, WorldData.parse_seed(seed_text)), -1)
	_set_dirty(true) # not on disk yet


## On failure, nothing changes (world, history, dirty state).
func load_world_dir(dir: String) -> WorldLoadResult:
	if is_busy():
		return WorldLoadResult.failed(MSG_BUSY)
	var r := WorldSerializer.load_world(_worlds_root.path_join(dir), registry)
	if r.world == null:
		return r
	dir_name = dir
	_set_world(r.world, r.active_layer_id)
	_set_dirty(false)
	return r


func save() -> Error:
	if is_busy():
		return ERR_BUSY
	var err := WorldSerializer.save_world(world, _worlds_root.path_join(dir_name), active_layer_id)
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


# --- Active layer -------------------------------------------------------------------------------------

func active_layer() -> LayerData:
	return world.layer_by_id(active_layer_id) if world != null else null


func set_active_layer(id: int) -> void:
	if world.layer_by_id(id) == null:
		id = -1
	if id == active_layer_id:
		return
	active_layer_id = id
	if id >= 0:
		_active_index_hint = world.layer_index(id)
	active_layer_changed.emit(id)


## The layer an edit writes to: the active one, if visible and not locked. Without any layer, creates
## "Calque 1" (its command is appended to parts, already applied) and makes it active. Hidden or locked:
## tells the player and returns null.
func _edit_target(parts: Array[EditCommand]) -> LayerData:
	var l := active_layer()
	if l == null:
		if not world.layers.is_empty():
			set_active_layer(world.layers[world.layers.size() - 1].id)
			l = active_layer()
		else:
			var before := LayerStackCommand.capture(world)
			var created := LayerData.new(world, world.new_layer_id(), world.default_layer_name())
			var stack: Array[LayerData] = world.layers.duplicate()
			stack.append(created)
			world.set_stack(stack, world.folders)
			parts.append(LayerStackCommand.new(world, "Nouveau calque", before, LayerStackCommand.capture(world)))
			set_active_layer(created.id)
			return created
	if not world.layer_visible(l):
		notice.emit(MSG_LAYER_HIDDEN)
		return null
	if world.layer_locked(l):
		notice.emit(MSG_LAYER_LOCKED)
		return null
	return l


func _on_layers_changed() -> void:
	if world.layer_by_id(active_layer_id) != null:
		_active_index_hint = world.layer_index(active_layer_id)
		return
	if world.layers.is_empty():
		set_active_layer(-1)
		return
	var below := mini(_active_index_hint - 1, world.layers.size() - 1)
	set_active_layer(world.layers[maxi(below, 0)].id)


# --- Edits ---------------------------------------------------------------------------------------------

## Unlocks a chunk at a world position: only unlocks, or generates the terrain on the active layer in
## GENERE mode. Returns false (and records nothing) if it cannot.
func unlock_at(world_pos: Vector2) -> bool:
	if is_busy():
		return false
	var c := WorldData.chunk_coord_at(world_pos)
	if not world.can_unlock(c):
		return false
	if unlock_mode == UnlockMode.GENERE:
		return generate_at(world_pos)
	var unlock := UnlockChunkCommand.new(world, c)
	unlock.apply()
	_push(unlock)
	return true


## Generates the chunk under the point on the active layer, unlocking it first if needed (one undo step).
## False outside the world, or when the active layer refuses edits.
func generate_at(world_pos: Vector2) -> bool:
	if is_busy():
		return false
	var c := WorldData.chunk_coord_at(world_pos)
	if not world.in_bounds(c):
		return false
	var label := "Générer le bloc (%d, %d)" % [c.x, c.y]
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return false
	var unlock: UnlockChunkCommand = null
	if not world.is_unlocked(c):
		unlock = UnlockChunkCommand.new(world, c)
		unlock.apply()
		parts.append(unlock)
	var canvas := _new_canvas(layer, label)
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
		label = "Gommer" if ground_id == ChunkData.TRANSPARENT else "Peindre (%s)" % ground_id
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return
	_pending = parts
	_brush = GroundBrush.new(_new_canvas(layer, label), mode, ground_id, diameter, hardness, strength)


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
	_push_with_pending(cmd)


func start_fill(world_pos: Vector2, ground_id: String, threshold: float) -> void:
	if is_busy():
		return
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return
	_pending = parts
	_fill = GroundFill.new(_new_canvas(layer, "Remplir (%s)" % ground_id), world_pos, ground_id, threshold)


## Advances the fill. True when it is over (its command is then in the history).
func process_fill(budget_usec := 8000) -> bool:
	if _fill == null:
		return true
	if not _fill.step(budget_usec):
		return false
	var cmd := _fill.finish()
	_fill = null
	_push_with_pending(cmd)
	return true


func fill_progress() -> float:
	return _fill.progress() if _fill != null else 1.0


## Stops the fill: touched chunks get back their exact previous state, an implicit layer creation is
## undone too, and nothing enters the history.
func cancel_fill() -> void:
	if _fill == null:
		return
	_fill.cancel()
	_fill = null
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i].revert()
	_pending = []


func _new_canvas(layer: LayerData, label: String) -> GroundCanvas:
	var canvas := GroundCanvas.new(layer, label)
	canvas.set_generator(generator)
	canvas.palette_full.connect(func(): notice.emit(MSG_PALETTE_FULL))
	return canvas


## Pushes cmd together with the commands applied before it (implicit layer creation) as one undo step.
func _push_with_pending(cmd: EditCommand) -> void:
	var parts := _pending
	_pending = []
	if cmd != null:
		parts.append(cmd)
	if parts.is_empty():
		return
	if parts.size() == 1:
		_push(parts[0])
	else:
		_push(CompositeCommand.new(parts, parts[parts.size() - 1].label()))


func _set_world(w: WorldData, active_id: int) -> void:
	world = w
	generator = TerrainGenerator.new(world.world_seed, generation_rules)
	history.clear()
	world.layers_changed.connect(_on_layers_changed)
	active_layer_id = -2 # forces the signal
	_active_index_hint = 0
	set_active_layer(active_id)
	world_replaced.emit(world)


func _push(cmd: EditCommand) -> void:
	history.push_applied(cmd)
	_set_dirty(true)


func _set_dirty(value: bool) -> void:
	if is_dirty == value:
		return
	is_dirty = value
	dirty_changed.emit(value)
