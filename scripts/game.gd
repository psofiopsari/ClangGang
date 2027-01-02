extends Node
## Autoload Game: all run state and rules. Views read it and call its methods,
## and listen to its signals. Never touched by views directly.

signal changed
signal forged(totem: Array)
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
signal fit_warned            # a press that would throw away a fitting totem was held back
signal stage_started(stage: int)
signal binned(slot: int, amount: int)
signal run_lost                 # out of forges with slots unfilled (Stages.LIMIT_ENDS_RUN)
## A relic did something: its icon flashes; `where` says where its number or marker goes
## ("gold", "anvil:i", "slot:i", "bench:i", "charges", "forges", ""); `text` is that number.
signal relic_fired(id: StringName, where: String, text: String)
signal roll_began               # a forge, a strike or a bought part starts: what relics do from here ...
signal landed                   # ... is shown after the parts have landed as rolled (this moment)
signal part_bought(slot: int)
signal hatched(id: StringName)  # the Egg became this relic
signal colour_lock_wanted       # Colour Lock: a stage started, pick a colour
signal fluke(totem: Array, odds: float)      # a straight forge rarer than Cfg.HALL_ODDS
signal album_found(combos: Array)               # album entries this forge filled
signal potion_used(id: StringName, where: String, text: String)   # a potion was spent
signal unlocked(kind: String, id: StringName)   # "relic" or "potion": a goal in Unlocks was met

var seed_value := 0
var rng_forge := RandomNumberGenerator.new()
var rng_shop := RandomNumberGenerator.new()
var rng_stage := RandomNumberGenerator.new()
var rng_relic := RandomNumberGenerator.new()   # relic chances (Pocket Furnace, Colour Bleed...)

var stage := 1                  # 1 .. Stages.COUNT
var stage_done := false        # all slots filled, waiting for Continue
var pyramids: Array = []        # all 10 stages' slot lists, dealt at the start of the run
var lost := false              # the run ended: out of forges with slots unfilled
var colour_lock := -1           # Colour Lock: the colour picked for this stage (-1 = none yet)
var steady_ready := false      # Steady Hands: this totem's first strike is still free
var growing_bonus := 0         # Growing Anvil: its current gold per sale
var hot_forges := 0            # (old Hot Hand free forges; unused)
var chili_ready := false       # Chili Pepper: the next totem gets extra free strikes
var strikes_given := 0         # free strikes this totem started with (the meter's pips)
var bonus_forges := 0          # Second Chance: extra forges this stage
var second_chance_used := false
var yolk_used := false         # Twin Yolk: this stage's first forge already had its double
var lipstick_used := false     # Lipstick: this stage's first benched part already went up
var shop_potions: Array[Dictionary] = []   # {id, price, sold}
var wild_card_used := false    # Wild Card: used this stage
var wild_card_armed := false   # Wild Card: clicked, waiting for a part
var pitch_pending := false     # Perfect Pitch: the totem filled one slot and can fill another
var head_start: Array = []     # [{slot, cond}] requirements Head Start met this stage
var last_fluke := {}             # {totem, odds, saved}: the latest fluke, for its pop-up
var carry := 0                 # forges carried into this stage (Stages.LIMIT_CARRIES, Umbrella)
var lollipop_ready := false    # Lollipop: the first buy in this shop is still free
var midas := false             # Midas: the totem on the anvil sells for Cfg.MIDAS_MULT x
var rng_mulligan := RandomNumberGenerator.new()   # Mulligan: its own seeded stream
var hourglass_pts := 0.0       # Hourglass: epic chance it added this stage (resets each stage)
var well_pts := 0.0            # Wishing Well: wild shape chance it added this run
var wish_pts := 0.0            # Wishbone: legendary chance it added this run
var snow_pts := 0.0            # Snowball: mythic chance it built up since the last mythic part
var toaster_n := 0             # Toaster: strikes on the totem on the anvil (reset by each forge)
var worm_pts: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # Worm: chance it added to each rarity this run
var lantern_pts := 0.0         # Lantern: mythic chance it added this run
var register_n := 0            # Cash Register: sales since its last x2
var rod_n := 0                 # Fishing Rod: sales since its last potion
var cookie_pts := 0.0          # Fortune Cookie: epic chance it added this run
var grapes_pts := 0.0          # Grapes: epic chance it added this run
var free_reroll := false       # Boomerang: this shop's free reroll is still there
var egg_left := 0              # Egg: stages until it hatches
var rolling := false           # between roll_began and forged / struck: the view queues relic triggers (TriggerShow)
var _rolled_at := -1           # the part this strike rolled (Blue Cheese)
var _stamp_live := false       # a totem is filling a slot: Stamp may keep a copy ...
var _stamped := false          # ... and does
var worm_last := 0             # Worm: the rarity it was last fed (the screen points at it)
var cake_ready := false        # Birthday Cake: the next forge gets a double
var _recycled: Part = null     # the part in the bin, while its On recycle relics run
var _dropped := false          # this strike lowered the part's rarity (Band-Aid)
var _same_shape := false       # this strike kept the part's shape (Yo-Yo)
var _paid := -1                # what this strike cost: 0 a free strike, more = gold, -1 nothing
var totem_strikes := 0         # strikes on the totem on the anvil, however they were paid
var _live_odds := ""           # Cherries / Treasure Map: what their bonus is built from, to notice changes
var _well_live := false        # off while new_run sets the starting gold

## Gold. Every increase is one gold gain (On gold: Wishing Well); spending is not.
var gold := 0:
	set(v):
		var gain := v - gold
		if gain > 0 and _well_live:
			gold_earned += gain
		if gain > 0 and _well_live:
			_on_gold_gain()
		gold = v
		if _saving and _well_live:
			Unlocks.add("gold_gained", gain)
			Unlocks.best("gold_held", v)
var free_forge := false        # the forge after a fill costs nothing (only with Cfg.FREE_FORGE_AFTER_FILL)
var forges := 0
var stage_start_forges := 0     # `forges` when this stage was dealt
var stage_log: Array[Dictionary] = []   # per cleared stage: {stage, forges, target, bonus}
var last_record: Dictionary = {}      # the finished run, as saved (see save_run)
# This run's end-screen numbers. The score is totem_points + spare_forges * Cfg.SCORE_FORGE.
var gold_earned := 0            # every gold gain, not the starting gold
var strikes_run := 0            # strikes of every kind
var totem_points := 0           # the parts put in slots, by part_points()
var spare_forges := 0           # forges left when stages were cleared
var since_shop := 0             # forges since the shop last opened
var rerolls := 0               # rerolls in this shop: each one doubles the next one's price
var relic_stats := {}          # relic id -> {"gold", "saved", "strikes", "forges", "free", "fires"} this run (tooltips)
var elapsed := 0.0
var timing := false

var anvil: Array = []            # [] = nothing on the anvil, else 3 entries (Part or null)
var anvil_struck := false       # a strike or bench move touched this totem (not a straight forge)
var tainted := false            # a bench part, shop part or potion touched this totem: not Pristine until the next forge (user, 2026-12-25)
var shoebox_used := false      # High Heel: this totem's free bench move is spent (user, 2026-12-15)
var hammer_used := 0           # Tiny Hammer: bench parts put on this totem so far
var struck_n := 0              # strikes on this totem (Pillow: the first one, Sunglasses: none). Bench moves don't count.
var paid_strikes := 0           # gold strikes on this totem (each one costs more); 0 after a forge
var cooldown_left := 0.0
var charges := 0
var charge_progress := 0.0       # seconds toward the next free charge

var shelf: Array[Dictionary] = []   # {def, text, totem (Array or null), odds (float)}
var bench: Array = []               # Part or null per slot
var relics: Array[StringName] = []

var shop_is_open := false
var shop_relics: Array[Dictionary] = []   # {id, price, sold}
var shop_parts: Array[Dictionary] = []    # {part, price, sold}
var is_won := false
# The playable tutorial (DemoOverlay; user, 2026-12-30): fixed rolls, one slot, and only the moves in
# demo_want ([action, ...]) work. The real run waits in _kept_run; nothing is saved or counted.
var demo := false
var demo_want: Array = []
var demo_rolls: Array = []     # the next totems
var demo_strikes: Array = []   # what the next strikes make
var in_menu := false           # the start screen is up (Esc in a run): the clock stops (user, 2026-12-20)
var fitting: Array[int] = []

## Slot chances: worked out on a background thread when relics change them, cached
## by slot and relic set. Tests turn the thread off to read results at once.
var odds_in_background := true
var _odds_cache: Dictionary = {}     # "conds|mods" -> chance
var _odds_job := 0
var _odds_task := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	relic_fired.connect(_tally_relic)
	struck.connect(func(pos: int) -> void:
		if pos >= 0 and pos < anvil.size() and anvil[pos] != null and (anvil[pos] as Part).rarity == Cfg.Rarity.MYTHIC:
			_snowball_reset())
	changed.connect(func() -> void: _unsaved = true)
	bench_changed.connect(func() -> void: _unsaved = true)
	bench_changed.connect(_goal_bench)
	potion_used.connect(func(_id: StringName, _w: String, _t: String) -> void: _goal("potions"))
	new_run()


func new_run(with_seed: int = -1) -> void:
	if with_seed < 0:
		randomize()
		with_seed = randi() % 1000000
	seed_value = with_seed
	rng_forge.seed = hash("forge:%d" % seed_value)
	rng_shop.seed = hash("shop:%d" % seed_value)
	rng_stage.seed = hash("stage:%d" % seed_value)
	rng_relic.seed = hash("relic:%d" % seed_value)
	rng_mulligan.seed = hash("mulligan:%d" % seed_value)
	_well_live = false
	hourglass_pts = 0.0
	well_pts = 0.0
	wish_pts = 0.0
	snow_pts = 0.0
	toaster_n = 0
	worm_pts = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	lantern_pts = 0.0
	register_n = 0
	rod_n = 0
	cake_ready = false
	cookie_pts = 0.0
	grapes_pts = 0.0
	free_reroll = false
	egg_left = 0
	stage = 1
	stage_done = false
	lost = false
	carry = 0
	colour_lock = -1
	steady_ready = false
	growing_bonus = Cfg.GROWING_ANVIL_START
	hot_forges = 0
	chili_ready = false
	strikes_given = 0
	pitch_pending = false
	wild_card_armed = false
	lollipop_ready = false
	midas = false
	pyramids = DemoOverlay.pyramids() if demo else Stages.generate_run(rng_stage)
	gold = Cfg.START_GOLD
	free_forge = false
	forges = 0
	stage_log = []
	last_record = {}
	gold_earned = 0
	strikes_run = 0
	totem_points = 0
	spare_forges = 0
	since_shop = 0
	elapsed = 0.0
	relic_stats = {}
	rerolls = 0
	timing = false
	anvil = []
	paid_strikes = 0
	cooldown_left = 0.0
	relics = []
	_set_part_rules()
	charges = 0
	charge_progress = 0.0
	bench = []
	bench.resize(Cfg.BENCH_START)
	shop_is_open = false
	shop_relics = []
	shop_parts = []
	shop_potions = []
	is_won = false
	fitting = []
	_deal_stage()
	_well_live = true
	changed.emit()
	bench_changed.emit()


func _process(delta: float) -> void:
	_tick_saving(delta)
	# Cherries / Treasure Map / Lava Lamp follow the bench and your gold: recount the odds when they move.
	var live := "%d|%d|%d" % [roundi(cherries_pts() * 1000.0), roundi(treasure_pts() * 10000.0), roundi(lava_pts() * 1000.0)]
	if live != _live_odds:
		_live_odds = live
		_queue_odds()
	if is_won:
		return
	if timing and not in_menu:
		elapsed += delta
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - delta)
	# Out of forges: the totem's leftover strikes and gold must do. Stuck with nothing that
	# could still help: the run is lost.
	if out_of_forges() and stuck():
		end_run()


# --- Relic-driven numbers --------------------------------------------------

func has_relic(id: StringName) -> bool:
	return relics.has(id)


## Shape rules that relics change for every part (Ketchup, Beach Ball, Disco Ball).
func _set_part_rules() -> void:
	Part.red_triangle_wild = has_relic(&"triangle_truth")
	Part.rainbow_wild = has_relic(&"beach_ball")
	Part.circle_wild = has_relic(&"disco_ball")


## How many copies of a relic you own (stackable relics can be owned many times).
func relic_count(id: StringName) -> int:
	return relics.count(id)


