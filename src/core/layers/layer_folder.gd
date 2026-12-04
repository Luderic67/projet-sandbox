class_name LayerFolder
extends RefCounted
## A folder of layers (ADR-0013): its own name, visibility and lock, inherited by its layers.

var id := -1
var name := ""
var visible := true
var locked := false
## Display state of the layers panel (saved, not undoable).
var collapsed := false


func copy() -> LayerFolder:
	var f := LayerFolder.new()
	f.id = id
	f.name = name
	f.visible = visible
	f.locked = locked
	f.collapsed = collapsed
	return f
