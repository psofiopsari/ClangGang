extends Node
## Autoload Game: all run state and rules. Views read it and call its methods,
## and listen to its signals. Never touched by views directly.

signal changed
signal forged(weapon: Array)
signal sold(amount: int)
signal paid(amount: int)
signal struck(pos: int)
signal denied(reason: String, where: String)
signal placed(slot: int)
signal slot_started_fitting
signal shop_opened
signal shop_closed
signal won
signal charge_ready
signal relic_gained(id: StringName)
signal bench_changed
signal odds_changed
signal stage_cleared(stage: int, bonus: int)
signal slot_paid(slot: int, amount: int)
signal fit_warned            # a press that would throw away a fitting weapon was held back
signal stage_started(stage: int)
signal binned(slot: int, amount: int)
signal run_lost                 # out of forges with slots unfilled (Stages.LIMIT_ENDS_RUN)

var seed_value := 0
var rng_forge := RandomNumberGenerator.new()
var rng_shop := RandomNumberGenerator.new()
var rng_stage := RandomNumberGenerator.new()

var stage := 1                  # 1 .. Stages.COUNT
var stage_done := false        # all slots filled, waiting for Continue
var pyramids: Array = []        # all 10 stages' slot lists, dealt at the start of the run
var lost := false              # the run ended: out of forges with slots unfilled
var carry := 0                 # forges carried into this stage (Stages.LIMIT_CARRIES)

var gold := 0
var free_forge := false        # the forge after placing a weapon costs nothing
var forges := 0
var stage_start_forges := 0     # `forges` when this stage was dealt
var stage_log: Array[Dictionary] = []   # per cleared stage: {stage, forges, target, bonus}
var last_record: Dictionary = {}      # the finished run, as saved (see save_run)
var since_shop := 0             # forges since the shop last opened
var elapsed := 0.0
var timing := false

var anvil: Array = []            # [] = nothing on the anvil, else 3 entries (Part or null)
var anvil_struck := false       # a strike or bench move touched this weapon (not a straight forge)
var paid_strikes := 0           # gold strikes on this weapon (each one costs more); 0 after a forge
var cooldown_left := 0.0
var charges := 0
var charge_progress := 0.0       # seconds toward the next free charge

var shelf: Array[Dictionary] = []   # {def, text, weapon (Array or null), odds (float)}
var bench: Array = []               # Part or null per slot
var relics: Array[StringName] = []

var shop_is_open := false
var shop_relics: Array[Dictionary] = []   # {id, price, sold}
var shop_parts: Array[Dictionary] = []    # {part, price, sold}
var is_won := false
var fitting: Array[int] = []

## Slot chances: worked out on a background thread when relics change them, cached
## by slot and relic set. Tests turn the thread off to read results at once.
var odds_in_background := true
var _odds_cache: Dictionary = {}     # "conds|mods" -> chance
var _odds_job := 0
var _odds_task := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	new_run()


func new_run(with_seed: int = -1) -> void:
	if with_seed < 0:
		randomize()
		with_seed = randi() % 1000000
	seed_value = with_seed
	rng_forge.seed = hash("forge:%d" % seed_value)
	rng_shop.seed = hash("shop:%d" % seed_value)
	rng_stage.seed = hash("stage:%d" % seed_value)
	stage = 1
	stage_done = false
	lost = false
	carry = 0
	pyramids = Stages.generate_run(rng_stage)
	gold = Cfg.START_GOLD
	free_forge = false
	forges = 0
	stage_log = []
	last_record = {}
	since_shop = 0
	elapsed = 0.0
	timing = false
	anvil = []
	cooldown_left = 0.0
	relics = []
	charges = max_charges()
	charge_progress = 0.0
	bench = []
	bench.resize(Cfg.BENCH_START)
	shop_is_open = false
	shop_relics = []
	shop_parts = []
	is_won = false
	fitting = []
	_deal_stage()
	changed.emit()
	bench_changed.emit()


