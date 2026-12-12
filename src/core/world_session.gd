class_name WorldSession
extends RefCounted
## The editing session: current world, undo history, save folder and "modified" state.
## The UI only talks to this object (ADR-0002).

signal world_replaced(world: WorldData)
signal dirty_changed(is_dirty: bool)
## A short message for the player (status bar).
signal notice(text: String)
## The chosen trace changed (selected_trace_id).
signal trace_selection_changed
## The decor hidden during a trace drag changed (decor_preview_cleared).
signal decor_preview_changed
## The layer the tools write to changed (-1: none).
signal active_layer_changed(id: int)
## The selected decor elements changed (ADR-0015 §2).
signal selection_changed

enum UnlockMode { OCEAN, GENERE }
## EXEMPLE: the painted default island. VIERGE: an ocean with a small island. TERRE: firm ground everywhere and no
## layer (tests and debug demos, not offered to the player).
enum Template { EXEMPLE, VIERGE, TERRE }

const MSG_PALETTE_FULL := "Ce bloc contient déjà 8 types de sol. Retirez-en un pour en peindre un nouveau."
const MSG_DETAILS_FULL := "Ce bloc contient déjà 8 sortes de détails sur ce calque. Gommez-en une pour en peindre une nouvelle."
const MSG_BUSY := "Une opération est en cours."
const MSG_LAYER_HIDDEN := "Ce calque est caché."
const MSG_LAYER_LOCKED := "Ce calque est verrouillé."
const MSG_MERGE_TOO_MANY := "Fusion impossible : un bloc contiendrait plus de 8 types de sol."
const MSG_MERGE_TOO_MANY_DETAILS := "Fusion impossible : un bloc contiendrait plus de 8 sortes de détails."
const MSG_MERGE_HIDDEN := "Fusion impossible : un des deux calques est caché."
const MSG_NO_DECOR_TYPE := "Cochez au moins un type de décor."
const MSG_LAST_RACE := "Un monde garde au moins une race."
const MSG_RACE_NAME_TAKEN := "Une race porte déjà ce nom."
const MSG_DECOR_LOCKED := "Le décor ne peut pas aller sur un bloc verrouillé."
const MSG_DECOR_ON_WATER := "Pas de décor sur l'eau ni sur un chemin."

var registry := GroundTypeRegistry.new()
var detail_registry := DetailTypeRegistry.new()
var decor_registry := DecorTypeRegistry.new()
var trace_registry := TraceTypeRegistry.new()
## Water, paths and bridges of every layer (ADR-0020), bound to the current world.
var trace_space := TraceSpace.new()
## Types and colours of water, and the water bodies of the current world (ADR-0022).
var water_catalog := WaterCatalog.load_default()
var water_bodies := WaterBodies.new()
## The catalogue of race parts (ADR-0016 §1).
var race_parts := RacePartRegistry.new()
var world: WorldData
var history := CommandHistory.new()
var dir_name := ""
var is_dirty := false
var registry_errors: PackedStringArray = []
var unlock_mode := UnlockMode.OCEAN
var generation_rules: GenerationRules
var generator: TerrainGenerator
var decor_generator: DecorGenerator
## The layer the tools write to, -1 when there is none.
var active_layer_id := -1
## Ids of the selected decor elements, always on the active layer (ADR-0015 §2). Read only.
var selection := PackedInt32Array()
## Runs the adventurers of the world (ADR-0017); recreated with the world.
var simulation: Simulation

var _worlds_root: String
var _brush: GroundBrush
var _fill: GroundFill
## Commands applied before the stroke or fill (implicit layer creation), pushed with it as one undo step.
var _pending: Array[EditCommand] = []
var _active_index_hint := 0
var _picker := DecorPicker.new(randi())
var _decor_brush: DecorBrush
var _decor_eraser: DecorEraser
## Raising (with the ground brush) or digging (the water tool) in progress, ADR-0022 §2.
var _height_brush: HeightBrush
var _digging := false
var _height_at := Vector2.INF # where the button is held
var _height_time := 0.0 # seconds, when the height last moved
var _bodies_before: WaterBodies
var _wear_eraser: WearEraser
## Rivers and paths (ADR-0020 §3): the trace chosen on the active layer (-1: none), and whether tracing clears decor.
var selected_trace_id := -1
var clear_decor := true
var _drag := {} # layer, id, index, part, before (Trace)
var _preview_cleared := {} # decor id -> true, hidden by the view during a drag
## Copies of the selected elements when a move began; empty outside a move.
var _move_before: Array[DecorItem] = []


func _init(worlds_root := WorldSerializer.WORLDS_ROOT) -> void:
	_worlds_root = worlds_root
	registry_errors = registry.load_from_file(GroundTypeRegistry.DEFAULT_PATH)
	registry_errors.append_array(detail_registry.load_from_file(DetailTypeRegistry.DEFAULT_PATH))
	registry.warnings.append_array(detail_registry.warnings)
	registry_errors.append_array(decor_registry.load_from_file(DecorTypeRegistry.DEFAULT_PATH))
	registry.warnings.append_array(decor_registry.warnings)
	registry_errors.append_array(race_parts.load_from_file(RacePartRegistry.DEFAULT_PATH))
	registry_errors.append_array(trace_registry.load_from_file(TraceTypeRegistry.DEFAULT_PATH))
	generation_rules = GenerationRules.load_from_file()
	registry_errors.append_array(generation_rules.errors)
	registry_errors.append_array(water_catalog.errors)


## True while a stroke or a fill is in progress: other edits, undo and save are refused.
func is_busy() -> bool:
	return _brush != null or _fill != null or _decor_brush != null or not _move_before.is_empty() 			or _digging or not _drag.is_empty()



## A new world from a starting template: EXEMPLE paints a small map on a few layers (nothing to undo),
## VIERGE has no layer.
func new_world(world_name: String, seed_text: String, template := Template.EXEMPLE) -> void:
	if is_busy():
		return
	dir_name = WorldSerializer.unique_dir_name(
		WorldSerializer.sanitize_dir_name(world_name), WorldSerializer.existing_dir_names(_worlds_root))
	var w := WorldData.create_new(world_name, WorldData.parse_seed(seed_text),
			HeightMath.OCEAN if template == Template.VIERGE else HeightMath.LAND)
	if template == Template.VIERGE:
		var ground := LayerData.new(w, w.new_layer_id(), "Calque 1")
		w.set_stack([ground] as Array[LayerData], [] as Array[LayerFolder])
		Island.build(w, ground)
	w.races = example_races()
	for r in w.races:
		w.reserve_race_ids(r.id)
	_set_world(w, -1 if w.layers.is_empty() else w.layers[0].id)
	if template == Template.EXEMPLE:
		ExampleTemplate.apply(self)
	_set_dirty(true) # not on disk yet


