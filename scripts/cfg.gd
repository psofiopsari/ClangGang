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
# The faint odds line under the forge button: how rare the totem on the anvil is (its
# rarities and rare extras, with the odds in effect). It fades after ODDS_LINE_HOLD s
# unless the totem is rarer than ODDS_LINE_SPECIAL.
const ODDS_LINE_HOLD := 2.0
const ODDS_LINE_FADE := 0.6
const ODDS_LINE_SPECIAL := 0.001

# --- Gold ----------------------------------------------------------------
const START_GOLD := 30
const FREE_FORGE_AFTER_FILL := false   # (user, 2026-12-14: removed) the forge after filling a slot was free
const FORGE_COST := 0               # (Handoff 2, user 2026-12-15) forging is free; the stage forge limit is the brake

# MEASURED SLOT RATING (Handoff 2 difficulty, step 2). false = the old rating: each row deals
# from a band of odds per forge (Stages.BAND_*), and each top slot is harder than the last.
# true = slots are picked by the robot's measured fill chance (data/slot_fill.json) against
# FILL_TARGETS [top, middle, bottom] per stage; no "harder than the last top" rule.
const MEASURED_RATING := true
# Stages 1-6: the fill the robot measured for today's bands (relics and potions, median).
# Stages 7-10: the top eases down to 10% at stage 10; middle and bottom stay as measured.
const FILL_TARGETS := [   # [top, middle, bottom] per stage
	[1.00, 1.00, 1.00], [1.00, 1.00, 1.00], [0.97, 1.00, 1.00], [0.80, 1.00, 1.00], [0.71, 1.00, 1.00],
	[0.45, 0.99, 1.00], [0.36, 0.97, 1.00], [0.27, 0.87, 1.00], [0.19, 0.80, 1.00], [0.10, 0.81, 1.00],
]
const FILL_TOLERANCE := 0.05     # a slot's fill chance may be this far from the target (widens if none)
const PRISTINE_FILL_EASE := 0.15 # (flag) a Pristine slot aims this much higher (it can't use the bench)
# A part sells for VALUE_SCALE / sqrt(how rare it is): rarer parts pay much more.
const VALUE_SCALE := 1.0

# --- Forge and strikes ---------------------------------------------------
const FORGE_COOLDOWN := 0.7
const FREE_CHARGES := 2              # free strikes on each new totem (no refill timer, Handoff 2)
const CHARGE_REFILL := 10.0          # (unused: the old refill timer)
# A strike rerolls one part, swaps two parts of the totem, or moves a part to or from the
# bench. Free strikes first (they reset with each forge); then
# gold, and each paid strike on the same totem costs more than the last: STRIKE_PRICES,
# then x STRIKE_PRICE_GROWTH each (placeholders). The price resets with a new forge.
const STRIKE_PRICES: Array[int] = [5, 7, 10, 14]
const STRIKE_PRICE_GROWTH := 1.4

# --- Bench ---------------------------------------------------------------
const BENCH_START := 2                    # (user 2026-12-18: was 1)
const BENCH_MAX := 4                      # always (user, 2026-12-26): Traffic Cones and Moth together
const BENCH_RELICS: Array[StringName] = [&"deep_bench", &"leaky_bucket"]   # not sold once the bench is at its max
const BENCH_SHOP_PARTS_ONLY := false

# --- Shop ----------------------------------------------------------------
const SHOP_EVERY := 10
const REROLL_START := 50               # shop reroll (user 2026-12-18): 50, then doubles each time (100, 200, 400...), from 50 again in the next shop
const SHOP_RELICS := 3
const SHOP_PARTS := 2           # (Handoff 2, 8c: was 3)
const SHOP_PRICE_MULT := 4          # a shop part costs 4x what it sells for
const SHOP_PRICE_MIN := 6
const TOTEM_TIP := "Your totem: three parts, top, middle, bottom"   # shown once, on the first forge ever
const TOTEM_TIP_TIME := 4.0
const SHOP_PRICE_BOOST := 1.725     # shop parts and potions (relics have their own full prices). x1.5 (Handoff 2), then +15% (user, 2026-12-25)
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
# RELIC_TIER_WEIGHTS, then a relic of it, priced by RELIC_PRICES.
# "stack": the relic can be owned many times (its icon shows the count); otherwise it is
# unique and leaves the shop pool once owned. "trigger": the keyword its text starts with.
enum Tier { COMMON, UNCOMMON, RARE, LEGENDARY }
const TIER_NAMES := ["Common", "Uncommon", "Rare", "Legendary"]
const TIER_COLORS: Array[Color] = [Color("a8a6b4"), Color("5f7bff"), Color("ffd23f"), Color("ff8a1e")]
const RELIC_TIER_WEIGHTS: Array[float] = [55.0, 39.0, 5.0, 1.0]   # per shop relic slot (placeholder)
# What a relic costs in the shop, in full: its tier, then its "step" (1 cheap, 2 middle, 3 pricey).
# (user, 2027-01-02) every step picked by the user. Receipt and Lollipop come off these.
const RELIC_PRICES: Array[Array] = [[60, 75, 90], [100, 125, 150], [160, 200, 240], [250, 325, 400]]
# Trigger keywords: the card text starts with one, then a colon. Passive relics have none.
const TRIGGER_NAMES := {&"forge": "On forge", &"strike": "On strike", &"sell": "On sell",
	&"fill": "On fill", &"place": "On fill", &"recycle": "On recycle", &"gold": "On gold gain",
	&"stage": "", &"active": "Active", &"passive": "",
	&"stage_end": "On stage end"}

