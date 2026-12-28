class_name Stages
extends RefCounted
## The run: 10 stages, each a small pyramid shelf (top 1 slot, middle 2, bottom 3).
## Every seed deals its own slots, but each row's slot is drawn from a fixed DIFFICULTY
## BAND, so every run is equally hard. Bands use d = -log10(odds per forge):
## d 1 = 1 in 10, d 2 = 1 in 100, d 3 = 1 in 1,000 ...
## The pool of candidate slots with exact odds is data/slot_pool.json (tools/build_pool.gd).

const COUNT := 10
const ROWS := [1, 2, 3]   # top to bottom; the shelf lists the hardest slot first

# Band [lowest d, highest d] per row (top, middle, bottom) at stage 1 and at stage 10;
# stages in between are interpolated in a straight line.
const BAND_FIRST := [Vector2(1.5, 1.9), Vector2(0.8, 1.15), Vector2(0.25, 0.6)]
const BAND_LAST := [Vector2(6.6, 7.2), Vector2(3.6, 4.1), Vector2(2.1, 2.5)]
# How the bands climb from stage 1 to 10: 1 = a straight line, above 1 = gentle early, steep
# late (stage 10's top is a dream slot). Every stage's top slot is at least TOP_STEP
# harder (d) than the one before, so difficulty always rises.
const DIFFICULTY_CURVE := 1.4
const TOP_STEP := 0.25

# PRISTINE: the totem has no bench parts (strikes are fine; bench and shop
# parts are not). How many of a stage's 6 slots are Pristine; WHICH ones is random per
# seed, so an easy bottom slot can be Pristine as well as the hardest top one.
const PRISTINE_COUNT := [0, 0, 1, 1, 2, 2, 2, 3, 3, 3]   # stage 1 .. 10
const PRISTINE_EASE := 0.4          # a Pristine slot's band is this much easier (d)

# GOLD. What a slot pays when you fill it, by its row and the stage (user, 2026-12-25: round
# numbers that grow; before, it went by how hard the slot was). [top, middle, bottom] of stage 1 .. 10.
const SLOT_GOLD := [[30, 10, 5], [40, 10, 5], [50, 15, 5], [60, 15, 10], [70, 20, 10],
	[80, 20, 10], [90, 25, 10], [100, 25, 15], [110, 30, 15], [120, 30, 15]]
# FORGE LIMIT per stage (user, 2026-12-27): short early stages, +5 a stage to 50, then slower.
# Each forge you don't use pays LEFTOVER_BONUS gold when the stage is cleared.
const FORGE_LIMIT := [20, 25, 30, 35, 40, 45, 50, 53, 56, 60]   # stage 1 .. 10 (was 35 .. 60)
const LEFTOVER_BONUS := 3
const LOW_FORGES := 5          # the forges-left counter turns amber at this many
# (flag) Out of forges with slots unfilled ends the run. false: the limit is only a target.
const LIMIT_ENDS_RUN := true
# (flag) Unspent forges carry over to the next stage's limit (and still pay the bonus).
const LIMIT_CARRIES := false

static var _pool: Array = []


## Slot `i` of a stage: 0 is the top, 1 and 2 the middle, the rest the bottom row.
static func slot_gold(stage: int, i: int) -> int:
	return SLOT_GOLD[clampi(stage, 1, SLOT_GOLD.size()) - 1][0 if i == 0 else 1 if i < 3 else 2]


static func limit(stage: int) -> int:
	return FORGE_LIMIT[clampi(stage - 1, 0, FORGE_LIMIT.size() - 1)]


## Bonus gold for clearing a stage with `left` forges unused.
static func bonus(left: int) -> int:
	return maxi(0, left) * LEFTOVER_BONUS


