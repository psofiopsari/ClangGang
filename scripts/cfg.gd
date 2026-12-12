class_name Cfg
extends RefCounted
## Every tunable number of the game lives here. Text is built from these values.

enum Shape { CIRCLE, SQUARE, TRIANGLE, STAR, WILD }
enum Col { RED, BLUE, GREEN, YELLOW, RAINBOW }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, MYTHIC }

const SHAPE_NAMES: Array[String] = ["circle", "square", "triangle", "star", "wild shape"]
const COLOR_NAMES: Array[String] = ["red", "blue", "green", "yellow", "rainbow"]
const RARITY_NAMES: Array[String] = ["common", "uncommon", "rare", "epic", "legendary", "mythic"]
const POS_NAMES: Array[String] = ["top", "middle", "bottom"]

# --- Rolling -------------------------------------------------------------
const STAR_CHANCE := 0.05            # the plain shapes (circle, square, triangle) share the rest equally
const WILD_CHANCE := 0.02            # (placeholder) the wild shape counts as every shape
const STAR_IS_WILDCARD := false      # true: a star matches any shape a slot asks for
const RAINBOW_CHANCE := 0.03         # rainbow matches any colour
const RARITY_WEIGHTS: Array[float] = [59.5, 25.0, 10.0, 4.0, 1.0, 0.5]   # mythic 1 in 200
const DOUBLE_CHANCE := 0.005         # 1 in 200: a second shape on the same part
# Chance rules: every group of chances adds up to 100%. Raising one option shrinks the
# others in proportion; rarity relics take from common, never below COMMON_FLOOR.
const COMMON_FLOOR := 0.10
# The faint odds line under the forge button: how rare the weapon on the anvil is (its
# rarities and rare extras, with the odds in effect). It fades after ODDS_LINE_HOLD s
# unless the weapon is rarer than ODDS_LINE_SPECIAL.
const ODDS_LINE_HOLD := 2.0
const ODDS_LINE_FADE := 0.6
const ODDS_LINE_SPECIAL := 0.001

# --- Gold ----------------------------------------------------------------
const START_GOLD := 30
const FORGE_COST := 10              # above the average sale (about 8): forging alone loses gold; slots, the
                                    # leftover bonus and rare parts pay. (Handoff 2: forge must cost more.)
# A part sells for VALUE_SCALE / sqrt(how rare it is): rarer parts pay much more.
const VALUE_SCALE := 1.0

# --- Forge and strikes ---------------------------------------------------
const FORGE_COOLDOWN := 0.7
const FREE_CHARGES := 2
const CHARGE_REFILL := 10.0          # seconds per free charge
# A strike rerolls one part or moves a part to or from the bench. Free charges first; then
# gold, and each paid strike on the same weapon costs more than the last: STRIKE_PRICES,
# then x STRIKE_PRICE_GROWTH each (placeholders). The price resets with a new forge.
const STRIKE_PRICES: Array[int] = [5, 7, 10, 14]
const STRIKE_PRICE_GROWTH := 1.4

# --- Bench ---------------------------------------------------------------
const BENCH_START := 1
const BENCH_SHOP_PARTS_ONLY := false

# --- Shop ----------------------------------------------------------------
const SHOP_EVERY := 10
const SHOP_RELICS := 3
const SHOP_PARTS := 3
const SHOP_PRICE_MULT := 4          # a shop part costs 4x what it sells for
const SHOP_PRICE_MIN := 6
const SHOP_VALUE_MAX := 60           # a shop part sells for at most 60, so it costs at most 240
const SHOP_RARITY_WEIGHTS: Array[float] = [30.0, 30.0, 22.0, 11.5, 6.0, 0.5]
const SHOP_STAR_CHANCE := 0.15
const SHOP_WILD_CHANCE := 0.05
const SHOP_RAINBOW_CHANCE := 0.12
const SHOP_DOUBLE_CHANCE := 0.08

# --- Odds ----------------------------------------------------------------
const ODDS_SAMPLES := 60000

# --- Relics --------------------------------------------------------------
const LUCKY_ANVIL_EVERY := 3
const ECHO_CHANCE := 0.3
const CHEAP_HANDS_OFF := 3            # each paid strike costs 3 less (at least 1)
const QUICK_HANDS_REFILL := 5.0
const DEEP_BENCH_SLOTS := 1
const STAR_SEEKER_POINTS := 0.05     # star chance +5 points, the other shapes shrink
const PRISM_POINTS := 0.05           # rainbow chance +5 points, the other colours shrink
const THIRD_HAND_CHARGES := 1
const HAGGLER_DISCOUNT := 0.25
const SHOP_BELL_EVERY := 7
const HOT_IRON_COOLDOWN := 0.3

