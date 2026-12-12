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
# Old (disabled) relics' numbers.
const LUCKY_ANVIL_EVERY := 3
const ECHO_CHANCE := 0.3
const CHEAP_HANDS_OFF := 3            # each paid strike costs 3 less (at least 1)
const QUICK_HANDS_REFILL := 5.0
const STAR_SEEKER_POINTS := 0.05     # star chance +5 points, the other shapes shrink
const PRISM_POINTS := 0.05           # rainbow chance +5 points, the other colours shrink
const THIRD_HAND_CHARGES := 1
const SHOP_BELL_EVERY := 7
const HOT_IRON_COOLDOWN := 0.3


# Handoff 2 relics. Tiers: common, uncommon, rare, legendary; the shop picks a tier by
# RELIC_TIER_WEIGHTS, then a relic of it, priced by RELIC_TIER_PRICES (placeholders).
# "stack": the relic can be owned many times (its icon shows the count); otherwise it is
# unique and leaves the shop pool once owned. "trigger": the keyword its text starts with.
enum Tier { COMMON, UNCOMMON, RARE, LEGENDARY }
const TIER_NAMES := ["Common", "Uncommon", "Rare", "Legendary"]
const TIER_COLORS: Array[Color] = [Color("a8a6b4"), Color("5f7bff"), Color("ffd23f"), Color("ff8a1e")]
const RELIC_TIER_WEIGHTS: Array[float] = [50.0, 30.0, 15.0, 5.0]
const RELIC_TIER_PRICES: Array[int] = [30, 45, 65, 100]
const TRIGGER_NAMES := {&"forge": "On forge", &"strike": "On strike", &"sell": "On sell",
	&"place": "On place", &"stage": "Per stage", &"active": "Active", &"passive": "Always"}

# Relic numbers (placeholders).
const LUCKY_ANVIL_POINTS := 0.03            # from common, per copy
const LUCKY_ANVIL_SPLIT := [0.25, 0.35, 0.25, 0.1, 0.05]   # uncommon .. mythic: the middle tiers get most
const QUICK_STRIKE_MULT := 0.9              # charges refill 10% faster per copy (multiplied)
const COIN_MAGNET_GOLD := 2
const SPARK_PLUG_CHARGES := 1
const LUCKY_TIN_POINTS := 0.01              # to rare, from common
const DOUBLE_DOWN_POINTS := 0.005           # double and rainbow, each
const POCKET_FURNACE_CHANCE := 0.10         # per copy: 1 - 0.9^copies
const TWIN_SEEDS_POINTS := 0.005
const RAINBOW_DUST_POINTS := 0.01
const STAR_SEEKER_STEP := 0.01
const WILD_SEEDS_POINTS := 0.01
const FINE_METAL_POINTS := 0.02             # to uncommon only
const HOARDER_GOLD := 1                     # per bench part, per copy
const MIRROR_ANVIL_CHANCE := 0.20
const COLOUR_BLEED_CHANCE := 0.20
const GROWING_ANVIL_START := 1
const COLOUR_LOCK_MULT := 2.0
const HOT_HAND_FORGES := 3
const HOT_HAND_COUNTS := true               # (flag) Hot Hand's free forges still count against the limit
const SECOND_CHANCE_FORGES := 5
const DEEP_BENCH_SLOTS := 1                 # per copy
const HAGGLER_DISCOUNT := 0.25
const WILD_CARD_BREAKS_STRAIGHT := true     # (flag) a Wild Card part is no longer a straight forge