# Relic numbers (placeholders). Names are the handoff's; the ids are the old relics'
# (renamed in place, so saved runs still read): see RELICS below.
const LUCKY_ANVIL_POINTS := 0.03            # Nyx: rare +3%, every lower tier pays in proportion
const SHAPE_RELIC_POINTS := 0.03            # Apple / Sticky Note / Pizza Slice: circle / square / triangle +3%
const QUICK_STRIKE_MULT := 0.9              # (old Instant Coffee: faster refills; unused)
const INSTANT_COFFEE_STRIKES := 1           # Instant Coffee: free strikes on each new totem, per copy
const FREE_SAMPLE_CHANCE := 0.20            # Free Sample (one copy only, user 2026-12-16)
const CHILI_STRIKES := 2                    # Chili Pepper: extra free strikes on the next totem
const COIN_MAGNET_GOLD := 2                 # Piggy Bank
const COUPON_OFF := 2                       # Coupon: a paid strike costs 2 less per copy (at least 1)
const POCKET_FURNACE_CHANCE := 0.10         # Gold Tooth: +10% per copy (added)
const TWIN_SEEDS_POINTS := 0.01             # Walkie Talkie: double +1% per copy (was 0.5)
const RAINBOW_DUST_POINTS := 0.01           # Chameleon (was Paintbrush)
const STAR_SEEKER_STEP := 0.01              # Sheriff
const WILD_SEEDS_POINTS := 0.01             # Clay
const FINE_METAL_POINTS := 0.02             # Rubber Duck: uncommon +2%
const CROWN_POINTS := 0.01                  # Crown Temple: legendary +1% (base 1%), per copy
const COMET_POINTS := 0.005                 # Comet (placeholder name): mythic +0.5% (base 0.5%), per copy
const HOARDER_GOLD := 2                     # Toolbox: per bench part, per copy
const HAGGLER_DISCOUNT := 0.25              # Receipt
const INK_BOTTLE_GOLD := 10                 # Ink Bottle: per copy
const CRAYON_POINTS := 0.05                 # Red / Blue / Green / Yellow Crayon
const HOT_HAND_FORGES := 1                  # Chili Pepper: free forges after a fill
const HOT_HAND_COUNTS := true               # (flag) Chili Pepper's free forge still uses the stage limit
const BULLSEYE_FLOOR := Rarity.RARE         # Bullseye: the middle part's lowest rarity
const DEEP_BENCH_SLOTS := 1                 # Traffic Cone: per copy
const DEEP_BENCH_MAX := 2                   # Traffic Cone: max copies (bench 2 + 2 = 4)
const LEAKY_BUCKET_SLOTS := 1               # Moth: bench slots
const LEAKY_BUCKET_DROP := 1                # Moth: rarities one random bench part loses each stage start
const EARLY_BIRD_MAX := 3                   # Early Bird: max copies (user 2026-12-18): the shop comes 1 forge earlier per copy
const MIRROR_ANVIL_CHANCE := 0.20           # Matchbox: the bottom part copies the top part
const GROWING_ANVIL_START := 1              # Basil
const BATTERIES_FORGES := 2                 # Battery (id batteries): per copy, every stage (Handoff 2: was 3)
const SHOEBOX_BACK_FREE := true             # (user, 2026-12-14) High Heel: a swap with a full bench slot is free too
# Old relics' numbers (disabled, kept so they can be restored).
const LUCKY_ANVIL_SPLIT := [0.25, 0.35, 0.25, 0.1, 0.05]
const SPARK_PLUG_CHARGES := 1
const LUCKY_TIN_POINTS := 0.01
const DOUBLE_DOWN_POINTS := 0.005
const COLOUR_BLEED_CHANCE := 0.20
const COLOUR_LOCK_MULT := 2.0
const SECOND_CHANCE_FORGES := 5
const WILD_CARD_BREAKS_STRAIGHT := true     # (flag) a Wild Card part is no longer a straight forge