## The forge's chances with every relic applied (see Chances for the rules).
func mods() -> Dictionary:
	var m := Roller.default_mods()
	var n := 0
	# Rarity: a tier rises and every lower tier pays in proportion (common never below
	# the floor). Rubber Duck (uncommon) first, then Nyx (rare).
	n = relic_count(&"fine_metal")
	if n > 0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.UNCOMMON, Cfg.FINE_METAL_POINTS * n)[0]
	n = relic_count(&"lucky_anvil")
	if n > 0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.RARE, Cfg.LUCKY_ANVIL_POINTS * n)[0]
	n = relic_count(&"crown")
	if n > 0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.LEGENDARY, Cfg.CROWN_POINTS * n)[0]
	n = relic_count(&"comet")
	if n > 0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.MYTHIC, Cfg.COMET_POINTS * n)[0]
	# Wishbone (legendary) and Snowball, Treasure Map (mythic): built up during the run.
	var legend := wish_pts
	if legend > 0.0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.LEGENDARY, legend)[0]
	# Toaster: strikes on this totem heat it (only strikes roll after the first one).
	if toaster_n > 0 and has_relic(&"toaster"):
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.LEGENDARY, Cfg.TOASTER_LEGENDARY * toaster_n)[0]
	var mythic := snow_pts + treasure_pts() + lantern_pts
	if toaster_n > 0 and has_relic(&"toaster"):
		mythic += Cfg.TOASTER_MYTHIC * toaster_n
	if mythic > 0.0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.MYTHIC, mythic)[0]
	# Hourglass: epic, built up by this stage's forges.
	# Fortune Cookie and Grapes: epic too, for the run. Night Owl: a fixed share per copy.
	var epic := hourglass_pts + cookie_pts + grapes_pts + Cfg.NIGHT_OWL_POINTS * relic_count(&"night_owl")
	if epic > 0.0:
		m.rarity = Chances.raise_tier(m.rarity, Cfg.Rarity.EPIC, epic)[0]
	# Worm: the rarities it was fed. Common has no lower tier to pay for it, so the others all shrink.
	for t in worm_pts.size():
		if worm_pts[t] > 0.0:
			m.rarity = Chances.raise(m.rarity, 0, worm_pts[t]) if t == 0 else Chances.raise_tier(m.rarity, t, worm_pts[t])[0]
	# Shapes and colours: one option rises, the others shrink in proportion.
	for r in Cfg.RELICS:
		if r.has("shape_up") and relic_count(r.id) > 0:
			m.shape = Chances.raise(m.shape, int(r.shape_up), Cfg.SHAPE_RELIC_POINTS * relic_count(r.id))
	n = relic_count(&"star_seeker")
	if n > 0:
		m.shape = Chances.raise(m.shape, Cfg.Shape.STAR, Cfg.STAR_SEEKER_STEP * n)
	n = relic_count(&"wild_seeds")
	if n > 0:
		m.shape = Chances.raise(m.shape, Cfg.Shape.WILD, Cfg.WILD_SEEDS_POINTS * n)
	# Wishing Well: the wild shape, built up by this run's gold gains.
	if well_pts > 0.0:
		m.shape = Chances.raise(m.shape, Cfg.Shape.WILD, well_pts)
	var lava := lava_pts()
	if lava > 0.0:
		m.shape = Chances.raise(m.shape, Cfg.Shape.WILD, lava)
	var rainbow := Cfg.RAINBOW_DUST_POINTS * relic_count(&"rainbow_dust")
	if rainbow > 0.0:
		m.color = Chances.raise(m.color, Cfg.Col.RAINBOW, rainbow)
	for r in Cfg.RELICS:
		if r.has("crayon") and relic_count(r.id) > 0:
			m.color = Chances.raise(m.color, int(r.crayon), Cfg.CRAYON_POINTS * relic_count(r.id))
	if has_relic(&"colour_lock") and colour_lock >= 0:
		var c: Array[float] = m.color.duplicate()
		c[colour_lock] *= Cfg.COLOUR_LOCK_MULT
		m.color = Chances.normalized(c)
	# The double is its own roll: Walkie Talkie adds to it and takes from nothing.
	m.double = minf(1.0, m.double + Cfg.TWIN_SEEDS_POINTS * relic_count(&"twin_seeds"))
	m.double = minf(1.0, m.double + cherries_pts())
	# Old Boot / Belt / Top Hat: a position rolls its rarity twice and keeps the better.
	var twice: Array = []
	for pair in [[0, &"top_hat"], [1, &"belt"], [2, &"old_boot"]]:
		if has_relic(pair[1]):
			twice.append(pair[0])
	m.twice = twice
	m.gilded = has_relic(&"gilded_edge")
	m.mirror = Cfg.MIRROR_ANVIL_CHANCE if has_relic(&"mirror_anvil") else 0.0
	m.mid_floor = Cfg.BULLSEYE_FLOOR if has_relic(&"bullseye") else -1
	m.truth = has_relic(&"triangle_truth")
	m.beach = has_relic(&"beach_ball")
	m.disco = has_relic(&"disco_ball")
	# Old (disabled) relics, still working if restored.
	if has_relic(&"star_seeker_old"):
		m.shape = Chances.raise(m.shape, Cfg.Shape.STAR, Cfg.STAR_SEEKER_POINTS)
	if has_relic(&"prism"):
		m.color = Chances.raise(m.color, Cfg.Col.RAINBOW, Cfg.PRISM_POINTS)
	m.lucky = has_relic(&"lucky_anvil_old")
	return m


## The chances that rolled the part at `pos` on the anvil: a middle part Bullseye floored
## only rolled its floor or better; a Twin Yolk double was certain. (Struck parts roll freely.)
func mods_at(pos: int) -> Dictionary:
	var m := mods()
	var p: Part = anvil[pos] if pos >= 0 and pos < anvil.size() else null
	if p != null and p.floored:
		m.rarity = Chances.floored(m.rarity, Cfg.BULLSEYE_FLOOR)
	if p != null and p.twice:
		m.rarity = Chances.best_of_two(m.rarity)
	if p != null and p.yolk:
		m.double = 1.0
	return m


## The gold price of the next paid strike on this totem (rises with each one).
func gold_strike_cost() -> int:
	return Cfg.strike_price(paid_strikes, strike_off())


## How much less every paid strike costs (Coupon, per copy; old Cheap Hands).
func strike_off() -> int:
	return Cfg.COUPON_OFF * relic_count(&"spark_plug") + (Cfg.CHEAP_HANDS_OFF if has_relic(&"cheap_hands") else 0)


## Pay for one strike: a free charge, else gold at the rising price. False (and a "Not
## enough gold" denial at `where`) when neither is there.
func _pay_strike(where: String) -> bool:
	_paid = -1
	if pitch_pending:
		Sfx.denied()
		denied.emit("Pick a second slot, or forge to skip", where)
		return false
	if charges > 0:
		charges -= 1
		if _free_sample():
			charges += 1   # refund: the free strike is not used up
			relic_fired.emit(&"steady_hands", where, "Free")
		else:
			_paid = 0
		return true
	var cost := gold_strike_cost()
	if gold >= cost:
		if _free_sample():
			relic_fired.emit(&"steady_hands", where, "Free")
			if _well_live:
				_on_gold_gain()   # the refund counts as one gold gain (On gold)
			return true   # refund: no gold taken, the price doesn't rise
		gold -= cost
		_paid = cost
		paid_strikes += 1
		if relic_count(&"spark_plug") > 0:
			relic_fired.emit(&"spark_plug", where, "-%d" % (Cfg.COUPON_OFF * relic_count(&"spark_plug")))
		paid.emit(cost)
		return true
	Sfx.denied()
	denied.emit("Not enough gold", where)
	return false


## Free Sample: the chance a strike costs nothing (it doesn't stack, user 2026-12-16).
func free_sample_chance() -> float:
	return Cfg.FREE_SAMPLE_CHANCE if has_relic(&"steady_hands") else 0.0


func _free_sample() -> bool:
	return has_relic(&"steady_hands") and rng_relic.randf() < free_sample_chance()


func strike_text() -> String:
	return "Strike: free" if charges > 0 else "Strike: %d gold" % gold_strike_cost()


func bench_capacity() -> int:
	return mini(Cfg.BENCH_MAX, Cfg.BENCH_START + Cfg.DEEP_BENCH_SLOTS * relic_count(&"deep_bench") \
		+ (Cfg.LEAKY_BUCKET_SLOTS if has_relic(&"leaky_bucket") else 0))


## You can't gain this relic: owned (unique), at its max copies, or a bench slot past the max.
func relic_maxed(id: StringName) -> bool:
	var r := Cfg.relic(id)
	if relic_count(id) >= (int(r.get("max", 1 << 30)) if r.get("stack", false) else 1):
		return true
	return Cfg.BENCH_RELICS.has(id) and bench_capacity() >= Cfg.BENCH_MAX


func forges_to_shop() -> int:
	return maxi(1, shop_every() - since_shop)


## The shop is due (user, 2026-12-26): it no longer opens over the roll. The forge button says
## Shop and pressing it goes in; until then the totem can be used, but nothing is forged.
func shop_waiting() -> bool:
	return since_shop >= shop_every() and not shop_is_open and not is_won and not lost and not stage_done


func shop_every() -> int:
	var every := Cfg.SHOP_BELL_EVERY if has_relic(&"shop_bell") else Cfg.SHOP_EVERY
	# Early Bird: 1 forge earlier per copy (max 3). Night Owl: 1 later per copy.
	return every - relic_count(&"early_bird") + Cfg.NIGHT_OWL_LATER * relic_count(&"night_owl")


## Free strikes each new totem starts with (Instant Coffee adds; Chili Pepper adds on top
## for one totem only).
func max_charges() -> int:
	return Cfg.FREE_CHARGES + Cfg.INSTANT_COFFEE_STRIKES * relic_count(&"quick_strike") + (Cfg.THIRD_HAND_CHARGES if has_relic(&"third_hand") else 0)


func forge_cooldown() -> float:
	return Cfg.HOT_IRON_COOLDOWN if has_relic(&"hot_iron") else Cfg.FORGE_COOLDOWN


## A shop price after relics (Haggler).
func shop_cost(base: int) -> int:
	if has_relic(&"haggler"):
		return maxi(1, roundi(base * (1.0 - Cfg.HAGGLER_DISCOUNT)))
	return base


# --- The forge -----------------------------------------------------------

func has_totem() -> bool:
	return not anvil.is_empty()


func totem_price() -> int:
	var v := 0
	for p: Part in anvil:
		if p != null:
			v += part_sell_value(p)
	return v


## What this part adds to a totem sale (Price Tag: doubles count PRICE_TAG_MULT times).
func part_sell_value(p: Part) -> int:
	return p.value() * (Cfg.PRICE_TAG_MULT if p.is_double() and has_relic(&"price_tag") else 1)


## What the next forge costs: free right after placing a totem on the shelf.
func forge_cost() -> int:
	return 0 if free_forge or hot_forges > 0 else Cfg.FORGE_COST


## Gold every sale adds from relics (Coin Magnet, Hoarder's Bench, Growing Anvil).
func sale_bonus() -> int:
	var b := Cfg.COIN_MAGNET_GOLD * relic_count(&"coin_magnet")
	b += Cfg.HOARDER_GOLD * _bench_parts() * relic_count(&"hoarders_bench")
	if has_relic(&"growing_anvil"):
		b += growing_bonus
	return b


## Parts on the bench (potions don't count).
func _bench_parts() -> int:
	return bench.filter(func(p: Variant) -> bool: return p is Part).size()


## What selling the totem on the anvil pays (before a Pocket Furnace double).
func sale_price() -> int:
	return (_base_sale() + sale_bonus()) * (Cfg.CASH_REGISTER_MULT if register_left() == 1 else 1) if has_totem() else 0


## Cash Register: sales until one pays more (5 down to 1 = the next one). 0 without it.
func register_left() -> int:
	return Cfg.CASH_REGISTER_EVERY - register_n if has_relic(&"cash_register") else 0


## Fishing Rod: the chance the next sale gives a potion.
func rod_chance() -> float:
	return minf(1.0, Cfg.FISHING_ROD_STEP * (rod_n + 1))


## The totem's own price, doubled by a Midas potion.
func _base_sale() -> int:
	return totem_price() * (Cfg.MIDAS_MULT if midas else 1)


## Gold Tooth (Pocket Furnace): the chance a sale pays double (+10% per copy, added).
func furnace_chance() -> float:
	return minf(1.0, Cfg.POCKET_FURNACE_CHANCE * relic_count(&"pocket_furnace"))


## Pay a sale with every sale relic: the bonus, then maybe a Pocket Furnace double.
## Returns the gold paid.
func _pay_sale(base: int, where: String) -> int:
	var price := base + sale_bonus()
	for id: StringName in [&"coin_magnet", &"hoarders_bench", &"growing_anvil"]:
		if has_relic(id) and (id != &"hoarders_bench" or _bench_parts() > 0):
			relic_fired.emit(id, "", "")
	var mult := 1
	if has_relic(&"pocket_furnace") and rng_relic.randf() < furnace_chance():
		mult = 2
		price *= 2
		relic_fired.emit(&"pocket_furnace", where, "x2  +%d" % price)
	if has_relic(&"cash_register"):
		register_n += 1
		if register_n >= Cfg.CASH_REGISTER_EVERY:
			register_n = 0
			mult *= Cfg.CASH_REGISTER_MULT
			price *= Cfg.CASH_REGISTER_MULT
			relic_fired.emit(&"cash_register", where, "x%d  +%d" % [Cfg.CASH_REGISTER_MULT, price])
	# Basil ("On sell: gain X gold") pays as its own gold gain; the rest is the sale itself.
	var basil := growing_bonus * mult if has_relic(&"growing_anvil") else 0
	# So do Piggy Bank and Toolbox (user, 2026-12-23): each relic is one gain, copies added.
	var piggy := Cfg.COIN_MAGNET_GOLD * relic_count(&"coin_magnet") * mult
	var tools := Cfg.HOARDER_GOLD * _bench_parts() * relic_count(&"hoarders_bench") * mult
	gold += price - basil - piggy - tools
	for extra: int in [piggy, tools, basil]:
		if extra > 0:
			gold += extra
	return price


## True when gold plus the sale of the totem on the anvil can't cover the forge.
func forge_short() -> bool:
	return gold + sale_price() < forge_cost()


func can_forge() -> bool:
	return not demo_blocks(["forge"]) and not is_won and not lost and not stage_done and not shop_is_open and not shop_waiting() and cooldown_left <= 0.0