const RELICS: Array[Dictionary] = [
	{"id": &"lucky_anvil", "name": "Lucky Anvil", "tier": Tier.COMMON, "stack": true, "trigger": &"forge", "odds": true},
	{"id": &"quick_strike", "name": "Quick Strike", "tier": Tier.COMMON, "stack": true, "trigger": &"passive"},
	{"id": &"coin_magnet", "name": "Coin Magnet", "tier": Tier.COMMON, "stack": true, "trigger": &"sell"},
	{"id": &"steady_hands", "name": "Steady Hands", "tier": Tier.COMMON, "stack": false, "trigger": &"forge"},
	{"id": &"spark_plug", "name": "Spark Plug", "tier": Tier.COMMON, "stack": true, "trigger": &"place"},
	{"id": &"lucky_tin", "name": "Lucky Tin", "tier": Tier.COMMON, "stack": true, "trigger": &"forge", "odds": true},
	{"id": &"double_down", "name": "Double Down", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"pocket_furnace", "name": "Pocket Furnace", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"sell"},
	{"id": &"twin_seeds", "name": "Twin Seeds", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"rainbow_dust", "name": "Rainbow Dust", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"star_seeker", "name": "Star Seeker", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"wild_seeds", "name": "Wild Seeds", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"fine_metal", "name": "Fine Metal", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"forge", "odds": true},
	{"id": &"hoarders_bench", "name": "Hoarder's Bench", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"sell"},
	{"id": &"gilded_edge", "name": "Gilded Edge", "tier": Tier.UNCOMMON, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"haggler", "name": "Haggler", "tier": Tier.UNCOMMON, "stack": false, "trigger": &"passive"},
	{"id": &"deep_bench", "name": "Deep Bench", "tier": Tier.UNCOMMON, "stack": true, "trigger": &"passive"},
	{"id": &"triangle_truth", "name": "Triangle Truth", "tier": Tier.RARE, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"mirror_anvil", "name": "Mirror Anvil", "tier": Tier.RARE, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"colour_bleed", "name": "Colour Bleed", "tier": Tier.RARE, "stack": false, "trigger": &"strike"},
	{"id": &"head_start", "name": "Head Start", "tier": Tier.RARE, "stack": true, "trigger": &"stage"},
	{"id": &"growing_anvil", "name": "Growing Anvil", "tier": Tier.RARE, "stack": false, "trigger": &"sell"},
	{"id": &"spare_parts", "name": "Spare Parts", "tier": Tier.RARE, "stack": false, "trigger": &"sell"},
	{"id": &"colour_lock", "name": "Colour Lock", "tier": Tier.RARE, "stack": false, "trigger": &"stage", "odds": true},
	{"id": &"hot_hand", "name": "Hot Hand", "tier": Tier.RARE, "stack": false, "trigger": &"place"},
	{"id": &"perfect_pitch", "name": "Perfect Pitch", "tier": Tier.LEGENDARY, "stack": false, "trigger": &"place"},
	{"id": &"wild_card", "name": "Wild Card", "tier": Tier.LEGENDARY, "stack": false, "trigger": &"active"},
	{"id": &"second_chance", "name": "Second Chance", "tier": Tier.LEGENDARY, "stack": false, "trigger": &"stage"},
]

# The old relics, out of the shop (Handoff 2). Their code still works: move one back into
# RELICS (with a tier, stack and trigger) to restore it.
const RELICS_DISABLED: Array[Dictionary] = [
	{"id": &"lucky_anvil_old", "name": "Lucky Anvil (old)", "price": 60, "odds": true},
	{"id": &"star_seeker_old", "name": "Star Seeker (old)", "price": 70, "odds": true},
	{"id": &"prism", "name": "Prism", "price": 80, "odds": true},
	{"id": &"dye_lock", "name": "Dye Lock", "price": 45},
	{"id": &"echo", "name": "Echo", "price": 50},
	{"id": &"cheap_hands", "name": "Cheap Hands", "price": 35},
	{"id": &"quick_hands", "name": "Quick Hands", "price": 40},
	{"id": &"mould", "name": "Mould", "price": 45},
	{"id": &"whetstone", "name": "Whetstone", "price": 75},
	{"id": &"second_wind", "name": "Second Wind", "price": 45},
	{"id": &"third_hand", "name": "Third Hand", "price": 50},
	{"id": &"showcase", "name": "Showcase", "price": 55},
	{"id": &"shop_bell", "name": "Shop Bell", "price": 35},
	{"id": &"hot_iron", "name": "Hot Iron", "price": 30},
]


static func relic_price(r: Dictionary) -> int:
	return int(r.price) if r.has("price") else RELIC_TIER_PRICES[int(r.get("tier", 0))]


## "Common · Stacks · On forge"
static func relic_tag(id: StringName) -> String:
	var r := relic(id)
	if not r.has("tier"):
		return "Disabled"
	return "%s  ·  %s  ·  %s" % [TIER_NAMES[r.tier], "Stacks" if r.stack else "Unique", TRIGGER_NAMES[r.trigger]]


static func relic(id: StringName) -> Dictionary:
	for r in RELICS + RELICS_DISABLED:
		if r.id == id:
			return r
	return {}


## A relic's text: its trigger keyword, then what it does, built from the numbers above.
static func relic_text(id: StringName) -> String:
	var r := relic(id)
	var body := _relic_body(id)
	if body != "" and r.has("trigger") and r.trigger != &"passive":
		return "%s: %s" % [TRIGGER_NAMES[r.trigger], body]
	return body if body != "" else _old_relic_text(id)


static func _pts(x: float) -> String:
	return num(snappedf(x * 100.0, 0.1))


