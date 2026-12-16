extends SceneTree
## THE ROBOT PLAYER (user, 2026-12-16): how hard each slot REALLY is once you use strikes
## and the bench, not just "does one forge land it". Per slot it plays four styles, no relics:
##   forge  - forge only, no strikes: exactly 1 / per-forge odds (worked out, not played)
##   free   - the 2 free strikes on each totem, no bench, no gold (what a Pristine slot allows)
##   bench  - free strikes + the 1-slot bench (keep the best part, swap it in, reorder)
##   paid   - bench + paid strikes while one strike has a real chance (>= PAID_MIN) and
##            the price is at most PAID_CAP; reports the gold spent too
## Result per style: forges per fill (and gold per fill for "paid"), measured over a budget
## of forges (renewal count: forges played / slots filled), so very hard slots still get a
## number, or "> budget" when the robot never filled them.
## Run: Godot --headless --path . -s res://tools/effort_sim.gd [-- --seed=N --budget=N]
## Writes docs/effort_report.md.

const BUDGET := 10000         # forges played per slot per style
const FREE := 2               # free strikes per new totem (Cfg.FREE_CHARGES)
const PAID_MIN := 0.02        # a paid strike only when it finishes the slot this often
const PAID_CAP := 14          # ... and costs at most this much

var g: Array = []             # groups: [part, chance]
var cum: PackedFloat64Array
var conds: Array = []
var _match: Dictionary = {}   # "a,b,c" -> bool
var _p1: Dictionary = {}      # "a,b,c|i" -> chance one strike at i finishes
var _p2: Dictionary = {}      # "a,b,c" -> best chance two strikes finish
var _keep: Dictionary = {}    # group -> best chance a random totem around it matches
var _outer: Array = []        # [group, weight] for the two-step looks: every group, or a sample when there are many
const SAMPLE_OVER := 40       # more groups than this: the two-step looks use a sample
const SAMPLE_N := 60
var rng := RandomNumberGenerator.new()