## On failure, nothing changes (world, history, dirty state).
## The folder holding the saved worlds.
func worlds_root() -> String:
	return _worlds_root


func load_world_dir(dir: String) -> WorldLoadResult:
	if is_busy():
		return WorldLoadResult.failed(MSG_BUSY)
	var r := WorldSerializer.load_world(_worlds_root.path_join(dir), registry, decor_registry, race_parts, trace_registry)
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
		clear_selection()
		_set_dirty(true)
	return done


func redo() -> bool:
	if is_busy():
		return false
	var done := history.redo()
	if done:
		clear_selection()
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
	if selected_trace_id != -1:
		selected_trace_id = -1
		trace_selection_changed.emit()
	if id >= 0:
		_active_index_hint = world.layer_index(id)
	clear_selection()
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
	var active := world.layer_by_id(active_layer_id)
	if active != null:
		_active_index_hint = world.layer_index(active_layer_id)
		if not world.layer_visible(active) or world.layer_locked(active):
			clear_selection()
		return
	if world.layers.is_empty():
		set_active_layer(-1)
		return
	var below := mini(_active_index_hint - 1, world.layers.size() - 1)
	set_active_layer(world.layers[maxi(below, 0)].id)


# --- Layer stack (ADR-0013): every call that returns true (or an id) is one undo step ------------------

## New layer above the active one (on top without one), in its folder; it becomes active. -1 when busy.
func add_layer(layer_name := "") -> int:
	if is_busy():
		return -1
	var before := LayerStackCommand.capture(world)
	var l := LayerData.new(world, world.new_layer_id(), layer_name if not layer_name.is_empty() else world.default_layer_name())
	var active := active_layer()
	var stack := world.layers.duplicate()
	if active != null:
		l.folder_id = active.folder_id
		stack.insert(world.layer_index(active.id) + 1, l)
	else:
		stack.append(l)
	_set_stack(stack, world.folders)
	_push_stack("Nouveau calque", before)
	set_active_layer(l.id)
	return l.id


func delete_layer(id: int) -> bool:
	var l := _editable_layer(id)
	if l == null:
		return false
	var before := LayerStackCommand.capture(world)
	var stack := world.layers.duplicate()
	stack.erase(l)
	_set_stack(stack, world.folders)
	_push_stack("Supprimer « %s »" % l.name, before)
	return true


## Copy placed just above, in the same folder; it becomes active. -1 when it cannot.
func duplicate_layer(id: int) -> int:
	var l := world.layer_by_id(id)
	if l == null or is_busy():
		return -1
	var before := LayerStackCommand.capture(world)
	var copy := l.duplicate_as(world.new_layer_id(), "%s (copie)" % l.name)
	var stack := world.layers.duplicate()
	stack.insert(world.layer_index(id) + 1, copy)
	_set_stack(stack, world.folders)
	_push_stack("Dupliquer « %s »" % l.name, before)
	set_active_layer(copy.id)
	return copy.id


## folder_id: -2 keeps the layer's folder, -1 takes it out. The layers of a folder stay contiguous:
## entering a folder puts the layer above the folder's layers. Locked layers can be moved.
func move_layer(id: int, new_index: int, folder_id := -2) -> bool:
	var l := world.layer_by_id(id)
	if l == null or is_busy() or (folder_id >= 0 and world.folder_by_id(folder_id) == null):
		return false
	var before := LayerStackCommand.capture(world)
	var stack := world.layers.duplicate()
	stack.erase(l)
	var index := clampi(new_index, 0, stack.size())
	if folder_id != -2 and folder_id != l.folder_id:
		l.folder_id = folder_id
		if folder_id >= 0:
			var top := -1
			for i in stack.size():
				if stack[i].folder_id == folder_id:
					top = i
			if top >= 0:
				index = top + 1
	stack.insert(index, l)
	_set_stack(_grouped(stack), world.folders)
	_push_stack("Déplacer « %s »" % l.name, before)
	return true


func rename_layer(id: int, layer_name: String) -> bool:
	var l := world.layer_by_id(id)
	if l == null or is_busy() or layer_name.strip_edges().is_empty() or layer_name == l.name:
		return false
	var label := "Renommer « %s »" % l.name
	return _change_layer(l, label, func(): l.name = layer_name.strip_edges())


func set_layer_visible(id: int, v: bool) -> bool:
	var l := world.layer_by_id(id)
	if l == null or is_busy() or l.visible == v:
		return false
	return _change_layer(l, ("Afficher « %s »" if v else "Cacher « %s »") % l.name, func(): l.visible = v)


func set_layer_locked(id: int, v: bool) -> bool:
	var l := world.layer_by_id(id)
	if l == null or is_busy() or l.locked == v:
		return false
	return _change_layer(l, ("Verrouiller « %s »" if v else "Déverrouiller « %s »") % l.name, func(): l.locked = v)


## While dragging the opacity slider: applied at once, not recorded.
func preview_layer_opacity(id: int, o: float) -> void:
	var l := world.layer_by_id(id)
	if l == null:
		return
	l.opacity = clampf(o, 0.0, 1.0)
	world.layers_changed.emit()


## On release: one step from o_start to o.
func set_layer_opacity(id: int, o: float, o_start: float) -> bool:
	var l := world.layer_by_id(id)
	if l == null or is_busy() or is_equal_approx(o, o_start):
		return false
	l.opacity = clampf(o_start, 0.0, 1.0)
	return _change_layer(l, "Opacité de « %s »" % l.name, func(): l.opacity = clampf(o, 0.0, 1.0))