# "max": a stackable relic leaves the shop pool at that many copies. "tint": the icon's
# colour instead of the tier's (the four crayons share one icon, recoloured).
const RELICS: Array[Dictionary] = [
	{"id": &"lucky_anvil", "name": "Nyx", "tier": Tier.COMMON, "step": 2, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"quick_strike", "name": "Instant Coffee", "tier": Tier.RARE, "step": 1, "stack": true, "trigger": &"passive"},
	{"id": &"coin_magnet", "name": "Piggy Bank", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"passive"},
	{"id": &"spark_plug", "name": "Coupon", "tier": Tier.COMMON, "step": 2, "stack": true, "trigger": &"passive"},
	{"id": &"lucky_tin", "name": "High Heel", "tier": Tier.COMMON, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"apple", "name": "Apple", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "shape_up": Shape.CIRCLE},
	{"id": &"sticky_note", "name": "Sticky Note", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "shape_up": Shape.SQUARE},
	{"id": &"pizza_slice", "name": "Pizza Slice", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "shape_up": Shape.TRIANGLE},
	{"id": &"steady_hands", "name": "Free Sample", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"strike"},
	{"id": &"double_down", "name": "Twin Yolk", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"passive"},
	{"id": &"pocket_furnace", "name": "Gold Tooth", "tier": Tier.UNCOMMON, "step": 2, "stack": true, "trigger": &"passive"},
	{"id": &"twin_seeds", "name": "Walkie Talkie", "tier": Tier.UNCOMMON, "step": 3, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"rainbow_dust", "name": "Chameleon", "tier": Tier.UNCOMMON, "step": 2, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"star_seeker", "name": "Sheriff", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"wild_seeds", "name": "Clay", "tier": Tier.UNCOMMON, "step": 2, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"fine_metal", "name": "Rubber Duck", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"crown", "name": "Crown Temple", "tier": Tier.RARE, "step": 2, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"comet", "name": "Comet", "tier": Tier.LEGENDARY, "step": 1, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"hoarders_bench", "name": "Toolbox", "tier": Tier.UNCOMMON, "step": 2, "stack": true, "trigger": &"passive"},
	{"id": &"haggler", "name": "Receipt", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"passive"},
	{"id": &"ink_bottle", "name": "Ink Bottle", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"forge"},
	{"id": &"red_crayon", "name": "Red Crayon", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "crayon": Col.RED},
	{"id": &"blue_crayon", "name": "Blue Crayon", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "crayon": Col.BLUE},
	{"id": &"green_crayon", "name": "Green Crayon", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "crayon": Col.GREEN},
	{"id": &"yellow_crayon", "name": "Yellow Crayon", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true, "crayon": Col.YELLOW},
	{"id": &"hot_hand", "name": "Chili Pepper", "tier": Tier.UNCOMMON, "step": 1, "stack": false, "trigger": &"fill"},
	{"id": &"bullseye", "name": "Bullseye", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"deep_bench", "name": "Traffic Cone", "tier": Tier.LEGENDARY, "step": 2, "stack": true, "max": DEEP_BENCH_MAX, "trigger": &"passive"},
	{"id": &"early_bird", "name": "Early Bird", "tier": Tier.RARE, "step": 1, "stack": true, "max": EARLY_BIRD_MAX, "trigger": &"passive"},
	{"id": &"triangle_truth", "name": "Ketchup", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"mirror_anvil", "name": "Matchbox", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"head_start", "name": "Pineapple", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"stage"},
	{"id": &"growing_anvil", "name": "Basil", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"sell"},
	{"id": &"spare_parts", "name": "Oven Mitt", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"sell"},
	{"id": &"perfect_pitch", "name": "Tuning Fork", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"fill"},
	{"id": &"batteries", "name": "Battery", "art": "batteries", "tier": Tier.RARE, "step": 2, "stack": true, "trigger": &"passive"},
	# Handoff 2 (2026-12-17): 14 new relics. "art": the art file when it isn't the name.
	{"id": &"paycheck", "name": "Paycheck", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"stage"},
	{"id": &"metronome", "name": "Metronome", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"passive"},
	{"id": &"dirty_sock", "name": "Dirty Sock", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"forge", "art": "socks"},
	{"id": &"parcel", "name": "Parcel", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"stage"},
	{"id": &"ladybug", "name": "Ladybug", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"forge"},
	{"id": &"trophy", "name": "Trophy", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"forge"},
	{"id": &"beach_ball", "name": "Beach Ball", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"umbrella", "name": "Umbrella", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"disco_ball", "name": "Disco Ball", "tier": Tier.LEGENDARY, "step": 2, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"anchor", "name": "Anchor", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"lollipop", "name": "Lollipop", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"spellbook", "name": "Spellbook", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"stage"},
	{"id": &"jackpot", "name": "Jackpot", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"forge"},
	{"id": &"four_leaf_clover", "name": "Four-Leaf Clover", "tier": Tier.LEGENDARY, "step": 3, "stack": false, "trigger": &"forge", "art": "four_leaf_clover"},
	# Handoff 2 (second version, 2026-12-18): 9 more relics.
	{"id": &"bowling_pin", "name": "Bowling Pin", "tier": Tier.COMMON, "step": 2, "stack": true, "trigger": &"strike"},
	{"id": &"teapot", "name": "Teapot", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"passive"},
	{"id": &"funnel", "name": "Funnel", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"recycle"},
	{"id": &"medal", "name": "Medal", "tier": Tier.UNCOMMON, "step": 1, "stack": true, "trigger": &"fill"},
	{"id": &"price_tag", "name": "Price Tag", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"passive"},
	{"id": &"domino", "name": "Domino", "tier": Tier.RARE, "step": 1, "stack": true, "trigger": &"fill"},
	{"id": &"wishing_well", "name": "Wishing Well", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"gold", "odds": true},
	{"id": &"hourglass", "name": "Hourglass", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"cauldron", "name": "Cauldron", "tier": Tier.LEGENDARY, "step": 3, "stack": false, "trigger": &"sell"},
	# Odds relics designed with the user (2026-12-19).
	{"id": &"old_boot", "name": "Old Boot", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"top_hat", "name": "Top Hat", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"belt", "name": "Belt", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"wishbone", "name": "Wishbone", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"snowball", "name": "Snowball", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"forge", "odds": true},
	{"id": &"cherries", "name": "Cherries", "tier": Tier.UNCOMMON, "step": 2, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"treasure_map", "name": "Treasure Map", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"passive", "odds": true},
	# Toaster (user, 2026-12-19): strikes heat the forge for the totem on the anvil.
	{"id": &"toaster", "name": "Toaster", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"strike", "odds": true},
	# Handoff 3 (2026-12-21).
	{"id": &"sourdough", "name": "Sourdough", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"stage_end"},
	{"id": &"small_hammer", "name": "Tiny Hammer", "art": "small_hammer", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"passive"},
	# (user, 2026-12-26; name placeholder) a bench slot with a price: it leaks a rarity each stage.
	{"id": &"leaky_bucket", "name": "Moth", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"passive"},   # was Leaky Bucket (user, 2026-12-26); the id stays for saves
	# Eleven designed with the user (2026-12-27), his art.
	{"id": &"band_aid", "name": "Band-Aid", "tier": Tier.COMMON, "step": 2, "stack": true, "trigger": &"strike", "art": "band_aid"},
	{"id": &"cash_register", "name": "Cash Register", "tier": Tier.UNCOMMON, "step": 2, "stack": false, "trigger": &"passive"},
	{"id": &"yo_yo", "name": "Yo-Yo", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"strike", "art": "yo_yo"},
	{"id": &"worm", "name": "Worm", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"recycle", "odds": true},
	{"id": &"balloon", "name": "Balloon", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"fill"},
	{"id": &"fishing_rod", "name": "Fishing Rod", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"sell"},
	{"id": &"birthday_cake", "name": "Birthday Cake", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"fill"},
	{"id": &"rubber_band", "name": "Rubber Band", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"forge"},
	{"id": &"ice_cream", "name": "Ice Cream", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"fill"},
	{"id": &"sardine", "name": "Sardine", "tier": Tier.LEGENDARY, "step": 2, "stack": false, "trigger": &"recycle"},
	{"id": &"lantern", "name": "Lantern", "tier": Tier.LEGENDARY, "step": 1, "stack": false, "trigger": &"gold", "odds": true},
	# Two more designed with the user (2026-12-27), his art.
	{"id": &"double_rainbow", "name": "Double Rainbow", "tier": Tier.LEGENDARY, "step": 3, "stack": false, "trigger": &"forge"},
	{"id": &"ice_cube", "name": "Ice Cube", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"passive"},
	# Twelve designed with the user (2026-12-31), his art. All one copy; price levels inside a tier: later.
	{"id": &"energy_drink", "name": "Energy Drink", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"passive"},
	{"id": &"gumball_machine", "name": "Gumball Machine", "tier": Tier.RARE, "step": 3, "stack": false, "trigger": &"passive"},
	{"id": &"sandwich", "name": "Sandwich", "tier": Tier.UNCOMMON, "step": 2, "stack": false, "trigger": &"forge"},
	{"id": &"blue_cheese", "name": "Blue Cheese", "tier": Tier.RARE, "step": 2, "stack": false, "trigger": &"strike"},
	{"id": &"penguin", "name": "Penguin", "tier": Tier.UNCOMMON, "step": 1, "stack": false, "trigger": &"forge"},
	{"id": &"donut", "name": "Donut", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"forge"},
	{"id": &"gift_box", "name": "Gift Box", "tier": Tier.UNCOMMON, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"fortune_cookie", "name": "Fortune Cookie", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"ladder", "name": "Ladder", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"forge"},
	{"id": &"stamp", "name": "Stamp", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"fill"},
	{"id": &"egg", "name": "Egg", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"alarm_clock", "name": "Alarm Clock", "tier": Tier.UNCOMMON, "step": 1, "stack": false, "trigger": &"passive"},
	# Six designed with the user (2027-01-01), his art.
	{"id": &"night_owl", "name": "Night Owl", "tier": Tier.COMMON, "step": 1, "stack": true, "trigger": &"passive", "odds": true},
	{"id": &"grapes", "name": "Grapes", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"fill", "odds": true},
	{"id": &"party_hat", "name": "Party Hat", "tier": Tier.UNCOMMON, "step": 1, "stack": false, "trigger": &"forge"},
	{"id": &"lava_lamp", "name": "Lava Lamp", "tier": Tier.UNCOMMON, "step": 3, "stack": false, "trigger": &"passive", "odds": true},
	{"id": &"boomerang", "name": "Boomerang", "tier": Tier.RARE, "step": 1, "stack": false, "trigger": &"passive"},
	{"id": &"red_wine", "name": "Red Wine", "tier": Tier.LEGENDARY, "step": 3, "stack": false, "trigger": &"passive"},
	# Six commons designed with the user (2027-01-02), his art.
	{"id": &"horseshoe", "name": "Horseshoe", "tier": Tier.COMMON, "step": 1, "stack": false, "trigger": &"stage"},
	{"id": &"pillow", "name": "Pillow", "tier": Tier.COMMON, "step": 2, "stack": false, "trigger": &"passive"},
	{"id": &"lipstick", "name": "Lipstick", "tier": Tier.COMMON, "step": 3, "stack": false, "trigger": &"passive"},
	{"id": &"dice", "name": "Dice", "tier": Tier.COMMON, "step": 2, "stack": false, "trigger": &"passive"},
	{"id": &"cactus", "name": "Cactus", "tier": Tier.COMMON, "step": 1, "stack": false, "trigger": &"stage"},
	{"id": &"sunglasses", "name": "Sunglasses", "tier": Tier.COMMON, "step": 2, "stack": false, "trigger": &"fill"},
]