func _process(delta: float) -> void:
	if is_won:
		return
	if timing:
		elapsed += delta
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - delta)
	if charges < max_charges():
		charge_progress += delta
		var need := refill_time()
		if charge_progress >= need:
			charge_progress -= need
			charges += 1
			if charges >= max_charges():
				charge_progress = 0.0
			Sfx.charge_ready()
			charge_ready.emit()
			changed.emit()


# --- Relic-driven numbers --------------------------------------------------

func has_relic(id: StringName) -> bool:
	return relics.has(id)


func mods() -> Dictionary:
	var m := Roller.default_mods()
	if has_relic(&"star_seeker"):
		m.shape = Chances.raise(m.shape, Cfg.Shape.STAR, Cfg.STAR_SEEKER_POINTS)
	if has_relic(&"prism"):
		m.color = Chances.raise(m.color, Cfg.Col.RAINBOW, Cfg.PRISM_POINTS)
	m.lucky = has_relic(&"lucky_anvil")
	return m


func refill_time() -> float:
	return Cfg.QUICK_HANDS_REFILL if has_relic(&"quick_hands") else Cfg.CHARGE_REFILL


## The gold price of the next paid strike on this weapon (rises with each one).
func gold_strike_cost() -> int:
	return Cfg.strike_price(paid_strikes, Cfg.CHEAP_HANDS_OFF if has_relic(&"cheap_hands") else 0)


## Pay for one strike: a free charge, else gold at the rising price. False (and a "Not
## enough gold" denial at `where`) when neither is there.
func _pay_strike(where: String) -> bool:
	if charges > 0:
		if charges >= max_charges():
			charge_progress = 0.0
		charges -= 1
		return true
	var cost := gold_strike_cost()
	if gold >= cost:
		gold -= cost
		paid_strikes += 1
		paid.emit(cost)
		return true
	Sfx.denied()
	denied.emit("Not enough gold", where)
	return false


func strike_text() -> String:
	return "Strike: free" if charges > 0 else "Strike: %d gold" % gold_strike_cost()


func bench_capacity() -> int:
	return Cfg.BENCH_START + (Cfg.DEEP_BENCH_SLOTS if has_relic(&"deep_bench") else 0)


func forges_to_shop() -> int:
	return maxi(1, shop_every() - since_shop)


func shop_every() -> int:
	return Cfg.SHOP_BELL_EVERY if has_relic(&"shop_bell") else Cfg.SHOP_EVERY


func max_charges() -> int:
	return Cfg.FREE_CHARGES + (Cfg.THIRD_HAND_CHARGES if has_relic(&"third_hand") else 0)


func forge_cooldown() -> float:
	return Cfg.HOT_IRON_COOLDOWN if has_relic(&"hot_iron") else Cfg.FORGE_COOLDOWN


## A shop price after relics (Haggler).
func shop_cost(base: int) -> int:
	if has_relic(&"haggler"):
		return maxi(1, roundi(base * (1.0 - Cfg.HAGGLER_DISCOUNT)))
	return base


# --- The forge -----------------------------------------------------------

func has_weapon() -> bool:
	return not anvil.is_empty()


func weapon_price() -> int:
	var v := 0
	for p: Part in anvil:
		if p != null:
			v += p.value()
	return v


## What the next forge costs: free right after placing a weapon on the shelf.
func forge_cost() -> int:
	return 0 if free_forge else Cfg.FORGE_COST


## True when gold plus the sale of the weapon on the anvil can't cover the forge.
func forge_short() -> bool:
	return gold + (weapon_price() if has_weapon() else 0) < forge_cost()


func can_forge() -> bool:
	return not is_won and not lost and not stage_done and not shop_is_open and cooldown_left <= 0.0