## Forge a new totem. Selling the one on the anvil first, automatically.
## `forced` (debug) replaces the roll.
func forge(forced: Array = []) -> bool:
	if not can_forge():
		return false
	if out_of_forges():
		Sfx.denied()
		denied.emit("No forges left this stage", "")
		return false
	# Second Chance: the limit ran out with slots unfilled, so 5 more forges.
	if Stages.LIMIT_ENDS_RUN and forges_left() <= 0 and _second_chance_ready():
		second_chance_used = true
		bonus_forges += Cfg.SECOND_CHANCE_FORGES
		relic_fired.emit(&"second_chance", "forges", "+%d forges" % Cfg.SECOND_CHANCE_FORGES)
	if pitch_pending:
		# Perfect Pitch skipped: the totem is already on the shelf, nothing to sell.
		pitch_pending = false
		anvil = []
	if has_totem():
		_sell_anvil()
	# Pay for the forge. Short on gold, it takes what you have, so you are never stuck.
	var pay := mini(forge_cost(), gold)
	free_forge = false
	if pay > 0:
		gold -= pay
		paid.emit(pay)
	forges += 1
	timing = true
	if demo:
		forced = demo_rolls.pop_front()
	cooldown_left = forge_cooldown()
	toaster_n = 0   # Toaster: a new totem, a cold forge
	totem_strikes = 0
	_begin_roll()
	_forced = not forced.is_empty()
	if forced.is_empty():
		# Bullseye, Matchbox, Top Hat, Belt and Old Boot act after the parts land (_trigger), in the order you got them.
		var m := mods()
		m.mid_floor = -1
		m.mirror = 0.0
		m.twice = []
		anvil = Roller.roll_totem(rng_forge, m, forges)
	else:
		anvil = forced
	anvil_struck = false
	tainted = false
	shoebox_used = false
	hammer_used = 0
	struck_n = 0
	paid_strikes = 0
	# Fresh free strikes for the new totem (nothing refills while you wait).
	charges = max_charges()
	if chili_ready:
		chili_ready = false
		charges += Cfg.CHILI_STRIKES
		relic_fired.emit(&"hot_hand", "charges", "+%d" % Cfg.CHILI_STRIKES)
	# Alarm Clock: the last forges of the stage, from the moment the counter turned amber.
	if has_relic(&"alarm_clock") and forges_left() < Stages.LOW_FORGES:
		charges += Cfg.ALARM_STRIKES
		relic_fired.emit(&"alarm_clock", "charges", "+%d" % Cfg.ALARM_STRIKES)
	strikes_given = charges
	charge_ready.emit()
	if forced.is_empty():
		for p: Part in anvil:
			_roll_lost(p)
	for i in anvil.size():
		var q: Part = anvil[i]
		if q != null and q.gilded:
			relic_fired.emit(&"gilded_edge", "anvil:%d" % i, "+1 rarity")
	midas = false
	landed.emit()
	for i in anvil.size():
		_ice_cube(i)
	# On-forge relics: the parts landed as rolled, now each relic acts on the totem the one before
	# it left, in their turn (in_turn). Metronome: every Nth forge of the run,
	# they trigger again.
	# Twin Yolk: the first forge of each stage gets a double on one random part. Birthday Cake: the
	# forge after a fill gets one too (another part, if both are due). They take their turn as well.
	var due: Array[StringName] = []
	if has_relic(&"double_down") and not yolk_used and forced.is_empty():
		yolk_used = true
		due.append(&"double_down")
	if cake_ready and forced.is_empty():
		cake_ready = false
		if has_relic(&"birthday_cake"):
			due.append(&"birthday_cake")
		else:
			_make_double(&"birthday_cake")
	var chain := {}
	for id in in_turn():
		if due.has(id):
			_make_double(id)
		if Cfg.relic(id).get("trigger", &"") == &"forge":
			_trigger(id, chain)
	if has_relic(&"metronome") and forges % Cfg.METRONOME_EVERY == 0:
		relic_fired.emit(&"metronome", "", "Again")
		var again := {}
		for id in owned_with(&"forge"):
			_trigger(id, again)
	Sfx.forge()
	var best := 0
	var special := false
	for p: Part in anvil:
		best = maxi(best, p.rarity)
		special = special or p.special_count() > 0
	Sfx.forge_roll(best, special)
	var left := forges_left()
	if left == Stages.LOW_FORGES or left == 1:
		Sfx.forge_limit_warning()
	for p: Part in anvil:
		_goal_part(p)
	if left == Stages.LOW_FORGES and has_relic(&"alarm_clock"):
		relic_fired.emit(&"alarm_clock", "", "")   # it rings: the next forges are the last ones
	rolling = false
	forged.emit(anvil)
	_anvil_changed()
	_hall_check()
	since_shop += 1
	changed.emit()   # the forge button may say Shop now
	return true


var _forced := false   # this forge's parts were given (tests, the tutorial), not rolled


func _begin_roll() -> void:
	roll_began.emit()
	rolling = true


## A random single part of the new totem becomes a double, thanks to relic `id`.
func _make_double(id: StringName) -> void:
	var singles: Array = []
	for i in anvil.size():
		if anvil[i] != null and not (anvil[i] as Part).is_double() and (anvil[i] as Part).lost == 0:
			singles.append(i)
	if singles.is_empty():
		return
	var i: int = singles[rng_relic.randi_range(0, singles.size() - 1)]
	var q: Part = anvil[i]
	var m := mods()
	var squares := q.both_count(Cfg.Shape.SQUARE, Cfg.Col.BLUE)
	q.shape2 = Chances.pick(rng_relic, m.shape)
	q.color2 = Chances.pick(rng_relic, m.color)
	q.yolk = true
	relic_fired.emit(id, "anvil:%d" % i, "Double")
	_ice_cube(i, squares)   # the new half can be a blue square too


## Top Hat, Belt, Old Boot: the part at `i` rolls its rarity a second time and keeps the better
## (once per part, and never on a fixed roll). With Bullseye before it, the second roll has its floor.
func _second_roll(id: StringName, i: int) -> void:
	if _forced or not has_totem() or anvil[i] == null or (anvil[i] as Part).twice:
		return
	var p: Part = anvil[i]
	p.twice = true
	var odds: Array = mods().rarity
	if p.floored:
		odds = Chances.floored(odds, Cfg.BULLSEYE_FLOOR)
	var again := Chances.pick(rng_relic, odds)
	if again <= p.rarity:
		return
	p.rarity = again
	relic_fired.emit(id, "anvil:%d" % i, "Up")
	if again == Cfg.Rarity.MYTHIC:
		_snowball_reset()


## Ink Bottle: every colour of every part counts as one same colour (red, blue, green or
## yellow; rainbow counts as every colour). A double needs both its colours to match.
static func same_colour(w: Array) -> bool:
	if w.size() < 3:
		return false
	for c in 4:
		var all := true
		for p in w:
			if p == null:
				return false
			for x: int in (p as Part).colors():
				if x != c and x != Cfg.Col.RAINBOW:
					all = false
		if all:
			return true
	return false


# --- The three lost kids (user, 2026-12-24) ---
# A secret roll for every part a forge or strike makes, on its own random numbers (the
# global ones, never the run's): no relic, potion or run number changes it.
func _roll_lost(p: Part) -> void:
	if p == null or demo or not save_records or not Hall.enabled:   # not in tests and robots
		return
	var k := lost_for(randf())
	if k == 0:
		return
	p.lose(k)
	Hall.find_kid(k)


## Which kid (1-3) a roll of 0..1 gives, 0 = none.
static func lost_for(x: float) -> int:
	for i in Cfg.LOST_KIDS.size():
		if x < Cfg.LOST_KIDS[i]:
			return i + 1
		x -= Cfg.LOST_KIDS[i]
	return 0


## The halls: a straight forge can be a fluke (rarer than Cfg.HALL_ODDS with the odds in
## effect for this roll) and can fill album entries. Trophies only: nothing changes in play.
func _hall_check() -> void:
	if demo or not is_straight() or anvil.any(func(p: Part) -> bool: return p.lost > 0):
		return
	var odds := totem_odds()
	if odds < Cfg.HALL_ODDS:
		last_fluke = {"totem": anvil.map(func(p: Part) -> Part: return p.copy()), "odds": odds, "saved": false}
		fluke.emit(last_fluke.totem, odds)
	var filled := Hall.fill(anvil)
	if not filled.is_empty():
		album_found.emit(filled)


## Save the last fluke to the Hall of Fame (optional, from its pop-up).
func save_fluke() -> bool:
	if last_fluke.is_empty() or last_fluke.saved:
		return false
	Hall.save_fluke(last_fluke.totem, last_fluke.odds, seed_value)
	last_fluke.saved = true
	return true


func _sell_anvil() -> void:
	var sold_parts := anvil.duplicate()
	if has_relic(&"price_tag") and sold_parts.any(func(p: Variant) -> bool: return p != null and (p as Part).is_double()):
		relic_fired.emit(&"price_tag", "", "")
	var price := _pay_sale(_base_sale(), "gold")
	anvil = []
	midas = false
	Sfx.sell()
	sold.emit(price)
	_goal_sold(sold_parts)
	_cauldron(sold_parts)
	_fish()
	# Spare Parts: one random part of the sold totem drops onto the bench.
	if has_relic(&"spare_parts"):
		var slot := free_bench_slot()
		var left := sold_parts.filter(func(p: Variant) -> bool: return p != null)
		if slot >= 0 and not left.is_empty():
			var p: Part = (left[rng_relic.randi_range(0, left.size() - 1)] as Part).copy()
			p.benched = true
			p.washed = false
			bench[slot] = p
			bench_changed.emit()
			relic_fired.emit(&"spare_parts", "bench:%d" % slot, "")
	changed.emit()


func add_gold(n: int) -> void:
	gold += n
	changed.emit()


# --- Safety net -----------------------------------------------------------
# Player presses go through try_forge / try_strike. While the totem fits a slot:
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
	if not has_totem() or is_won or lost or stage_done or shop_is_open or demo_blocks(["strike", pos]):
		return false
	if not _pay_strike("anvil:%d" % pos):
		return false
	_begin_roll()
	var old: Part = anvil[pos]
	# Forge-only relics (Gilded Edge, Mirror Anvil) never act on strikes.
	var m := mods()
	m.gilded = false
	m.mirror = 0.0
	m.mid_floor = -1
	var p: Part = demo_strikes.pop_front() if demo else Roller.roll_part(rng_forge, m)
	var held := -1
	if has_relic(&"mould") and old != null and old.lost == 0:
		p.shape = old.shape
		if p.is_double() and old.is_double():
			p.shape2 = old.shape2
	var holder := &"anchor" if has_relic(&"anchor") else &"pillow"   # Pillow: only the first strike on a totem
	struck_n += 1
	var holds := has_relic(&"anchor") or (has_relic(&"pillow") and struck_n == 1)
	if (has_relic(&"whetstone") or holds) and old != null:
		if holds:
			held = old.rarity   # it acts once the part has landed
		else:
			p.rarity = maxi(p.rarity, old.rarity)
	if has_relic(&"dye_lock") and old != null and old.lost == 0:
		p.color = old.color
		if p.is_double() and old.is_double():
			p.color2 = old.color2
	_roll_lost(p)
	anvil[pos] = p
	anvil_struck = true
	landed.emit()
	# Anchor, Pillow: the part landed as it rolled, now it goes back up to what it was.
	if held > p.rarity:
		p.rarity = held
		relic_fired.emit(holder, "anvil:%d" % pos, Cfg.RARITY_NAMES[held].capitalize())
	_goal_part(p)
	# Colour Bleed: each other part may take the new part's colour (rainbow spreads too).
	if has_relic(&"colour_bleed"):
		for n in 3:
			if n == pos or anvil[n] == null:
				continue
			if rng_relic.randf() < Cfg.COLOUR_BLEED_CHANCE:
				var q: Part = anvil[n]
				q.color = p.color
				if q.is_double():
					q.color2 = p.color
				relic_fired.emit(&"colour_bleed", "anvil:%d" % n, Cfg.COLOR_NAMES[p.color].capitalize())
	if has_relic(&"echo"):
		for n in [pos - 1, pos + 1]:
			if n < 0 or n > 2 or anvil[n] == null:
				continue
			if rng_forge.randf() < Cfg.ECHO_CHANCE:
				var q: Part = anvil[n]
				q.color = p.color
				if q.is_double():
					q.color2 = p.color
	_ice_cube(pos)
	_dropped = old != null and p.rarity < old.rarity
	_same_shape = old != null and _shapes(p) == _shapes(old)
	_rolled_at = pos
	_after_strike("anvil:%d" % pos)
	_rolled_at = -1
	_dropped = false
	_same_shape = false
	Sfx.strike()
	Sfx.forge_roll(p.rarity, p.special_count() > 0)
	rolling = false
	struck.emit(pos)
	_anvil_changed()
	return true


# --- Relic triggers --------------------------------------------------------
# A trigger (on forge, at the start of each stage, ...) runs every owned relic with that
# keyword through _trigger. Relics that trigger other relics (Dirty Sock, Jackpot,
# Four-Leaf Clover) pass the same `chain` on, and each relic fires at most once per chain,
# so nothing can loop. A triggered relic with nothing to act on does nothing.

## The relics you own (each once) in the order they trigger: the ones you got first go first
## (user, 2026-12-31), but those that check the totem wait until the others are done (Cfg.TOTEM_CHECKS).
func in_turn() -> Array[StringName]:
	var out: Array[StringName] = []
	for checks in [false, true]:
		for id in relics:
			if Cfg.TOTEM_CHECKS.has(id) == checks and not out.has(id):
				out.append(id)
	return out