# Handoff 2 new relics' numbers (placeholders).
const PAYCHECK_GOLD := 20                   # Paycheck: per copy, at the start of each stage
const METRONOME_EVERY := 10                 # Metronome: every Nth forge of the run
const TROPHY_POTION := &"wish"              # Trophy: the potion it gives
const UMBRELLA_CAP := 12                    # Umbrella: most forges carried into a stage
const LADYBUG_SHAPE := Shape.STAR           # Ladybug: all three parts this shape
const TROPHY_RARITY := Rarity.EPIC          # Trophy: all three parts this rarity or better
const JACKPOT_DOUBLES := 2                  # Jackpot: this many doubles on the totem
# Handoff 2 (second version) relics' numbers (placeholders).
const BOWLING_PIN_GOLD := 1                 # Bowling Pin: per copy, every strike (free or paid)
const TEAPOT_CHANCE := 0.15                 # Teapot: a used potion is not used up
const MEDAL_GOLD := 10                      # Medal: per copy, each slot filled
const HOURGLASS_POINTS := 0.005             # Hourglass: epic +0.5% per forge, for the rest of the stage
const PRICE_TAG_MULT := 3                   # Price Tag: a double part counts this many times its value in a sale
const DOMINO_CHANCE := 0.01                 # Domino: per copy (added), on each fill
const WISHING_WELL_POINTS := 0.0001         # Wishing Well: wild shape +0.01% per gold gain, for the run, uncapped
const FUNNEL_STRIKES := 1                   # Funnel: free strikes per copy, per recycle
# Odds relics (2026-12-19) numbers.
const WISHBONE_RARITY := Rarity.RARE        # Wishbone: all three parts this rarity or better
const WISHBONE_POINTS := 0.01               # Wishbone: legendary +1% each time, for the run
const SNOWBALL_POINTS := 0.001              # Snowball: mythic +0.1% per forge with no mythic part
const TOASTER_LEGENDARY := 0.01           # Toaster: legendary +1% per strike on this totem
const TOASTER_MYTHIC := 0.0025            # Toaster: mythic +0.25% per strike on this totem
const CHERRIES_POINTS := 0.01               # Cherries: double +1% per double part on the bench
const TREASURE_MAP_POINTS := 0.0025         # Treasure Map: mythic +0.25% ...
const TREASURE_MAP_STEP := 100              # ... for every this much gold you have
const SOURDOUGH_STEPS := 1                  # Sourdough: rarities up per bench part, each stage end (mythic stays)
const SMALL_HAMMER_FREE_PARTS := 1         # Tiny Hammer: bench parts per totem that don't break pristine (user, 2026-12-21)
# The eleven of 2026-12-27.
const BAND_AID_GOLD := 3                    # Band-Aid: per copy, when a strike lowers the part's rarity
const CASH_REGISTER_EVERY := 5              # Cash Register: every Nth sale ...
const CASH_REGISTER_MULT := 2               # ... pays this many times as much
const WORM_POINTS := 0.002                  # Worm: +0.2% of the recycled part's rarity, for the run
const FISHING_ROD_STEP := 0.01              # Fishing Rod: its first chance, and what each sale without a potion adds
const ICE_CUBE_GOLD := 20                   # Ice Cube: per blue square a forge or strike rolls
# The twelve of 2026-12-31.
const ENERGY_DRINK_POTIONS := 1             # Energy Drink: more potions in the shop
const GUMBALL_RELICS := 1                   # Gumball Machine: more relics in the shop
const FREE_STRIKE_RELIC := 1                # Penguin and Donut: free strikes
const COOKIE_POINTS := 0.005                # Fortune Cookie: epic +0.5% per potion used, for the run
const STAMP_CHANCE := 0.15                  # Stamp: the totem that filled a slot leaves a copy on the anvil
const EGG_STAGES := 2                       # Egg: stages until it hatches (never offered when too few are left)
const ALARM_STRIKES := 2                    # Alarm Clock: extra free strikes in the last Stages.LOW_FORGES forges
# The six of 2027-01-01.
const NIGHT_OWL_POINTS := 0.02              # Night Owl: epic +2% per copy (no max) ...
const NIGHT_OWL_LATER := 1                  # ... and the shop comes this many forges later per copy
const GRAPES_POINTS := 0.001                # Grapes: epic +0.1% per filled slot, for the run
const PARTY_HAT_EVERY := 10                 # Party Hat: every Nth forge of the run
const LAVA_LAMP_POINTS := 0.005             # Lava Lamp: wild shape +0.5% per part on the bench
# THE SCORE (win or lose): each part put in a slot, by rarity plus its extras (user, 2027-01-02;
# on a double each half counts), and each unused forge.
const SCORE_RARITY: Array[int] = [10, 20, 50, 100, 250, 1000]
const SCORE_RAINBOW := 100
const SCORE_WILD := 150
const SCORE_DOUBLE := 500
const SCORE_FORGE := 20
const ICE_CREAM_FORGES := 1                 # Ice Cream: forges per filled slot
const HORSESHOE_FORGES := 1                 # Horseshoe: forges at the start of each stage
const DICE_FORGES := 1                      # Dice: forges per shop reroll
const SUNGLASSES_FORGES := 1                # Sunglasses: forges per slot filled without a strike
const LANTERN_POINTS := 0.0001              # Lantern: mythic +0.01% per gold gain, for the run, uncapped
# Relics that trigger other relics: which relics count as which kind.
# THE RULE OF TURNS (user, 2027-01-02): first the relics that change the totem, then these, which
# check it, so a check always sees the finished totem. Both in the order you got them.
# A new relic that reads the totem without changing it goes in here.
const TOTEM_CHECKS: Array[StringName] = [&"ink_bottle", &"dirty_sock", &"ladybug", &"double_rainbow", &"trophy",
	&"wishbone", &"snowball", &"jackpot", &"four_leaf_clover", &"penguin", &"donut", &"rubber_band"]