## Forge a new weapon. Selling the one on the anvil first, automatically.
## `forced` (debug) replaces the roll.
func forge(forced: Array = []) -> bool:
	if not can_forge():
		return false
	if out_of_forges():
		Sfx.denied()
		denied.emit("No forges left this stage", "")
		return false
	if has_weapon():
		_sell_anvil()
	# Pay for the forge. Short on gold, it takes what you have, so you are never stuck.
	var pay := mini(forge_cost(), gold)
	free_forge = false
	if pay > 0:
		gold -= pay
		paid.emit(pay)
	forges += 1
	timing = true
	cooldown_left = forge_cooldown()
	if forced.is_empty():
		anvil = Roller.roll_weapon(rng_forge, mods(), forges)
	else:
		anvil = forced
	anvil_struck = false
	paid_strikes = 0
	Sfx.forge()
	var best := 0
	var special := false
	for p: Part in anvil:
		best = maxi(best, p.rarity)
		special = special or p.special_count() > 0
	Sfx.forge_roll(best, special)
	forged.emit(anvil)
	_anvil_changed()
	since_shop += 1
	if since_shop >= shop_every():
		open_shop()
	return true


func _sell_anvil() -> void:
	var price := weapon_price()
	anvil = []
	add_gold(price)
	Sfx.sell()
	sold.emit(price)


func add_gold(n: int) -> void:
	gold += n
	changed.emit()


# --- Safety net -----------------------------------------------------------
# Player presses go through try_forge / try_strike. While the weapon fits a slot:
# for FIT_PAUSE s after the fit appears presses are ignored (spam, a held key), and
# after that the first press only warns (fit_warned); a second press within
# FIT_CONFIRM s goes ahead. forge() and strike() themselves never ask.

const FIT_PAUSE := 0.4
const FIT_CONFIRM := 1.5
var _fit_pause_until := 0
var _fit_confirm_until := 0
var last_guarded := false     # the last try_ was held back by the safety net


func try_forge() -> bool:
	return _guard_ok() and forge()


func try_strike(pos: int) -> bool:
	return _guard_ok() and strike(pos)


## True while the next press would go ahead despite a fit (the warning was shown).
func fit_confirm_waiting() -> bool:
	return not fitting.is_empty() and Time.get_ticks_msec() < _fit_confirm_until


func _guard_ok() -> bool:
	last_guarded = false
	if fitting.is_empty() or is_won or stage_done or shop_is_open:
		return true
	var now := Time.get_ticks_msec()
	if now < _fit_pause_until:
		last_guarded = true
		return false
	if now < _fit_confirm_until:
		_fit_confirm_until = 0
		return true
	_fit_confirm_until = now + roundi(FIT_CONFIRM * 1000.0)
	last_guarded = true
	fit_warned.emit()
	return false


# --- Strikes -------------------------------------------------------------

## Strike only the part at `pos` (shape, colour, rarity and double all re-roll).
func strike(pos: int) -> bool:
	if not has_weapon() or is_won or lost or stage_done or shop_is_open:
		return false
	if not _pay_strike("anvil:%d" % pos):
		return false
	var old: Part = anvil[pos]
	var p := Roller.roll_part(rng_forge, mods())
	if has_relic(&"mould") and old != null:
		p.shape = old.shape
		if p.is_double() and old.is_double():
			p.shape2 = old.shape2
	if has_relic(&"whetstone") and old != null:
		p.rarity = maxi(p.rarity, old.rarity)
	if has_relic(&"dye_lock") and old != null:
		p.color = old.color
		if p.is_double() and old.is_double():
			p.color2 = old.color2
	anvil[pos] = p
	anvil_struck = true
	if has_relic(&"echo"):
		for n in [pos - 1, pos + 1]:
			if n < 0 or n > 2 or anvil[n] == null:
				continue
			if rng_forge.randf() < Cfg.ECHO_CHANCE:
				var q: Part = anvil[n]
				q.color = p.color
				if q.is_double():
					q.color2 = p.color
	Sfx.strike()
	Sfx.forge_roll(p.rarity, p.special_count() > 0)
	struck.emit(pos)
	_anvil_changed()
	return true