## Those whose card starts with this trigger keyword, in their turn.
func owned_with(trigger: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in in_turn():
		if Cfg.relic(id).get("trigger", &"") == trigger:
			out.append(id)
	return out


func _trigger(id: StringName, chain: Dictionary) -> void:
	if chain.has(id) or not has_relic(id):
		return
	chain[id] = true
	var n := relic_count(id)
	match id:
		&"ink_bottle":
			if same_colour(anvil):
				var g := Cfg.INK_BOTTLE_GOLD * n
				gold += g
				relic_fired.emit(id, "gold", "+%d" % g)
		&"mirror_anvil":
			if has_totem() and anvil[0] != null and rng_relic.randf() < Cfg.MIRROR_ANVIL_CHANCE:
				var c := (anvil[0] as Part).copy()
				c.mirrored = true
				anvil[2] = c
				relic_fired.emit(id, "anvil:2", "Copy")
		&"bullseye":
			# A middle part below the floor goes up to it or higher, so that its final chances are
			# exactly those of Roller.mods_for (what the slot odds count with).
			if has_totem() and anvil[1] != null:
				var mid: Part = anvil[1]
				if mid.rarity < Cfg.BULLSEYE_FLOOR:
					var with := mods()
					with.twice = [1] if mid.twice else []   # Belt: only if it already had its turn
					var without := with.duplicate()
					without.mid_floor = -1
					var a: Array = Roller.mods_for(with, 1).rarity
					var b: Array = Roller.mods_for(without, 1).rarity
					var up: Array[float] = []
					for t in a.size():
						up.append(maxf(0.0, float(a[t]) - float(b[t])) if t >= Cfg.BULLSEYE_FLOOR else 0.0)
					mid.rarity = Roller.roll_weighted(rng_relic, up)
					relic_fired.emit(id, "anvil:1", Cfg.RARITY_NAMES[mid.rarity].capitalize())
					if mid.rarity == Cfg.Rarity.MYTHIC:
						_snowball_reset()
				mid.floored = true
		&"party_hat":
			# Only the shape: a double stays a double (both halves wild), colours stay. A lost kid never changes.
			if forges % Cfg.PARTY_HAT_EVERY == 0 and has_totem() and anvil[0] != null and (anvil[0] as Part).lost == 0:
				var top: Part = anvil[0]
				if top.shape != Cfg.Shape.WILD or top.is_double() and top.shape2 != Cfg.Shape.WILD:
					if top.is_double():
						top.shape2 = Cfg.Shape.WILD
					top.shape = Cfg.Shape.WILD
					relic_fired.emit(id, "anvil:0", "Wild")
		&"grapes":
			grapes_pts += Cfg.GRAPES_POINTS
			relic_fired.emit(id, "", "+%s%%" % Cfg._pts(Cfg.GRAPES_POINTS))
			_queue_odds()
		&"top_hat":
			_second_roll(id, 0)
		&"belt":
			_second_roll(id, 1)
		&"old_boot":
			_second_roll(id, 2)
		&"sandwich":
			if has_totem() and anvil[0] != null and anvil[2] != null and _same_kind(anvil[0], anvil[2]):
				_rarity_up(id, [1])
		&"ladder":
			if _all_parts(func(_p: Part) -> bool: return true) and anvil[0].rarity > anvil[1].rarity and anvil[1].rarity > anvil[2].rarity:
				_rarity_up(id, [0, 1, 2])
		&"blue_cheese":
			if _rolled_at >= 0 and has_totem() and anvil[_rolled_at] != null \
					and (anvil[_rolled_at] as Part).both_count(Cfg.Shape.TRIANGLE, Cfg.Col.BLUE) > 0:
				_rarity_up(id, [_rolled_at - 1, _rolled_at + 1])
		&"penguin":
			if _all_parts(func(_p: Part) -> bool: return true) and _three_colours(anvil):
				_free_strike(id)
		&"donut":
			if has_totem() and anvil[1] != null and (anvil[1] as Part).shape_count(Cfg.Shape.CIRCLE) > 0:
				_free_strike(id)
		&"stamp":
			# One chance per totem that fills a slot (place() then leaves its copy on the anvil).
			if _stamp_live:
				_stamp_live = false
				_stamped = rng_relic.randf() < Cfg.STAMP_CHANCE
		&"dirty_sock":
			if same_colour(anvil):
				relic_fired.emit(id, "", "")
				for r in owned_with(&"fill"):
					_trigger(r, chain)
		&"ladybug":
			if _all_parts(func(p: Part) -> bool: return p.shape_count(Cfg.LADYBUG_SHAPE) > 0):
				var i := meet_requirement()
				if i >= 0:
					relic_fired.emit(id, "slot:%d" % i, "Met")
		&"double_rainbow":
			if anvil.any(func(p: Variant) -> bool: return p != null and (p as Part).is_double() and (p as Part).rainbow_count() > 0):
				var i := meet_requirement()
				if i >= 0:
					relic_fired.emit(id, "slot:%d" % i, "Met")
		&"trophy":
			if _all_parts(func(p: Part) -> bool: return p.rarity >= Cfg.TROPHY_RARITY):
				var slot := _give_potion(Cfg.TROPHY_POTION)
				if slot >= 0:
					relic_fired.emit(id, "bench:%d" % slot, Cfg.potion(Cfg.TROPHY_POTION).get("name", ""))
		&"jackpot":
			var doubles := 0
			for p in anvil:
				if p != null and (p as Part).is_double():
					doubles += 1
			if doubles >= Cfg.JACKPOT_DOUBLES:
				relic_fired.emit(id, "", "")
				for r in owned_with(&"stage"):
					_trigger(r, chain)
		&"four_leaf_clover":
			if _all_parts(func(p: Part) -> bool: return p.rainbow_count() == p.colors().size()):
				relic_fired.emit(id, "", "")
				for r in Cfg.RELICS:
					_trigger(r.id, chain)
		&"growing_anvil":
			gold += growing_bonus
			relic_fired.emit(id, "gold", "+%d" % growing_bonus)
		&"spare_parts":
			var left := anvil.filter(func(p: Variant) -> bool: return p != null)
			var slot := free_bench_slot()
			if slot >= 0 and not left.is_empty():
				var p: Part = (left[rng_relic.randi_range(0, left.size() - 1)] as Part).copy()
				p.benched = true
				p.washed = false
				bench[slot] = p
				bench_changed.emit()
				relic_fired.emit(id, "bench:%d" % slot, "")
		&"hot_hand":
			chili_ready = true
			relic_fired.emit(id, "charges", "Next totem +%d strikes" % Cfg.CHILI_STRIKES)
		&"paycheck":
			var g := Cfg.PAYCHECK_GOLD * n
			gold += g
			relic_fired.emit(id, "gold", "+%d" % g)
		&"parcel":
			for k in n:
				var slot := free_bench_slot()
				if slot < 0:
					break
				var p := Roller.roll_part(rng_relic, mods())
				p.benched = true
				_goal_part(p)
				bench[slot] = p
				bench_changed.emit()
				relic_fired.emit(id, "bench:%d" % slot, "")
		&"head_start":
			for k in n:
				var i := meet_requirement()
				if i >= 0:
					relic_fired.emit(id, "slot:%d" % i, "Met")
		&"sourdough":
			# Every part on the bench goes up a rarity (mythic stays; potions and an empty bench: nothing).
			var up := false
			for slot in bench.size():
				var p = bench[slot]
				if p is Part and (p as Part).rarity < Cfg.Rarity.MYTHIC:
					p.rarity = mini(p.rarity + Cfg.SOURDOUGH_STEPS, Cfg.Rarity.MYTHIC)
					up = true
					relic_fired.emit(id, "bench:%d" % slot, Cfg.RARITY_NAMES[p.rarity].capitalize())
			if up:
				bench_changed.emit()
		&"spellbook":
			var slot := _give_potion(random_potion(rng_relic))
			if slot >= 0:
				relic_fired.emit(id, "bench:%d" % slot, "")
		&"toaster":
			toaster_n += 1
			relic_fired.emit(id, "", "Hotter")
			_queue_odds()
		&"band_aid":
			if _dropped:
				var g := Cfg.BAND_AID_GOLD * n
				gold += g
				relic_fired.emit(id, "gold", "+%d" % g)
		&"yo_yo":
			# The strike was paid before the roll: give back what it cost.
			if _same_shape and _paid >= 0:
				if _paid == 0:
					charges += 1
				else:
					paid_strikes -= 1
					gold += _paid
					gold_earned -= _paid   # its own money back
				_paid = -1
				relic_fired.emit(id, "charges", "Free")
		&"balloon", &"sardine":
			_bench_up(id)
		&"worm":
			if _recycled != null:
				worm_pts[_recycled.rarity] += Cfg.WORM_POINTS
				worm_last = _recycled.rarity
				relic_fired.emit(id, "", "")
				_queue_odds()
		&"fishing_rod":
			_fish()
		&"birthday_cake":
			cake_ready = true   # never stacks with itself
			relic_fired.emit(id, "", "")
		&"rubber_band":
			if _all_parts(func(p: Part) -> bool: return p.rarity == Cfg.Rarity.COMMON):
				bonus_forges += 1
				relic_fired.emit(id, "forges", "+1 forge")
		&"ice_cream":
			bonus_forges += Cfg.ICE_CREAM_FORGES
			relic_fired.emit(id, "forges", "+%d forge" % Cfg.ICE_CREAM_FORGES)
		&"horseshoe":
			bonus_forges += Cfg.HORSESHOE_FORGES
			relic_fired.emit(id, "forges", "+%d forge" % Cfg.HORSESHOE_FORGES)
		&"cactus":
			var slot := _give_potion(_random_potion_of(rng_relic, Cfg.Tier.COMMON))
			if slot >= 0:
				relic_fired.emit(id, "bench:%d" % slot, "")
		&"sunglasses":
			if struck_n == 0:
				bonus_forges += Cfg.SUNGLASSES_FORGES
				relic_fired.emit(id, "forges", "+%d forge" % Cfg.SUNGLASSES_FORGES)
		&"lantern":
			_lantern()
		&"bowling_pin":
			var g := Cfg.BOWLING_PIN_GOLD * n
			gold += g
			relic_fired.emit(id, "gold", "+%d" % g)
		&"medal":
			var g := Cfg.MEDAL_GOLD * n
			gold += g
			relic_fired.emit(id, "gold", "+%d" % g)
		&"domino":
			if rng_relic.randf() < minf(1.0, Cfg.DOMINO_CHANCE * n):
				var i := meet_requirement()
				if i >= 0:
					relic_fired.emit(id, "slot:%d" % i, "Met")
		&"hourglass":
			hourglass_pts += Cfg.HOURGLASS_POINTS
			relic_fired.emit(id, "", "")
			_queue_odds()
		&"cauldron":
			_cauldron(anvil)
		&"funnel":
			if has_totem():
				charges += Cfg.FUNNEL_STRIKES * n
				strikes_given = maxi(strikes_given, charges)
				charge_ready.emit()
				relic_fired.emit(id, "charges", "+%d" % (Cfg.FUNNEL_STRIKES * n))
		&"wishing_well":
			_wishing_well()
		&"wishbone":
			if _all_parts(func(p: Part) -> bool: return p.rarity >= Cfg.WISHBONE_RARITY):
				wish_pts += Cfg.WISHBONE_POINTS
				relic_fired.emit(id, "", "+%s%%" % Cfg._pts(Cfg.WISHBONE_POINTS))
				_queue_odds()
		&"snowball":
			if not has_totem():
				pass
			elif anvil.any(func(p: Part) -> bool: return p != null and p.rarity == Cfg.Rarity.MYTHIC):
				_snowball_reset()
			else:
				snow_pts += Cfg.SNOWBALL_POINTS
				_queue_odds()
	changed.emit()


## These parts of the totem go up one rarity (mythic stays). The relic fires only if one did.
func _rarity_up(id: StringName, at: Array) -> void:
	var up: Array[int] = []
	for i: int in at:
		if i >= 0 and i < anvil.size() and anvil[i] != null and (anvil[i] as Part).rarity < Cfg.Rarity.MYTHIC:
			(anvil[i] as Part).rarity += 1
			up.append(i)
	if up.is_empty():
		return
	for i in up:
		if (anvil[i] as Part).rarity == Cfg.Rarity.MYTHIC:
			_snowball_reset()
	# One trigger, with a word on every part it lifted.
	relic_fired.emit(id, "anvil:%s" % ",".join(PackedStringArray(up.map(func(i: int) -> String: return str(i)))), "Up")


## Both parts are, by their tags, one same shape in one same colour (rainbow is every colour, the
## wild shape every shape, a double either of its two).
static func _same_kind(a: Part, b: Part) -> bool:
	for s in Cfg.SHAPE_NAMES.size():
		for c in 4:
			if a.both_count(s, c) > 0 and b.both_count(s, c) > 0:
				return true
	return false


## No colour is on two of the parts. Rainbow is every colour, so it never counts.
static func _three_colours(w: Array) -> bool:
	var seen: Array[int] = []
	for p: Part in w:
		for c in p.colors():
			if c == Cfg.Col.RAINBOW or seen.has(c):
				return false
		seen.append_array(p.colors())
	return true


## Penguin and Donut.
func _free_strike(id: StringName) -> void:
	charges += Cfg.FREE_STRIKE_RELIC
	strikes_given = maxi(strikes_given, charges)
	charge_ready.emit()
	relic_fired.emit(id, "charges", "+%d" % Cfg.FREE_STRIKE_RELIC)


## Fortune Cookie: a potion was used (kept by the Teapot or not).
func _cookie() -> void:
	if has_relic(&"fortune_cookie"):
		cookie_pts += Cfg.COOKIE_POINTS
		relic_fired.emit(&"fortune_cookie", "", "+%s%%" % Cfg._pts(Cfg.COOKIE_POINTS))
		_queue_odds()


## Egg: a stage is over. After the last one it is gone and a random legendary relic takes its place
## (any other relic you can still get, the highest tier first, if you have every legendary).
func _tick_egg() -> void:
	if not has_relic(&"egg"):
		return
	egg_left -= 1
	if egg_left > 0:
		relic_fired.emit(&"egg", "", "")
		return
	relics.erase(&"egg")
	for tier in [Cfg.Tier.LEGENDARY, Cfg.Tier.RARE, Cfg.Tier.UNCOMMON, Cfg.Tier.COMMON]:
		var can := Cfg.RELICS.filter(func(r: Dictionary) -> bool:
			return r.tier == tier and r.id != &"egg" and not relic_maxed(r.id) and Unlocks.is_open("relic", r.id))
		if can.is_empty():
			continue
		var id: StringName = can[rng_relic.randi_range(0, can.size() - 1)].id
		gain_relic(id)
		hatched.emit(id)
		return


## After any strike (a reroll, a swap or a bench move, free or paid): the On strike relics
## (Free Sample acts in the payment itself).
func _after_strike(_where: String) -> void:
	totem_strikes += 1
	strikes_run += 1
	if _saving:
		Unlocks.best("totem_strikes", totem_strikes)
	var chain := {&"steady_hands": true}
	for id in owned_with(&"strike"):
		_trigger(id, chain)


## A part's shapes in a fixed order, to tell whether a strike kept them.
static func _shapes(p: Part) -> Array:
	var s := [p.shape, p.shape2]
	s.sort()
	return s


## Ice Cube: the part just rolled at `i` pays for each blue square on it (what counts as blue
## or a square counts here too, like its tags).
func _ice_cube(i: int, paid_for := 0) -> void:
	if not has_relic(&"ice_cube") or anvil[i] == null:
		return
	var g := Cfg.ICE_CUBE_GOLD * ((anvil[i] as Part).both_count(Cfg.Shape.SQUARE, Cfg.Col.BLUE) - paid_for)
	if g > 0:
		gold += g
		relic_fired.emit(&"ice_cube", "gold", "+%d" % g)


## Balloon and Sardine: a random bench part goes up one rarity (never picks a mythic).
func _bench_up(id: StringName) -> void:
	var can: Array[int] = []
	for i in bench.size():
		if bench[i] is Part and (bench[i] as Part).rarity < Cfg.Rarity.MYTHIC:
			can.append(i)
	if can.is_empty():
		return
	var slot: int = can[rng_relic.randi_range(0, can.size() - 1)]
	var p: Part = bench[slot]
	p.rarity += 1
	bench_changed.emit()
	relic_fired.emit(id, "bench:%d" % slot, Cfg.RARITY_NAMES[p.rarity].capitalize())


## Fishing Rod: a sale may bring a random potion; each one that doesn't makes the next likelier.
## With a full bench there is nothing to catch, but the chance keeps growing.
func _fish() -> void:
	if not has_relic(&"fishing_rod"):
		return
	if free_bench_slot() >= 0 and rng_relic.randf() < rod_chance():
		rod_n = 0
		var slot := _give_potion(random_potion(rng_relic))
		relic_fired.emit(&"fishing_rod", "bench:%d" % slot, "Potion")
	else:
		rod_n += 1


## Cauldron: each mythic part of a sold totem becomes a random legendary potion on the
## bench while there is room (one with no room is lost).
func _cauldron(parts: Array) -> void:
	if not has_relic(&"cauldron"):
		return
	var legend := Cfg.POTIONS.filter(func(p: Dictionary) -> bool: return p.tier == Cfg.Tier.LEGENDARY and Unlocks.is_open("potion", p.id))
	for p in parts:
		if p == null or (p as Part).rarity != Cfg.Rarity.MYTHIC or legend.is_empty():
			continue
		var slot := _give_potion(legend[rng_relic.randi_range(0, legend.size() - 1)].id)
		if slot >= 0:
			relic_fired.emit(&"cauldron", "bench:%d" % slot, "Potion")


## On gold: a gold gain happened (every increase of `gold` is one).
func _on_gold_gain() -> void:
	if has_relic(&"wishing_well"):
		_wishing_well()
	if has_relic(&"lantern"):
		_lantern()


func _lantern() -> void:
	lantern_pts += Cfg.LANTERN_POINTS
	relic_fired.emit(&"lantern", "", "")
	_queue_odds()


func _wishing_well() -> void:
	well_pts += Cfg.WISHING_WELL_POINTS
	relic_fired.emit(&"wishing_well", "", "")
	_queue_odds()


## Odds refresh once, at the end of the frame (many gains in one action, one refresh).
var _odds_queued := false

func _queue_odds() -> void:
	if _odds_queued:
		return
	_odds_queued = true
	(func() -> void:
		_odds_queued = false
		refresh_odds()).call_deferred()


## Teapot: a used potion has a chance not to be used up.
func _teapot_keeps(b: int) -> bool:
	if has_relic(&"teapot") and rng_relic.randf() < Cfg.TEAPOT_CHANCE:
		relic_fired.emit(&"teapot", "bench:%d" % b, "Kept")
		return true
	return false


func _all_parts(test: Callable) -> bool:
	if not has_totem():
		return false
	for p in anvil:
		if p == null or not test.call(p):
			return false
	return true


## Put a potion on the first free bench slot; -1 (nothing happens) when the bench is full.
func _give_potion(potion_id: StringName) -> int:
	var slot := free_bench_slot()
	if slot >= 0 and not Cfg.potion(potion_id).is_empty():
		bench[slot] = Potion.make(potion_id)
		Found.add("potion", potion_id)
		bench_changed.emit()
	return slot


## A random potion at the shop's tier odds (a tier with none falls to the next with some).
func random_potion(rng: RandomNumberGenerator) -> StringName:
	var tier := Roller.roll_weighted(rng, Cfg.POTION_TIER_WEIGHTS)
	for k in 4:
		var t := (tier - k + 4) % 4
		var of_tier := Cfg.POTIONS.filter(func(p: Dictionary) -> bool: return p.tier == t and Unlocks.is_open("potion", p.id))
		if not of_tier.is_empty():
			return of_tier[rng.randi_range(0, of_tier.size() - 1)].id
	return Cfg.POTIONS[0].id


## A random unlocked potion of one tier (Cactus).
func _random_potion_of(rng: RandomNumberGenerator, tier: int) -> StringName:
	var of_tier := Cfg.POTIONS.filter(func(p: Dictionary) -> bool: return p.tier == tier and Unlocks.is_open("potion", p.id))
	return &"" if of_tier.is_empty() else of_tier[rng.randi_range(0, of_tier.size() - 1)].id


## Meet one random unmet requirement of a random unfilled slot (or of `slot`). Every source works
## the same (user, 2026-12-27: Pineapple, Ladybug, Domino, Double Rainbow, Wish): it can be the
## slot's last one, which fills the slot outright (unless it is Pristine: then any Pristine totem
## fills it). A requirement is never met twice (it leaves the slot). Pristine is never a
## requirement these meet. Returns the slot, or -1.
func meet_requirement(slot := -1) -> int:
	var can: Array[int] = []
	for i in shelf.size():
		if slot >= 0 and i != slot or shelf[i].totem != null:
			continue
		if (shelf[i].def.conds as Array).size() >= 1:
			can.append(i)
	if can.is_empty():
		return -1
	var i: int = can[rng_relic.randi_range(0, can.size() - 1)]
	var def: Dictionary = shelf[i].def
	var conds: Array = def.conds
	var c: Dictionary = conds.pop_at(rng_relic.randi_range(0, conds.size() - 1))
	def.met = (def.get("met", []) as Array) + [c]
	shelf[i].text = ShelfData.text_of(def)
	if conds.is_empty() and not def.get("pristine", false):
		shelf[i].totem = []
		_fill_rewards(i)
		placed.emit(i)
		Sfx.place()
	refresh_odds()
	_anvil_changed()
	_check_win()
	return i


## A part's points for the score: its rarity, and each rainbow, wild shape and double on it.
static func part_points(p: Part) -> int:
	return Cfg.SCORE_RARITY[p.rarity] + Cfg.SCORE_RAINBOW * p.rainbow_count() \
		+ Cfg.SCORE_WILD * p.wild_count() + (Cfg.SCORE_DOUBLE if p.is_double() else 0)


## A totem's points for the score (a slot Wish filled has no parts: 0).
static func points_of(totem: Variant) -> int:
	var n := 0
	for p in (totem as Array if totem is Array else []):
		if p != null:
			n += part_points(p)
	return n


func score() -> int:
	return totem_points + spare_forges * Cfg.SCORE_FORGE


## What filling slot `i` gives: its gold, and the on-fill relics (Basil's +1, Chili Pepper).
func _fill_rewards(i: int) -> void:
	totem_points += points_of(shelf[i].totem)
	var pay: int = shelf[i].gold
	if pay > 0:
		gold += pay
		slot_paid.emit(i, pay)
	if has_relic(&"growing_anvil"):
		growing_bonus += 1
		relic_fired.emit(&"growing_anvil", "", "+%d" % growing_bonus)
	# The On fill relics.
	var chain := {}
	for id in owned_with(&"fill"):
		_trigger(id, chain)


## Mulligan: replace unfilled slot `i` with a new slot from the same row and difficulty
## band (its own seeded stream), once per slot. Its met marks are cleared.
func mulligan(i: int) -> bool:
	var s: Dictionary = shelf[i]
	if s.totem != null or s.def.get("mulled", false):
		return false
	var used_keys: Array[String] = []
	var used_types: Array[String] = []
	for j in shelf.size():
		for c: Dictionary in (shelf[j].def.conds as Array) + (shelf[j].def.get("met", []) as Array):
			used_keys.append(JSON.stringify(c))
			if j != i:
				used_types.append(c.t)
	var band: Vector2 = s.def.get("band", Vector2(0.0, 1.0))
	var pick := Stages._pick(band, used_keys, used_types, rng_mulligan)
	if pick.is_empty():
		return false
	var def := {"conds": (pick.conds as Array).duplicate(true), "pristine": s.def.get("pristine", false),
		"band": band, "odds": pick.odds, "mulled": true}
	shelf[i] = {"def": def, "text": ShelfData.text_of(def), "totem": null, "odds": float(pick.odds),
		"gold": Stages.slot_gold(stage, i)}
	pyramids[stage - 1][i] = def.duplicate(true)
	refresh_odds()
	_anvil_changed()
	return true


# --- The shelf -----------------------------------------------------------

func slot_fits(i: int) -> bool:
	if shelf[i].totem != null or not has_totem():
		return false
	if shelf[i].def.get("pristine", false) and not is_pristine():
		return false
	return ShelfData.matches(anvil, shelf[i].def.conds)


## STRAIGHT FORGE: the totem came right off the forge: no strikes, no bench or shop parts.
## (Pristine allows strikes; this does not.) For the Hall of Fame, the album and relics later.
func is_straight() -> bool:
	return has_totem() and not anvil_struck and is_pristine()


## PRISTINE: no bench part, shop part or potion has touched this totem since it was forged.
func is_pristine() -> bool:
	return not tainted and ShelfData.pristine(anvil)


## The totem matches the slot except that it isn't Pristine (for a hint).
func slot_needs_pristine(i: int) -> bool:
	return shelf[i].totem == null and has_totem() and shelf[i].def.get("pristine", false) \
		and not is_pristine() and ShelfData.matches(anvil, shelf[i].def.conds)


func place(i: int) -> bool:
	if not slot_fits(i) or shop_is_open or is_won or lost or stage_done or demo_blocks(["fill", i]):
		return false
	if has_relic(&"showcase"):
		var price := totem_price()
		gold += price
		sold.emit(price)
	# Tuning Fork: a straight forge that fits other slots too also fills the hardest of them
	# (lowest chance). No picking.
	var second := -1
	if has_relic(&"perfect_pitch") and is_straight():
		for j in shelf.size():
			if j != i and slot_fits(j) and (second < 0 or float(shelf[j].odds) < float(shelf[second].odds)):
				second = j
	_goal_filled(i)
	shelf[i].totem = anvil.duplicate()
	free_forge = Cfg.FREE_FORGE_AFTER_FILL
	_stamped = false
	_stamp_live = true
	_fill_rewards(i)
	_stamp_live = false
	placed.emit(i)
	if second >= 0 and shelf[second].totem == null:   # Domino may have filled it
		_goal_filled(second)
		shelf[second].totem = anvil.duplicate()
		totem_points += points_of(shelf[second].totem)
		var pay: int = shelf[second].gold
		if pay > 0:
			gold += pay
			slot_paid.emit(second, pay)
		placed.emit(second)
		relic_fired.emit(&"perfect_pitch", "slot:%d" % second, "Filled too")
		for id: StringName in [&"medal", &"balloon", &"ice_cream", &"sunglasses"]:
			_trigger(id, {})
	pitch_pending = false
	if has_relic(&"second_wind") and charges < max_charges():
		charges = max_charges()
		charge_progress = 0.0
		charge_ready.emit()
	# Stamp: the totem is in its slot, an exact copy of it is still on the anvil.
	anvil = anvil.map(func(p: Part) -> Part: return p.copy()) if _stamped else []
	midas = false
	Sfx.place()
	if _stamped:
		relic_fired.emit(&"stamp", "anvil:1", "Copy")
	_anvil_changed()
	_check_win()
	# Out of forges with nothing left on the anvil: nothing more can be done.
	if stuck():
		end_run()
	return true


## Forges spent on this stage so far.
func stage_forges() -> int:
	return forges - stage_start_forges


## This stage's forge limit (plus any carried forges).
func forge_limit() -> int:
	return Stages.limit(stage) + carry + bonus_forges + Cfg.BATTERIES_FORGES * relic_count(&"batteries")


func _second_chance_ready() -> bool:
	return has_relic(&"second_chance") and not second_chance_used


func forges_left() -> int:
	return maxi(0, forge_limit() - stage_forges())


## The limit is used up (only matters when it ends runs).
func out_of_forges() -> bool:
	return Stages.LIMIT_ENDS_RUN and forges_left() <= 0 and not _second_chance_ready()


## Out of forges with nothing left that could make the totem fit: no free strike, not
## enough gold for a paid one, no potion on the bench and no free High Heel swap.
func stuck() -> bool:
	if not out_of_forges() or lost or is_won or stage_done or shop_is_open or shop_waiting() or pitch_pending:
		return false
	if not has_totem():
		return true
	if not fitting.is_empty() or charges > 0:
		return false
	if gold >= gold_strike_cost():
		return false
	for b in bench:
		if b is Potion or (b is Part and _shoebox_free()):
			return false
	return true


## Out of forges: the totem on the anvil (if any) can still be struck and placed; with
## nothing placeable left the player ends the run (or it ends itself with an empty anvil).
func end_run() -> void:
	if lost or is_won or stage_done:
		return
	lost = true
	timing = false
	_goal("losses")
	save_run()
	Sfx.denied()
	run_lost.emit()
	changed.emit()


func filled_count() -> int:
	var n := 0
	for s in shelf:
		if s.totem != null:
			n += 1
	return n


func _check_win() -> void:
	if demo or stage_done or is_won or lost:   # an On fill relic (Domino) already finished it
		return
	if filled_count() < shelf.size():
		return
	var used := stage_forges()
	var left := forge_limit() - used
	var b := Stages.bonus(left)
	stage_log.append({"stage": stage, "forges": used, "limit": forge_limit(), "bonus": b})
	# Unspent forges carry over with Stages.LIMIT_CARRIES or the Umbrella (up to its cap).
	carry = 0
	if Stages.LIMIT_CARRIES:
		carry = maxi(0, left)
	elif has_relic(&"umbrella"):
		carry = clampi(left, 0, Cfg.UMBRELLA_CAP)
		if carry > 0:
			relic_fired.emit(&"umbrella", "forges", "+%d" % carry)
	spare_forges += maxi(0, left) - (carry if stage < Stages.COUNT else 0)   # carried forges count once, where they end up
	gold += b
	if not bench.has(null):
		_goal("full_bench")
	if stage >= Stages.COUNT:
		is_won = true
		_goal("wins")
		timing = false
		save_run()
		Sfx.win()
		won.emit()
		changed.emit()
		return
	stage_done = true
	Sfx.win()
	Sfx.stage_clear()
	stage_cleared.emit(stage, b)
	changed.emit()


## Continue after a cleared stage: the next stage's shelf. Gold, relics and the bench stay.
func next_stage() -> void:
	if not stage_done:
		return
	# "On stage end" relics (Handoff 3): after the stage-cleared screen's Continue, before the next
	# stage is dealt and before its start-of-stage relics.
	var chain := {}
	for id in owned_with(&"stage_end"):
		_trigger(id, chain)
	_tick_egg()
	stage_done = false
	stage += 1
	if _saving:
		Unlocks.best("stage", stage)
	_deal_stage()
	Sfx.stage_start()
	if has_relic(&"wild_card"):
		Sfx.relic_active_ready()
	changed.emit()


func _deal_stage() -> void:
	stage_start_forges = forges
	hourglass_pts = 0.0   # Hourglass: its bonus lasts one stage
	# Per-stage relics reset.
	bonus_forges = 0
	second_chance_used = false
	yolk_used = false
	lipstick_used = false
	wild_card_used = false
	wild_card_armed = false
	if pitch_pending:
		pitch_pending = false
		anvil = []
	var defs: Array = pyramids[stage - 1].duplicate(true)
	set_shelf(defs, true)
	stage_started.emit(stage)
	# Pineapple: the pyramid itself never changes, only this stage's copy.
	head_start = []
	for k in relic_count(&"head_start"):
		var i := meet_requirement()
		if i >= 0:
			head_start.append({"slot": i, "cond": shelf[i].def.met[-1]})
			relic_fired.emit(&"head_start", "slot:%d" % i, "Met")
	_leaky_bucket()   # before Parcel and Spellbook, so their gifts are safe this stage
	# The other start-of-stage relics (Pineapple already met its requirement above).
	var chain := {&"head_start": true}
	for id in owned_with(&"stage"):
		_trigger(id, chain)
	colour_lock = -1
	if has_relic(&"colour_lock"):
		colour_lock_wanted.emit()


## Moth: one random bench part drops a rarity. Common parts can't drop, so they are never
## picked. Only a real stage start does this (Jackpot and Four-Leaf Clover don't repeat it).
func _leaky_bucket() -> void:
	if not has_relic(&"leaky_bucket"):
		return
	var can: Array[int] = []
	for i in bench.size():
		if bench[i] is Part and (bench[i] as Part).rarity > Cfg.Rarity.COMMON:
			can.append(i)
	if can.is_empty():
		return
	var slot: int = can[rng_relic.randi_range(0, can.size() - 1)]
	var p: Part = bench[slot]
	p.rarity = maxi(p.rarity - Cfg.LEAKY_BUCKET_DROP, Cfg.Rarity.COMMON)
	bench_changed.emit()
	relic_fired.emit(&"leaky_bucket", "bench:%d" % slot, Cfg.RARITY_NAMES[p.rarity].capitalize())


## Colour Lock: pick the colour that is twice as likely this stage.
func pick_colour_lock(c: int) -> void:
	if not has_relic(&"colour_lock") or c < 0 or c > 3:
		return
	colour_lock = c
	relic_fired.emit(&"colour_lock", "", Cfg.COLOR_NAMES[c].capitalize())
	refresh_odds()
	changed.emit()


## Wild Card (active): arm it, then click a part on the anvil.
func arm_wild_card() -> void:
	if not has_relic(&"wild_card") or wild_card_used or not has_totem() or pitch_pending:
		Sfx.denied()
		return
	wild_card_armed = not wild_card_armed
	changed.emit()


func use_wild_card(pos: int) -> bool:
	if not wild_card_armed or not has_totem() or anvil[pos] == null:
		return false
	var p: Part = anvil[pos]
	# On a double only the first shape turns wild.
	p.shape = Cfg.Shape.WILD
	wild_card_armed = false
	wild_card_used = true
	if Cfg.WILD_CARD_BREAKS_STRAIGHT:
		anvil_struck = true
	relic_fired.emit(&"wild_card", "anvil:%d" % pos, "Wild")
	Sfx.relic_active_use()
	struck.emit(pos)
	_anvil_changed()
	return true


## Put these slot definitions on the shelf (tests use fixed ones).
func set_shelf(defs: Array, background := false) -> void:
	shelf = []
	for d: Dictionary in defs:
		shelf.append({"def": d, "text": ShelfData.text_of(d), "totem": null, "odds": 0.0, "gold": 0})
	fitting = []
	if background:
		refresh_odds()
	else:
		compute_odds()
	for i in shelf.size():
		shelf[i].gold = Stages.slot_gold(stage, i)
	_anvil_changed()


## Debug: fill the shelf and clear the stage.
func debug_clear_stage() -> void:
	for s in shelf:
		if s.totem == null:
			s.totem = [Part.make(0, 0, 0), Part.make(0, 0, 0), Part.make(0, 0, 0)]
	_check_win()


func _anvil_changed() -> void:
	_goal_totem()
	if anvil.any(func(p: Part) -> bool: return p != null and not p.pristine()):
		tainted = true   # striking that part away doesn't bring Pristine back (Soap does)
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
	for s in shelf:
		var key := _odds_key(s.def.conds, m)
		if not _odds_cache.has(key):
			_odds_cache[key] = Odds.slot_odds(s.def.conds, m)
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
		elif s.totem == null and not todo.has(s.def.conds):   # a filled slot keeps its last number
			todo.append(s.def.conds)
	odds_changed.emit()
	if todo.is_empty():
		return
	_odds_job += 1
	if _odds_task >= 0:
		return   # the running one sees it is old, stops, and then the newest starts: waiting for it froze the game
	var job := _odds_job
	# A newer job cancels this one (the slow slots took minutes).
	var stop := func() -> bool: return _odds_job != job
	_odds_task = WorkerThreadPool.add_task(func() -> void:
		var res: Array = []
		for c in todo:
			var x := Odds.slot_odds(c, m, [], stop)
			if x < 0.0:
				break   # cancelled: keep the ones that were done
			res.append(x)
		_apply_odds.call_deferred(job, m, todo, res))


func _apply_odds(job: int, m: Dictionary, todo: Array, res: Array) -> void:
	_wait_odds_task()
	for i in res.size():
		_odds_cache[_odds_key(todo[i], m)] = res[i]
	if job != _odds_job:
		refresh_odds()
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
	save_progress()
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
	const BIG := [[1e18, "quintillion"], [1e15, "quadrillion"], [1e12, "trillion"]]
	for b: Array in BIG:
		if r >= b[0]:
			var v: float = r / b[0]
			return "%s %s" % [Cfg.num(snappedf(v, 0.1)) if v < 1000.0 else _grouped(int(v)), b[1]]
	if r >= 1e9:
		return "%s billion" % Cfg.num(snappedf(r / 1e9, 0.1))
	if r >= 1e6:
		return "%s million" % Cfg.num(snappedf(r / 1e6, 0.1))
	return _grouped(int(r))


## How rare the totem on the anvil is: each part's rarity and rare extras (star, wild,
## rainbow, double) with the odds in effect now. 1.0 with no totem.
func totem_odds() -> float:
	var x := 1.0
	for i in anvil.size():
		var p: Part = anvil[i]
		if p != null:
			x *= Odds.notable_chance(p, mods_at(i))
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
	if not has_totem() or b >= bench.size() or anvil[pos] == null or shop_is_open or demo_blocks(["to_bench", pos]):
		return false
	var p: Part = anvil[pos]
	if Cfg.BENCH_SHOP_PARTS_ONLY and not p.from_shop:
		Sfx.denied()
		denied.emit("Only shop parts go on the bench", "bench:%d" % b)
		return false
	if bench[b] is Potion:
		Sfx.denied()
		denied.emit("A potion is in that slot", "bench:%d" % b)
		return false
	# Moving a part to the bench is a strike. High Heel: free when nothing comes back
	# (a swap brings a bench part onto the totem, which stays paid; Cfg.SHOEBOX_BACK_FREE).
	if _shoebox_free() and (bench[b] == null or Cfg.SHOEBOX_BACK_FREE):
		shoebox_used = true
		relic_fired.emit(&"lucky_tin", "bench:%d" % b, "Free")
	elif not _pay_strike("bench:%d" % b):
		return false
	var old: Part = bench[b]
	p.benched = true
	p.washed = false
	anvil_struck = true
	bench[b] = p
	anvil[pos] = old
	if old != null and has_relic(&"small_hammer") and hammer_used < Cfg.SMALL_HAMMER_FREE_PARTS:
		hammer_used += 1
		old.washed = true   # Tiny Hammer: the swapped-in bench part stays pristine
		relic_fired.emit(&"small_hammer", "anvil:%d" % pos, "Pristine")
	_after_strike("bench:%d" % b)
	_lipstick(b)
	if old == null:
		Sfx.bench_move()
	else:
		Sfx.bench_move()
	bench_changed.emit()
	_anvil_changed()
	return true


## Lipstick: the first part you put on the bench from the totem each stage goes up a rarity
## (a mythic can't, and doesn't use it up).
func _lipstick(b: int) -> void:
	if lipstick_used or not has_relic(&"lipstick") or not (bench[b] is Part) or (bench[b] as Part).rarity >= Cfg.Rarity.MYTHIC:
		return
	lipstick_used = true
	var p: Part = bench[b]
	p.rarity += 1
	relic_fired.emit(&"lipstick", "bench:%d" % b, Cfg.RARITY_NAMES[p.rarity].capitalize())


## Drag one part of the totem onto another: swap them, for 1 strike.
func anvil_swap(a: int, b: int) -> bool:
	if not has_totem() or a == b or shop_is_open or is_won or lost or stage_done or demo_blocks(["swap", mini(a, b), maxi(a, b)]):
		return false
	if anvil[a] == null and anvil[b] == null:
		return false
	if not _pay_strike("anvil:%d" % b):
		return false
	var p = anvil[a]
	anvil[a] = anvil[b]
	anvil[b] = p
	anvil_struck = true
	Sfx.bench_move()
	_after_strike("anvil:%d" % b)
	_anvil_changed()
	return true


## Drag a bench part onto a part of the totem: swap them.
func bench_to_anvil(b: int, pos: int) -> bool:
	if not has_totem() or not (bench[b] is Part) or shop_is_open or demo_blocks(["to_anvil", pos]):
		return false
	# Moving a part from the bench onto the totem is a strike. High Heel: free when it is a
	# swap (a totem part goes to the bench), with Cfg.SHOEBOX_BACK_FREE.
	if _shoebox_free() and Cfg.SHOEBOX_BACK_FREE and anvil[pos] != null:
		shoebox_used = true
		relic_fired.emit(&"lucky_tin", "bench:%d" % b, "Free")
	elif not _pay_strike("bench:%d" % b):
		return false
	var old: Part = anvil[pos]
	anvil[pos] = bench[b]
	anvil_struck = true
	# Tiny Hammer: the first bench part(s) on each totem stay pristine (like Soap's wash: it
	# lasts until the part goes back to the bench or a potion is used on it).
	if has_relic(&"small_hammer") and hammer_used < Cfg.SMALL_HAMMER_FREE_PARTS:
		hammer_used += 1
		(anvil[pos] as Part).washed = true
		relic_fired.emit(&"small_hammer", "anvil:%d" % pos, "Pristine")
	if Cfg.BENCH_SHOP_PARTS_ONLY and old != null and not old.from_shop:
		old = null  # only shop parts may sit on the bench: the forged part is let go
	if old != null:
		old.benched = true
		old.washed = false
	_after_strike("bench:%d" % b)
	bench[b] = old
	_lipstick(b)
	if old == null:
		Sfx.bench_move()
	else:
		Sfx.bench_move()
	bench_changed.emit()
	_anvil_changed()
	return true


## Drag a bench part into the bin: RECYCLE it for its normal value. Not a sale: no On sell
## relics, no Piggy Bank or Toolbox. Works while the shop is open too, so a full bench never
## locks you out of buying.
func bin_bench(b: int) -> bool:
	if b < 0 or b >= bench.size() or bench[b] == null or is_won or demo:
		return false
	var was_part: bool = bench[b] is Part
	var price := bench_recycle_value(b)
	_recycled = bench[b] if was_part else null
	bench[b] = null
	gold += price
	Sfx.bin_recycle()
	sold.emit(price)
	binned.emit(b, price)
	# On recycle (a bench part, not a potion): Funnel, Worm, Sardine.
	if was_part:
		var chain := {}
		for id in owned_with(&"recycle"):
			_trigger(id, chain)
	_recycled = null
	bench_changed.emit()
	changed.emit()
	return true


## What the bin pays for the bench slot `b` (0 = empty).
func bench_recycle_value(b: int) -> int:
	if b < 0 or b >= bench.size() or bench[b] == null:
		return 0
	if bench[b] is Potion:
		return Cfg.POTION_RECYCLE
	return (bench[b] as Part).value()


# --- Potions -------------------------------------------------------------
# One-use items on the bench, used by dragging: "part" potions onto a part on the anvil,
# "anywhere" potions onto the anvil (or a double-click), "slot" potions onto a shelf slot.
# A potion that can't do anything there refuses it and is not spent. Using one on the
# totem breaks Pristine and the straight forge; Soap restores Pristine only.

func _potion_at(b: int) -> Potion:
	if b < 0 or b >= bench.size() or not (bench[b] is Potion):
		return null
	if is_won or lost or stage_done or shop_is_open:
		return null
	return bench[b]


## The potion's target kind: &"part", &"anywhere" or &"slot" (&"" if none).
func potion_target(b: int) -> StringName:
	var po := _potion_at(b)
	return po.data().get("target", &"") if po != null else &""


## True when the potion in bench slot `b` can be used on the anvil part at `pos`
## ("anywhere" potions: anywhere on the anvil, `pos` doesn't matter).
func potion_can_target(b: int, pos: int) -> bool:
	var po := _potion_at(b)
	if po == null:
		return false
	var d := po.data()
	if d.target == &"anywhere":
		return _anywhere_ok(po.id)
	if d.target != &"part" or not has_totem() or pos < 0 or pos >= anvil.size() or anvil[pos] == null:
		return false
	var p: Part = anvil[pos]
	var above: Part = anvil[pos - 1] if pos > 0 else null
	if p.lost > 0 and (d.has("shape") or d.has("color") or po.id in [&"echo", &"tint", &"double"]):
		return false   # a lost kid never changes shape or colour
	if d.has("shape"):
		return p.shape != int(d.shape) or p.is_double() and p.shape2 != int(d.shape)
	if d.has("color"):
		return p.color != int(d.color) or p.is_double() and p.color2 != int(d.color)
	match po.id:
		&"downgrade":
			return p.rarity > Cfg.Rarity.COMMON
		&"booster":
			return p.rarity < Cfg.Rarity.MYTHIC
		&"gamble":
			return true
		&"echo":
			return above != null and (p.shape != above.shape or p.shape2 != _echo_shape2(p, above))
		&"tint":
			return above != null and (p.color != above.color or p.is_double() and p.color2 != _tint_color2(above))
		&"mirror":
			return above != null and not _same_part(p, above)
		&"double":
			return not p.is_double()   # a Wild may become a double too (user, 2026-12-19)
	return false


## Echo's second shape: the one above's, or on a double under a single part that same shape again.
func _echo_shape2(p: Part, above: Part) -> int:
	return above.shape if p.is_double() and not above.is_double() else above.shape2


## Tint's colour for a double's second half.
func _tint_color2(above: Part) -> int:
	return above.color2 if above.is_double() else above.color


func _anywhere_ok(id: StringName) -> bool:
	match id:
		&"midas":
			return has_totem() and not midas
		&"refill":
			return has_totem() and charges < _full_charges()
		&"soap":
			return has_totem() and not is_pristine()
		&"extra_time":
			return true
	return false


func _full_charges() -> int:
	return maxi(strikes_given, max_charges())


static func _same_part(a: Part, b: Part) -> bool:
	return a.shape == b.shape and a.color == b.color and a.rarity == b.rarity and a.shape2 == b.shape2 and a.color2 == b.color2


## True when the potion in bench slot `b` can be used on shelf slot `i`.
func potion_can_slot(b: int, i: int) -> bool:
	var po := _potion_at(b)
	if po == null or po.data().target != &"slot" or i < 0 or i >= shelf.size() or shelf[i].totem != null:
		return false
	var def: Dictionary = shelf[i].def
	match po.id:
		&"wish":
			return not def.get("wished", false) and not (def.conds as Array).is_empty()
		&"mulligan":
			return not def.get("mulled", false)
		&"smudge":
			return def.get("pristine", false)
	return false


## Use the potion in bench slot `b` on the anvil part at `pos` (or anywhere on the anvil).
func use_potion(b: int, pos: int) -> bool:
	if not potion_can_target(b, pos):
		return false
	var po: Potion = bench[b]
	var d := po.data()
	var text := ""
	if d.target == &"anywhere":
		match po.id:
			&"midas":
				midas = true
				text = "x%d" % Cfg.MIDAS_MULT
			&"refill":
				charges = _full_charges()
				charge_ready.emit()
				text = "Full"
			&"soap":
				text = "Pristine"
			&"extra_time":
				bonus_forges += Cfg.EXTRA_TIME_FORGES
				text = "+%d forges" % Cfg.EXTRA_TIME_FORGES
		if po.id == &"soap":
			anvil_struck = true
			tainted = false
			for p in anvil:
				if p != null:
					(p as Part).washed = true
		elif po.id != &"extra_time" or Cfg.EXTRA_TIME_BREAKS_PRISTINE:
			if Cfg.POTION_BREAKS_PRISTINE_ANYWHERE:
				_dose_totem()
		pos = -1
	else:
		var p: Part = anvil[pos]
		var above: Part = anvil[pos - 1] if pos > 0 else null
		if d.has("shape"):
			p.shape = int(d.shape)   # on a double: both shapes (user)
			if p.is_double():
				p.shape2 = int(d.shape)
			text = Cfg.SHAPE_NAMES[p.shape].capitalize()
		elif d.has("color"):
			p.color = int(d.color)   # on a double: both halves (user)
			if p.is_double():
				p.color2 = int(d.color)
			text = Cfg.COLOR_NAMES[p.color].capitalize()
		else:
			match po.id:
				&"downgrade":
					p.rarity -= 1
				&"booster":
					p.rarity += 1
					_goal_part(p)
				&"gamble":
					var up := rng_relic.randf() < Cfg.GAMBLE_UP
					p.rarity = clampi(p.rarity + (1 if up else -1), 0, Cfg.Rarity.MYTHIC)
				&"echo":
					p.shape2 = _echo_shape2(p, above)   # a double stays a double (user, 2027-01-02)
					p.shape = above.shape
					if p.is_double() and p.color2 < 0:
						p.color2 = p.color
				&"tint":
					p.color = above.color
					if p.is_double():
						p.color2 = _tint_color2(above)
				&"mirror":
					var c := above.copy()
					c.from_shop = p.from_shop
					c.benched = p.benched
					c.washed = p.washed   # matters with Red Wine only (any other potion unwashes the totem)
					anvil[pos] = c
					p = c
				&"double":
					p.shape2 = Chances.pick(rng_relic, mods().shape)
					p.color2 = p.color
			if po.id in [&"downgrade", &"booster", &"gamble", &"mirror"]:
				text = Cfg.RARITY_NAMES[p.rarity].capitalize()
			elif po.id == &"double":
				text = "Double"
		_dose_totem()
	if not _teapot_keeps(b):
		bench[b] = null
	potion_used.emit(po.id, "anvil:%d" % pos if pos >= 0 else "", text)
	_cookie()
	Sfx.potion_use()
	if pos >= 0:
		struck.emit(pos)
	bench_changed.emit()
	_anvil_changed()
	return true


## Would this potion take Pristine from the totem on the anvil? (its tooltip warns)
func potion_breaks_pristine(id: StringName) -> bool:
	if not has_totem() or not is_pristine() or has_relic(&"red_wine"):
		return false
	match StringName(Cfg.potion(id).get("target", &"")):
		&"part":
			return true
		&"anywhere":
			if id == &"soap":
				return false
			if id == &"extra_time":
				return Cfg.EXTRA_TIME_BREAKS_PRISTINE
			return Cfg.POTION_BREAKS_PRISTINE_ANYWHERE
	return false

## A potion was used on the totem: no longer Pristine, no longer a straight forge. With Red Wine it
## stays Pristine (but a totem changed by a potion is still no straight forge).
func _dose_totem() -> void:
	anvil_struck = true
	if has_relic(&"red_wine"):
		if is_pristine():
			relic_fired.emit(&"red_wine", "", "")
		return
	for p in anvil:
		if p != null:
			(p as Part).dosed = true
			(p as Part).washed = false


## Use the potion in bench slot `b` on shelf slot `i` (Wish, Mulligan).
func use_potion_slot(b: int, i: int) -> bool:
	if not potion_can_slot(b, i):
		return false
	var po: Potion = bench[b]
	if not _teapot_keeps(b):
		bench[b] = null
	bench_changed.emit()
	var text := ""
	match po.id:
		&"wish":
			shelf[i].def.wished = true
			meet_requirement(i)
			text = "Met"
		&"mulligan":
			mulligan(i)
			text = "New slot"
		&"smudge":
			shelf[i].def.pristine = false
			pyramids[stage - 1][i].pristine = false
			refresh_odds()
			_anvil_changed()
			text = "Not pristine"
	potion_used.emit(po.id, "slot:%d" % i, text)
	_cookie()
	Sfx.potion_use()
	changed.emit()
	return true


func buy_potion(i: int) -> bool:
	var o := shop_potions[i]
	if o.sold:
		return false
	var slot := free_bench_slot()
	if slot < 0:
		Sfx.denied()
		denied.emit("Bench full", "potion:%d" % i)
		return false
	if not _pay_offer(o, "potion:%d" % i):
		return false
	o.sold = true
	bench[slot] = Potion.make(o.id)
	Found.add("potion", o.id)
	Sfx.buy()
	bench_changed.emit()
	changed.emit()
	return true


## What a shop offer costs right now (Lollipop: the first buy in each shop is free).
func offer_price(o: Dictionary) -> int:
	return 0 if lollipop_ready else int(o.price)


func _pay_offer(o: Dictionary, where: String) -> bool:
	var price := offer_price(o)
	if gold < price:
		Sfx.denied()
		denied.emit("Not enough gold", where)
		return false
	gold -= price
	if lollipop_ready:
		lollipop_ready = false
		relic_fired.emit(&"lollipop", where, "Free")
	return true


## Rearrange the bench (free: nothing leaves or joins the totem).
func bench_move(a: int, b: int) -> void:
	if a == b or demo:
		return
	var t = bench[a]
	bench[a] = bench[b]
	bench[b] = t
	Sfx.bench_move()
	bench_changed.emit()


func _grow_bench() -> void:
	while bench.size() < bench_capacity():
		bench.append(null)
	bench_changed.emit()


# --- Goals that unlock relics and potions (Unlocks) ---
# Counted only while a profile is playing (_saving), never in tests, tools or robots.

func _goal(key: String, n := 1) -> void:
	if _saving:
		Unlocks.add(key, n)


static func _doubles(parts: Array) -> int:
	return parts.filter(func(p: Variant) -> bool: return p is Part and (p as Part).is_double()).size()


## A part you got (forge, strike, shop, Parcel, Booster).
func _goal_part(p: Part) -> void:
	if p != null and p.rarity == Cfg.Rarity.LEGENDARY:
		_goal("legendaries")


func _goal_bench() -> void:
	if _saving:
		Unlocks.best("bench_doubles", _doubles(bench))


## The totem as it is now, forged or put together (the same tests as the relics these unlock).
func _goal_totem() -> void:
	if not _saving or not has_totem():
		return
	Unlocks.best("totem_doubles", _doubles(anvil))
	if _all_parts(func(p: Part) -> bool: return p.shape_count(Cfg.LADYBUG_SHAPE) > 0):
		Unlocks.best("three_stars", 1)
	if _all_parts(func(p: Part) -> bool: return p.rainbow_count() == p.colors().size()):
		Unlocks.best("three_rainbow", 1)
	if _all_parts(func(p: Part) -> bool: return p.rarity >= Cfg.WISHBONE_RARITY):
		Unlocks.best("three_rare", 1)
	if _all_parts(func(p: Part) -> bool: return p.rarity >= Cfg.TROPHY_RARITY):
		Unlocks.best("three_epic", 1)


func _goal_sold(parts: Array) -> void:
	_goal("totems_sold")
	_goal("doubles_sold", _doubles(parts))
	_goal("mythics_sold", parts.filter(func(p: Variant) -> bool: return p is Part and (p as Part).rarity == Cfg.Rarity.MYTHIC).size())


func _goal_filled(i: int) -> void:
	_goal("slots")
	if shelf[i].def.get("pristine", false):
		_goal("pristine")


# --- The shop ------------------------------------------------------------

func open_shop() -> void:
	shop_is_open = true
	rerolls = 0   # the reroll price starts at 50 again in every shop (user)
	since_shop = 0
	lollipop_ready = has_relic(&"lollipop")
	free_reroll = has_relic(&"boomerang")
	_stock_shop()
	Sfx.shop_open()
	shop_opened.emit()
	changed.emit()


## Fill the shop with new offers (opening it, or a reroll).
func _stock_shop() -> void:
	shop_relics = []
	for i in Cfg.SHOP_RELICS + Cfg.GUMBALL_RELICS * relic_count(&"gumball_machine"):
		_offer_relic()
	shop_parts = []
	for i in Cfg.SHOP_PARTS:
		var p := Roller.roll_shop_part(rng_shop)
		shop_parts.append({"part": p, "price": shop_cost(Cfg.boosted(Roller.shop_price(p))), "sold": false})
	shop_potions = []
	for i in Cfg.SHOP_POTIONS + Cfg.ENERGY_DRINK_POTIONS * relic_count(&"energy_drink"):
		_offer_potion()


## One more relic on the shelf (never one that is already there). It rolls a tier by
## Cfg.RELIC_TIER_WEIGHTS, then a relic of it. A tier with nothing left falls down to the next tier
## that has some (then up, if none below). Unique relics you own are out of the pool; stackable
## ones stay until their max.
func _offer_relic() -> void:
	var pool := _relic_pool()
	if pool.is_empty():
		return
	var tier := Roller.roll_weighted(rng_shop, Cfg.RELIC_TIER_WEIGHTS)
	var has_tier := func(t: int) -> bool:
		return pool.any(func(r: Dictionary) -> bool: return r.tier == t)
	var t0 := tier
	while tier >= 0 and not has_tier.call(tier):
		tier -= 1
	if tier < 0:
		tier = t0
		while not has_tier.call(tier):
			tier += 1
	var of_tier := pool.filter(func(r: Dictionary) -> bool: return r.tier == tier)
	var r: Dictionary = of_tier[rng_shop.randi_range(0, of_tier.size() - 1)]
	shop_relics.append({"id": r.id, "price": shop_cost(Cfg.relic_price(r)), "sold": false})


## The relics the shop could still offer now.
func _relic_pool() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for r in Cfg.RELICS:
		if relic_maxed(r.id) or not Unlocks.is_open("relic", r.id) or shop_relics.any(func(o: Dictionary) -> bool: return o.id == r.id):
			continue
		if r.id == &"egg" and stage + Cfg.EGG_STAGES > Stages.COUNT:
			continue   # it would never hatch
		pool.append(r)
	return pool


func _offer_potion() -> void:
	if Cfg.POTIONS.is_empty():
		return
	var po := Cfg.potion(random_potion(rng_shop))
	shop_potions.append({"id": po.id, "price": shop_cost(Cfg.boosted(Cfg.potion_price(po))), "sold": false})


## Reroll: new relics, parts and potions. 50 gold, doubling with each paid reroll in this shop
## (Boomerang: the first one is free and doesn't count).
func reroll_price() -> int:
	if free_reroll:
		return 0
	return Cfg.REROLL_START * (1 << mini(rerolls, 20))


func reroll_shop() -> bool:
	if not shop_is_open:
		return false
	var price := reroll_price()
	if gold < price:
		Sfx.denied()
		denied.emit("Not enough gold", "reroll")
		return false
	gold -= price
	if free_reroll:
		free_reroll = false
		relic_fired.emit(&"boomerang", "reroll", "Free")
	else:
		rerolls += 1
	_stock_shop()
	if has_relic(&"dice"):
		bonus_forges += Cfg.DICE_FORGES
		relic_fired.emit(&"dice", "forges", "+%d forge" % Cfg.DICE_FORGES)
	Sfx.buy()
	shop_opened.emit()
	changed.emit()
	return true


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
	if Cfg.BENCH_RELICS.has(o.id) and relic_maxed(o.id):
		# Two bench relics in one shop, and the first one filled the last spot.
		Sfx.denied()
		denied.emit("Bench max %d" % Cfg.BENCH_MAX, "relic:%d" % i)
		return false
	if not _pay_offer(o, "relic:%d" % i):
		return false
	o.sold = true
	gain_relic(o.id)
	Sfx.buy()
	return true


func gain_relic(id: StringName) -> void:
	if relic_maxed(id):
		return
	relics.append(id)
	Found.add("relic", id)
	_set_part_rules()
	if id == &"colour_lock":
		colour_lock_wanted.emit()
	Sfx.relic_gain()
	_grow_bench()
	if id == &"lollipop" and shop_is_open:
		lollipop_ready = true   # works at once: the next buy in this shop is free (user, 2026-12-20)
	if id == &"boomerang" and shop_is_open and rerolls == 0:
		free_reroll = true   # works at once, unless this shop's first reroll is gone
	if id == &"egg":
		egg_left = Cfg.EGG_STAGES
	# Gumball Machine and Energy Drink: the shop you are in gets its extra offer at once.
	if shop_is_open and id in [&"gumball_machine", &"energy_drink"]:
		if id == &"gumball_machine":
			_offer_relic()
		else:
			_offer_potion()
		shop_opened.emit()
	if id == &"third_hand":
		charges = mini(charges + Cfg.THIRD_HAND_CHARGES, max_charges())
	if id == &"haggler":
		for o in shop_relics + shop_parts + shop_potions:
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
	if not _pay_offer(o, "part:%d" % i):
		return false
	o.sold = true
	_begin_roll()
	var p := (o.part as Part).copy()
	bench[slot] = p
	landed.emit()
	# Gift Box: it lands as bought, then jumps up a rarity (you paid for the lower one).
	if has_relic(&"gift_box") and p.rarity < Cfg.Rarity.MYTHIC:
		p.rarity += 1
		relic_fired.emit(&"gift_box", "bench:%d" % slot, Cfg.RARITY_NAMES[p.rarity].capitalize())
	rolling = false
	_goal_part(p)
	Sfx.buy()
	part_bought.emit(slot)
	bench_changed.emit()
	changed.emit()
	return true


# --- The run in progress (user, 2026-12-24) ----------------------------------
# Saved a moment after every change and when the game closes; gone when the run ends. Off until
# a profile is opened from the start screen, so tests and tools never save.

const SAVE_WAIT := 0.4       # seconds after a change
const SAVE_CLOCK := 20.0     # and this often for the run's clock
var _saving := false
var _unsaved := false
var _save_t := 0.0


## Opens the profile's run (or a fresh one) and keeps it saved from now on.
func start_saving() -> void:
	new_run()
	var file := Profiles.path(Profiles.RUN)
	if RunSave.load_into(self, file):
		_set_part_rules()
		_queue_odds()
	elif FileAccess.file_exists(file):
		DirAccess.rename_absolute(file, file + ".old")   # one this version can't read: put aside
		new_run()
	_unsaved = false
	_saving = true
	var runs := load_runs()
	Found.first_look(relics, bench, runs)
	Unlocks.first_look(self, runs.filter(won_run).size())
	changed.emit()
	bench_changed.emit()


# --- The tutorial -----------------------------------------------------------
var _kept_run := {}            # the real run, put aside
var _kept_saving := false


func demo_blocks(move: Array) -> bool:
	return demo and not demo_want.has(move)


## Puts the run aside and deals the tutorial. Load the game scene (again) after this.
func start_demo() -> void:
	if demo:
		return
	save_progress()
	_kept_run = RunSave.grab(self)
	_kept_saving = _saving
	_saving = false
	demo = true
	demo_want = []
	DemoOverlay.deal()
	new_run(1)


## Brings the real run back exactly as it was. Load the game scene (again) after this.
func end_demo() -> void:
	if not demo:
		return
	demo = false
	cooldown_left = 0.0
	RunSave.put(self, _kept_run)
	_kept_run = {}
	_set_part_rules()
	_queue_odds()
	_unsaved = false
	_saving = _kept_saving


## Saves the run and stops (the profile is about to change).
func stop_saving() -> void:
	save_progress()
	_saving = false


func save_progress() -> void:
	if not _saving:
		return
	Unlocks.flush()
	_unsaved = false
	_save_t = 0.0
	var file := Profiles.path(Profiles.RUN)
	if forges > 0 and not is_won and not lost:
		RunSave.save(self, file)
	elif FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)


