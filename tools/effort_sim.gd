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
	if "--new" in OS.get_cmdline_user_args():
		_rate_new(1000 if budget == BUDGET else budget)
		quit()
		return
	if "--relics" in OS.get_cmdline_user_args():
		_rate_relics(1000 if budget == BUDGET else budget, "--limit" in OS.get_cmdline_user_args())
		quit()
		return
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
	_after.clear()
	_pair.clear()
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
	var k := _key_but(t, i)
	if not _p1.has(k):
		var s := 0.0
		var u := t.duplicate()
		for x in g.size():
			u[i] = x
			if _ok(u):
				s += float(g[x][1])
		_p1[k] = s
	return _p1[k]


## The part being rerolled doesn't matter: only the other two are in the key.
func _key_but(t: Array, i: int) -> int:
	return (((0 if i == 0 else t[0]) * 256 + (0 if i == 1 else t[1])) * 256 + (0 if i == 2 else t[2])) * 4 + i


## Best chance that rerolling two positions finishes it.
func p2(t: Array) -> float:
	var k := _key(t)
	if not _p2.has(k):
		var best := 0.0
		for pair in [[0, 1], [0, 2], [1, 2]]:
			var stay: int = 3 - pair[0] - pair[1]   # the one part that stays decides it
			var pk: int = t[stay] * 4 + stay
			if not _pair.has(pk):
				var s := 0.0
				var u := t.duplicate()
				for e in _outer:
					u[pair[0]] = e[0]
					s += float(e[1]) * p1(u, pair[1])
				_pair[pk] = s
			best = maxf(best, _pair[pk])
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
var _after: Dictionary = {}
var _pair: Dictionary = {}
func after_strike(t: Array, i: int) -> float:
	var k := _key_but(t, i)
	if _after.has(k):
		return _after[k]
	var s := 0.0
	var u := t.duplicate()
	for x in g.size():
		u[i] = x
		s += float(g[x][1]) * score(u)
	_after[k] = s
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
	var pots := 0.0
	while forges < budget:
		forges += 1
		pots += potion_rate
		var t := [_roll(), _roll(), _roll()]
		var free := FREE
		var paid := 0
		while not _ok(t):
			# The options this totem has, each with the score it leads to.
			var best_v := score(t)
			var best_a := []
			var can := free > 0 or (pay and Cfg.strike_price(paid, coupon) <= PAID_CAP)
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
				gold += Cfg.strike_price(paid, coupon)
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
		# Out of strikes: a potion that turns one part into a fitting one finishes it.
		if not _ok(t) and pots >= 1.0 and _potion_fix(t):
			pots -= 1.0
			potions_used += 1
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


## RELIC MODE (--relics, user 2026-12-17: "run the robot test with relics"): the whole slot
## list again, the "paid" style only, three times, as a player at three points of a run:
##   early (stages 1-3) 2 relics, mid (4-6) 4 relics, late (7-10) 6 relics.
## Relics: for each slot the robot sees 3 shop offers per relic it may own (rolled by the
## shop's tier odds, Cfg.RELIC_TIER_WEIGHTS) and keeps the ones that raise THIS slot's
## per-forge odds the most (a player buying for their hardest slot). Only relics the robot
## understands count: every odds relic (rarity, shape, colour, double, rainbow, Ketchup,
## Beach Ball, Disco Ball...) and Coupon (cheaper paid strikes). Gold for relics is ignored.
## Potions: one per shop (Cfg.SHOP_EVERY forges), saved up; when it gives up on a totem it
## drinks one if a single shape, colour or one-step rarity change (Booster) would finish it.
## Each loadout is played without and with potions. One JSON line per slot in
## docs/effort_relics.jsonl: {"i", "d", per loadout: "<name>_d" (odds with its relics),
## "<name>" (forges per fill), "<name>_pot" (with potions), "<name>_gold", "<name>_relics"}.
## Resumes like --pool (--fresh starts over).
const LOADOUTS := [["early", 2], ["mid", 4], ["late", 6]]
var potion_rate := 0.0     # potions gained per forge (0 = none)
var coupon := 0            # paid strikes this much cheaper
var potions_used := 0
var _relics: Array[StringName] = []


func _rate_relics(budget: int, _limit: bool) -> void:
	var pool := Stages.pool()
	var path := "res://docs/effort_relics.jsonl"
	var done := 0
	if "--fresh" not in OS.get_cmdline_user_args() and FileAccess.file_exists(path):
		done = FileAccess.get_file_as_string(path).split("\n", false).size()
	var f := FileAccess.open(path, FileAccess.READ_WRITE if done > 0 else FileAccess.WRITE)
	f.seek_end()
	var only := -1
	var every := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		if a.begins_with("--count="):
			only = int(a.substr(8))
	print("Robot player with relics: %d of %d slots already done, carrying on." % [done, pool.size()])
	var t0 := Time.get_ticks_msec()
	# --every=N rates every Nth slot (the list is sorted by difficulty, so every level is covered).
	var stop := pool.size() if only < 0 else mini(pool.size(), (done + only) * every)
	for i in range(done * every, stop, every):
		var e: Dictionary = pool[i]
		var out := {"i": i, "d": snappedf(float(e.d), 0.001)}
		_rate_entry(e, i, budget, out)
		f.store_line(JSON.stringify(out))
		f.flush()
		print("slot %d of %d done - %d s" % [i + 1, pool.size(), (Time.get_ticks_msec() - t0) / 1000])
	f.close()
	print("Relic run done." if stop == pool.size() else "Stopped early.")