## Merges layer id into the one just below: the result keeps the lower layer's id, name and folder, with
## opacity 1, and looks the same. Refused (nothing changes) when one of them is locked, when one of them is
## hidden (its paint would appear or disappear), or a chunk would
## need more than 8 palette entries.
func merge_layer_down(id: int) -> bool:
	var hi := world.layer_by_id(id)
	if hi == null or is_busy():
		return false
	var index := world.layer_index(id)
	if index == 0:
		return false
	var lo := world.layers[index - 1]
	if world.layer_locked(hi) or world.layer_locked(lo):
		notice.emit(MSG_LAYER_LOCKED)
		return false
	if not world.layer_visible(hi) or not world.layer_visible(lo):
		notice.emit(MSG_MERGE_HIDDEN)
		return false
	var coords := {}
	for c in lo.chunk_coords():
		coords[c] = true
	for c in hi.chunk_coords():
		coords[c] = true
	# Chunks are merged in parallel (pure computation on data nobody changes meanwhile).
	var coord_list: Array = coords.keys()
	var outs := []
	outs.resize(coord_list.size())
	var dirs := detail_registry.directional_ids()
	var task := WorkerThreadPool.add_group_task(func(i: int): outs[i] = LayerMath.merge(lo, hi, coord_list[i], dirs),
			coord_list.size(), -1, true, "Fusionner des calques")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var results := {}
	for i in coord_list.size():
		var m: Dictionary = outs[i]
		if m.is_empty() or m.has("refused_details"):
			notice.emit(MSG_MERGE_TOO_MANY if m.is_empty() else MSG_MERGE_TOO_MANY_DETAILS)
			return false
		results[coord_list[i]] = m
	var label := "Fusionner « %s » vers le bas" % hi.name
	var before_snaps: Array[ChunkSnapshot] = []
	var after_snaps: Array[ChunkSnapshot] = []
	var full := Rect2i(0, 0, WorldData.TEXELS_PER_CHUNK, WorldData.TEXELS_PER_CHUNK)
	var n := WorldData.TEXELS_PER_CHUNK
	var merged := {}
	for c in results:
		var m: Dictionary = results[c]
		merged[c] = ChunkData.from_images(c, m["palette"],
			Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, m["bytes"][0]),
			Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, m["bytes"][1]))
	# Types on the facing edges of the neighbours keep a slot (zero weight), or a seam appears (ADR-0012).
	for c in merged:
		var keep := PackedStringArray()
		for d in GroundCanvas.NEIGHBOR_DIRS:
			var nchunk: ChunkData = merged[c + d] if merged.has(c + d) else lo.get_chunk(c + d)
			if nchunk == null:
				continue
			for tid in nchunk.edge_types(-d):
				if not keep.has(tid):
					keep.append(tid)
		var ch: ChunkData = merged[c]
		ch.free_unused_slots(keep)
		for tid in keep:
			if ch.slot_of(tid) < 0 and ch.palette.size() < ChunkData.MAX_PALETTE:
				ch.ensure_slot(tid)
	for c in results:
		var old := lo.get_chunk(c)
		before_snaps.append(ChunkSnapshot.capture(old, full, lo.get_details(c)) if old != null else ChunkSnapshot.capture_absent(c))
		var m: Dictionary = results[c]
		var chunk: ChunkData = merged[c]
		var details_d: DetailChunk = m["details"]
		if details_d != null and details_d.is_empty():
			details_d = null
		if chunk.palette == PackedStringArray([ChunkData.TRANSPARENT]) and details_d == null:
			lo.remove_chunk(c)
			after_snaps.append(ChunkSnapshot.capture_absent(c))
		else:
			lo.set_chunk(chunk)
			lo.set_details(c, details_d)
			after_snaps.append(ChunkSnapshot.capture(chunk, full, details_d))
		lo.chunk_ground_changed.emit(c)
	var ground := GroundEditCommand.new(lo, label, before_snaps, after_snaps)
	var parts: Array[EditCommand] = [ground]
	# Decor (ADR-0015 §1): the elements of both layers end on the lower one, opacity multiplied by their layer's.
	if not hi.decor.is_empty() or (not lo.decor.is_empty() and not is_equal_approx(lo.opacity, 1.0)):
		var decor_after: Array[DecorItem] = []
		for pair in [[lo, lo.opacity], [hi, hi.opacity]]:
			for it in (pair[0] as LayerData).decor.all():
				var c := it.copy()
				c.opacite *= pair[1]
				decor_after.append(c)
		var decor_cmd := DecorEditCommand.new(lo, label, lo.decor.all(), decor_after)
		decor_cmd.apply()
		parts.append(decor_cmd)
	# Traces (ADR-0020): those of the upper layer move to the lower one.
	if not hi.traces.is_empty():
		var trace_cmd := TraceEditCommand.new(lo, label, [] as Array[Trace], hi.traces.all())
		trace_cmd.apply()
		parts.append(trace_cmd)
	var before := LayerStackCommand.capture(world)
	var stack := world.layers.duplicate()
	stack.erase(hi)
	lo.opacity = 1.0
	_set_stack(stack, world.folders)
	var stack_cmd := LayerStackCommand.new(world, label, before, LayerStackCommand.capture(world))
	parts.append(stack_cmd)
	_push(CompositeCommand.new(parts, label))
	set_active_layer(lo.id)
	return true


## New empty folder on top of the stack. -1 when busy.
func add_folder(folder_name := "") -> int:
	if is_busy():
		return -1
	var before := LayerStackCommand.capture(world)
	var f := LayerFolder.new()
	f.id = world.new_folder_id()
	f.name = folder_name if not folder_name.is_empty() else world.default_folder_name()
	var folders := world.folders.duplicate()
	folders.append(f)
	_set_stack(world.layers, folders)
	_push_stack("Nouveau dossier", before)
	return f.id


## Its layers leave it and stay in place.
func delete_folder(id: int) -> bool:
	var f := world.folder_by_id(id)
	if f == null or is_busy():
		return false
	var before := LayerStackCommand.capture(world)
	for l in world.layers:
		if l.folder_id == id:
			l.folder_id = -1
	var folders := world.folders.duplicate()
	folders.erase(f)
	_set_stack(world.layers, folders)
	_push_stack("Supprimer le dossier « %s »" % f.name, before)
	return true


func rename_folder(id: int, folder_name: String) -> bool:
	var f := world.folder_by_id(id)
	if f == null or is_busy() or folder_name.strip_edges().is_empty() or folder_name == f.name:
		return false
	return _change_folder(f, "Renommer le dossier « %s »" % f.name, func(): f.name = folder_name.strip_edges())


func set_folder_visible(id: int, v: bool) -> bool:
	var f := world.folder_by_id(id)
	if f == null or is_busy() or f.visible == v:
		return false
	return _change_folder(f, ("Afficher le dossier « %s »" if v else "Cacher le dossier « %s »") % f.name, func(): f.visible = v)