func _tick_saving(delta: float) -> void:
	if not _saving:
		return
	_save_t += delta
	if _save_t >= (SAVE_WAIT if _unsaved else SAVE_CLOCK) and (_unsaved or timing and not in_menu):
		save_progress()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_progress()


# --- Run records (for the win screen, and leaderboards later) ----------------

const RECORDS_PATH := "forge_runs.json"   # of the profile playing now
const RECORDS_KEEP := 100
var save_records := true    # tests turn this off so they never touch your records


## Saves the finished run, won or lost, and fills `last_record`: the record plus best_before
## (the highest score of earlier runs, 0 = none) and new_best.
func save_run() -> void:
	var runs := load_runs() if save_records else []
	var best_before := 0
	for r: Dictionary in runs:
		best_before = maxi(best_before, int(r.get("score", 0)))
	var rec := {
		"won": is_won, "stage": stage, "score": score(), "strikes": strikes_run, "gold": gold_earned,
		"forges": forges, "time": snappedf(elapsed, 0.1), "seed": seed_value,
		"date": Time.get_datetime_string_from_system(), "stages": stage_log.duplicate(true),
		"relics": relics.map(func(id: StringName) -> String: return String(id)),
		"relic_stats": relic_stats.duplicate(true),   # what each relic did, for the Runs page
	}
	runs.append(rec)
	while runs.size() > RECORDS_KEEP:
		runs.remove_at(_least_run(runs))
	if save_records:
		Profiles.write(Profiles.path(RECORDS_PATH), runs)
	last_record = rec.duplicate()
	last_record.best_before = best_before
	last_record.new_best = score() > best_before