# --- The shelf -----------------------------------------------------------

func slot_fits(i: int) -> bool:
	if shelf[i].weapon != null or not has_weapon():
		return false
	if shelf[i].def.get("pristine", false) and not ShelfData.pristine(anvil):
		return false
	return ShelfData.matches(anvil, shelf[i].def.conds)


## STRAIGHT FORGE: the weapon came right off the forge: no strikes, no bench or shop parts.
## (Pristine allows strikes; this does not.) For the Hall of Fame, the album and relics later.
func is_straight() -> bool:
	return has_weapon() and not anvil_struck and ShelfData.pristine(anvil)


## The weapon matches the slot except that it isn't Pristine (for a hint).
func slot_needs_pristine(i: int) -> bool:
	return shelf[i].weapon == null and has_weapon() and shelf[i].def.get("pristine", false) \
		and not ShelfData.pristine(anvil) and ShelfData.matches(anvil, shelf[i].def.conds)


func place(i: int) -> bool:
	if not slot_fits(i) or shop_is_open or is_won or lost or stage_done:
		return false
	if has_relic(&"showcase"):
		var price := weapon_price()
		gold += price
		sold.emit(price)
	shelf[i].weapon = anvil
	free_forge = true
	var pay: int = shelf[i].gold
	if pay > 0:
		gold += pay
		slot_paid.emit(i, pay)
	if has_relic(&"second_wind") and charges < max_charges():
		charges = max_charges()
		charge_progress = 0.0
		charge_ready.emit()
	anvil = []
	Sfx.place()
	placed.emit(i)
	_anvil_changed()
	_check_win()
	# Out of forges with nothing left on the anvil: nothing more can be done.
	if out_of_forges() and not stage_done and not is_won:
		end_run()
	return true


## Forges spent on this stage so far.
func stage_forges() -> int:
	return forges - stage_start_forges


## This stage's forge limit (plus any carried forges).
func forge_limit() -> int:
	return Stages.limit(stage) + carry


func forges_left() -> int:
	return maxi(0, forge_limit() - stage_forges())


## The limit is used up (only matters when it ends runs).
func out_of_forges() -> bool:
	return Stages.LIMIT_ENDS_RUN and forges_left() <= 0


## Out of forges: the weapon on the anvil (if any) can still be struck and placed; with
## nothing placeable left the player ends the run (or it ends itself with an empty anvil).
func end_run() -> void:
	if lost or is_won or stage_done:
		return
	lost = true
	timing = false
	Sfx.denied()
	run_lost.emit()
	changed.emit()


func filled_count() -> int:
	var n := 0
	for s in shelf:
		if s.weapon != null:
			n += 1
	return n


func _check_win() -> void:
	if filled_count() < shelf.size():
		return
	var used := stage_forges()
	var left := forge_limit() - used
	var b := Stages.bonus(left)
	stage_log.append({"stage": stage, "forges": used, "limit": forge_limit(), "bonus": b})
	carry = maxi(0, left) if Stages.LIMIT_CARRIES else 0
	gold += b
	if stage >= Stages.COUNT:
		is_won = true
		timing = false
		save_run()
		Sfx.win()
		won.emit()
		changed.emit()
		return
	stage_done = true
	Sfx.win()
	stage_cleared.emit(stage, b)
	changed.emit()


## Continue after a cleared stage: the next stage's shelf. Gold, relics and the bench stay.
func next_stage() -> void:
	if not stage_done:
		return
	stage_done = false
	stage += 1
	_deal_stage()
	changed.emit()


func _deal_stage() -> void:
	stage_start_forges = forges
	set_shelf(pyramids[stage - 1], true)
	stage_started.emit(stage)