func set_folder_locked(id: int, v: bool) -> bool:
	var f := world.folder_by_id(id)
	if f == null or is_busy() or f.locked == v:
		return false
	return _change_folder(f, ("Verrouiller le dossier « %s »" if v else "Déverrouiller le dossier « %s »") % f.name, func(): f.locked = v)


## Display state of the layers panel: saved, not undoable.
func set_folder_collapsed(id: int, v: bool) -> void:
	var f := world.folder_by_id(id)
	if f == null or f.collapsed == v:
		return
	f.collapsed = v
	_set_dirty(true)
	world.layers_changed.emit()


func _editable_layer(id: int) -> LayerData:
	var l := world.layer_by_id(id)
	if l == null or is_busy():
		return null
	if world.layer_locked(l):
		notice.emit(MSG_LAYER_LOCKED)
		return null
	return l


func _change_layer(_l: LayerData, label: String, change: Callable) -> bool:
	var before := LayerStackCommand.capture(world)
	change.call()
	_set_stack(world.layers, world.folders)
	_push_stack(label, before)
	return true


func _change_folder(f: LayerFolder, label: String, change: Callable) -> bool:
	var before := LayerStackCommand.capture(world)
	change.call()
	_set_stack(world.layers, world.folders)
	_push_stack(label, before)
	return true


func _set_stack(layers: Array, folders: Array) -> void:
	var l: Array[LayerData] = []
	l.assign(layers)
	var f: Array[LayerFolder] = []
	f.assign(folders)
	world.set_stack(l, f)


func _push_stack(label: String, before: Dictionary) -> void:
	_push(LayerStackCommand.new(world, label, before, LayerStackCommand.capture(world)))


## The layers of each folder made contiguous, the block at the place of its lowest layer.
static func _grouped(stack: Array) -> Array:
	var out := []
	var done := {}
	for l in stack:
		if l.folder_id < 0:
			out.append(l)
		elif not done.has(l.folder_id):
			done[l.folder_id] = true
			for m in stack:
				if m.folder_id == l.folder_id:
					out.append(m)
	return out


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
	# Firm ground, with a beach towards the ocean around (ADR-0022 §6).
	_bodies_before = water_bodies.snapshot()
	var heights := Coast.generate(world, c)
	var area := WorldData.chunk_rect(c)
	for n in heights:
		area = area.merge(WorldData.chunk_rect(n))
	world.height_changed.emit(area)
	parts.append(_height_command(label, heights, area))
	_bodies_before = null
	var canvas := _new_canvas(layer, label)
	canvas.write_generated(c)
	var ground := canvas.finish()
	if ground != null:
		parts.append(ground)
	# Decor (ADR-0015 §3): the elements whose foot is in the chunk are replaced by the generated ones.
	var added: Array[DecorItem] = []
	for it in decor_generator.items_for(layer, c):
		var gdef := decor_registry.get_def(it.type_id)
		if not trace_space.blocks_decor(it.pos, gdef.pied * it.taille if gdef != null else 0.0):
			added.append(it)
	for it in added:
		it.id = world.new_decor_id()
	var decor_cmd := DecorEditCommand.new(layer, label, layer.decor.in_chunk(c), added)
	if not decor_cmd.is_empty():
		decor_cmd.apply()
		parts.append(decor_cmd)
	if parts.is_empty():
		return false
	_push(CompositeCommand.new(parts, label))
	return true


func begin_stroke(settings: BrushSettings) -> void:
	if is_busy():
		return
	var label := "Adoucir"
	if settings.mode == GroundBrush.Mode.PAINT:
		if settings.ground_id == ChunkData.TRANSPARENT:
			label = "Gommer"
		elif settings.ground_id.is_empty():
			label = "Peindre des détails"
		else:
			label = "Peindre (%s)" % settings.ground_id
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return
	_pending = parts
	_brush = GroundBrush.new(_new_canvas(layer, label), settings)
	if settings.mode == GroundBrush.Mode.PAINT and not settings.ground_id in ["", ChunkData.TRANSPARENT]:
		_begin_height(settings.diameter, settings.rise_speed, true)
	if settings.mode == GroundBrush.Mode.PAINT and settings.ground_id == ChunkData.TRANSPARENT and settings.erase_decor:
		_decor_eraser = DecorEraser.new(layer, label, settings.diameter, settings.erase_decor_ids)
	if settings.mode == GroundBrush.Mode.PAINT and settings.ground_id == ChunkData.TRANSPARENT and settings.erase_wear:
		_wear_eraser = WearEraser.new(simulation.state.wear, label, settings.diameter, simulation.state.clock.minutes)


func stroke_to(world_pos: Vector2) -> void:
	if _brush != null:
		_brush.stroke_to(world_pos)
		_hold_height(world_pos)
	if _decor_eraser != null:
		_decor_eraser.stroke_to(world_pos)
	if _wear_eraser != null:
		_wear_eraser.stroke_to(world_pos)


func process_stroke(budget_usec := 6000) -> void:
	if _brush != null:
		_brush.process(budget_usec)
	_hold_height(_height_at)


func end_stroke() -> void:
	if _brush == null:
		return
	var cmd: EditCommand = _brush.finish()
	_brush = null
	if _decor_eraser != null:
		var decor_cmd := _decor_eraser.finish()
		_decor_eraser = null
		if decor_cmd != null:
			cmd = decor_cmd if cmd == null else CompositeCommand.new([cmd, decor_cmd] as Array[EditCommand], cmd.label())
	if _wear_eraser != null:
		var wear_cmd := _wear_eraser.finish()
		_wear_eraser = null
		if wear_cmd != null:
			cmd = wear_cmd if cmd == null else CompositeCommand.new([cmd, wear_cmd] as Array[EditCommand], cmd.label())
	if _height_brush != null:
		var parts: Array[EditCommand] = []
		if cmd != null:
			parts.append(cmd)
		parts.append_array(_end_height("Faire monter la terre" if cmd == null else cmd.label()))
		cmd = null if parts.is_empty() else (parts[0] if parts.size() == 1 else CompositeCommand.new(parts, parts[0].label()))
	_push_with_pending(cmd)


## The water tool (ADR-0022 §2): digs the world under the brush while held, whatever the active layer. size is the
## diameter in world units, speed an index of HeightBrush.SPEEDS. One undo step per stroke.
func begin_dig(size: float, speed := 1) -> void:
	if is_busy():
		return
	_digging = true
	_begin_height(size, speed, false)


