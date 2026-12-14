class_name Part
extends RefCounted
## One part of a weapon: a shape with a colour and a rarity, optionally a second shape (a double).

var shape: int = Cfg.Shape.CIRCLE
var color: int = Cfg.Col.RED
var rarity: int = Cfg.Rarity.COMMON
var shape2: int = -1
var color2: int = -1
var from_shop := false
var benched := false     # it has been on the bench (no longer Pristine)

## Triangle Truth (a relic): red triangles count as every shape. Set by Game.
static var red_triangle_wild := false

# Marks for the relic that touched this part (the anvil shows them).
var gilded := false      # Gilded Edge lifted it
var mirrored := false    # Matchbox (Mirror Anvil) copied it
var floored := false     # Bullseye set its rarity floor (its odds use the floor)
var yolk := false        # Twin Yolk gave it its second shape (its odds skip the double)


static func make(s: int, c: int, r: int, s2: int = -1, c2: int = -1) -> Part:
	var p := Part.new()
	p.shape = s
	p.color = c
	p.rarity = r
	p.shape2 = s2
	p.color2 = c2 if s2 >= 0 else -1
	return p


func is_double() -> bool:
	return shape2 >= 0


func shapes() -> Array[int]:
	var a: Array[int] = [shape]
	if is_double():
		a.append(shape2)
	return a


func colors() -> Array[int]:
	var a: Array[int] = [color]
	if is_double():
		a.append(color2)
	return a


## How many of its shapes count as shape `s` (a double counts as both shapes; the wild
## shape counts as every shape).
func shape_count(s: int) -> int:
	var n := 0
	var sh := shapes()
	for k in sh.size():
		if sh[k] == s or counts_as_every_shape(k):
			n += 1
	return n


## Shape `k` (0, or 1 on a double) counts as every shape: the wild shape, or a red
## triangle with Triangle Truth.
func counts_as_every_shape(k: int) -> bool:
	var s := shape if k == 0 else shape2
	if s == Cfg.Shape.WILD or (Cfg.STAR_IS_WILDCARD and s == Cfg.Shape.STAR):
		return true
	return red_triangle_wild and s == Cfg.Shape.TRIANGLE and (color if k == 0 else color2) == Cfg.Col.RED


## A red triangle that counts as every shape right now (for its marker).
func is_true_triangle() -> bool:
	return red_triangle_wild and (counts_as_every_shape(0) and shape == Cfg.Shape.TRIANGLE or is_double() and shape2 == Cfg.Shape.TRIANGLE and counts_as_every_shape(1))


## How many of its shapes count as colour `c` (rainbow counts as any colour).
func color_count(c: int) -> int:
	var n := 0
	for x in colors():
		if x == c or (x == Cfg.Col.RAINBOW and c != Cfg.Col.RAINBOW):
			n += 1
	return n


func star_count() -> int:
	return shapes().count(Cfg.Shape.STAR)


func rainbow_count() -> int:
	return colors().count(Cfg.Col.RAINBOW)


func wild_count() -> int:
	return shapes().count(Cfg.Shape.WILD)


func value() -> int:
	var v := Part.value_of(rare_chance())
	# A shop part sells for at most SHOP_VALUE_MAX, so its price stays in reach
	# and it never sells for more than it cost.
	return mini(v, Cfg.SHOP_VALUE_MAX) if from_shop else v


## How rare a part this good is (rarity, star, wild shape, rainbow, double), at the base odds:
## relics that change the odds don't change prices.
func rare_chance() -> float:
	return Odds.notable_chance(self, Roller.default_mods())


## The price rule: 1 divided by the square root of how rare it is, at least 1.
## 60% -> 1, 10% -> 3, 1% -> 10, 0.05% -> 45, 0.005% -> 141.
static func value_of(chance: float) -> int:
	return maxi(1, roundi(Cfg.VALUE_SCALE / sqrt(chance)))


func special_count() -> int:
	var n := 0
	if star_count() > 0:
		n += 1
	if rainbow_count() > 0:
		n += 1
	if wild_count() > 0:
		n += 1
	if is_double():
		n += 1
	return n


func copy() -> Part:
	var p := Part.make(shape, color, rarity, shape2, color2)
	p.from_shop = from_shop
	p.benched = benched
	return p


func shape_text(i: int = 0) -> String:
	var s := shape if i == 0 else shape2
	var c := color if i == 0 else color2
	return "%s %s" % [Cfg.COLOR_NAMES[c], Cfg.SHAPE_NAMES[s]]


## Short trait text, e.g. "Rare red circle" or "Epic double: blue square + rainbow star".
func title() -> String:
	var r := Cfg.RARITY_NAMES[rarity].capitalize()
	if is_double():
		return "%s double: %s + %s" % [r, shape_text(0), shape_text(1)]
	return "%s %s" % [r, shape_text(0)]


func describe() -> String:
	var lines: Array[String] = [title()]
	lines.append("Worth %d gold (%s rare)" % [value(), Odds.pct(rare_chance())])
	if rainbow_count() > 0:
		lines.append("Rainbow counts as any colour.")
	if wild_count() > 0:
		lines.append("The wild shape counts as every shape.")
	if is_double():
		lines.append("A double counts as both shapes.")
	return "\n".join(lines)


## Straight from the forge: never on the bench, not bought.
func pristine() -> bool:
	return not from_shop and not benched
