class_name Chances
extends RefCounted
## The chance rules, used everywhere a roll's odds are set or changed.
## A "mods" dictionary holds every chance a roll uses, each group adding up to 1:
##   rarity: [6 shares]   common .. mythic
##   shape:  [5 shares]   circle, square, triangle, star, wild
##   color:  [5 shares]   red, blue, green, yellow, rainbow
##   double: float        chance of a second shape on the part
##   lucky:  bool         Lucky Anvil
## Rules: a relic that raises one option never adds from nowhere. Shape and colour relics
## raise one option and SHRINK THE OTHERS IN PROPORTION (`raise`). Rarity relics TAKE FROM
## COMMON (`from_common`), never below Cfg.COMMON_FLOOR.


## The forge's chances with no relics.
static func base() -> Dictionary:
	return {
		"rarity": normalized(Cfg.RARITY_WEIGHTS),
		"shape": shapes(Cfg.STAR_CHANCE, Cfg.WILD_CHANCE),
		"color": colors(Cfg.RAINBOW_CHANCE),
		"double": Cfg.DOUBLE_CHANCE,
		"lucky": false,
		"gilded": false,   # Gilded Edge: a double rolls one rarity higher (forges only)
		"mirror": 0.0,     # Mirror Anvil: chance the middle part copies the top (forges only)
		"truth": false,    # Triangle Truth: red triangles count as every shape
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
		"truth": false,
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
