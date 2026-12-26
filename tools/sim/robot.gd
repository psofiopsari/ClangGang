extends RefCounted
## A robot that plays whole runs of The Forge through the real game (sim_game.gd), pressing
## the same buttons as a person. It knows only what a player can see: the slots of this
## stage, the anvil, the bench, the shop and the chances. Three styles, see STYLES.

const Model := preload("res://tools/sim/slot_model.gd")

## look: strikes thought ahead; steps: bench/potion moves combined in one plan; save: keeps
## parts on the bench; pay: how much a chance is worth in gold (1 = full); swaps: reorders;
## slip: the chance to miss a good move and just forge on.
const STYLES := {
	"careless": {"look": 1, "steps": 1, "save": false, "pay": 0.3, "swaps": false, "slip": 0.25, "reroll": 0.0},
	"normal": {"look": 2, "steps": 1, "save": true, "pay": 0.7, "swaps": false, "slip": 0.05, "reroll": 5.0},
	"careful": {"look": 3, "steps": 2, "save": true, "pay": 1.0, "swaps": true, "slip": 0.0, "reroll": 3.0},
}
const TOTEMS := 60            # random forges it imagines to judge a slot
const FILL_FLOOR := 0.00001

var g                          # the game
var style: Dictionary
var style_name := ""
var shop_mode := "taste"       # taste / random / none
var taste := {}                # relic id -> score (higher = wanted more)
var rng := RandomNumberGenerator.new()
var say := Callable()          # step-by-step log
var models := {}               # conds text -> Model
var _odds_key := ""
var _outcomes: Array = []
var _totems: Array = []
var led: Array = []            # per stage gold in and out
var rec := {}


func _log(s: String) -> void:
	if say.is_valid():
		say.call("st%d f%d left%d gold%d | %s" % [g.stage, g.forges, g.forges_left(), g.gold, s])


func _book(kind: String, amount: int) -> void:
	var d: Dictionary = led[g.stage - 1]
	d[kind] = int(d.get(kind, 0)) + amount


# --- What it thinks -----------------------------------------------------------

func refresh() -> void:
	var m: Dictionary = g.mods()
	var flags := "%s%s%s" % [Part.red_triangle_wild, Part.rainbow_wild, Part.circle_wild]
	if rec.get("flags", "") != flags:
		rec.flags = flags
		models.clear()
	var key := JSON.stringify(m) + flags
	if key != _odds_key:
		_odds_key = key
		var strike: Dictionary = m.duplicate()
		strike.mirror = 0.0
		strike.mid_floor = -1
		_outcomes = Odds.part_outcomes(strike)
		_totems = []
		for i in TOTEMS:
			_totems.append(Roller.roll_totem(rng, m, 1))
		for k in models:
			models[k].stale = true
	for i in g.shelf.size():
		if g.shelf[i].totem == null:
			model(i)


func model(i: int):
	var conds: Array = g.shelf[i].def.conds
	var tag: Array = g.shelf[i].get("robot", [])   # its name, worked out once
	if tag.is_empty() or tag[0] != conds.size():
		tag = [conds.size(), JSON.stringify(conds)]
		g.shelf[i].robot = tag
	var k: String = tag[1]
	if not models.has(k):
		var fresh := Model.new()
		fresh.setup(conds, _outcomes)
		models[k] = {"m": fresh, "stale": true}
	var e: Dictionary = models[k]
	if e.stale:
		e.m.set_odds(_outcomes, _totems, rng)
		e.stale = false
	return e.m


func open_slots() -> Array:
	var out: Array = []
	for i in g.shelf.size():
		if g.shelf[i].totem == null:
			out.append(i)
	return out


func bench_parts() -> Array:
	return g.bench.filter(func(p: Variant) -> bool: return p is Part)


func installs(i: int) -> int:
	if g.shelf[i].def.get("pristine", false):
		return 1 if g.has_relic(&"small_hammer") else 0
	return 2 if style.save else 1


func rate_of(i: int, parts: Array) -> float:
	var m = model(i)
	var ids: Array = parts.map(func(p: Part) -> int: return m.group(p))
	return m.rate(mini(g.max_charges(), 4), ids, installs(i))


## What filling slot `i` right now is worth to it, in gold: forges saved, and far more when
## the stage may not be finished in time.
func worth(i: int, parts: Array) -> float:
	return _worth(rate_of(i, parts))