## The relics the robot owns for this slot: up to `n`, from 3 offers per relic, greedy by
## how much each raises the slot's odds (Coupon is taken when nothing raises them).
func _pick_relics(c: Array, n: int, seed_i: int) -> Array[StringName]:
	var r := RandomNumberGenerator.new()
	r.seed = seed_i * 7919 + n
	var offers: Array[StringName] = []
	for k in n * 3:
		var tier := Chances.pick(r, Chances.normalized(Cfg.RELIC_TIER_WEIGHTS))
		var of_tier := Cfg.RELICS.filter(func(x: Dictionary) -> bool: return x.tier == tier)
		if not of_tier.is_empty():
			offers.append(of_tier[r.randi() % of_tier.size()].id)
	var owned: Array[StringName] = []
	_set_relics(owned)
	var known := {}   # mods -> odds: most relics don't change the odds, so don't work them out again
	var base := _known_odds(c, known)
	while owned.size() < n and not offers.is_empty():
		var best := -1
		var best_v := base
		var tried := {}
		for k in offers.size():
			var id: StringName = offers[k]
			if tried.has(id):
				continue
			tried[id] = true
			var rd := Cfg.relic(id)
			if owned.has(id) and (not rd.get("stack", false) or owned.count(id) >= int(rd.get("max", 1 << 30))):
				continue
			_set_relics(owned + [id])
			var v := _known_odds(c, known)
			if v > best_v * 1.0001:
				best_v = v
				best = k
		if best < 0:
			var ci := offers.find(&"spark_plug")
			if ci < 0 or owned.count(&"spark_plug") >= int(Cfg.relic(&"spark_plug").get("max", 1 << 30)):
				break
			best = ci
		owned.append(offers[best])
		offers.remove_at(best)
		base = best_v
	_set_relics(owned)
	return owned


var _outcomes := {}   # mods -> every part with its chance

func _outcomes_for(m: Dictionary) -> Array:
	var k := str(m.rarity, m.shape, m.color, m.double, m.gilded)
	if not _outcomes.has(k):
		if _outcomes.size() > 40:
			_outcomes.clear()
		_outcomes[k] = Odds.part_outcomes(m)
	return _outcomes[k]


func _known_odds(c: Array, known: Dictionary) -> float:
	var m := _mods()
	var k := str(m)
	if not known.has(k):
		known[k] = Odds.slot_odds(c, m, _outcomes_for(m))
	return known[k]


## A potion that finishes the totem: one part changed in shape, colour, or rarity one step up.
func _potion_fix(t: Array) -> bool:
	for i in 3:
		var cur: Part = g[t[i]][0]
		var u := t.duplicate()
		for x in g.size():
			var p: Part = g[x][0]
			var same_r := p.rarity == cur.rarity
			var same_sc := p.shape == cur.shape and p.color == cur.color
			var plain := not p.is_double() and not cur.is_double()
			var one := plain and ((same_r and (p.shape == cur.shape) != (p.color == cur.color)) or (same_sc and p.rarity == cur.rarity + 1))
			if not one:
				continue
			u[i] = x
			if _ok(u):
				t[i] = x
				return true
	return false


func _set_relics(ids: Array) -> void:
	_relics.clear()
	for id in ids:
		_relics.append(id)
	Part.red_triangle_wild = _relics.has(&"triangle_truth")
	Part.rainbow_wild = _relics.has(&"beach_ball")
	Part.circle_wild = _relics.has(&"disco_ball")


## The odds relics, as GameState.mods() works them out (keep the two the same).
func _mods() -> Dictionary:
	var m := Roller.default_mods()
	var n := _relics.count(&"fine_metal")
	if n > 0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.UNCOMMON, Cfg.FINE_METAL_POINTS * n)[0]
	n = _relics.count(&"lucky_anvil")
	if n > 0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.RARE, Cfg.LUCKY_ANVIL_POINTS * n)[0]
	for r in Cfg.RELICS:
		if r.has("shape_up") and _relics.has(r.id):
			m.shape = Chances.raise(m.shape, int(r.shape_up), Cfg.SHAPE_RELIC_POINTS * _relics.count(r.id))
	n = _relics.count(&"star_seeker")
	if n > 0:
		m.shape = Chances.raise(m.shape, Cfg.Shape.STAR, Cfg.STAR_SEEKER_STEP * n)
	n = _relics.count(&"wild_seeds")
	if n > 0:
		m.shape = Chances.raise(m.shape, Cfg.Shape.WILD, Cfg.WILD_SEEDS_POINTS * n)
	var rainbow := Cfg.RAINBOW_DUST_POINTS * _relics.count(&"rainbow_dust")
	if rainbow > 0.0:
		m.color = Chances.raise(m.color, Cfg.Col.RAINBOW, rainbow)
	for r in Cfg.RELICS:
		if r.has("crayon") and _relics.has(r.id):
			m.color = Chances.raise(m.color, int(r.crayon), Cfg.CRAYON_POINTS * _relics.count(r.id))
	m.double = minf(1.0, m.double + Cfg.TWIN_SEEDS_POINTS * _relics.count(&"twin_seeds"))
	m.gilded = _relics.has(&"gilded_edge")
	m.truth = _relics.has(&"triangle_truth")
	m.beach = _relics.has(&"beach_ball")
	m.disco = _relics.has(&"disco_ball")
	return m