func dig_to(world_pos: Vector2) -> void:
	if _digging:
		_hold_height(world_pos)


func end_dig() -> void:
	if not _digging:
		return
	_hold_height(_height_at)
	_digging = false
	var parts := _end_height("Creuser l'eau")
	if not parts.is_empty():
		_push(parts[0] if parts.size() == 1 else CompositeCommand.new(parts, parts[0].label()))


## Holds the height brush where it is for dt seconds (tests, demos: nothing then depends on the real clock).
func hold_stroke(dt: float) -> void:
	if _height_brush != null and _height_at != Vector2.INF:
		_height_brush.step_to(_height_at, dt)
		_preview_drowned()
	_height_time = Time.get_ticks_usec() / 1e6


func _begin_height(size: float, speed: int, raise: bool) -> void:
	_bodies_before = water_bodies.snapshot()
	_height_brush = HeightBrush.begin(world, size,
			HeightBrush.SPEEDS[clampi(speed, 0, HeightBrush.SPEEDS.size() - 1)], raise)
	_height_at = Vector2.INF
	_height_time = Time.get_ticks_usec() / 1e6


## Moves the height brush to p during the time gone since the last call.
func _hold_height(p: Vector2) -> void:
	if _height_brush == null or p == Vector2.INF:
		return
	var now := Time.get_ticks_usec() / 1e6
	_height_brush.step_to(p, minf(now - _height_time, 0.1))
	_height_at = p
	_height_time = now
	_preview_drowned()


## Digging: the decor already under water is hidden until the stroke ends.
func _preview_drowned() -> void:
	if not _digging or _height_brush.area.size == Vector2.ZERO:
		return
	var drowned := DecorClearing.ids(DecorClearing.for_water(world, _height_brush.area))
	if drowned.size() != _preview_cleared.size():
		_preview_cleared = drowned
		decor_preview_changed.emit()


## The commands of the height stroke, already applied: the ground, then the decor it drowned.
func _end_height(label: String) -> Array[EditCommand]:
	var parts: Array[EditCommand] = []
	var area := _height_brush.area
	var bytes := _height_brush.end()
	_height_brush = null
	_height_at = Vector2.INF
	if not _preview_cleared.is_empty():
		_preview_cleared = {}
		decor_preview_changed.emit()
	if not bytes.is_empty():
		parts.append(_height_command(label, bytes, area))
		parts.append_array(DecorClearing.apply(world, DecorClearing.for_water(world, area), label))
	_bodies_before = null
	return parts


## The command of a ground height already changed in the area: settles the player's water choices on the new shores
## and tells the world. _bodies_before holds the waters from before the change.
func _height_command(label: String, bytes: Dictionary, area: Rect2) -> HeightEditCommand:
	var before := world.water_choices
	var after := water_bodies.reconcile(_bodies_before, before)
	var cmd := HeightEditCommand.new(world, label, bytes, before, after)
	if not WaterChoice.same(before, after):
		world.set_water_choices(after)
	world.height_settled.emit(area)
	return cmd


# --- Water bodies (ADR-0022 §4) ---------------------------------------------------------------------------

## The water body under p, -1 on the land.
func water_body_at(p: Vector2) -> int:
	return water_bodies.body_at(p)


## Gives the whole water under p a type (mer, lac or marais). One undo step.
func set_water_type(p: Vector2, type_id: String) -> bool:
	if not water_catalog.has_type(type_id):
		return false
	return _choose_water(p, "Type d'eau", func(c: WaterChoice): c.type_id = type_id)


## Gives the whole water under p a colour, kept when its type changes. One undo step.
func set_water_colour(p: Vector2, colour_id: String) -> bool:
	if not water_catalog.has_colour(colour_id):
		return false
	return _choose_water(p, "Couleur de l'eau", func(c: WaterChoice): c.colour_id = colour_id)


func _choose_water(p: Vector2, label: String, change: Callable) -> bool:
	var id := water_bodies.body_at(p)
	if id < 0 or is_busy():
		return false
	var current := water_bodies.choice_of(id)
	var after: Array[WaterChoice] = []
	var mine: WaterChoice = null
	for c in world.water_choices:
		var copy := c.copy()
		if c == current:
			mine = copy
		after.append(copy)
	if mine == null:
		mine = WaterChoice.make(water_bodies.anchor_at(p), "", "")
		after.append(mine)
	change.call(mine)
	if WaterChoice.same(world.water_choices, after):
		return false
	var cmd := WaterChoiceCommand.new(world, label, world.water_choices, after)
	cmd.apply()
	_push(cmd)
	return true


## Starts a new river or path of this sort with one point at p, on the active layer, and chooses it. -1 when refused.
func new_trace(type_id: String, p: Vector2) -> int:
	var def := trace_registry.get_def(type_id)
	if def == null or is_busy() or not world.is_unlocked(WorldData.chunk_coord_at(p)):
		return -1
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return -1
	var t := Trace.new()
	t.id = world.new_trace_id()
	t.type_id = type_id
	t.points.append(TracePoint.make(p, Vector2.ZERO, def.largeur_defaut))
	_pending = parts
	_commit_trace(layer, null, t, _trace_label(def))
	select_trace(t.id)
	return t.id


## Adds a point at the end of the trace; returns its index, -1 when refused.
func add_trace_point(id: int, p: Vector2) -> int:
	var l := _trace_layer(id)
	if l == null:
		return -1
	var before := l.traces.get_trace(id)
	var t := before.copy()
	var last: TracePoint = t.points[t.points.size() - 1]
	var h := (p - last.pos) * 0.3
	if last.handle == Vector2.ZERO and last.handle_in == Vector2.ZERO:
		last.set_handle(h)
	t.points.append(TracePoint.make(p, h, last.width))
	_commit_trace(l, before, t, _trace_label(trace_registry.get_def(t.type_id)))
	return t.points.size() - 1


## Inserts a point on the trace where it passes closest to p (within half its width plus 12 units); the curve does
## not move. Returns the new index, -1 when p is not on the trace.
func insert_trace_point(id: int, p: Vector2) -> int:
	var l := _trace_layer(id)
	if l == null:
		return -1
	var before := l.traces.get_trace(id)
	var s := TraceGeometry.sample(before)
	var d := TraceGeometry.distance(s, p)
	if d.x > d.y * 0.5 + 12.0:
		return -1
	var param := TraceGeometry.nearest_param(before, p)
	if param.is_empty():
		return -1
	var t := TraceGeometry.split_at(before, param[0], param[1])
	_commit_trace(l, before, t, "Modifier un tracé")
	return param[0] + 1