static func pool() -> Array:
	if _pool.is_empty():
		var f := FileAccess.open("res://data/slot_pool.json", FileAccess.READ)
		var data: Array = JSON.parse_string(f.get_as_text())
		for e: Dictionary in data:
			var conds: Array = []
			for c: Dictionary in e.conds:
				conds.append(_ints(c))
			if conds.size() == 2 and _kind(conds[0]) == _kind(conds[1]) or not fits(_pool_text(conds)):
				continue
			# "Exactly 3 X" reads almost like "3 X" (user, 2026-12-19: left out).
			if conds.any(func(c: Dictionary) -> bool: return c.t == "exactly" and c.kind != "rarity" and int(c.n) >= 3):
				continue
			# A rarity ceiling at a spot pairs only with "rare+ on top" among the rarity rules.
			if conds.size() == 2 and conds.any(func(c: Dictionary) -> bool: return c.t == "rarity_max_at") \
					and conds.any(func(c: Dictionary) -> bool: return c.t != "rarity_max_at" and _kind(c) == "rarity" and c.t != "rarity_at"):
				continue
			# A rarity mix only alone (2026-12-21): "2 stars and an epic+ and 2 uncommon+ parts" reads badly.
			if conds.size() > 1 and conds.any(func(c: Dictionary) -> bool: return c.t == "rarity_mix"):
				continue
			# "Rainbow order" (user, 2026-12-20): too complicated and subjective, removed.
			if conds.any(func(c: Dictionary) -> bool: return c.t == "rainbow_order"):
				continue
			_pool.append({"conds": conds, "odds": float(e.odds), "d": -log(float(e.odds)) / log(10.0),
				"key": JSON.stringify(conds), "kinds": _rule_kinds(conds), "ck": conds.map(JSON.stringify)})
		# New slots (user, 2026-12-28): three requirements, wild shapes, five of a shape or colour, two
		# shapes or colours at once (tools/build_new_slots.gd, already checked for length and sense).
		for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/slot_new.json")):
			var conds: Array = (e.conds as Array).map(_ints)
			_pool.append({"conds": conds, "odds": float(e.odds), "d": -log(float(e.odds)) / log(10.0),
				"key": JSON.stringify(conds), "kinds": _rule_kinds(conds), "ck": conds.map(JSON.stringify), "new": true})
	return _pool


## The text the pool filter measures. It keeps the wording from before 2026-12-19
## ("each part rarer than the one above"), so a shorter wording on screen never lets
## new slots into the pool (no balance change).
static func _pool_text(conds: Array) -> String:
	return ShelfData.text_of({"conds": conds}).replace("each part rarer going down", "each part rarer than the one above").replace("Each part rarer going down", "Each part rarer than the one above")


## JSON numbers come back as floats; the rules want ints.
static func _ints(c: Dictionary) -> Dictionary:
	var out := {}
	for k in c:
		if c[k] is Array:
			out[k] = (c[k] as Array).map(func(x: Variant) -> Variant: return int(x) if x is float else x)
		else:
			out[k] = int(c[k]) if c[k] is float else c[k]
	return out


static func band(stage: int, row: int) -> Vector2:
	var t := pow(clampf((stage - 1) / float(COUNT - 1), 0.0, 1.0), DIFFICULTY_CURVE)
	return BAND_FIRST[row].lerp(BAND_LAST[row], t)


static func pristine_count(stage: int) -> int:
	return PRISTINE_COUNT[clampi(stage - 1, 0, PRISTINE_COUNT.size() - 1)]


## The first stage with a Pristine slot.
static func pristine_first() -> int:
	for i in PRISTINE_COUNT.size():
		if PRISTINE_COUNT[i] > 0:
			return i + 1
	return COUNT + 1


