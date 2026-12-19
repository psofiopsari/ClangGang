extends SceneTree
## Builds data/slot_fill.json from the robot's relic run (docs/effort_relics.jsonl):
## for every rated pool slot, forges per fill with relics and potions at the three
## loadouts (early = stages 1-3, mid = 4-6, late = 7-10). Prints how many slots fall in
## each fill band per stage (fill chance = 1 - (1 - 1/f)^limit, the stage's forge limit),
## and the measured fill of the slots the current d-bands deal per row.
## Run: --headless --path . -s res://tools/build_fill_rates.gd
const BANDS := [0.0, 0.10, 0.25, 0.50, 0.75, 0.90, 0.99, 1.01]

func _init() -> void:
	var pool := Stages.pool()
	var out := {}
	# --merge (2026-12-19): keep data/slot_fill.json and add the new slots the robot rated
	# (docs/effort_new.jsonl, by key). Without it the file is rebuilt from the relic run by
	# pool POSITION, which is only right while the pool is the one that run used.
	if "--merge" in OS.get_cmdline_user_args():
		out = Stages.rates().duplicate()
		for l in FileAccess.get_file_as_string("res://docs/effort_new.jsonl").split("\n", false):
			var o: Dictionary = JSON.parse_string(l)
			out[o.key] = {"early": float(o.early_pot), "mid": float(o.mid_pot), "late": float(o.late_pot)}
	else:
		push_error("Rebuilding from docs/effort_relics.jsonl by position: only right for the pool that run used. Use -- --merge after a pool rebuild.")
		quit()
		return
	var f := FileAccess.open("res://data/slot_fill.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", true))
	f.close()
	print("slots rated: ", out.size(), " of ", pool.size())
	var head := "stage |"
	for b in BANDS.size() - 1:
		head += " %d-%d%% |" % [roundi(BANDS[b] * 100), mini(100, roundi(BANDS[b + 1] * 100))]
	print(head)
	for st in range(1, 11):
		var counts := []
		counts.resize(BANDS.size() - 1)
		counts.fill(0)
		for k in out:
			var c := Stages.fill_chance(out[k], st)
			for b in BANDS.size() - 1:
				if c >= BANDS[b] and c < BANDS[b + 1]:
					counts[b] += 1
		var line := "%d |" % st
		for n in counts:
			line += " %d |" % n
		print(line)
	print("measured fill of the slots in today's d-bands (median, rated slots only)")
	for st in range(1, 11):
		var line := "%d |" % st
		for row in 3:
			var b := Stages.band(st, row)
			var cs: Array = []
			for e: Dictionary in pool:
				if e.d >= b.x and e.d <= b.y and out.has(e.key):
					cs.append(Stages.fill_chance(out[e.key], st))
			cs.sort()
			line += " %s %d%% (%d) |" % [["top", "mid", "bot"][row], roundi(100 * cs[cs.size() / 2]) if cs.size() > 0 else -1, cs.size()]
		print(line)
	quit()