## Removes a point; a trace keeps at least two.
func remove_trace_point(id: int, index: int) -> bool:
	var l := _trace_layer(id)
	if l == null:
		return false
	var before := l.traces.get_trace(id)
	if before.points.size() <= 2 or index < 0 or index >= before.points.size():
		return false
	var t := before.copy()
	t.points.remove_at(index)
	_commit_trace(l, before, t, "Modifier un tracé")
	return true


func delete_trace(id: int) -> void:
	var l := _trace_layer(id)
	if l == null:
		return
	_commit_trace(l, l.traces.get_trace(id), null, "Supprimer un tracé")
	if selected_trace_id == id:
		select_trace(-1)


## Route or sentier: widths are brought inside the bounds of the new sort.
func set_trace_type(id: int, type_id: String) -> void:
	var def := trace_registry.get_def(type_id)
	var l := _trace_layer(id)
	if l == null or def == null:
		return
	var before := l.traces.get_trace(id)
	if before.type_id == type_id:
		return
	var t := before.copy()
	t.type_id = type_id
	for p in t.points:
		p.width = def.clamp_width(p.width)
	_commit_trace(l, before, t, "Modifier un tracé")


## Colour of a river of the active layer (ADR-0022). One undo step.
func set_trace_colour(id: int, colour_id: String) -> void:
	var l := _trace_layer(id)
	if l == null or not water_catalog.has_colour(colour_id):
		return
	var before := l.traces.get_trace(id)
	if before.colour_id == colour_id:
		return
	var t := before.copy()
	t.colour_id = colour_id
	_commit_trace(l, before, t, "Couleur de la rivière")


func select_trace(id: int) -> void:
	if id == selected_trace_id:
		return
	selected_trace_id = id
	trace_selection_changed.emit()


## Starts moving a point, one of its handles or its width (TraceDrag). The trace changes live; the decor it would
## clear is only hidden (decor_preview_cleared) until end_trace_drag.
func begin_trace_drag(id: int, index: int, part: int) -> void:
	var l := _trace_layer(id)
	if l == null:
		return
	var t := l.traces.get_trace(id)
	if index < 0 or index >= t.points.size():
		return
	_drag = {"layer": l, "id": id, "index": index, "part": part, "before": t.copy()}


func trace_drag_to(p: Vector2) -> void:
	if _drag.is_empty():
		return
	var l: LayerData = _drag["layer"]
	var t := l.traces.get_trace(_drag["id"]).copy()
	var tp: TracePoint = t.points[_drag["index"]]
	match _drag["part"]:
		TraceDrag.POINT:
			if world.is_unlocked(WorldData.chunk_coord_at(p)):
				tp.pos = p
		TraceDrag.HANDLE_OUT:
			tp.set_handle(p - tp.pos)
		TraceDrag.HANDLE_IN:
			tp.set_handle(tp.pos - p)
		TraceDrag.WIDTH:
			tp.width = trace_registry.get_def(t.type_id).clamp_width(2.0 * tp.pos.distance_to(p))
	l.replace_trace(t)
	_preview_cleared = DecorClearing.ids(DecorClearing.for_samples(world, decor_registry, TraceGeometry.sample(t))) \
			if clear_decor else {}
	decor_preview_changed.emit()


func end_trace_drag() -> void:
	if _drag.is_empty():
		return
	var l: LayerData = _drag["layer"]
	var before: Trace = _drag["before"]
	var after := l.traces.get_trace(_drag["id"]).copy()
	_drag = {}
	_preview_cleared = {}
	decor_preview_changed.emit()
	if not after.is_equal(before):
		_commit_trace(l, before, after, "Modifier un tracé")


## Decor ids the drag in progress would clear (the view hides them).
func decor_preview_cleared() -> Dictionary:
	return _preview_cleared


func _trace_label(def: TraceTypeDef) -> String:
	return "Tracer une rivière" if def.is_water() else "Tracer un chemin"


## The active layer, when it holds the trace and accepts edits (else a notice and null).
func _trace_layer(id: int) -> LayerData:
	var l := active_layer()
	if l == null or is_busy() or not l.traces.has(id):
		return null
	if not world.layer_visible(l):
		notice.emit(MSG_LAYER_HIDDEN)
		return null
	if world.layer_locked(l):
		notice.emit(MSG_LAYER_LOCKED)
		return null
	return l


## Puts after (null: removes) in place of before (null: creates), clears the decor under it when asked, and pushes
## everything (with any pending layer creation) as one undo step.
func _commit_trace(l: LayerData, before: Trace, after: Trace, label: String) -> void:
	var b: Array[Trace] = []
	var a: Array[Trace] = []
	if before != null:
		b.append(before)
	if after != null:
		a.append(after)
	var cmd := TraceEditCommand.new(l, label, b, a)
	cmd.apply()
	var parts: Array[EditCommand] = [cmd]
	if after != null and clear_decor:
		var cleared := DecorClearing.for_samples(world, decor_registry, TraceGeometry.sample(after))
		parts.append_array(DecorClearing.apply(world, cleared, label))
	_push_with_pending(cmd if parts.size() == 1 else CompositeCommand.new(parts, label))


func start_fill(world_pos: Vector2, settings: BrushSettings, threshold: float) -> void:
	if is_busy():
		return
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return
	_pending = parts
	_fill = GroundFill.new(_new_canvas(layer, "Remplir (%s)" % settings.ground_id), world_pos, settings, threshold)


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


# --- Decor (ADR-0015) -------------------------------------------------------------------------------

## Fixes the random sequence of the decor tools (tests, templates).
func decor_seed(s: int) -> void:
	_picker = DecorPicker.new(s)


## The next element to place (shown as a ghost by the place tool). Null, with a notice, when no type is checked.
func next_decor(settings: DecorSettings) -> DecorItem:
	var it := _picker.next(settings, decor_registry)
	if it == null:
		notice.emit(MSG_NO_DECOR_TYPE)
	return it


