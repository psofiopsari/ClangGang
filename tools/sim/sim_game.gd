extends "res://scripts/game.gd"
## The real game for the robot playtester (tools/run_sim.gd): every rule is game.gd's own.
## Only the slot chances SHOWN on screen are switched off (slow, and no rule reads them
## except Tuning Fork, which gets the slot's plain chance), and nothing is ever saved.

func refresh_odds() -> void:
	compute_odds()


func compute_odds() -> void:
	for s in shelf:
		s.odds = float(s.def.get("odds", 0.0))


func _hall_check() -> void:
	pass


func save_progress() -> void:
	pass