## All 10 pyramids of a run, dealt at the start from the seed and never changed (relics
## never make them easier: a 1-in-a-billion slot stays a fixed target). Each stage's top
## slot is at least TOP_STEP harder than the last one's.
static func generate_run(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	if Cfg.MEASURED_RATING and not rates().is_empty():
		_last_kinds.clear()
		_run_keys.clear()
		for st in range(1, COUNT + 1):
			var defs := _generate_measured(st, rng)
			_last_kinds.clear()
			for d: Dictionary in defs:
				_last_kinds.append_array(_rule_kinds(d.conds))
			out.append(defs)
		return out
	var prev_top := -INF
	for st in range(1, COUNT + 1):
		var defs := generate(st, rng, prev_top + TOP_STEP)
		prev_top = -log(maxf(float(defs[0].odds), 1e-18)) / log(10.0)
		out.append(defs)
	return out


## The stage's slots, hardest first: [{conds, pristine, band, odds}]. `min_top` (d) keeps
## the top slot harder than the previous stage's.
static func generate(stage: int, rng: RandomNumberGenerator, min_top := -INF) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used_keys: Array[String] = []      # each single condition once per stage
	var used_types: Array[String] = []     # prefer a new kind of condition each slot
	# Which slots are Pristine: a random pick of the six.
	var slots: Array = range(6)
	var marked: Array = []
	for i in pristine_count(stage):
		marked.append(slots.pop_at(rng.randi_range(0, slots.size() - 1)))
	var idx := 0
	for row in ROWS.size():
		for k in ROWS[row]:
			var pristine := marked.has(idx)
			idx += 1
			var b := band(stage, row)
			if pristine:
				b -= Vector2.ONE * PRISTINE_EASE
			if row == 0 and b.x < min_top:
				b = Vector2(min_top, maxf(b.y, min_top + 0.4))
			var pick := _pick(b, used_keys, used_types, rng)
			for c: Dictionary in pick.conds:
				used_keys.append(JSON.stringify(c))
				used_types.append(c.t)
			out.append({"conds": pick.conds, "pristine": pristine, "band": b, "odds": pick.odds})
	return out


static func _pick(b: Vector2, used_keys: Array[String], used_types: Array[String], rng: RandomNumberGenerator) -> Dictionary:
	var widen := 0.0
	while true:
		var fresh: Array = []
		var ok: Array = []
		for e: Dictionary in pool():
			if e.d < b.x - widen or e.d > b.y + widen:
				continue
			var clash := false
			var new_type := true
			for c: Dictionary in e.conds:
				if used_keys.has(JSON.stringify(c)):
					clash = true
				if used_types.has(c.t):
					new_type = false
			if clash:
				continue
			ok.append(e)
			if new_type:
				fresh.append(e)
		var from := fresh if not fresh.is_empty() else ok
		if not from.is_empty():
			return from[rng.randi_range(0, from.size() - 1)]
		widen += 0.15
	return {}


## What a condition is about (shape, colour, rarity, double). A slot never asks about
## the same thing twice ("a square on top and 3 squares" reads badly).
static func _kind(c: Dictionary) -> String:
	match c.t:
		"shape_at", "different_shapes": return "shape"
		"color_at", "same_color": return "color"
		"rarity_at", "rising", "same_rarity": return "rarity"
		"same_shape", "sandwich": return "shape"
		"different_colors": return "color"
		"doubles": return "double"
		"falling": return "rarity"
		"rarity_mix", "rarity_max": return "rarity"
		"rarity_max_at": return "rarity_low"   # pairs with "rare+ on top": "rare+ on top and a common part at the bottom"
		"color_sandwich", "rainbow_order", "no_color": return "color"
		"no_shape": return "shape"
		"exactly": return c.kind
		"count": return c.kind
	return c.t


## SLOT TEXT MUST FIT (user, 2026-12-16: long new requirements shrank to unreadable text):
## a slot is only dealt when its wording wraps to at most TEXT_LINES lines in the slot's
## normal text size, so the small fallback font never shows.
const TEXT_FONT := "res://fonts/monogram/monogram-extended.ttf"
const TEXT_W := 168.0       # ShelfSlot: 192 wide minus 12 px each side
const TEXT_FS := 32         # Ui.fs(18)
const TEXT_LINES := 4
static var _font: Font


static func fits(text: String) -> bool:
	if _font == null:
		_font = load(TEXT_FONT) as Font
	var lines := 1
	var line := ""
	for word in text.split(" ", false):
		var tryit := word if line == "" else line + " " + word
		if line != "" and _font.get_string_size(tryit, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_FS).x > TEXT_W:
			lines += 1
			line = word
		else:
			line = tryit
	return lines <= TEXT_LINES


## MEASURED RATING (Handoff 2 difficulty, step 2; switch Cfg.MEASURED_RATING, off = the
## d-bands above). Each pool slot's measured rate is the robot's forges per fill with
## relics and potions (data/slot_fill.json, tools/build_fill_rates.gd) at the stage's
## loadout; its FILL CHANCE is the chance to fill it within the stage's forge limit. A
## stage's slots are picked by fill chance (Cfg.FILL_TARGETS per row), never by odds per
## forge, and the top slot no longer has to be harder than the last stage's (no TOP_STEP).
static var _rates: Dictionary = {}


static func rates() -> Dictionary:
	if _rates.is_empty() and FileAccess.file_exists("res://data/slot_fill.json"):
		_rates = JSON.parse_string(FileAccess.get_file_as_string("res://data/slot_fill.json"))
	return _rates


## The robot loadout a stage uses: early (stages 1-3), mid (4-6), late (7-10).
static func loadout(stage: int) -> String:
	return "early" if stage <= 3 else ("mid" if stage <= 6 else "late")


## Chance to fill a slot with these rates within the stage's forge limit (0 = never filled).
static func fill_chance(r: Dictionary, stage: int) -> float:
	var f := float(r.get(loadout(stage), -1.0))
	if f <= 0.0:
		return 0.0
	if f <= 1.0:
		return 1.0
	return 1.0 - pow(1.0 - 1.0 / f, Stages.limit(stage))


static func fill_target(stage: int, row: int) -> float:
	return float(Cfg.FILL_TARGETS[clampi(stage - 1, 0, Cfg.FILL_TARGETS.size() - 1)][row])


static func _generate_measured(stage: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used_keys: Array[String] = []
	var used_types: Array[String] = []
	var slots: Array = range(6)
	var marked: Array = []
	for i in pristine_count(stage):
		marked.append(slots.pop_at(rng.randi_range(0, slots.size() - 1)))
	var idx := 0
	for row in ROWS.size():
		for k in ROWS[row]:
			var pristine := marked.has(idx)
			idx += 1
			var t := fill_target(stage, row)
			if pristine:
				t = minf(0.99, t + Cfg.PRISTINE_FILL_EASE)
			var b := band(stage, row)
			if pristine:
				b -= Vector2.ONE * PRISTINE_EASE
			var pick := _pick_measured(stage, t, b, used_keys, used_types, rng)
			for c: Dictionary in pick.conds:
				used_keys.append(JSON.stringify(c))
			used_types.append_array(_rule_kinds(pick.conds))
			_run_keys.append(str(pick.get("key", "")))
			out.append({"conds": pick.conds, "pristine": pristine, "band": Vector2(pick.d, pick.d), "odds": pick.odds,
				"fill": fill_chance(rates().get(pick.key, {}), stage)})
	return out


static var _rated: Dictionary = {}   # stage -> [[pool entry, fill chance], ...] (rated slots only)


## Slots needing 2 or more of the rarest parts (mythics and doubles, 0.5% each) are left out of the
## measured rating (user 2026-12-18): the robot kept spare ones on the bench between fills, so its
## numbers made them look far easier than they are (stage 7 "2 triangles and 2 mythic parts",
## stage 8 "3 red parts and 2 doubles").
## (user, 2026-12-19: "if they hit Pristine, tough luck") back in: EXCLUDE_RAREST false.
const EXCLUDE_RAREST := false
static func _collects_rarest(e: Dictionary) -> bool:
	if not EXCLUDE_RAREST:
		return false
	var n := 0
	for c: Dictionary in e.conds:
		match c.t:
			"rarity_at":
				n += 1 if int(c.min) >= Cfg.Rarity.MYTHIC else 0
			"count":
				if c.kind == "rarity" and int(c.value) >= Cfg.Rarity.MYTHIC:
					n += int(c.n)
			"double":
				n += 1
			"doubles":
				n += int(c.n)
	return n >= 2


static func _rated_for(stage: int) -> Array:
	if not _rated.has(stage):
		var list: Array = []
		var r := rates()
		for e: Dictionary in pool():
			if r.has(e.key) and not _collects_rarest(e):
				list.append([e, fill_chance(r[e.key], stage)])
		_rated[stage] = list
	return _rated[stage]


## VARIETY (user, 2026-12-19: late pyramids kept asking "4 X and ..."): a slot is picked by
## KIND OF RULE first, then a slot of that kind, so a kind with thousands of combinations
## ("exactly", counts) comes up no more often than one with a few (rainbow order, sandwich).
## Within a stage no two slots share a kind of rule; across stages a kind used in the last
## stage is avoided when another fits.
static var _last_kinds: Array[String] = []
static var _run_keys: Array[String] = []   # slots already dealt this run: never twice


static func _rule_kinds(conds: Array) -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in conds:
		out.append(c.t + (":" + str(c.kind) if c.has("kind") else ""))
	return out


## TOP VARIETY (user, 2026-12-28: the same few tops kept coming back): at the top the robot's fill
## chance decides. The old odds band reaches lower there, and kinds the last stage used are welcome:
## the two together left about 15 different tops for stage 10. Its hard end is a LIMIT (user,
## 2026-12-28: "2 doubles" came up in stage 5): nothing harder by odds is ever dealt there.
const TOP_FILL := 0.95          # slots aimed below this fill chance are "tops"
const TOP_EASIER := 1.2         # that much easier than the band (d) is fine

static func _pick_measured(stage: int, target: float, b: Vector2, used_keys: Array[String], used_types: Array[String], rng: RandomNumberGenerator) -> Dictionary:
	var top := target < TOP_FILL   # the top slot, and the middle ones from stage 8 on
	if top:
		b.x -= TOP_EASIER
	var widen := Cfg.FILL_TOLERANCE
	while widen < 2.0:
		# Best first: inside the old d-band, a kind new to this stage, a kind the last stage
		# didn't use; then each of those given up in turn (last stage first, band last).
		var tiers: Array = []
		for i in 8:
			tiers.append([])
		for pair: Array in _rated_for(stage):
			var e: Dictionary = pair[0]
			if absf(float(pair[1]) - target) > widen or top and e.d > b.y:
				continue
			var clash := false
			var shared := 0
			var fresh := true
			for c: String in e.ck:
				if used_keys.has(c):
					clash = true
			for k: String in e.kinds:
				if used_types.has(k):
					shared += 1
				if not top and _last_kinds.has(k):
					fresh = false
			if clash or _run_keys.has(e.key):
				continue
			var new_type := shared <= (e.conds as Array).size() - 2 if (e.conds as Array).size() == 3 else shared == 0   # three rules may share one
			var in_band: bool = e.d >= b.x and e.d <= b.y
			tiers[(0 if in_band else 4) + (0 if new_type else 2) + (0 if fresh else 1)].append(e)
		for from: Array in tiers:
			if not from.is_empty():
				return _by_kind(from, rng)
		widen += 0.05
	return pool()[0]


## A random kind of rule (by the kinds' combination, e.g. "exactly:shape + rarity_at"),
## then a random slot of that kind.
static func _by_kind(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	var groups := {}
	for e: Dictionary in list:
		var ks: Array = (e.kinds as Array).duplicate()
		ks.sort()
		var g := " + ".join(ks)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(e)
	var keys := groups.keys()
	var pick: Array = groups[keys[rng.randi_range(0, keys.size() - 1)]]
	return pick[rng.randi_range(0, pick.size() - 1)]