## Records from before 2026-12-27 have no "won": only wins were saved then.
static func won_run(r: Dictionary) -> bool:
	return r.get("won", true) and int(r.get("forges", 0)) > 0


## The record to drop when there are too many: the oldest loss, else the oldest win, never the best score.
static func _least_run(runs: Array) -> int:
	var top := 0
	for i in runs.size():
		if int(runs[i].get("score", 0)) > int(runs[top].get("score", 0)):
			top = i
	for want_won in [false, true]:
		for i in runs.size() - 1:
			if i != top and won_run(runs[i]) == want_won:
				return i
	return 0


func load_runs() -> Array:
	if not FileAccess.file_exists(Profiles.path(RECORDS_PATH)):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(Profiles.path(RECORDS_PATH)))
	return data if data is Array else []


## High Heel: the first bench move of each totem is free (user, 2026-12-15: it was every
## move, so parts could be shuffled through the bench forever).
func _shoebox_free() -> bool:
	return has_relic(&"lucky_tin") and not shoebox_used


## What each relic has done this run, read from its trigger pop-up, for its tooltip
## ("Gained 80 gold"). Gold and the rest are counted from the pop-up's number.
func _tally_relic(id: StringName, where: String, text: String) -> void:
	if text == "Counts as every shape":
		return   # drawn by the anvil each time it looks, not a trigger
	if not relic_stats.has(id):
		relic_stats[id] = {"gold": 0, "saved": 0, "strikes": 0, "forges": 0, "free": 0, "fires": 0}
	var s: Dictionary = relic_stats[id]
	var m := RegEx.create_from_string("([+-])(\\d+)").search(text)
	var n := int(m.get_string(2)) if m != null else 0
	if id in [&"pocket_furnace", &"cash_register"] and m != null:
		s.gold += n / 2   # the doubled sale: half of it is the relic's
	elif where == "gold" and m != null:
		s.gold += n
	elif id == &"spark_plug" and m != null:
		s.saved += n
	elif where == "charges" and text.begins_with("+"):
		s.strikes += n
	elif where == "forges" and m != null:
		s.forges += n
	elif text == "Free":
		s.free += 1
	elif id == &"growing_anvil" or id == &"hot_hand":
		pass   # a running number or a promise, not a gain
	else:
		s.fires += 1


