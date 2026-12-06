class_name Relation
extends RefCounted
## What an adventurer thinks of another one (ADR-0017 §1).

var other := -1
var affinite := 0.0 # -1..1
var rencontres := 0
var derniere := 0.0


func label() -> String:
	if affinite >= SimTuning.FRIEND:
		return "Ami"
	if affinite < SimTuning.FROISSE:
		return "Le froisse"
	return "Connaissance"


func to_dict() -> Dictionary:
	return {"other": other, "affinite": affinite, "rencontres": rencontres, "derniere": derniere}


static func from_dict(d: Dictionary) -> Relation:
	var r := Relation.new()
	r.other = int(d.get("other", -1))
	r.affinite = clampf(float(d.get("affinite", 0.0)), -1.0, 1.0)
	r.rencontres = int(d.get("rencontres", 0))
	r.derniere = float(d.get("derniere", 0.0))
	return r