func _worth(r: float) -> float:
	r = maxf(r, 1e-7)
	var left: int = g.forges_left()
	var fill := 1.0 - pow(1.0 - minf(r, 0.999), left)
	var run: float = 80.0 + g.gold * (2.0 if g.stage == Stages.COUNT else 1.0)
	return Stages.LEFTOVER_BONUS * minf(1.0 / r, left) + run * -log(maxf(fill, FILL_FLOOR))


## What a gold coin is worth now: less and less when the stage will probably be lost.
func gold_worth() -> float:
	var s := 1.0
	var left: int = g.forges_left()
	if left <= 0:
		return 0.03
	for i: int in open_slots():
		s *= 1.0 - pow(1.0 - minf(rate_of(i, bench_parts()), 0.999), left)
	return clampf(s * 1.5, 0.05, 1.0)


## Fishing: what one more strike is worth because it may turn up a part to save.
func fishing() -> float:
	if g.bench.all(func(p: Variant) -> bool: return p is Potion):
		return 0.0
	var parts := bench_parts()
	var room: bool = g.free_bench_slot() >= 0
	var out := 0.0
	for i: int in open_slots():
		if installs(i) == 0:
			continue
		var m = model(i)
		var now := worth(i, parts)
		if now < 40.0:
			continue
		var got := 0.0
		for x in m.n:
			if m.w[x] < 0.00002:
				continue
			var best := now
			if room:
				best = worth(i, parts + [m.reps[x]])
			else:
				for b in parts.size():
					var rest := parts.duplicate()
					rest[b] = m.reps[x]
					best = minf(best, worth(i, rest))
			got += m.w[x] * maxf(0.0, now - best)
		out = maxf(out, got)
	return out


## How much easier the open slots get with these parts on the bench instead of the present ones.
func bench_gain(parts: Array) -> float:
	var now := bench_parts()
	var gain := 0.0
	for i: int in open_slots():
		if installs(i) > 0:
			gain += worth(i, now) - worth(i, parts)
	return gain


# --- One totem ----------------------------------------------------------------

func play_totem() -> void:
	for guard in 60:
		if g.stage_done or g.is_won or g.lost or not g.has_totem():
			return
		if not g.fitting.is_empty():
			_place()
			continue
		if rng.randf() < style.slip:
			_log("misses what it could do")
			return
		if not _best_move():
			return


func _place() -> void:
	var best := -1
	var top := -INF
	for i: int in g.fitting:
		var x := worth(i, bench_parts())
		if style_name == "careless":
			x = rng.randf()
		if x > top:
			top = x
			best = i
	var before: int = g.gold
	var text: String = g.shelf[best].text
	var filled: int = g.filled_count()
	g.place(best)
	_log("FILLS slot %d (%s)" % [best, text])
	_note_fill(best, filled, before)


func _note_fill(slot: int, _filled: int, before: int) -> void:
	# The stage bonus is booked apart from the slot's own pay.
	var bonus := 0
	if g.stage_done or g.is_won:
		bonus = int(g.stage_log[-1].bonus)
	_book("bonus", bonus)
	_book("slots", g.gold - before - bonus)
	rec.fills.append([g.stage, slot, g.stage_forges()])