func _init() -> void:
	var seed_v := 1234
	var budget := BUDGET
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		if a.begins_with("--budget="):
			budget = int(a.substr(9))
	var m := Roller.default_mods()
	var outcomes := Odds.part_outcomes(m)
	if "--pool" in OS.get_cmdline_user_args():
		_rate_pool(outcomes, 1000 if budget == BUDGET else budget)
		quit()
		return
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var run := Stages.generate_run(r)
	var lines: Array[String] = []
	lines.append("# Robot player: real effort per slot (seed %d, no relics)" % seed_v)
	lines.append("")
	lines.append("Forges per fill. **forge** = luck only (1 / per-forge odds). **free** = 2 free strikes per totem, no bench (Pristine). **bench** = free strikes + 1 bench slot (a bench move after the free strikes is paid: gold after the slash). **paid** = bench + paid strikes (gold per fill after the slash). Budget %d forges per style." % budget)
	lines.append("")
	lines.append("| Stage | Row | Slot | Pristine | forge | free | bench (forges / gold) | paid (forges / gold) | easier than it looks |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	var t0 := Time.get_ticks_msec()
	# PROGRESS AND RESUME: each finished slot is saved at once to docs/effort_progress.md
	# ("slot N of 60" lines in the log too). Stop any time; run again and it carries on
	# from the next slot. --fresh starts over.
	var done: Array[String] = []
	var prog := "res://docs/effort_progress_%d_%d.md" % [seed_v, budget]
	if "--fresh" not in OS.get_cmdline_user_args() and FileAccess.file_exists(prog):
		for l in FileAccess.get_file_as_string(prog).split("\n", false):
			done.append(l)
	var total := 0
	for defs: Array in run:
		total += defs.size()
	var pf := FileAccess.open(prog, FileAccess.READ_WRITE if FileAccess.file_exists(prog) and not done.is_empty() else FileAccess.WRITE)
	pf.seek_end()
	print("Robot player: %d of %d slots already done, carrying on." % [done.size(), total])
	for st in run.size():
		var defs: Array = run[st]
		for i in defs.size():
			var n := st * 6 + i
			if n < done.size():
				lines.append(done[n])
				continue
			var d: Dictionary = defs[i]
			_setup(d.conds, outcomes)
			var forge := 1.0 / maxf(float(d.odds), 1e-18)
			# Slots with very many kinds of part are slow to look ahead on: fewer forges.
			var b := budget if g.size() <= SAMPLE_OVER else maxi(1000, budget / 10)
			var free := _play(b, false, false)
			var bench := _play(b, true, false)
			var paid := _play(b, true, true)
			var best := free if d.pristine else paid
			var ratio := forge / best.x if best.x > 0.0 else 0.0
			var row := 0 if i == 0 else (1 if i < 3 else 2)
			var line := "| %d | %s | %s | %s | %s | %s | %s / %s | %s / %s | %s |" % [st + 1, ["top", "middle", "bottom"][row],
				ShelfData.text_of({"conds": d.conds}), "yes" if d.pristine else "",
				_n(forge), _f(free), _f(bench), _g(bench), _f(paid), _g(paid), ("x%s" % _n(ratio)) if ratio > 0.0 else "?"]
			lines.append(line)
			pf.store_line(line)
			pf.flush()
			print("slot %d of %d done (stage %d) - %d s" % [n + 1, total, st + 1, (Time.get_ticks_msec() - t0) / 1000])
	pf.close()
	print("\n%d s" % ((Time.get_ticks_msec() - t0) / 1000))
	var f := FileAccess.open("res://docs/effort_report.md", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("\n".join(lines))
	quit()


func _setup(c: Array, outcomes: Array) -> void:
	conds = c
	g = Odds._groups(outcomes, conds, false)
	cum = PackedFloat64Array()
	var s := 0.0
	for e in g:
		s += float(e[1])
		cum.append(s)
	_match.clear()
	_p1.clear()
	_p2.clear()
	_keep.clear()
	_rk = -1.0
	_outer.clear()
	if g.size() <= SAMPLE_OVER:
		for x in g.size():
			_outer.append([x, float(g[x][1])])
	else:
		rng.seed = 7
		for n in SAMPLE_N:
			_outer.append([_roll(), 1.0 / SAMPLE_N])


func _roll() -> int:
	var x := rng.randf() * cum[cum.size() - 1]
	var lo := 0
	var hi := cum.size() - 1
	while lo < hi:
		var mid := (lo + hi) >> 1
		if cum[mid] < x:
			lo = mid + 1
		else:
			hi = mid
	return lo


func _key(t: Array) -> int:
	return (t[0] * 256 + t[1]) * 256 + t[2]


func _ok(t: Array) -> bool:
	var k := _key(t)
	if not _match.has(k):
		_match[k] = ShelfData.matches([g[t[0]][0], g[t[1]][0], g[t[2]][0]], conds)
	return _match[k]


## Chance that rerolling position i finishes the slot.
func p1(t: Array, i: int) -> float:
	var k := _key(t) * 4 + i
	if not _p1.has(k):
		var s := 0.0
		var u := t.duplicate()
		for x in g.size():
			u[i] = x
			if _ok(u):
				s += float(g[x][1])
		_p1[k] = s
	return _p1[k]


## Best chance that rerolling two positions finishes it.
func p2(t: Array) -> float:
	var k := _key(t)
	if not _p2.has(k):
		var best := 0.0
		for pair in [[0, 1], [0, 2], [1, 2]]:
			var s := 0.0
			var u := t.duplicate()
			for e in _outer:
				u[pair[0]] = e[0]
				s += float(e[1]) * p1(u, pair[1])
			best = maxf(best, s)
		_p2[k] = best
	return _p2[k]


## How promising a totem is: 1 if it fits, else the best one-strike chance, with the
## two-strike chance as a small tie-breaker (progress on slots that need two fixes).
func score(t: Array) -> float:
	if _ok(t):
		return 1.0
	var b := 0.0
	for i in 3:
		b = maxf(b, p1(t, i))
	if b > 0.0:
		return b
	return 0.001 * p2(t)   # needs two fixes: the two-strike chance shows progress


## Expected score after striking i.
func after_strike(t: Array, i: int) -> float:
	var s := 0.0
	var u := t.duplicate()
	for x in g.size():
		u[i] = x
		s += float(g[x][1]) * score(u)
	return s


## A part's worth on the bench: the best chance a totem built around it fits, with the two
## other parts random (at whichever position suits it).
func keep_value(x: int) -> float:
	if not _keep.has(x):
		var best := 0.0
		for i in 3:
			var s := 0.0
			var u := [0, 0, 0]
			u[i] = x
			var j := (i + 1) % 3
			var k := (i + 2) % 3
			for e in _outer:
				u[j] = e[0]
				s += float(e[1]) * p1(u, k)
			best = maxf(best, s)
		_keep[x] = best
	return _keep[x]


## Plays forges until `budget` is used; returns Vector2(forges per fill, gold per fill)
## (-1 when it never filled).
func _play(budget: int, use_bench: bool, pay: bool) -> Vector2:
	rng.seed = 99
	var forges := 0
	var fills := 0
	var gold := 0
	var bench := -1
	while forges < budget:
		forges += 1
		var t := [_roll(), _roll(), _roll()]
		var free := FREE
		var paid := 0
		while not _ok(t):
			# The options this totem has, each with the score it leads to.
			var best_v := score(t)
			var best_a := []
			var can := free > 0 or (pay and Cfg.strike_price(paid) <= PAID_CAP)
			if not can:
				break
			for i in 3:
				var v := after_strike(t, i)
				if v > best_v:
					best_v = v
					best_a = ["strike", i]
			# Reorder: swap two parts (one strike).
			for pair in [[0, 1], [0, 2], [1, 2]]:
				var u := t.duplicate()
				u[pair[0]] = t[pair[1]]
				u[pair[1]] = t[pair[0]]
				var v := score(u)
				if v > best_v:
					best_v = v
					best_a = ["swap", pair]
			if use_bench and bench >= 0:
				for i in 3:
					var u := t.duplicate()
					u[i] = bench
					var v := score(u)
					if v > best_v:
						best_v = v
						best_a = ["bench", i]
			if best_a.is_empty():
				break
			# A paid strike only when it is likely enough to finish the slot.
			if free <= 0:
				var finish := 0.0
				match best_a[0]:
					"strike": finish = p1(t, best_a[1])
					_: finish = best_v
				if finish < PAID_MIN:
					break
				gold += Cfg.strike_price(paid)
				paid += 1
			else:
				free -= 1
			match best_a[0]:
				"strike":
					t[best_a[1]] = _roll()
				"swap":
					var a: int = t[best_a[1][0]]
					t[best_a[1][0]] = t[best_a[1][1]]
					t[best_a[1][1]] = a
				"bench":
					var a: int = t[best_a[1]]
					t[best_a[1]] = bench
					bench = a
		if _ok(t):
			fills += 1
			# Each slot is filled once in a run: the next try starts from scratch.
			if use_bench:
				bench = -1
			continue
		# Giving up on this totem: bench its best part when it is clearly worth more than the
		# one on the bench (x1.2) and than a random part. A bench move is a strike: a free
		# one if left, else a paid one (gold counted), as a player would do it.
		if use_bench:
			var top := -1
			var top_v := maxf(keep_value(bench) if bench >= 0 else 0.0, _random_keep()) * 1.2
			for i in 3:
				var v := keep_value(t[i])
				if v > top_v:
					top_v = v
					top = t[i]
			if top >= 0:
				if free > 0:
					free -= 1
				else:
					gold += Cfg.strike_price(paid)
					paid += 1
				bench = top
	if fills == 0:
		return Vector2(-1, -1)
	return Vector2(float(forges) / fills, float(gold) / fills)


## After a fill the bench part stays (the next fill of the same slot can use it).
func _useful_after(_x: int) -> bool:
	return true


func _n(v: float) -> String:
	if v >= 1e6:
		return "%.1fM" % (v / 1e6)
	if v >= 1e4:
		return "%dk" % roundi(v / 1000.0)
	if v >= 100:
		return "%d" % roundi(v)
	if v >= 10:
		return "%.0f" % v
	return "%.1f" % v


func _f(v: Vector2) -> String:
	return ("> %s" % _n(BUDGET)) if v.x < 0.0 else _n(v.x)


func _g(v: Vector2) -> String:
	return "-" if v.x < 0.0 else "%d" % roundi(v.y)


## What an average part is worth on the bench (below this, benching it is pointless).
var _rk := -1.0
func _random_keep() -> float:
	if _rk < 0.0:
		_rk = 0.0
		for e in _outer:
			_rk += float(e[1]) * keep_value(e[0])
	return _rk


## WHOLE-LIST MODE (--pool): rates every slot in data/slot_pool.json, one JSON line per slot
## in docs/effort_pool.jsonl: {"i", "d" (per-forge difficulty), "free", "bench", "bench_gold",
## "paid", "paid_gold"} (forges and gold per fill; -1 = never filled within the budget).
## Saved line by line: stop any time, run again and it carries on (--fresh starts over).
func _rate_pool(outcomes: Array, budget: int) -> void:
	var pool := Stages.pool()
	var path := "res://docs/effort_pool.jsonl"
	var done := 0
	if "--fresh" not in OS.get_cmdline_user_args() and FileAccess.file_exists(path):
		done = FileAccess.get_file_as_string(path).split("\n", false).size()
	var f := FileAccess.open(path, FileAccess.READ_WRITE if done > 0 else FileAccess.WRITE)
	f.seek_end()
	print("Robot player, whole list: %d of %d slots already done, carrying on." % [done, pool.size()])
	var t0 := Time.get_ticks_msec()
	for i in range(done, pool.size()):
		var e: Dictionary = pool[i]
		_setup(e.conds, outcomes)
		var b := budget if g.size() <= SAMPLE_OVER else maxi(300, budget / 3)
		var free := _play(b, false, false)
		var bench := _play(b, true, false)
		var paid := _play(b, true, true)
		f.store_line(JSON.stringify({"i": i, "d": snappedf(float(e.d), 0.001), "free": snappedf(free.x, 0.01),
			"bench": snappedf(bench.x, 0.01), "bench_gold": snappedf(bench.y, 0.1),
			"paid": snappedf(paid.x, 0.01), "paid_gold": snappedf(paid.y, 0.1)}))
		f.flush()
		var s := (Time.get_ticks_msec() - t0) / 1000
		print("slot %d of %d done - %d s" % [i + 1, pool.size(), s])
	f.close()
	print("Whole list done.")