## Places a copy of item with its foot at pos on the active layer: one undo step. Refused without a word when the
## foot is on a locked chunk; refused with a notice on a hidden or locked layer. Creates "Calque 1" without a layer.
func place_decor(item: DecorItem, pos: Vector2) -> bool:
	if item == null or is_busy() or not world.is_unlocked(WorldData.chunk_coord_at(pos)):
		return false
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return false
	var def := decor_registry.get_def(item.type_id)
	if trace_space.blocks_decor(pos, def.pied * item.taille if def != null else 0.0):
		notice.emit(MSG_DECOR_ON_WATER)
		return false
	var placed := item.copy()
	placed.id = world.new_decor_id()
	placed.pos = pos
	var cmd := DecorEditCommand.new(layer, "Poser (%s)" % (def.name if def != null else placed.type_id),
		[] as Array[DecorItem], [placed] as Array[DecorItem])
	cmd.apply()
	parts.append(cmd)
	_push(parts[0] if parts.size() == 1 else CompositeCommand.new(parts, cmd.label()))
	return true


## Starts a decor brush stroke on the active layer. Nothing starts (with a notice) when no type is checked, or when
## the active layer refuses edits.
func begin_decor_stroke(settings: DecorSettings) -> void:
	if is_busy():
		return
	if not _has_decor_type(settings):
		notice.emit(MSG_NO_DECOR_TYPE)
		return
	var parts: Array[EditCommand] = []
	var layer := _edit_target(parts)
	if layer == null:
		return
	_pending = parts
	_decor_brush = DecorBrush.new(layer, "Pinceau de décor", settings, decor_registry, _picker)
	_decor_brush.space = trace_space


func decor_stroke_to(world_pos: Vector2) -> void:
	if _decor_brush != null:
		_decor_brush.stroke_to(world_pos)


func end_decor_stroke() -> void:
	if _decor_brush == null:
		return
	var cmd := _decor_brush.finish()
	_decor_brush = null
	_push_with_pending(cmd)


# --- Decor selection (ADR-0015 §2): every action that returns true is one undo step --------------------

## Click: the front element under pos (the lowest foot whose circle holds pos). toggle (Shift) adds it or takes it
## out; otherwise it replaces the selection (an empty click empties it). Nothing on a hidden or locked layer.
func select_at(pos: Vector2, toggle: bool) -> void:
	var layer := _selectable_layer()
	if layer == null:
		return
	var id := layer.decor.pick(pos, decor_registry)
	var sel := selection.duplicate() if toggle else PackedInt32Array()
	if id >= 0:
		var at := sel.find(id)
		if toggle and at >= 0:
			sel.remove_at(at)
		else:
			sel.append(id)
	_set_selection(sel)


## Rectangle: the elements whose foot is inside r (any orientation), added to the selection when add is true.
func select_rect(r: Rect2, add: bool) -> void:
	var layer := _selectable_layer()
	if layer == null:
		return
	var sel := selection.duplicate() if add else PackedInt32Array()
	for it in layer.decor.in_rect(r.abs()):
		if not sel.has(it.id):
			sel.append(it.id)
	_set_selection(sel)


func clear_selection() -> void:
	_set_selection(PackedInt32Array())


## Starts moving the selection: preview_move shows it at once, end_move records it.
func begin_move() -> void:
	if is_busy() or _edit_layer_quiet() == null:
		return
	for it in _selected_items():
		_move_before.append(it.copy())


## Puts every moved element at its start position + delta, not recorded.
func preview_move(delta: Vector2) -> void:
	var layer := active_layer()
	for it in _move_before:
		var moved := it.copy()
		moved.pos = it.pos + delta
		layer.replace_decor(moved)


## Records the move as one step. Refused as a whole (everything goes back, one notice) when a foot is on a locked
## chunk; false too when nothing moved.
func end_move() -> bool:
	var before := _move_before
	_move_before = []
	if before.is_empty():
		return false
	var layer := active_layer()
	var after: Array[DecorItem] = []
	var allowed := true
	for it in before:
		var now := layer.decor.get_item(it.id)
		after.append(now.copy())
		allowed = allowed and world.is_unlocked(WorldData.chunk_coord_at(now.pos))
	if not allowed:
		for it in before:
			layer.replace_decor(it.copy())
		notice.emit(MSG_DECOR_LOCKED)
		return false
	if after[0].pos == before[0].pos:
		return false
	_push(DecorEditCommand.new(layer, "Déplacer le décor", before, after))
	return true


## Turns each selected element around its own foot, in degrees.
func rotate_selection(degrees: float) -> bool:
	return _edit_selection("Tourner le décor", func(it: DecorItem): it.angle = fposmod(it.angle + deg_to_rad(degrees), TAU))


## Multiplies the size of each selected element, clamped to [DecorItem.MIN_TAILLE, DecorItem.MAX_TAILLE].
func scale_selection(factor: float) -> bool:
	return _edit_selection("Taille du décor", func(it: DecorItem): it.taille *= factor)


## Gives the selection a chosen colour, or back its type's natural colour (naturelle). ecart is kept.
func recolor_selection(couleur: Color, naturelle: bool) -> bool:
	return _edit_selection("Recolorer le décor", func(it: DecorItem):
		it.naturelle = naturelle
		if not naturelle:
			it.couleur = couleur)


func delete_selection() -> bool:
	var layer := _edit_layer_quiet()
	var before := _selected_items()
	if layer == null or before.is_empty():
		return false
	var cmd := DecorEditCommand.new(layer, "Supprimer le décor", before, [] as Array[DecorItem])
	cmd.apply()
	_push(cmd)
	clear_selection()
	return true


## Applies change to copies of the selected elements and records the result as one step; false when nothing
## changed.
func _edit_selection(label: String, change: Callable) -> bool:
	var layer := _edit_layer_quiet()
	var before := _selected_items()
	if layer == null or before.is_empty():
		return false
	var after: Array[DecorItem] = []
	var changed := false
	for it in before:
		var c := it.copy()
		change.call(c)
		changed = changed or not c.is_equal(it)
		after.append(c)
	if not changed:
		return false
	var cmd := DecorEditCommand.new(layer, label, before, after)
	cmd.apply()
	_push(cmd)
	return true


## The selected elements still on the active layer, in selection order.
func _selected_items() -> Array[DecorItem]:
	var out: Array[DecorItem] = []
	var layer := active_layer()
	if layer == null:
		return out
	for id in selection:
		var it := layer.decor.get_item(id)
		if it != null:
			out.append(it)
	return out


## The active layer when the selection can act on it (not busy, visible, unlocked), else null, without a notice:
## the selection is empty on a hidden or locked layer.
func _edit_layer_quiet() -> LayerData:
	if is_busy():
		return null
	return _selectable_layer()


