class_name LayerStackCommand
extends EditCommand
## A change of the layer stack (ADR-0013): create, delete, duplicate, move, settings, folders.
## Keeps the whole stack state before and after: the layer objects themselves (their chunks stay in them),
## their settings and copies of the folders.

const CHUNK_COST := 524288

var _world: WorldData
var _label: String
var _before: Dictionary
var _after: Dictionary


func _init(world: WorldData, p_label: String, before: Dictionary, after: Dictionary) -> void:
	_world = world
	_label = p_label
	_before = before
	_after = after


## {"layers": Array[LayerData], "props": Array[Dictionary], "folders": Array[LayerFolder]}
static func capture(world: WorldData) -> Dictionary:
	var props: Array[Dictionary] = []
	for l in world.layers:
		props.append(l.props())
	var folders: Array[LayerFolder] = []
	for f in world.folders:
		folders.append(f.copy())
	return {"layers": world.layers.duplicate(), "props": props, "folders": folders}


func apply() -> void:
	_restore(_after)


func revert() -> void:
	_restore(_before)


func label() -> String:
	return _label


## Layers present in only one of the two states: their chunks and decor are kept alive by this command.
func memory_cost() -> int:
	var total := 0
	for state in [[_before, _after], [_after, _before]]:
		for l in state[0]["layers"]:
			if not state[1]["layers"].has(l):
				total += CHUNK_COST * (l as LayerData).chunk_coords().size()
				total += DecorEditCommand.ITEM_COST * (l as LayerData).decor.count()
	return total


func _restore(state: Dictionary) -> void:
	var layers: Array[LayerData] = []
	layers.assign(state["layers"])
	for i in layers.size():
		layers[i].set_props(state["props"][i])
	var folders: Array[LayerFolder] = []
	for f in state["folders"]:
		var copy := (f as LayerFolder).copy()
		var current := _world.folder_by_id(copy.id)
		if current != null:
			copy.collapsed = current.collapsed # display state, not undone
		folders.append(copy)
	_world.set_stack(layers, folders)