const FORGE_RELICS: Array[StringName] = [&"ink_bottle", &"bullseye", &"mirror_anvil", &"dirty_sock", &"ladybug", &"trophy", &"jackpot", &"four_leaf_clover"]
const FILL_RELICS: Array[StringName] = [&"growing_anvil", &"hot_hand", &"perfect_pitch"]
const STAGE_RELICS: Array[StringName] = [&"paycheck", &"parcel", &"head_start", &"spellbook", &"horseshoe", &"cactus"]
const SELL_RELICS: Array[StringName] = [&"growing_anvil", &"spare_parts"]

# Potions (Handoff 2, 7b): one-use items that live on the bench (one slot each), used by
# dragging them onto their target: "part" = a part on the anvil, "anywhere" = the anvil
# (or double-click), "slot" = a shelf slot. Tiers and shop odds as relics. "price" overrides
# the tier price; "art": the art file when it isn't the id. Joker keeps the old Wild Card id.
const POTION_TIER_PRICES: Array[int] = [25, 40, 65, 100]   # placeholders, before SHOP_PRICE_BOOST
const POTION_TIER_WEIGHTS: Array[float] = [55.0, 39.0, 5.0, 1.0]   # per shop potion (placeholder)
const POTIONS: Array[Dictionary] = [
	{"id": &"circle", "name": "Circle", "tier": Tier.COMMON, "target": &"part", "shape": Shape.CIRCLE},
	{"id": &"square", "name": "Square", "tier": Tier.COMMON, "target": &"part", "shape": Shape.SQUARE},
	{"id": &"triangle", "name": "Triangle", "tier": Tier.COMMON, "target": &"part", "shape": Shape.TRIANGLE},
	{"id": &"star", "name": "Star", "tier": Tier.COMMON, "target": &"part", "shape": Shape.STAR},
	{"id": &"red", "name": "Red", "tier": Tier.COMMON, "target": &"part", "color": Col.RED},
	{"id": &"blue", "name": "Blue", "tier": Tier.COMMON, "target": &"part", "color": Col.BLUE},
	{"id": &"green", "name": "Green", "tier": Tier.COMMON, "target": &"part", "color": Col.GREEN},
	{"id": &"yellow", "name": "Yellow", "tier": Tier.COMMON, "target": &"part", "color": Col.YELLOW},
	{"id": &"downgrade", "name": "Downgrade", "tier": Tier.COMMON, "target": &"part"},
	{"id": &"midas", "name": "Midas", "tier": Tier.COMMON, "target": &"anywhere"},
	{"id": &"echo", "name": "Echo", "tier": Tier.COMMON, "target": &"part"},
	{"id": &"tint", "name": "Tint", "tier": Tier.COMMON, "target": &"part"},
	{"id": &"gamble", "name": "Gamble", "tier": Tier.COMMON, "target": &"part"},
	{"id": &"wild_card", "name": "Joker", "tier": Tier.UNCOMMON, "target": &"part", "shape": Shape.WILD, "art": "joker"},
	{"id": &"rainbow", "name": "Rainbow", "tier": Tier.UNCOMMON, "target": &"part", "color": Col.RAINBOW},
	{"id": &"refill", "name": "Refill", "tier": Tier.UNCOMMON, "target": &"anywhere"},
	{"id": &"booster", "name": "Booster", "tier": Tier.RARE, "target": &"part", "price": 80},
	{"id": &"mirror", "name": "Mirror", "tier": Tier.RARE, "target": &"part"},
	{"id": &"soap", "name": "Soap", "tier": Tier.RARE, "target": &"anywhere"},
	{"id": &"extra_time", "name": "Extra Time", "tier": Tier.RARE, "target": &"anywhere"},
	{"id": &"double", "name": "Double", "tier": Tier.LEGENDARY, "target": &"part"},
	{"id": &"wish", "name": "Wish", "tier": Tier.LEGENDARY, "target": &"slot"},
	{"id": &"mulligan", "name": "Mulligan", "tier": Tier.LEGENDARY, "target": &"slot"},
	{"id": &"smudge", "name": "Smudge", "tier": Tier.LEGENDARY, "target": &"slot"},   # (user idea, 2026-12-20; name placeholder)
]
const SHOP_POTIONS := 2         # (Handoff 2, 8c: was 1)
const POTION_RECYCLE := 5        # (flag) a potion in the bin recycles for this flat amount
const MIDAS_MULT := 2         # Midas: the totem sells for this many times its price
const GAMBLE_UP := 0.5        # Gamble: the chance it goes up one rarity (else down)
const EXTRA_TIME_FORGES := 5  # Extra Time: forges added to this stage
const POTION_BREAKS_PRISTINE_ANYWHERE := true   # (flag) Midas, Refill and Soap's own use count as used on the totem
const EXTRA_TIME_BREAKS_PRISTINE := false        # (flag) Extra Time is about the stage, not the totem


static func potion(id: StringName) -> Dictionary:
	for p in POTIONS:
		if p.id == id:
			return p
	return {}


static func potion_price(p: Dictionary) -> int:
	return int(p.price) if p.has("price") else POTION_TIER_PRICES[int(p.get("tier", 0))]