## Every plan for this totem: some bench/potion/swap moves, then strikes. Does the first move
## of the best plan. False when nothing is worth doing.
func _best_move() -> bool:
	var free: int = g.charges
	var parts := bench_parts()
	var start := {"t": g.anvil.duplicate(), "used": 0, "cost": 0.0, "first": [], "b": range(g.bench.size()), "clean": g.is_pristine(), "inst": g.hammer_used}
	var plans := [start]
	var layer := [start]
	for step in int(style.steps) + (1 if free >= 2 and style.save else 0):
		var next: Array = []
		for p: Dictionary in layer:
			next.append_array(_moves(p, step))
		plans.append_array(next)
		layer = next
		if plans.size() > 400:
			break
	var coin := gold_worth()
	var best := 0.5
	var act: Array = []
	var why := ""
	for i: int in open_slots():
		var m = model(i)
		var need: bool = g.shelf[i].def.get("pristine", false)
		var u := worth(i, parts)
		for p: Dictionary in plans:
			if need and not p.clean:
				continue
			var a: int = m.group(p.t[0])
			var b: int = m.group(p.t[1])
			var c: int = m.group(p.t[2])
			var spare: int = free - int(p.used)
			var pay := 0.0
			if spare < 0:
				pay = _strike_gold(-spare)
			if pay > g.gold:
				continue
			for extra in 3:
				var k: int = maxi(0, spare) + extra
				if k > 0 and p.t.size() == 3:
					pass
				var cost: float = pay + (_strike_gold(maxi(0, -spare) + extra) - pay if extra > 0 else 0.0)
				if cost > g.gold:
					break
				var depth: int = mini(k, int(style.look) + 1)
				var chance: float = m.v(depth, a, b, c)
				if chance <= 0.0:
					continue
				var value: float = chance * u * (1.0 if cost == 0.0 else float(style.pay)) - cost * coin - float(p.cost)
				if value > best:
					if p.first.is_empty():
						var pos := 0
						var bv := -1.0
						for q in 3:
							var sv: float = m.strike_v(depth, a, b, c, q)
							if sv > bv:
								bv = sv
								pos = q
						# Striking a valuable part throws away its sale.
						if g.anvil[pos] != null:
							value -= maxf(0.0, g.part_sell_value(g.anvil[pos]) - 2.0) * (1.0 - chance)
						if value > best:
							best = value
							act = ["strike", pos]
							why = "slot %d, %.1f%%" % [i, chance * 100.0]
					else:
						if p.first[0] == "install" and chance < 1.0:
							var after: Array = []
							for x in g.bench.size():
								var q = g.bench[x] if x != p.first[1] else g.anvil[p.first[2]]
								if q is Part:
									after.append(q)
							value += minf(0.0, bench_gain(after)) * (1.0 - chance)
						if value <= best:
							continue
						best = value
						act = p.first
						why = "slot %d, %.1f%%" % [i, chance * 100.0]
	# Or keep a part for later.
	if style.save:
		var cost := 0.0 if free > 0 or g._shoebox_free() else float(g.gold_strike_cost())
		if cost <= g.gold:
			for pos in 3:
				if g.anvil[pos] == null:
					continue
				for b in g.bench.size():
					if g.bench[b] is Potion:
						continue
					var after: Array = []
					for x in g.bench.size():
						if x != b and g.bench[x] is Part:
							after.append(g.bench[x])
					after.append(g.anvil[pos])
					var gain := bench_gain(after) * 0.9 - cost * coin
					if g.bench[b] is Part:
						gain += 0.1 * ((g.anvil[pos] as Part).value() - (g.bench[b] as Part).value())
					if gain > maxf(best, 3.0):
						best = gain
						act = ["keep", pos, b]
						why = "worth %.0f" % gain
	# Or strike the least useful part, hoping for one to save.
	if style.save and act.is_empty() or style.save and act[0] == "strike":
		var cost: float = 0.0 if free > 0 else float(g.gold_strike_cost())
		if cost <= g.gold:
			var low := 0
			for pos in 3:
				if g.anvil[pos] == null:
					low = pos
					break
				if g.anvil[low] != null and (g.anvil[pos] as Part).value() < (g.anvil[low] as Part).value():
					low = pos
			var f := fishing() * (1.0 if cost == 0.0 else float(style.pay)) - cost * coin
			if g.anvil[low] != null:
				f -= maxf(0.0, g.part_sell_value(g.anvil[low]) - 2.0)
			if f > best:
				best = f
				act = ["strike", low]
				why = "fishing for a part, worth %.0f" % f
	if act.is_empty():
		return false
	return _do(act, why)


func _strike_gold(n: int) -> float:
	var s := 0.0
	for k in n:
		s += Cfg.strike_price(g.paid_strikes + k, g.strike_off())
	return s


