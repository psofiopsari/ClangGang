class_name Potion
extends RefCounted
## A potion on the bench (Handoff 2, 7b): a one-time active that takes one bench slot and
## is used by dragging it onto its target. Its rules live in Cfg.POTIONS / Game.use_potion.

var id: StringName


static func make(potion_id: StringName) -> Potion:
	var p := Potion.new()
	p.id = potion_id
	return p


func data() -> Dictionary:
	return Cfg.potion(id)


func title() -> String:
	return String(data().get("name", id))
