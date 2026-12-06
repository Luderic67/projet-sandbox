class_name CharacterGroup
extends RefCounted
## A group of 1 to 3 individuals shown by CharacterView (ADR-0016 §3): where it stands, where it looks, what it does,
## and its members, each a (race_id, graine) pair. display_scale enlarges the whole group (the editor's preview).

var id := 0
var foot := Vector2.ZERO
var dir := CharacterModel.Dir.FACE
var anim := CharacterModel.Anim.REPOS
var display_scale := 1.0
## Opacity of the whole group (the mannequin's ghost is translucent).
var alpha := 1.0
## Draws the group ring even for one member (the selected adventurer).
var ring_forced := false
var members: Array[Vector2i] = []


static func make(group_id: int, at: Vector2, direction: int, individuals: Array, animation := CharacterModel.Anim.REPOS) -> CharacterGroup:
	var g := CharacterGroup.new()
	g.id = group_id
	g.foot = at
	g.dir = direction
	g.anim = animation
	for m in individuals:
		g.members.append(m)
	return g