## The bench, swap and potion moves from a plan, as further plans. What a potion will do is
## the robot's expectation (its tooltip); the game does the real thing.
func _moves(p: Dictionary, step: int) -> Array:
	var out: Array = []
	var t: Array = p.t
	for b: int in p.b:
		var it = g.bench[b]
		if it is Part:
			for pos in 3:
				var u := t.duplicate()
				u[pos] = it
				var clean: bool = p.clean and g.has_relic(&"small_hammer") and int(p.inst) < Cfg.SMALL_HAMMER_FREE_PARTS
				var used: int = 0 if g._shoebox_free() and t[pos] != null and int(p.used) == 0 and p.first.is_empty() else 1
				out.append(_plan(p, u, used, 0.0, ["install", b, pos], b, clean, 1))
		elif it is Potion and step <= int(style.steps):
			var d: Dictionary = it.data()
			var cost: float = Cfg.potion_price(d) * 0.5
			if d.target == &"part":
				for pos in 3:
					for u: Array in _potion_result(it.id, d, t, pos):
						out.append(_plan(p, u, 0, cost, ["potion", b, pos], b, false, 0))
			elif it.id == &"refill" and g.charges == 0:
				out.append(_plan(p, t, -g.max_charges(), cost, ["potion", b, 0], b, false, 0))
			elif it.id == &"soap" and not p.clean and t.all(func(x: Variant) -> bool: return x != null):
				out.append(_plan(p, t, 0, cost, ["potion", b, 0], b, true, 0))
	if style.swaps and step == 0:
		for pair in [[0, 1], [1, 2], [0, 2]]:
			var u := t.duplicate()
			u[pair[0]] = t[pair[1]]
			u[pair[1]] = t[pair[0]]
			out.append(_plan(p, u, 1, 0.0, ["swap", pair[0], pair[1]], -1, p.clean, 0))
	return out


func _plan(p: Dictionary, t: Array, used: int, cost: float, act: Array, b: int, clean: bool, inst: int) -> Dictionary:
	return {"t": t, "used": int(p.used) + used, "cost": float(p.cost) + cost, "first": act if p.first.is_empty() else p.first,
		"b": p.b.filter(func(x: int) -> bool: return x != b), "clean": clean, "inst": int(p.inst) + inst}


func _potion_result(id: StringName, d: Dictionary, t: Array, pos: int) -> Array:
	if t[pos] == null or id in [&"gamble", &"double"]:
		return []   # a gamble is not a plan
	var q: Part = (t[pos] as Part).copy()
	var above: Part = t[pos - 1] if pos > 0 else null
	if d.has("shape"):
		q.shape = int(d.shape)
		if q.is_double():
			q.shape2 = int(d.shape)
	elif d.has("color"):
		q.color = int(d.color)
		if q.is_double():
			q.color2 = int(d.color)
	elif id == &"downgrade" and q.rarity > 0:
		q.rarity -= 1
	elif id == &"booster" and q.rarity < Cfg.Rarity.MYTHIC:
		q.rarity += 1
	elif id == &"echo" and above != null:
		q.shape = above.shape
		q.shape2 = above.shape2
		q.color2 = -1 if q.shape2 < 0 else (q.color2 if q.color2 >= 0 else q.color)
	elif id == &"tint" and above != null:
		q.color = above.color
	elif id == &"mirror" and above != null:
		q = above.copy()
	else:
		return []
	var p: Part = t[pos]
	if q.shape == p.shape and q.shape2 == p.shape2 and q.color == p.color and q.color2 == p.color2 and q.rarity == p.rarity:
		return []   # nothing would change
	var u := t.duplicate()
	u[pos] = q
	return [u]


func _do(act: Array, why: String) -> bool:
	var before: int = g.gold
	var ok := false
	var name := ""
	match act[0]:
		"strike":
			var was: Part = g.anvil[act[1]]
			ok = g.strike(act[1])
			name = "strikes %s: %s -> %s" % [Cfg.POS_NAMES[act[1]], was.title() if was != null else "gap", g.anvil[act[1]].title()]
			rec.strikes += 1
			if g.gold < before:
				rec.paid_strikes += 1
		"install":
			name = "bench %s to %s" % [g.bench[act[1]].title(), Cfg.POS_NAMES[act[2]]]
			ok = g.bench_to_anvil(act[1], act[2])
			rec.installs += 1
		"swap":
			ok = g.anvil_swap(act[1], act[2])
			name = "swaps %s and %s" % [Cfg.POS_NAMES[act[1]], Cfg.POS_NAMES[act[2]]]
		"keep":
			name = "keeps %s" % g.anvil[act[1]].title()
			ok = g.anvil_to_bench(act[1], act[2])
			rec.keeps += 1
		"potion":
			var id: StringName = g.bench[act[1]].id
			ok = g.use_potion(act[1], act[2])
			name = "drinks %s on %s" % [id, Cfg.POS_NAMES[act[2]]]
			if ok:
				_count("potion_used", id)
				if not g.fitting.is_empty():
					_count("potion_finished", id)
	_book("strikes", g.gold - before)
	_log("%s  (%s)%s" % [name, why, "" if ok else "  REFUSED"])
	if not ok:
		rec.refused += 1
	return ok