static func potion_text(id: StringName) -> String:
	var p := potion(id)
	if p.has("shape"):
		return "Drag onto a part: it becomes %s." % ("the wild shape" if p.shape == Shape.WILD else "a " + SHAPE_NAMES[int(p.shape)])
	if p.has("color"):
		return "Drag onto a part: it becomes %s." % COLOR_NAMES[int(p.color)]
	match id:
		&"downgrade":
			return "Drag onto a part: it goes down one rarity (not below common)."
		&"midas":
			return "This totem sells for %s." % ("double" if MIDAS_MULT == 2 else "x%d" % MIDAS_MULT)
		&"echo":
			return "Drag onto a part: it takes the shape of the part above it."
		&"tint":
			return "Drag onto a part: it takes the colour of the part above it."
		&"gamble":
			return "Drag onto a part: %d%% up one rarity, %d%% down one." % [roundi(GAMBLE_UP * 100), roundi((1.0 - GAMBLE_UP) * 100)]
		&"refill":
			return "Free strikes on this totem go back to full."
		&"booster":
			return "Drag onto a part: it goes up one rarity (max mythic)."
		&"mirror":
			return "Drag onto a part: it copies the part above it."
		&"soap":
			return "This totem counts as pristine again."
		&"extra_time":
			return "+%d forges this stage." % EXTRA_TIME_FORGES
		&"double":
			return "Drag onto a part: it gains a random second shape."
		&"wish":
			return "Drag onto a slot: one random unmet requirement is met."
		&"mulligan":
			return "Drag onto a slot: it is replaced by a new slot of the same difficulty."
		&"smudge":
			return "Drag onto a Pristine slot: it no longer needs a pristine totem."
	return ""

