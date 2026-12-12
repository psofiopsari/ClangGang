extends SceneTree
## Prints the numbers Handoff 2 asks about: average weapon sale vs forge cost,
## and the odds of each stage's top slot for a few seeds.
## Run: --headless --path . -s res://tools/economy_report.gd

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var m := Roller.default_mods()
	var n := 200000
	var vals: Array[int] = []
	var total := 0
	for i in n:
		var v := 0
		for p: Part in Roller.roll_weapon(rng, m, i + 1):
			v += p.value()
		vals.append(v)
		total += v
	vals.sort()
	var below := 0
	for v in vals:
		if v < Cfg.FORGE_COST:
			below += 1
	print("weapon sale: mean %.2f  median %d  p90 %d  p99 %d   forge cost %d   sells for less than the cost: %.1f%%" % [
		float(total) / n, vals[n / 2], vals[n * 9 / 10], vals[n * 99 / 100], Cfg.FORGE_COST, 100.0 * below / n])
	print("net gold per forge (sale - cost): %+.2f on average" % (float(total) / n - Cfg.FORGE_COST))
	var outcomes := Odds.part_outcomes(m)
	for s in [1, 2, 3]:
		var r := RandomNumberGenerator.new()
		r.seed = hash("stage:%d" % s)
		var line := "seed %d top slots:" % s
		var run := Stages.generate_run(r)
		for st in range(1, Stages.COUNT + 1):
			var top: Dictionary = run[st - 1][0]
			var o := Odds.slot_odds(top.conds, m, outcomes)
			line += "  %d: 1 in %s" % [st, _short(1.0 / o)]
		print(line)
	quit()


func _short(x: float) -> String:
	if x >= 1e6:
		return "%.1fM" % (x / 1e6)
	if x >= 1e3:
		return "%.1fk" % (x / 1e3)
	return str(roundi(x))