func _count(what: String, id: StringName) -> void:
	rec[what][String(id)] = int(rec[what].get(String(id), 0)) + 1


## Potions for a slot or the stage, and Midas, before the next forge.
func _side_potions() -> void:
	if style_name == "careless" and rng.randf() < 0.7:
		return
	for b in g.bench.size():
		if not (g.bench[b] is Potion) or g.stage_done or g.is_won:
			continue
		var id: StringName = g.bench[b].id
		var hard := -1
		var top := 0.0
		for i: int in open_slots():
			if g.potion_can_slot(b, i):
				var u := worth(i, bench_parts())
				if u > top:
					top = u
					hard = i
		var used := false
		var before: int = g.gold
		var filled: int = g.filled_count()
		if id in [&"wish", &"smudge", &"mulligan"] and hard >= 0:
			var limit := 25.0 if id != &"mulligan" else 60.0
			if top > limit:
				used = g.use_potion_slot(b, hard)
				if used and g.filled_count() > filled:
					_note_fill(hard, filled, before)
					_count("potion_finished", id)
		elif id == &"extra_time" and g.forges_left() <= 3:
			used = g.use_potion(b, 0)
		elif id == &"midas" and g.has_totem() and g.totem_price() >= 15:
			used = g.use_potion(b, 0)
		elif id in [&"gamble", &"double"] and g.has_totem() and g.forges_left() <= 3:
			used = g.use_potion(b, 0)
		if used:
			_count("potion_used", id)
			_log("drinks %s%s" % [id, " on slot %d" % hard if hard >= 0 else ""])


# --- The shop -----------------------------------------------------------------

func shop() -> void:
	rec.shops += 1
	for round in 4:
		refresh()
		_shop_relics()
		if shop_mode != "none":
			_shop_parts()
			_shop_potions()
		if float(style.reroll) <= 0.0 or g.gold < g.reroll_price() * float(style.reroll):
			break
		var before: int = g.gold
		g.reroll_shop()
		_book("rerolls", g.gold - before)
		_log("rerolls the shop")
	g.close_shop()


## Gold it keeps for strikes.
func reserve() -> int:
	return 0 if style_name == "careless" else 15 + 5 * g.stage if g.stage < 9 else 120


func _shop_relics() -> void:
	if shop_mode == "none":
		return
	var order: Array = range(g.shop_relics.size())
	if shop_mode == "random" or style_name == "careless":
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = order[i]
			order[i] = order[j]
			order[j] = t
	else:
		order.sort_custom(func(a: int, b: int) -> bool: return _want(g.shop_relics[a].id) > _want(g.shop_relics[b].id))
	for i: int in order:
		var o: Dictionary = g.shop_relics[i]
		var price: int = g.offer_price(o)
		if o.sold or g.gold - price < reserve():
			continue
		if shop_mode == "taste" and style_name != "careless" and _want(o.id) < 0.0:
			continue
		if g.buy_relic(i):
			_book("relics", -price)
			rec.bought.append([String(o.id), g.stage, g.forges, price])
			_log("buys relic %s for %d" % [Cfg.relic(o.id).name, price])


func _want(id: StringName) -> float:
	return float(taste.get(String(id), 0.0))


func _shop_parts() -> void:
	refresh()
	for i in g.shop_parts.size():
		var o: Dictionary = g.shop_parts[i]
		var price: int = g.offer_price(o)
		if o.sold or g.gold < price:
			continue
		var slot: int = g.free_bench_slot()
		var after := bench_parts()
		after.append(o.part)
		var out := -1
		if slot < 0:
			# Full: would it be better than the worst part there?
			var top := -INF
			for b in g.bench.size():
				if g.bench[b] is Part:
					var rest := bench_parts()
					rest.erase(g.bench[b])
					rest.append(o.part)
					var x := bench_gain(rest)
					if x > top:
						top = x
						out = b
						after = rest
			if out < 0:
				continue
		var gain := bench_gain(after) * float(style.pay)
		if style_name == "careless":
			gain = 1000.0 if out < 0 and price < g.gold / 3 and rng.randf() < 0.3 else 0.0
		if gain < price * 1.2:
			continue
		if out >= 0:
			var was: int = g.gold
			g.bin_bench(out)
			_book("recycled", g.gold - was)
		if g.buy_part(i):
			_book("parts", -price)
			rec.parts_bought += 1
			_log("buys part %s for %d (worth %.0f)" % [o.part.title(), price, gain])