# The old relics, out of the shop (Handoff 2). Their code still works: move one back into
# RELICS (with a tier, stack and trigger) to restore it.
const RELICS_DISABLED: Array[Dictionary] = [
	{"id": &"gilded_edge", "name": "Gilded Edge", "price": 45, "odds": true},
	{"id": &"colour_bleed", "name": "Colour Bleed", "price": 65},
	{"id": &"colour_lock", "name": "Colour Lock", "price": 65, "odds": true},
	{"id": &"second_chance", "name": "Second Chance", "price": 100},
	{"id": &"wild_card", "name": "Wild Card (relic)", "price": 100},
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


## A shop price with the Handoff 2 boost (parts and potions; strikes untouched).
static func boosted(base: int) -> int:
	return roundi(base * SHOP_PRICE_BOOST)


## A relic's full shop price.
static func relic_price(r: Dictionary) -> int:
	return int(r.price) if r.has("price") else int(RELIC_PRICES[int(r.tier)][int(r.step) - 1])


## "Common - Stacks - On forge"
static func relic_tag(id: StringName) -> String:
	var r := relic(id)
	if not r.has("tier"):
		return "Disabled"
	# Tier and Stacks / Unique only: the trigger keyword starts the card text.
	var stack := "Unique"
	if r.stack:
		stack = "Stacks (max %d)" % r.max if r.has("max") else "Stacks"
	return "%s  -  %s" % [TIER_NAMES[r.tier], stack]


static func relic(id: StringName) -> Dictionary:
	for r in RELICS + RELICS_DISABLED:
		if r.id == id:
			return r
	return {}


## A relic's text: its trigger keyword, then what it does, built from the numbers above.
static func relic_text(id: StringName) -> String:
	var r := relic(id)
	var body := _relic_body(id)
	if body.ends_with("%.") or body.ends_with("%"):
		body = body.trim_suffix(".")   # a stat line ("Triangle +3%") ends on its number (user)
	if body != "" and not body.begins_with("Every ") and r.has("trigger") and String(TRIGGER_NAMES.get(r.trigger, "")) != "":
		return "%s: %s" % [TRIGGER_NAMES[r.trigger], body]
	return body if body != "" else _old_relic_text(id)


static func _pts(x: float) -> String:
	return num(snappedf(x * 100.0, 0.1))


static func _relic_body(id: StringName) -> String:
	match id:
		&"lucky_anvil":
			return "Rare chance +%s%%." % _pts(LUCKY_ANVIL_POINTS)
		&"apple", &"sticky_note", &"pizza_slice":
			return "%s +%s%%." % [SHAPE_NAMES[int(relic(id).shape_up)].capitalize(), _pts(SHAPE_RELIC_POINTS)]
		&"quick_strike":
			return "+%d free strike on each new totem." % INSTANT_COFFEE_STRIKES
		&"coin_magnet":
			return "+%d gold on every sale." % COIN_MAGNET_GOLD
		&"spark_plug":
			return "Strikes cost %d gold less." % COUPON_OFF
		&"lucky_tin":
			return "Your first bench move each forge is free."
		&"steady_hands":
			return "%d%% chance it costs nothing." % roundi(FREE_SAMPLE_CHANCE * 100)
		&"double_down":
			return "Your first forge each stage has a double."
		&"pocket_furnace":
			return "%d%% chance a sale pays double." % roundi(POCKET_FURNACE_CHANCE * 100)
		&"twin_seeds":
			return "Double shapes +%s%%." % _pts(TWIN_SEEDS_POINTS)
		&"rainbow_dust":
			return "Rainbow +%s%%." % _pts(RAINBOW_DUST_POINTS)
		&"star_seeker":
			return "Star +%s%%." % _pts(STAR_SEEKER_STEP)
		&"wild_seeds":
			return "Wild shape +%s%%." % _pts(WILD_SEEDS_POINTS)
		&"fine_metal":
			return "Uncommon +%s%%." % _pts(FINE_METAL_POINTS)
		&"crown":
			return "Legendary +%s%%." % _pts(CROWN_POINTS)
		&"comet":
			return "Mythic +%s%%." % _pts(COMET_POINTS)
		&"hoarders_bench":
			return "+%d gold per bench part on every sale." % HOARDER_GOLD
		&"haggler":
			return "Shop prices -%d%%." % roundi(HAGGLER_DISCOUNT * 100)
		&"ink_bottle":
			return "if all three parts match in colour, gain %d gold." % INK_BOTTLE_GOLD
		&"red_crayon", &"blue_crayon", &"green_crayon", &"yellow_crayon":
			return "%s +%s%%." % [COLOR_NAMES[int(relic(id).crayon)].capitalize(), _pts(CRAYON_POINTS)]
		&"hot_hand":
			return "your next totem has %d extra free strikes." % CHILI_STRIKES
		&"bullseye":
			return "middle part is %s or better." % RARITY_NAMES[BULLSEYE_FLOOR].capitalize()
		&"early_bird":
			return "The shop comes 1 forge earlier."
		&"deep_bench":
			return "+%d bench slot." % DEEP_BENCH_SLOTS
		&"triangle_truth":
			return "Red triangles count as every shape."
		&"mirror_anvil":
			return "%d%% chance the bottom part copies the top part." % roundi(MIRROR_ANVIL_CHANCE * 100)
		&"head_start":
			return "At the start of each stage, one random requirement is already met."
		&"growing_anvil":
			return "+%d gold. +1 more each time you fill a slot." % GROWING_ANVIL_START
		&"spare_parts":
			return "one random part goes to your bench, if there's room."
		&"perfect_pitch":
			return "a straight forge that fits several slots fills two of them."
		&"batteries":
			return "+%d forges each stage." % BATTERIES_FORGES
		&"paycheck":
			return "At the start of each stage, gain %d gold." % PAYCHECK_GOLD
		&"metronome":
			return "Every %s forge, your on-forge relics trigger again." % ordinal(METRONOME_EVERY)
		&"dirty_sock":
			return "if all three parts match in colour, your on-fill relics trigger."
		&"parcel":
			return "At the start of each stage, gain a random part."
		&"top_hat":
			return "the top part rolls its rarity twice and keeps the better roll."
		&"belt":
			return "the middle part rolls its rarity twice and keeps the better roll."
		&"old_boot":
			return "the bottom part rolls its rarity twice and keeps the better roll."
		&"wishbone":
			return "if all three parts are %s or better, permanently gain Legendary +%s%%." % [RARITY_NAMES[WISHBONE_RARITY].capitalize(), _pts(WISHBONE_POINTS)]
		&"small_hammer":
			return "Your first %s on each totem %s it Pristine. Potions still break it." % (["bench part", "keeps"] if SMALL_HAMMER_FREE_PARTS == 1 else ["%d bench parts" % SMALL_HAMMER_FREE_PARTS, "keep"])
		&"leaky_bucket":
			return "+%d bench slot. At the start of each stage, a random part on your bench drops %s." % [LEAKY_BUCKET_SLOTS, "one rarity" if LEAKY_BUCKET_DROP == 1 else "%d rarities" % LEAKY_BUCKET_DROP]
		&"sourdough":
			return "every part on your bench goes up %s." % ("one rarity" if SOURDOUGH_STEPS == 1 else "%d rarities" % SOURDOUGH_STEPS)
		&"toaster":
			return "Legendary +%s%% and Mythic +%s%% for this forge." % [String.num(TOASTER_LEGENDARY * 100.0, 2), String.num(TOASTER_MYTHIC * 100.0, 2)]
		&"snowball":
			return "if no part is Mythic, Mythic +%s%%. Resets when one appears." % _pts(SNOWBALL_POINTS)
		&"cherries":
			return "Double shapes +%s%% for each double on your bench." % _pts(CHERRIES_POINTS)
		&"treasure_map":
			return "Mythic +%s%% for every %d gold you have." % [String.num(TREASURE_MAP_POINTS * 100.0, 2), TREASURE_MAP_STEP]
		&"ladybug":
			return "if all three parts are %ss, one random requirement is met." % SHAPE_NAMES[LADYBUG_SHAPE]
		&"trophy":
			return "if all three parts are %s or better, gain a %s potion." % [RARITY_NAMES[TROPHY_RARITY], potion(TROPHY_POTION).get("name", "")]
		&"beach_ball":
			return "Rainbow parts count as every shape."
		&"umbrella":
			return "Unspent forges carry over to the next stage (up to %d)." % UMBRELLA_CAP
		&"disco_ball":
			return "Circles count as every shape."
		&"anchor":
			return "Strikes never lower rarity."
		&"lollipop":
			return "The first thing you buy in each shop is free."
		&"spellbook":
			return "At the start of each stage, gain a random potion."
		&"jackpot":
			return "if %s parts are doubles, your start-of-stage relics trigger." % ["one", "two", "three"][JACKPOT_DOUBLES - 1]
		&"four_leaf_clover":
			return "if all three parts are rainbow, every relic you own triggers."
		&"bowling_pin":
			return "gain %d gold." % BOWLING_PIN_GOLD
		&"teapot":
			return "Each time you use a potion, %d%% chance it isn't used up." % roundi(TEAPOT_CHANCE * 100)
		&"funnel":
			return "your totem gains %d free strike." % FUNNEL_STRIKES
		&"medal":
			return "gain %d gold." % MEDAL_GOLD
		&"price_tag":
			return "Double parts sell for %d times as much." % PRICE_TAG_MULT
		&"domino":
			return "%s%% chance one random requirement of another slot is met." % _pts(DOMINO_CHANCE)
		&"wishing_well":
			return "permanently gain wild shape +%s%%." % String.num(WISHING_WELL_POINTS * 100.0, 2)
		&"hourglass":
			return "epic chance +%s%% for the rest of the stage." % _pts(HOURGLASS_POINTS)
		&"cauldron":
			return "each mythic part on the totem becomes a random legendary potion on your bench, if there's room."
		&"band_aid":
			return "if the part drops in rarity, gain %d gold." % BAND_AID_GOLD
		&"cash_register":
			return "Every %s sale pays x%d." % [ordinal(CASH_REGISTER_EVERY), CASH_REGISTER_MULT]
		&"yo_yo":
			return "if the part keeps its shape, the strike is free."
		&"worm":
			return "permanently gain +%s%% of that rarity." % _pts(WORM_POINTS)
		&"balloon", &"sardine":
			return "a random part on your bench goes up one rarity."
		&"fishing_rod":
			return "%s%% chance to gain a random potion. +%s%% each sale, resets when you get one." % [_pts(FISHING_ROD_STEP), _pts(FISHING_ROD_STEP)]
		&"birthday_cake":
			return "your next forge has a double."
		&"rubber_band":
			return "if all three parts are common, get the forge back."
		&"ice_cream":
			return "+%d forge this stage." % ICE_CREAM_FORGES
		&"lantern":
			return "permanently gain Mythic +%s%%." % String.num(LANTERN_POINTS * 100.0, 2)
		&"double_rainbow":
			return "if a part is a rainbow double, one random requirement is met."
		&"ice_cube":
			return "Whenever you roll a blue square, gain %d gold." % ICE_CUBE_GOLD
		&"energy_drink":
			return "The shop has %d more potion." % ENERGY_DRINK_POTIONS
		&"gumball_machine":
			return "The shop has %d more relic." % GUMBALL_RELICS
		&"sandwich":
			return "if top and bottom are the same shape and colour, the middle goes up a rarity."
		&"blue_cheese":
			return "if you roll a blue triangle, the parts next to it go up a rarity."
		&"penguin":
			return "if all three parts have different colours, gain a free strike."
		&"donut":
			return "if the middle part is a circle, gain a free strike."
		&"gift_box":
			return "Parts you buy in the shop go up a rarity."
		&"fortune_cookie":
			return "Each time you use a potion, permanently gain Epic +%s%%." % _pts(COOKIE_POINTS)
		&"ladder":
			return "if rarity climbs from bottom to top, all three parts go up a rarity."
		&"stamp":
			return "%d%% chance to keep a copy of the totem on the anvil." % roundi(STAMP_CHANCE * 100)
		&"egg":
			return "Hatches into a random legendary relic after %d stages." % EGG_STAGES
		&"alarm_clock":
			return "In the last %d forges of a stage, new totems have %d extra free strikes." % [Stages.LOW_FORGES, ALARM_STRIKES]
		&"night_owl":
			return "Epic +%s%%. The shop comes %d forge later." % [_pts(NIGHT_OWL_POINTS), NIGHT_OWL_LATER]
		&"grapes":
			return "permanently gain Epic +%s%%." % _pts(GRAPES_POINTS)
		&"party_hat":
			return "Every %s forge, the top part turns wild." % ordinal(PARTY_HAT_EVERY)
		&"lava_lamp":
			return "Wild shape +%s%% for each part on your bench." % _pts(LAVA_LAMP_POINTS)
		&"boomerang":
			return "The first reroll in each shop is free."
		&"red_wine":
			return "Potions never break pristine."
		&"horseshoe":
			return "At the start of each stage, gain %d forge." % HORSESHOE_FORGES
		&"pillow":
			return "Your first strike on each totem never lowers rarity."
		&"lipstick":
			return "The first part you bench each stage goes up a rarity."
		&"dice":
			return "Each time you reroll the shop, gain %d forge." % DICE_FORGES
		&"cactus":
			return "At the start of each stage, gain a random common potion."
		&"sunglasses":
			return "if you didn't strike, gain %d forge." % SUNGLASSES_FORGES
	return ""


static func _old_relic_text(id: StringName) -> String:
	match id:
		&"gilded_edge":
			return "A part that rolls a double is one rarity higher."
		&"colour_bleed":
			return "After a strike rerolls a part, each other part has a %d%% chance to take its colour." % roundi(COLOUR_BLEED_CHANCE * 100)
		&"colour_lock":
			return "Pick a colour: it is %s times as likely this stage; the others shrink." % num(COLOUR_LOCK_MULT)
		&"wild_card":
			return "Once per stage: click it, then a part on the anvil. That part becomes the wild shape."
		&"second_chance":
			return "Once per stage, when you run out of forges with slots unfilled, get %d more." % SECOND_CHANCE_FORGES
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
			return "Star chance +%s%% (%s to %s). The other shapes shrink to make room." % [num(STAR_SEEKER_POINTS * 100), pct0(STAR_CHANCE), pct0(STAR_CHANCE + STAR_SEEKER_POINTS)]
		&"prism":
			return "Rainbow chance +%s%% (%s to %s). The other colours shrink to make room." % [num(PRISM_POINTS * 100), pct0(RAINBOW_CHANCE), pct0(RAINBOW_CHANCE + PRISM_POINTS)]
		&"mould":
			return "Striking a part keeps its shape."
		&"whetstone":
			return "A strike never lowers rarity: the part keeps the better of its old and new rarity."
		&"second_wind":
			return "Placing a totem on the shelf refills all your free strikes."
		&"third_hand":
			return "+%d free strike (%d in all)." % [THIRD_HAND_CHARGES, FREE_CHARGES + THIRD_HAND_CHARGES]
		&"showcase":
			return "Placing a totem on the shelf also pays its sell value."
		&"shop_bell":
			return "The shop opens every %d forges (was %d)." % [SHOP_BELL_EVERY, SHOP_EVERY]
		&"hot_iron":
			return "The forge is ready again in %s s (was %s s)." % [num(HOT_IRON_COOLDOWN), num(FORGE_COOLDOWN)]
	return ""


## The first `n` paid-strike prices on one totem, less `off` (Cheap Hands), at least 1.
static func strike_prices(n: int, off: int = 0) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(strike_price(i, off))
	return out


## The price of the paid strike number `i` (0 = first) on one totem.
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


# --- Sound ------------------------------------------------------------
# The four steps of the Music and Sound effects settings: name, then dB (step 0 is muted).
const VOLUME_NAMES := ["Off", "Low", "Medium", "Full"]
const VOLUME_DB: Array[float] = [-80.0, -12.0, -6.0, 0.0]
const VOLUME_DEFAULT := 3


# --- Hall of Fame -----------------------------------------------------
# A straight forge rarer than this (combined odds now in effect) is a fluke: celebrate it
# and offer Save to Hall of Fame. Bigger tiers, bigger party (placeholders).
# The three lost kids (user, 2026-12-24): the chance per rolled part of each. Nothing changes
# these, and the game never shows them.
const LOST_KIDS: Array[float] = [1.0 / 100000.0, 1.0 / 500000.0, 1.0 / 1000000.0]
const HALL_ODDS := 1.0 / 100000.0
const HALL_FIREWORKS := 1.0 / 10000000.0     # 1 in 10 million: fireworks
const HALL_BANNER := 1.0 / 1000000000.0      # 1 in a billion: full-screen flash, banner, fanfare


# --- Text effects (Monogram; Handoff 2, 8b) ---------------------------------
const FX_WAVE_HEIGHT := 6.0     # px up and down at 48 px text (scaled with the size)
const FX_WAVE_PERIOD := 1.4     # seconds per full loop
const FX_WAVE_LAG := 0.8        # radians each letter lags the one before
const FX_SHAKE_PX := 2          # how far a letter jitters
const FX_SHAKE_TIME := 0.35     # seconds a shake burst lasts
const FX_GLOW_STEPS := 3        # outline steps behind glowing text
const FX_GLOW_STEP_PX := 2      # each step this much wider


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
# Text straight on the day sky (user, 2026-12-22): dark enough to read there.
const DAY_TEXT := Color("2a1d3e")
const DAY_GOLD := Color("8a4b00")
const DAY_BAD := Color("a80f2d")
const GOLD := Color("ffcf4a")
const GOOD := Color("5ee07a")
const BAD := Color("ff5a5a")