## One slot through the three relic loadouts, without and with potions (fills `out`).
func _rate_entry(e: Dictionary, i: int, budget: int, out: Dictionary) -> void:
	for lo in LOADOUTS:
		var picked := _pick_relics(e.conds, int(lo[1]), i)
		_set_relics(picked)
		var m: Dictionary = _mods()
		coupon = Cfg.COUPON_OFF * _relics.count(&"spark_plug")
		var outcomes := _outcomes_for(m)
		_setup(e.conds, outcomes)
		var b := budget if g.size() <= SAMPLE_OVER else maxi(300, budget / 3)
		potion_rate = 0.0
		var plain := _play(b, true, true)
		potion_rate = 1.0 / Cfg.SHOP_EVERY
		var pot := _play(b, true, true)
		var odds := Odds.slot_odds(e.conds, m, outcomes)
		out[lo[0] + "_d"] = snappedf(-log(maxf(odds, 1e-18)) / log(10.0), 0.001)
		out[lo[0]] = snappedf(plain.x, 0.01)
		out[lo[0] + "_gold"] = snappedf(plain.y, 0.1)
		out[lo[0] + "_pot"] = snappedf(pot.x, 0.01)
		out[lo[0] + "_relics"] = ",".join(picked.map(func(x: StringName) -> String: return str(x)))
	_set_relics([])
	potion_rate = 0.0
	coupon = 0


## NEW-SLOTS MODE (--new, 2026-12-19): rates only the pool slots that have no measured rate
## yet (not in data/slot_fill.json), like --relics, one JSON line per slot WITH ITS KEY in
## docs/effort_new.jsonl (positions in the pool move when it is rebuilt; keys don't).
## Resumes. --every=N rates every Nth new slot. Then tools/build_fill_rates.gd -- --merge.
func _rate_new(budget: int) -> void:
	var rated := Stages.rates()
	var path := "res://docs/effort_new.jsonl"
	# --shard=K/N (2026-12-21): run N robots side by side; shard K rates every Nth slot of the
	# to-do list into its own file (docs/effort_new_sK.jsonl); append them to effort_new.jsonl after.
	var shard := 0
	var shards := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shard="):
			shard = int(a.substr(8).get_slice("/", 0))
			shards = maxi(1, int(a.substr(8).get_slice("/", 1)))
	var out_path := path if shards == 1 else "res://docs/effort_new_s%d.jsonl" % shard
	var have := {}
	if FileAccess.file_exists(path):
		for l in FileAccess.get_file_as_string(path).split("\n", false):
			have[(JSON.parse_string(l) as Dictionary).key] = true
	if out_path != path and FileAccess.file_exists(out_path):
		for l in FileAccess.get_file_as_string(out_path).split("\n", false):
			have[(JSON.parse_string(l) as Dictionary).key] = true
	var every := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
	var todo: Array = []
	var k := 0
	for i in Stages.pool().size():
		var e: Dictionary = Stages.pool()[i]
		if rated.has(e.key):
			continue
		if "--rarity-kinds" in OS.get_cmdline_user_args() and not (e.conds as Array).any(func(c: Dictionary) -> bool: return c.t in ["rarity_mix", "rarity_max_at", "rarity_max"] or (c.t == "exactly" and c.kind == "rarity")):
			continue   # (2026-12-21) only the new rarity kinds
		if "--slot-new" in OS.get_cmdline_user_args() and not e.has("new"):
			continue   # (2026-12-28) only data/slot_new.json
		if k % every == 0 and not have.has(e.key):
			todo.append(i)
		k += 1
	if shards > 1:
		todo = todo.filter(func(i: int) -> bool: return todo.find(i) % shards == shard)
	var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
	f.seek_end()
	print("Robot player, new slots: %d unrated in the pool, %d done, %d to go." % [k, have.size(), todo.size()])
	var t0 := Time.get_ticks_msec()
	var n := 0
	for i in todo:
		var e: Dictionary = Stages.pool()[i]
		var out := {"key": e.key, "d": snappedf(float(e.d), 0.001)}
		_rate_entry(e, i, budget, out)
		f.store_line(JSON.stringify(out))
		f.flush()
		n += 1
		print("new slot %d of %d done - %d s" % [n, todo.size(), (Time.get_ticks_msec() - t0) / 1000])
	f.close()
	print("New slots done.")
