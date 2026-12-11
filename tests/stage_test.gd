extends SceneTree
## Deals 10 stages for a few seeds and prints each slot with its odds and band.

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	Stages.pool()
	print("pool load %d ms" % (Time.get_ticks_msec() - t0))
	for seed_ in [1, 2]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_
		print("== seed ", seed_)
		for st in range(1, 11):
			var t1 := Time.get_ticks_msec()
			var defs := Stages.generate(st, rng)
			var line := "stage %d (%d ms):" % [st, Time.get_ticks_msec() - t1]
			print(line)
			for d in defs:
				var o := Odds.slot_odds(d.conds, Roller.default_mods(), Odds.part_outcomes(Roller.default_mods()))
				print("   %s%s  %s  [1 in %d]" % ["[P] " if d.pristine else "", ShelfData.text_of(d), Odds.pct(o), roundi(1.0 / o)])
	quit()