func _selectable_layer() -> LayerData:
	var l := active_layer()
	if l == null or not world.layer_visible(l) or world.layer_locked(l):
		return null
	return l


func _set_selection(sel: PackedInt32Array) -> void:
	if sel == selection:
		return
	selection = sel
	selection_changed.emit()


func _has_decor_type(settings: DecorSettings) -> bool:
	for ch in settings.choices:
		if decor_registry.has(ch["type"]) and float(ch["proportion"]) > 0.0:
			return true
	return false


func _new_canvas(layer: LayerData, label: String) -> GroundCanvas:
	var canvas := GroundCanvas.new(layer, label)
	canvas.set_generator(generator)
	canvas.palette_full.connect(func(): notice.emit(MSG_PALETTE_FULL))
	canvas.details_full.connect(func(): notice.emit(MSG_DETAILS_FULL))
	canvas.directional = detail_registry.directional_ids()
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
	decor_generator = DecorGenerator.new(world.world_seed, generation_rules, decor_registry)
	history.clear()
	world.layers_changed.connect(_on_layers_changed)
	trace_space.bind(world, trace_registry)
	water_bodies.bind(world, water_catalog)
	simulation = Simulation.new()
	simulation.setup(world, decor_registry, race_parts, trace_space)
	simulation.progressed.connect(_set_dirty.bind(true))
	active_layer_id = -2 # forces the signal
	_active_index_hint = 0
	set_active_layer(active_id)
	world_replaced.emit(world)


## Advances the adventurers by real_delta seconds (one game minute each).
func step_simulation(real_delta: float) -> void:
	simulation.step(real_delta)


## Marks the world as changed outside the history (the players' settings).
func mark_dirty() -> void:
	_set_dirty(true)


func toggle_pause() -> void:
	world.sim.clock.paused = not world.sim.clock.paused


func _push(cmd: EditCommand) -> void:
	history.push_applied(cmd)
	_set_dirty(true)


func _set_dirty(value: bool) -> void:
	if is_dirty == value:
		return
	is_dirty = value
	dirty_changed.emit(value)


# --- Races (ADR-0016) -----------------------------------------------------------------------------------
# Race edits mark the world as modified but are not undoable (spec: no undo in the race editor at this stage).

## Fresh copies of the four example races (data/example_races.json), ids 1 to 4.
static func example_races() -> Array[RaceDef]:
	return RaceDef.examples()


## A copy of the Humans named « Nouvelle race » (numbered when taken). Returns its id.
func add_race() -> int:
	var r := example_races()[0]
	r.name = _free_race_name("Nouvelle race")
	return _insert_race(r, world.races.size())


## A copy of race id under « … (copie) », right after it. Returns its id, or -1.
func duplicate_race(id: int) -> int:
	var src := world.race_by_id(id)
	if src == null:
		return -1
	var r := src.copy()
	var base := "%s (copie)" % src.name
	r.name = base
	var n := 2
	while world.race_name_taken(r.name):
		r.name = "%s (copie %d)" % [src.name, n]
		n += 1
	return _insert_race(r, world.races.find(src) + 1)


## Refused for the last race (with a notice).
func remove_race(id: int) -> bool:
	var r := world.race_by_id(id)
	if r == null:
		return false
	if world.races.size() <= 1:
		notice.emit(MSG_LAST_RACE)
		return false
	simulation.on_race_removing(r)
	world.races.erase(r)
	_races_edited()
	return true


## Players of the race who have not left the game (the confirmation before removing it).
func race_player_count(id: int) -> int:
	return simulation.race_player_count(id)


## A whole race drawn at random (rng_seed -1: a random seed), named « Race surprise ». Returns its id.
func surprise_race(rng_seed := -1) -> int:
	var r := RaceSurprise.make(randi() if rng_seed == -1 else rng_seed, race_parts)
	r.name = _free_race_name("Race surprise")
	return _insert_race(r, world.races.size())


## Names are trimmed, not empty and unique (a taken name gives a notice).
func rename_race(id: int, race_name: String) -> bool:
	var r := world.race_by_id(id)
	var n := race_name.strip_edges()
	if r == null or n.is_empty() or n == r.name:
		return false
	if world.race_name_taken(n, id):
		notice.emit(MSG_RACE_NAME_TAKEN)
		return false
	r.name = n
	_race_edited(r)
	return true


## key: taille, carrure, tete or ecart; the value is clamped to its range.
func set_race_value(id: int, key: String, v: float) -> bool:
	var r := world.race_by_id(id)
	if r == null or not RaceDef.RANGES.has(key):
		return false
	r.set(key, RaceDef.clamp_value(key, v))
	_race_edited(r)
	return true


## palette: peaux, cheveux or tenues; 1 to 8 colours.
func set_race_colors(id: int, palette: String, colors: PackedColorArray) -> bool:
	var r := world.race_by_id(id)
	if r == null or not palette in RaceDef.PALETTES or colors.is_empty() or colors.size() > RaceDef.MAX_COLORS:
		return false
	r.set(palette, colors.duplicate())
	_race_edited(r)
	return true


## Allows or forbids one variant of a part; the last allowed variant of a part stays.
func set_race_variant(id: int, part: String, variant_id: String, allowed: bool) -> bool:
	var r := world.race_by_id(id)
	if r == null or not race_parts.has_variant(part, variant_id):
		return false
	var ids: PackedStringArray = r.permis.get(part, PackedStringArray()).duplicate()
	if allowed == (variant_id in ids):
		return false
	if allowed:
		ids.append(variant_id)
	else:
		var known := 0
		for v in ids:
			if race_parts.has_variant(part, v):
				known += 1
		if known <= 1:
			return false
		ids.remove_at(ids.find(variant_id))
	r.permis[part] = ids
	_race_edited(r)
	return true


func _insert_race(r: RaceDef, index: int) -> int:
	r.id = world.new_race_id()
	world.races.insert(clampi(index, 0, world.races.size()), r)
	_races_edited()
	return r.id


func _free_race_name(base: String) -> String:
	var n := base
	var i := 2
	while world.race_name_taken(n):
		n = "%s %d" % [base, i]
		i += 1
	return n


func _race_edited(r: RaceDef) -> void:
	r.revision += 1
	_races_edited()


func _races_edited() -> void:
	_set_dirty(true)
	world.races_changed.emit()