static func _relic_body(id: StringName) -> String:
	match id:
		&"lucky_anvil":
			return "Move %s points of chance from common to the higher rarities, mostly rare and epic. Per copy." % _pts(LUCKY_ANVIL_POINTS)
		&"quick_strike":
			return "Free strikes refill %d%% faster. Per copy, multiplied." % roundi((1.0 - QUICK_STRIKE_MULT) * 100)
		&"coin_magnet":
			return "+%d gold on every sale. Per copy." % COIN_MAGNET_GOLD
		&"steady_hands":
			return "The first strike on each new weapon is free, even with no charges left."
		&"spark_plug":
			return "Restore %d free strike. Per copy." % SPARK_PLUG_CHARGES
		&"lucky_tin":
			return "Rare chance +%s point, taken from common. Per copy." % _pts(LUCKY_TIN_POINTS)
		&"double_down":
			return "Double chance and rainbow chance +%s points each. Per copy." % _pts(DOUBLE_DOWN_POINTS)
		&"pocket_furnace":
			return "%d%% chance the sale pays double. Per copy." % roundi(POCKET_FURNACE_CHANCE * 100)
		&"twin_seeds":
			return "Double chance +%s points. Per copy." % _pts(TWIN_SEEDS_POINTS)
		&"rainbow_dust":
			return "Rainbow chance +%s point. Per copy." % _pts(RAINBOW_DUST_POINTS)
		&"star_seeker":
			return "Star chance +%s point; the other shapes shrink. Per copy." % _pts(STAR_SEEKER_STEP)
		&"wild_seeds":
			return "Wild shape chance +%s point. Per copy." % _pts(WILD_SEEDS_POINTS)
		&"fine_metal":
			return "Move %s points of chance from common to uncommon. Per copy." % _pts(FINE_METAL_POINTS)
		&"hoarders_bench":
			return "+%d gold for each part on your bench. Per copy." % HOARDER_GOLD
		&"gilded_edge":
			return "A part that rolls a double is one rarity higher."
		&"haggler":
			return "Everything in the shop costs %d%% less." % roundi(HAGGLER_DISCOUNT * 100)
		&"deep_bench":
			return "+%d bench slot. Per copy." % DEEP_BENCH_SLOTS
		&"triangle_truth":
			return "Red triangles count as every shape."
		&"mirror_anvil":
			return "%d%% chance the middle part copies the top part. Never on strikes." % roundi(MIRROR_ANVIL_CHANCE * 100)
		&"colour_bleed":
			return "After a strike rerolls a part, each other part has a %d%% chance to take its colour." % roundi(COLOUR_BLEED_CHANCE * 100)
		&"head_start":
			return "One random requirement of one random slot is already met. Never Pristine. Per copy."
		&"growing_anvil":
			return "+%d gold per sale, and +1 more for the rest of the run each time you fill a slot." % GROWING_ANVIL_START
		&"spare_parts":
			return "One random part of the sold weapon goes to your bench, if there is room."
		&"colour_lock":
			return "Pick a colour: it is %s times as likely this stage; the others shrink." % num(COLOUR_LOCK_MULT)
		&"hot_hand":
			return "Your next %d forges cost no gold%s." % [HOT_HAND_FORGES, " (they still use the forge limit)" if HOT_HAND_COUNTS else ""]
		&"perfect_pitch":
			return "A straight forge that fits several slots fills 2 of them. You pick."
		&"wild_card":
			return "Once per stage: click it, then a part on the anvil. That part becomes the wild shape."
		&"second_chance":
			return "Once per stage, when you run out of forges with slots unfilled, get %d more." % SECOND_CHANCE_FORGES
	return ""


static func _old_relic_text(id: StringName) -> String:
	match id:
		&"lucky_anvil_old":
			return "Every %s forge has at least 1 rare or better part." % ordinal(LUCKY_ANVIL_EVERY)
		&"dye_lock":
			return "Striking a part keeps its colour."
		&"echo":
			return "After a strike, each neighbouring part has a %d%% chance to copy its colour." % roundi(ECHO_CHANCE * 100)
		&"cheap_hands":
			return "Paid strikes cost %d gold less (at least 1): %s." % [CHEAP_HANDS_OFF, ", ".join(PackedStringArray(strike_prices(5, CHEAP_HANDS_OFF).map(func(n: int) -> String: return str(n))))]
		&"quick_hands":
			return "Free charges refill every %s s (was %s s)." % [num(QUICK_HANDS_REFILL), num(CHARGE_REFILL)]
		&"star_seeker_old":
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


# --- Hall of Fame -----------------------------------------------------
# A straight forge rarer than this (combined odds now in effect) is a fluke: celebrate it
# and offer Save to Hall of Fame. Bigger tiers, bigger party (placeholders).
const HALL_ODDS := 1.0 / 100000.0
const HALL_FIREWORKS := 1.0 / 10000000.0     # 1 in 10 million: fireworks
const HALL_BANNER := 1.0 / 1000000000.0      # 1 in a billion: full-screen flash, banner, fanfare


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
