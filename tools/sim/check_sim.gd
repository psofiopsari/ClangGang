extends SceneTree
## Checks the robot playtester against known numbers:
## the chances it thinks with, and the books of the runs in --in=<file>.
## Godot --headless --path . -s res://tools/sim/check_sim.gd -- --in=<runs.jsonl>

func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var bad := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var m := Roller.default_mods()
	var out := Odds.part_outcomes(m)
	var totems: Array = []
	for i in 40:
		totems.append(Roller.roll_totem(rng, m, 1))
	# 1. A forge's chance for a slot, from its groups, against the slot pool's exact odds.
	var pool := Stages.pool()
	var tried := 0
	var worst := 0.0
	var worst1 := 0.0
	for k in 400:
		if tried >= 25:
			break
		var e: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		var mo = load("res://tools/sim/slot_model.gd").new()
		mo.setup(e.conds, out)
		mo.set_odds(out, totems, rng)
		if mo.n > 14:
			continue
		tried += 1
		var p := 0.0
		for a in mo.n:
			for b in mo.n:
				for c in mo.n:
					if mo.fits(a, b, c):
						p += mo.w[a] * mo.w[b] * mo.w[c]
		worst = maxf(worst, absf(p / float(e.odds) - 1.0))
		# 2. One strike: its chance against 4,000 real strikes of the same spot.
		var t: Array = totems[k % 40]
		var pos: int = k % 3
		var q: float = 1.0 if ShelfData.matches(t, e.conds) else mo.strike_v(1, mo.group(t[0]), mo.group(t[1]), mo.group(t[2]), pos)
		if q < 1.0:
			var hit := 0
			for z in 4000:
				var u := t.duplicate()
				u[pos] = Roller.roll_part(rng, m)
				if ShelfData.matches(u, e.conds):
					hit += 1
			worst1 = maxf(worst1, absf(hit / 4000.0 - q) / maxf(sqrt(q * (1.0 - q) / 4000.0), 0.0003))
	print("%s slot chances agree with the game's (25 slots, worst off by %.4f%%)" % ["ok  " if worst < 0.001 else "FAIL", worst * 100.0])
	print("%s one-strike chances agree with real strikes (worst %.1f standard errors)" % ["ok  " if worst1 < 4.0 else "FAIL", worst1])
	bad += int(worst >= 0.001) + int(worst1 >= 4.0)
	# 3. The books: gold in minus gold out is the gold at the end; limits and shops are right.
	var runs := 0
	var gold_off := 0
	var over := 0
	var shops_off := 0
	var refused := 0
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--in="):
			continue
		for line in FileAccess.get_file_as_string(a.substr(5)).split("\n", false):
			var r: Dictionary = JSON.parse_string(line)
			runs += 1
			var sum := float(Cfg.START_GOLD)
			for d: Dictionary in r.ledger:
				for v in d.values():
					sum += float(v)
			if absf(sum - float(r.gold)) > 0.5:
				gold_off += 1
			refused += int(r.refused)
			var extra: bool = (r.relics as Array).has("batteries") or (r.relics as Array).has("umbrella") or (r.potion_used as Dictionary).has("extra_time")
			for f: Array in r.fills:
				if not extra and int(f[2]) > Stages.limit(int(f[0])):
					over += 1
			if not (r.relics as Array).has("early_bird") and absi(int(r.shops) - int(r.forges) / Cfg.SHOP_EVERY) > 1:
				shops_off += 1
	for c in [["gold books add up", gold_off], ["no stage went over its forge limit", over], ["shops came every %d forges" % Cfg.SHOP_EVERY, shops_off], ["no refused moves", refused]]:
		print("%s %s (%d runs, %d wrong)" % ["ok  " if c[1] == 0 else "FAIL", c[0], runs, c[1]])
		bad += int(c[1] > 0)
	print("SIM CHECK %s" % ("PASSED" if bad == 0 else "FAILED"))
	quit()
