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
const BAND_LAST := [Vector2(5.0, 5.5), Vector2(3.3, 3.75), Vector2(2.0, 2.45)]

# PRISTINE: the weapon must come straight from the forge (rerolls are fine, bench and shop
# parts are not). How many of a stage's 6 slots are Pristine; WHICH ones is random per
# seed, so an easy bottom slot can be Pristine as well as the hardest top one.
const PRISTINE_COUNT := [0, 0, 1, 1, 2, 2, 2, 3, 3, 3]   # stage 1 .. 10
const PRISTINE_EASE := 0.4          # a Pristine slot's band is this much easier (d)

const STAGE_REWARD := [20, 10]      # gold on clearing a stage: 20 + 10 per stage number

static var _pool: Array = []


static func reward(stage: int) -> int:
	return STAGE_REWARD[0] + STAGE_REWARD[1] * stage


static func pool() -> Array:
	if _pool.is_empty():
		var f := FileAccess.open("res://data/slot_pool.json", FileAccess.READ)
		var data: Array = JSON.parse_string(f.get_as_text())
		for e: Dictionary in data:
			var conds: Array = []
			for c: Dictionary in e.conds:
				conds.append(_ints(c))
			if conds.size() == 2 and _kind(conds[0]) == _kind(conds[1]):
				continue
			_pool.append({"conds": conds, "odds": float(e.odds), "d": -log(float(e.odds)) / log(10.0),
				"key": JSON.stringify(conds)})
	return _pool


## JSON numbers come back as floats; the rules want ints.
static func _ints(c: Dictionary) -> Dictionary:
	var out := {}
	for k in c:
		out[k] = int(c[k]) if c[k] is float else c[k]
	return out


static func band(stage: int, row: int) -> Vector2:
	var t := clampf((stage - 1) / float(COUNT - 1), 0.0, 1.0)
	return BAND_FIRST[row].lerp(BAND_LAST[row], t)


static func pristine_count(stage: int) -> int:
	return PRISTINE_COUNT[clampi(stage - 1, 0, PRISTINE_COUNT.size() - 1)]


## The first stage with a Pristine slot.
static func pristine_first() -> int:
	for i in PRISTINE_COUNT.size():
		if PRISTINE_COUNT[i] > 0:
			return i + 1
	return COUNT + 1


## The stage's slots, hardest first: [{conds, pristine, band}].
static func generate(stage: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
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
		"rarity_at": return "rarity"
		"count": return c.kind
	return c.t
