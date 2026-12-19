class_name Chances
extends RefCounted
## The chance rules, used everywhere a roll's odds are set or changed.
## A "mods" dictionary holds every chance a roll uses, each group adding up to 1:
##   rarity: [6 shares]   common .. mythic
##   shape:  [5 shares]   circle, square, triangle, star, wild
##   color:  [5 shares]   red, blue, green, yellow, rainbow
##   double: float        chance of a second shape on the part
##   lucky:  bool         Lucky Anvil (old)
##   mid_floor: int       Bullseye: the middle part rolls at least this rarity on forges (-1 none)
## Rules: a relic that raises one option never adds from nowhere. Shape and colour relics
## raise one option and SHRINK THE OTHERS IN PROPORTION (`raise`). Rarity relics TAKE FROM
## COMMON (`from_common`, old relics) or RAISE ONE TIER WITH EVERY LOWER TIER PAYING
## IN PROPORTION (`raise_tier`, Handoff 2), never below Cfg.COMMON_FLOOR.


## The forge's chances with no relics.
static func base() -> Dictionary:
	return {
		"rarity": normalized(Cfg.RARITY_WEIGHTS),
		"shape": shapes(Cfg.STAR_CHANCE, Cfg.WILD_CHANCE),
		"color": colors(Cfg.RAINBOW_CHANCE),
		"double": Cfg.DOUBLE_CHANCE,
		"lucky": false,
		"gilded": false,   # Gilded Edge: a double rolls one rarity higher (forges only)
		"mirror": 0.0,     # Matchbox: chance the bottom part copies the top (forges only)
		"mid_floor": -1,   # Bullseye: the middle part rolls at least this rarity (forges only)
		"truth": false,    # Triangle Truth: red triangles count as every shape
		"beach": false,    # Beach Ball: rainbow parts count as every shape
		"disco": false,    # Disco Ball: circles count as every shape
		"twice": [],       # Old Boot / Belt / Top Hat: these positions (0 top .. 2 bottom) roll rarity twice, keep the better (forges only)
	}


## The shop's chances (better odds; parts are shown before you buy).
static func shop() -> Dictionary:
	return {
		"rarity": normalized(Cfg.SHOP_RARITY_WEIGHTS),
		"shape": shapes(Cfg.SHOP_STAR_CHANCE, Cfg.SHOP_WILD_CHANCE),
		"color": colors(Cfg.SHOP_RAINBOW_CHANCE),
		"double": Cfg.SHOP_DOUBLE_CHANCE,
		"lucky": false,
		"gilded": false,
		"mirror": 0.0,
		"mid_floor": -1,
		"truth": false,
		"beach": false,
		"disco": false,
		"twice": [],
	}


## Star and wild take their share; circle, square and triangle split the rest equally.
static func shapes(star: float, wild: float) -> Array[float]:
	var plain := (1.0 - star - wild) / 3.0
	return [plain, plain, plain, star, wild]


## Rainbow takes its share; the four colours split the rest equally.
static func colors(rainbow: float) -> Array[float]:
	var plain := (1.0 - rainbow) / 4.0
	return [plain, plain, plain, plain, rainbow]


static func normalized(weights: Array) -> Array[float]:
	var total := 0.0
	for w in weights:
		total += w
	var out: Array[float] = []
	for w in weights:
		out.append(w / total)
	return out


## Option `i` gains `points` (0.01 = 1 point, at most up to 100%); every other option
## shrinks in proportion to its size, so the group still adds up to 1.
static func raise(shares: Array[float], i: int, points: float) -> Array[float]:
	var out := shares.duplicate()
	var target := clampf(shares[i] + points, 0.0, 1.0)
	var rest := 1.0 - shares[i]
	var k := (1.0 - target) / rest if rest > 0.0 else 0.0
	for j in out.size():
		out[j] = target if j == i else shares[j] * k
	return out


## Move `points` of chance from common to the higher tiers, split by `split` (weights for
## tiers 1..5, e.g. [0, 0, 1, 0, 0] = all to rare). Common never drops below the floor.
## Returns [new shares, points actually moved] (fewer than asked = "maxed").
static func from_common(shares: Array[float], points: float, split: Array) -> Array:
	var out := shares.duplicate()
	var moved := clampf(minf(points, shares[0] - Cfg.COMMON_FLOOR), 0.0, 1.0)
	var total := 0.0
	for w in split:
		total += w
	if moved <= 0.0 or total <= 0.0:
		return [out, 0.0]
	out[0] -= moved
	for t in split.size():
		out[t + 1] += moved * split[t] / total
	return [out, moved]


## Rarity relics (Handoff 2): tier `t` gains `points`, and EVERY LOWER TIER PAYS IN
## PROPORTION to its size; higher tiers are untouched. Common never drops below the floor
## (it pays its share only down to it). Returns [new shares, points actually moved].
static func raise_tier(shares: Array[float], t: int, points: float) -> Array:
	var out := shares.duplicate()
	var pool := 0.0
	for j in t:
		pool += shares[j]
	if pool <= 0.0 or points <= 0.0:
		return [out, 0.0]
	# Every lower tier shrinks by the same factor k; common stops at the floor.
	var k_floor := (Cfg.COMMON_FLOOR / shares[0]) if shares[0] > 0.0 else 0.0
	var max_move := pool * (1.0 - k_floor)
	var moved := clampf(points, 0.0, maxf(0.0, max_move))
	if moved <= 0.0:
		return [out, 0.0]
	var k := (pool - moved) / pool
	for j in t:
		out[j] = shares[j] * k
	out[t] += moved
	return [out, moved]


## True when common sits at the floor: rarity relics can't move any more.
static func common_maxed(m: Dictionary) -> bool:
	return m.rarity[0] <= Cfg.COMMON_FLOOR + 1e-9


static func pick(rng: RandomNumberGenerator, shares: Array) -> int:
	var x := rng.randf()
	for i in shares.size():
		x -= shares[i]
		if x < 0.0:
			return i
	# Rounding left a sliver: the last option with any chance.
	for i in range(shares.size() - 1, -1, -1):
		if shares[i] > 0.0:
			return i
	return 0


## Bullseye: only rarity `floor` and above can roll; they keep their sizes relative to each
## other. -1 = unchanged.
static func floored(shares: Array, floor_tier: int) -> Array[float]:
	var out: Array[float] = []
	for j in shares.size():
		out.append(shares[j] if j >= floor_tier else 0.0)
	if floor_tier < 0:
		return out
	return normalized(out)


## Two rarity rolls, keeping the better one (Top Hat, Belt, Old Boot): the chance the
## best of two is tier r = F(r)^2 - F(r-1)^2, F = the chance of r or lower.
static func best_of_two(shares: Array) -> Array[float]:
	var out: Array[float] = []
	var below := 0.0
	for j in shares.size():
		var upto: float = below + shares[j]
		out.append(upto * upto - below * below)
		below = upto
	return normalized(out)