## Put these slot definitions on the shelf (tests use fixed ones).
func set_shelf(defs: Array, background := false) -> void:
	shelf = []
	for d: Dictionary in defs:
		shelf.append({"def": d, "text": ShelfData.text_of(d), "weapon": null, "odds": 0.0, "gold": 0})
	fitting = []
	if background:
		refresh_odds()
	else:
		compute_odds()
	# What each slot pays: from its chance without relics, so relics never change it.
	for s in shelf:
		s.gold = Stages.slot_gold(float(s.def.odds) if s.def.has("odds") else s.odds)
	_anvil_changed()


## Debug: fill the shelf and clear the stage.
func debug_clear_stage() -> void:
	for s in shelf:
		if s.weapon == null:
			s.weapon = [Part.make(0, 0, 0), Part.make(0, 0, 0), Part.make(0, 0, 0)]
	_check_win()


func _anvil_changed() -> void:
	var now: Array[int] = []
	for i in shelf.size():
		if slot_fits(i):
			now.append(i)
	var new_fit := false
	for i in now:
		if not fitting.has(i):
			new_fit = true
	fitting = now
	if new_fit:
		# Safety net: a fresh fit ignores Forge and strike presses for a moment.
		_fit_pause_until = Time.get_ticks_msec() + roundi(FIT_PAUSE * 1000.0)
		_fit_confirm_until = 0
		Sfx.slot_fits()
		slot_started_fitting.emit()
	changed.emit()

## Exact odds per slot, per forge, before strikes (relics that change rolls count).
func compute_odds() -> void:
	var m := mods()
	var outcomes := Odds.part_outcomes(m)
	for s in shelf:
		var key := _odds_key(s.def.conds, m)
		if not _odds_cache.has(key):
			_odds_cache[key] = Odds.slot_odds(s.def.conds, m, outcomes)
		s.odds = _odds_cache[key]
	odds_changed.emit()


func _odds_key(conds: Array, m: Dictionary) -> String:
	return JSON.stringify(conds) + "|" + JSON.stringify(m)


## The same as compute_odds without freezing the game: known chances (the slot pool's,
## or cached) show at once; the rest are worked out on a thread. Until they arrive a
## slot keeps its old number (or the pool's chance without relics).
func refresh_odds() -> void:
	if not odds_in_background:
		compute_odds()
		return
	var m := mods()
	var base := Roller.default_mods()
	var todo: Array = []
	for s in shelf:
		if s.def.has("odds"):
			_odds_cache[_odds_key(s.def.conds, base)] = float(s.def.odds)
			if s.odds <= 0.0:
				s.odds = float(s.def.odds)
		var key := _odds_key(s.def.conds, m)
		if _odds_cache.has(key):
			s.odds = _odds_cache[key]
		elif not todo.has(s.def.conds):
			todo.append(s.def.conds)
	odds_changed.emit()
	if todo.is_empty():
		return
	_odds_job += 1
	var job := _odds_job
	_wait_odds_task()
	_odds_task = WorkerThreadPool.add_task(func() -> void:
		var outcomes := Odds.part_outcomes(m)
		var res: Array = []
		for c in todo:
			res.append(Odds.slot_odds(c, m, outcomes))
		_apply_odds.call_deferred(job, m, todo, res))


func _apply_odds(job: int, m: Dictionary, todo: Array, res: Array) -> void:
	_wait_odds_task()
	for i in todo.size():
		_odds_cache[_odds_key(todo[i], m)] = res[i]
	if job != _odds_job:
		return
	var now := mods()
	for s in shelf:
		var key := _odds_key(s.def.conds, now)
		if _odds_cache.has(key):
			s.odds = _odds_cache[key]
	odds_changed.emit()
	changed.emit()


func _wait_odds_task() -> void:
	if _odds_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_odds_task)
		_odds_task = -1


func _exit_tree() -> void:
	_wait_odds_task()


func odds_text(p: float) -> String:
	if p <= 0.0:
		return "impossible"
	if 1.0 / p < 1.5:
		return "almost every forge"
	return "about 1 in %s per forge" % one_in(p)