func _shop_potions() -> void:
	for i in g.shop_potions.size():
		var o: Dictionary = g.shop_potions[i]
		var price: int = g.offer_price(o)
		if o.sold or g.free_bench_slot() < 0 or g.gold - price < reserve():
			continue
		# One bench slot stays free for parts, unless it is a strong potion.
		var strong: bool = int(Cfg.potion(o.id).tier) >= Cfg.Tier.RARE
		var room: int = g.bench.count(null)
		if shop_mode == "random" or style_name == "careless":
			if rng.randf() < 0.5:
				continue
		elif o.id in [&"gamble", &"downgrade", &"midas"] or room < 2 and not strong and g.stage < 8:
			continue
		if g.buy_potion(i):
			_book("potions", -price)
			_count("potion_bought", o.id)
			_log("buys potion %s for %d" % [o.id, price])


# --- A whole run --------------------------------------------------------------

func play_run(seed_v: int, given: Array) -> Dictionary:
	rng.seed = hash("robot:%d:%s" % [seed_v, style_name])
	models.clear()
	_odds_key = ""
	rec = {"seed": seed_v, "style": style_name, "shop": shop_mode, "given": given.map(func(x: Variant) -> String: return String(x)),
		"bought": [], "fills": [], "strikes": 0, "paid_strikes": 0, "installs": 0, "keeps": 0, "refused": 0, "shops": 0, "parts_bought": 0,
		"potion_bought": {}, "potion_used": {}, "potion_finished": {}, "gold_at": []}
	led = []
	for i in Stages.COUNT:
		led.append({})
	g.new_run(seed_v)
	rec.tops = g.pyramids.map(func(s: Array) -> Array: return Stages._rule_kinds(s[0].conds))   # each stage's top slot rules
	for id in given:
		g.gain_relic(StringName(id))
	var guard := 0
	while not g.is_won and not g.lost and guard < 5000:
		guard += 1
		if g.stage_done:
			rec.gold_at.append(g.gold)
			_log("STAGE %d CLEARED, relics %s" % [g.stage, g.relics])
			var before: int = g.gold
			g.next_stage()
			_book("start", g.gold - before)
			continue
		if g.shop_waiting():
			g.open_shop()
		if g.shop_is_open:
			shop()
			refresh()
			# The totem that opened the shop is still on the anvil.
			play_totem()
			continue
		if g.out_of_forges():
			refresh()
			play_totem()
			_side_potions()
			if g.stage_done or g.is_won or g.lost or not g.out_of_forges():
				continue
			if not g.has_totem() or not _best_move():
				g.end_run()
			continue
		_side_potions()
		if g.stage_done or g.is_won:
			continue
		var before: int = g.gold
		g.cooldown_left = 0.0
		if not g.forge():
			g.end_run()
			break
		_book("sales", g.gold - before)
		if say.is_valid():
			_log("forges: %s" % " / ".join(g.anvil.map(func(p: Part) -> String: return p.title())))
		if g.shop_waiting():
			continue
		if g.forges % 5 == 0 or g.stage_forges() == 1:
			refresh()   # chances that creep up are looked at now and then
		play_totem()
	rec.won = g.is_won
	rec.stage = g.stage
	rec.filled = (g.stage - 1) * 6 + g.filled_count()
	rec.forges = g.forges
	rec.gold = g.gold
	rec.relics = g.relics.map(func(id: StringName) -> String: return String(id))
	rec.relic_stats = g.relic_stats.duplicate(true)
	rec.ledger = led
	rec.left = []
	if g.lost:
		for i: int in open_slots():
			rec.left.append([i, g.shelf[i].text, bool(g.shelf[i].def.get("pristine", false)), (g.shelf[i].def.conds as Array).map(func(c: Dictionary) -> String: return c.t + (":" + str(c.kind) if c.has("kind") else ""))])
	rec.erase("flags")
	_log("RUN %s at stage %d, %d slots filled" % ["WON" if g.is_won else "LOST", g.stage, rec.filled])
	return rec