const RELICS: Array[Dictionary] = [
	{"id": &"lucky_anvil", "name": "Lucky Anvil", "price": 60, "odds": true},
	{"id": &"dye_lock", "name": "Dye Lock", "price": 45},
	{"id": &"echo", "name": "Echo", "price": 50},
	{"id": &"cheap_hands", "name": "Cheap Hands", "price": 35},
	{"id": &"quick_hands", "name": "Quick Hands", "price": 40},
	{"id": &"deep_bench", "name": "Deep Bench", "price": 55},
	{"id": &"star_seeker", "name": "Star Seeker", "price": 70, "odds": true},
	{"id": &"prism", "name": "Prism", "price": 80, "odds": true},
	{"id": &"mould", "name": "Mould", "price": 45},
	{"id": &"whetstone", "name": "Whetstone", "price": 75},
	{"id": &"second_wind", "name": "Second Wind", "price": 45},
	{"id": &"third_hand", "name": "Third Hand", "price": 50},
	{"id": &"showcase", "name": "Showcase", "price": 55},
	{"id": &"haggler", "name": "Haggler", "price": 40},
	{"id": &"shop_bell", "name": "Shop Bell", "price": 35},
	{"id": &"hot_iron", "name": "Hot Iron", "price": 30},
]


static func relic(id: StringName) -> Dictionary:
	for r in RELICS:
		if r.id == id:
			return r
	return {}


static func relic_text(id: StringName) -> String:
	match id:
		&"lucky_anvil":
			return "Every %s forge has at least 1 rare or better part." % ordinal(LUCKY_ANVIL_EVERY)
		&"dye_lock":
			return "Striking a part keeps its colour."
		&"echo":
			return "After a strike, each neighbouring part has a %d%% chance to copy its colour." % roundi(ECHO_CHANCE * 100)
		&"cheap_hands":
			return "Paid strikes cost %d gold less (at least 1): %s." % [CHEAP_HANDS_OFF, ", ".join(PackedStringArray(strike_prices(5, CHEAP_HANDS_OFF).map(func(n: int) -> String: return str(n))))]
		&"quick_hands":
			return "Free charges refill every %s s (was %s s)." % [num(QUICK_HANDS_REFILL), num(CHARGE_REFILL)]
		&"deep_bench":
			return "+%d bench slot." % DEEP_BENCH_SLOTS
		&"star_seeker":
			return "Star chance +%s points (%s to %s). The other shapes shrink to make room." % [num(STAR_SEEKER_POINTS * 100), pct0(STAR_CHANCE), pct0(STAR_CHANCE + STAR_SEEKER_POINTS)]
		&"prism":
			return "Rainbow chance +%s points (%s to %s). The other colours shrink to make room." % [num(PRISM_POINTS * 100), pct0(RAINBOW_CHANCE), pct0(RAINBOW_CHANCE + PRISM_POINTS)]
		&"mould":
			return "Striking a part keeps its shape."
		&"whetstone":
			return "A strike never lowers rarity: the part keeps the better of its old and new rarity."
		&"second_wind":
			return "Placing a weapon on the shelf refills all your free strikes."
		&"third_hand":
			return "+%d free strike (%d in all)." % [THIRD_HAND_CHARGES, FREE_CHARGES + THIRD_HAND_CHARGES]
		&"showcase":
			return "Placing a weapon on the shelf also pays its sell value."
		&"haggler":
			return "Everything in the shop costs %d%% less." % roundi(HAGGLER_DISCOUNT * 100)
		&"shop_bell":
			return "The shop opens every %d forges (was %d)." % [SHOP_BELL_EVERY, SHOP_EVERY]
		&"hot_iron":
			return "The forge is ready again in %s s (was %s s)." % [num(HOT_IRON_COOLDOWN), num(FORGE_COOLDOWN)]
	return ""


## The first `n` paid-strike prices on one weapon, less `off` (Cheap Hands), at least 1.
static func strike_prices(n: int, off: int = 0) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(strike_price(i, off))
	return out


## The price of the paid strike number `i` (0 = first) on one weapon.
static func strike_price(i: int, off: int = 0) -> int:
	var p: float = STRIKE_PRICES[mini(i, STRIKE_PRICES.size() - 1)]
	for k in maxi(0, i - STRIKE_PRICES.size() + 1):
		p *= STRIKE_PRICE_GROWTH
	return maxi(1, roundi(p) - off)


static func ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "st"
			2: suffix = "nd"
			3: suffix = "rd"
	return "%d%s" % [n, suffix]


## A share as a short percentage: 0.05 -> "5%", 0.025 -> "2.5%".
static func pct0(x: float) -> String:
	return num(snappedf(x * 100.0, 0.1)) + "%"


static func num(x: float) -> String:
	if is_equal_approx(x, roundf(x)):
		return str(int(roundf(x)))
	return "%.1f" % x


# --- Look ----------------------------------------------------------------
const PART_COLORS: Array[Color] = [
	Color("e8453c"), Color("3d7cf0"), Color("3fbf5a"), Color("f2c933"), Color.WHITE,
]
const RARITY_COLORS: Array[Color] = [
	# Diablo-style ladder: grey, blue, yellow, purple, orange, red.
	Color("4a4a56"), Color("5f7bff"), Color("ffd23f"), Color("c45cff"), Color("ff8a1e"), Color("ff2a3d"),
]
const BG := Color("0e0e12")
const PANEL := Color("17171e")
const PANEL_LINE := Color("33333f")
const TEXT := Color("e6e3da")
const MUTED := Color("8a8794")
const GOLD := Color("ffcf4a")
const GOOD := Color("5ee07a")
const BAD := Color("ff5a5a")