## 1 / p rounded for reading: 7, 35, 3,200, 1,000,000 (two significant figures from 200).
static func one_in(p: float) -> String:
	var n := 1.0 / maxf(p, 1e-18)
	var r: float
	if n < 20:
		r = roundf(n)
	elif n < 200:
		r = roundf(n / 5.0) * 5
	else:
		var step := pow(10.0, floorf(log(n) / log(10.0)) - 1.0)
		r = roundf(n / step) * step
	if r >= 1e9:
		return "%s billion" % Cfg.num(snappedf(r / 1e9, 0.1))
	if r >= 1e6:
		return "%s million" % Cfg.num(snappedf(r / 1e6, 0.1))
	return _grouped(int(r))


## How rare the weapon on the anvil is: each part's rarity and rare extras (star, wild,
## rainbow, double) with the odds in effect now. 1.0 with no weapon.
func weapon_odds() -> float:
	var x := 1.0
	var m := mods()
	for p: Part in anvil:
		if p != null:
			x *= Odds.notable_chance(p, m)
	return x


static func _grouped(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


# --- The bench -----------------------------------------------------------

## Drag a part from the anvil onto a bench slot: save it there (swap if the slot holds one).
func anvil_to_bench(pos: int, b: int) -> bool:
	if not has_weapon() or b >= bench.size() or anvil[pos] == null or shop_is_open:
		return false
	var p: Part = anvil[pos]
	if Cfg.BENCH_SHOP_PARTS_ONLY and not p.from_shop:
		Sfx.denied()
		denied.emit("Only shop parts go on the bench", "bench:%d" % b)
		return false
	# Moving a part to the bench is a strike.
	if not _pay_strike("bench:%d" % b):
		return false
	var old: Part = bench[b]
	p.benched = true
	anvil_struck = true
	bench[b] = p
	anvil[pos] = old
	if old == null:
		Sfx.bench_save()
	else:
		Sfx.bench_swap()
	bench_changed.emit()
	_anvil_changed()
	return true


## Drag a bench part onto a part of the weapon: swap them.
func bench_to_anvil(b: int, pos: int) -> bool:
	if not has_weapon() or bench[b] == null or shop_is_open:
		return false
	# Moving a part from the bench onto the weapon is a strike.
	if not _pay_strike("bench:%d" % b):
		return false
	var old: Part = anvil[pos]
	anvil[pos] = bench[b]
	anvil_struck = true
	if Cfg.BENCH_SHOP_PARTS_ONLY and old != null and not old.from_shop:
		old = null  # only shop parts may sit on the bench: the forged part is let go
	if old != null:
		old.benched = true
	bench[b] = old
	if old == null:
		Sfx.place()
	else:
		Sfx.bench_swap()
	bench_changed.emit()
	_anvil_changed()
	return true


## Drag a bench part into the bin: sell it at its normal value. Works while the shop is
## open too, so a full bench never locks you out of buying.
func bin_bench(b: int) -> bool:
	if b < 0 or b >= bench.size() or bench[b] == null or is_won:
		return false
	var price := (bench[b] as Part).value()
	bench[b] = null
	gold += price
	Sfx.sell()
	sold.emit(price)
	binned.emit(b, price)
	bench_changed.emit()
	changed.emit()
	return true


## Rearrange the bench (free: nothing leaves or joins the weapon).
func bench_move(a: int, b: int) -> void:
	if a == b:
		return
	var t = bench[a]
	bench[a] = bench[b]
	bench[b] = t
	Sfx.bench_swap()
	bench_changed.emit()


func _grow_bench() -> void:
	while bench.size() < bench_capacity():
		bench.append(null)
	bench_changed.emit()


# --- The shop ------------------------------------------------------------

func open_shop() -> void:
	shop_is_open = true
	since_shop = 0
	shop_relics = []
	var pool: Array[Dictionary] = []
	for r in Cfg.RELICS:
		if not relics.has(r.id):
			pool.append(r)
	for i in Cfg.SHOP_RELICS:
		if pool.is_empty():
			break
		var r: Dictionary = pool.pop_at(rng_shop.randi_range(0, pool.size() - 1))
		shop_relics.append({"id": r.id, "price": shop_cost(r.price), "sold": false})
	shop_parts = []
	for i in Cfg.SHOP_PARTS:
		var p := Roller.roll_shop_part(rng_shop)
		shop_parts.append({"part": p, "price": shop_cost(Roller.shop_price(p)), "sold": false})
	Sfx.shop_open()
	shop_opened.emit()
	changed.emit()


func close_shop() -> void:
	if not shop_is_open:
		return
	shop_is_open = false
	Sfx.shop_close()
	shop_closed.emit()
	changed.emit()


func buy_relic(i: int) -> bool:
	var o := shop_relics[i]
	if o.sold:
		return false
	if gold < o.price:
		Sfx.denied()
		denied.emit("Not enough gold", "relic:%d" % i)
		return false
	gold -= o.price
	o.sold = true
	gain_relic(o.id)
	Sfx.buy()
	return true


func gain_relic(id: StringName) -> void:
	if relics.has(id):
		return
	relics.append(id)
	Sfx.relic_gain()
	_grow_bench()
	if id == &"third_hand":
		charges = mini(charges + Cfg.THIRD_HAND_CHARGES, max_charges())
	if id == &"haggler":
		for o in shop_relics + shop_parts:
			if not o.sold:
				o.price = shop_cost(o.price)
	if Cfg.relic(id).get("odds", false):
		refresh_odds()
	relic_gained.emit(id)
	changed.emit()


func free_bench_slot() -> int:
	for i in bench.size():
		if bench[i] == null:
			return i
	return -1


func buy_part(i: int) -> bool:
	var o := shop_parts[i]
	if o.sold:
		return false
	var slot := free_bench_slot()
	if slot < 0:
		Sfx.denied()
		denied.emit("Bench full", "part:%d" % i)
		return false
	if gold < o.price:
		Sfx.denied()
		denied.emit("Not enough gold", "part:%d" % i)
		return false
	gold -= o.price
	o.sold = true
	bench[slot] = (o.part as Part).copy()
	Sfx.buy()
	bench_changed.emit()
	changed.emit()
	return true


# --- Run records (for the win screen, and leaderboards later) ----------------

const RECORDS_PATH := "user://forge_runs.json"
const RECORDS_KEEP := 100
var save_records := true    # tests turn this off so they never touch your records


## Saves the finished run and fills `last_record`: {forges, time, seed, date, stages,
## relics, best_before (fewest forges of earlier wins, 0 = none), new_best}.
func save_run() -> void:
	var runs := load_runs() if save_records else []
	var best_before := 0
	for r: Dictionary in runs:
		var f := int(r.get("forges", 0))
		if f > 0 and (best_before == 0 or f < best_before):
			best_before = f
	var rec := {
		"forges": forges, "time": snappedf(elapsed, 0.1), "seed": seed_value,
		"date": Time.get_datetime_string_from_system(), "stages": stage_log.duplicate(true),
		"relics": relics.map(func(id: StringName) -> String: return String(id)),
	}
	runs.append(rec)
	while runs.size() > RECORDS_KEEP:
		runs.pop_front()
	var f := FileAccess.open(RECORDS_PATH, FileAccess.WRITE) if save_records else null
	if f != null:
		f.store_string(JSON.stringify(runs, "\t"))
	last_record = rec.duplicate()
	last_record.best_before = best_before
	last_record.new_best = best_before == 0 or forges < best_before


func load_runs() -> Array:
	if not FileAccess.file_exists(RECORDS_PATH):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(RECORDS_PATH))
	return data if data is Array else []