## The tooltip lines for what a relic has done so far ("" when nothing yet).
func relic_gains(id: StringName) -> Array[String]:
	return gains_of(relic_stats.get(id, {}))


## The same for the counts of any run (a saved one too).
static func gains_of(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if s.is_empty():
		return out
	if s.gold > 0:
		out.append("Gained %d gold" % s.gold)
	if s.saved > 0:
		out.append("Saved %d gold" % s.saved)
	if s.strikes > 0:
		out.append("Gained %d strike%s" % [s.strikes, "" if s.strikes == 1 else "s"])
	if s.forges > 0:
		out.append("Gained %d forge%s" % [s.forges, "" if s.forges == 1 else "s"])
	if s.free > 0:
		out.append("Free %d time%s" % [s.free, "" if s.free == 1 else "s"])
	if out.is_empty() and s.fires > 0:
		out.append("Triggered %d time%s" % [s.fires, "" if s.fires == 1 else "s"])
	return out


## Cherries: double chance from the doubles waiting on the bench.
func cherries_pts() -> float:
	if not has_relic(&"cherries"):
		return 0.0
	var n := 0
	for b in bench:
		if b is Part and (b as Part).is_double():
			n += 1
	return Cfg.CHERRIES_POINTS * n


## Lava Lamp: wild shape chance from the parts on the bench (potions don't count).
func lava_pts() -> float:
	return Cfg.LAVA_LAMP_POINTS * _bench_parts() if has_relic(&"lava_lamp") else 0.0


## Treasure Map: mythic chance from the gold you hold.
func treasure_pts() -> float:
	if not has_relic(&"treasure_map"):
		return 0.0
	return Cfg.TREASURE_MAP_POINTS * (maxi(gold, 0) / Cfg.TREASURE_MAP_STEP)


## Snowball: a mythic part appeared (forged, struck or made by a potion), so it starts over.
func _snowball_reset() -> void:
	if not has_relic(&"snowball") or snow_pts <= 0.0:
		return
	snow_pts = 0.0
	relic_fired.emit(&"snowball", "", "Reset")
	_queue_odds()


## Forges until Party Hat acts (10 down to 1).
func party_left() -> int:
	return Cfg.PARTY_HAT_EVERY - forges % Cfg.PARTY_HAT_EVERY


## Forges until Metronome triggers (10 down to 1).
func metronome_left() -> int:
	return Cfg.METRONOME_EVERY - forges % Cfg.METRONOME_EVERY
