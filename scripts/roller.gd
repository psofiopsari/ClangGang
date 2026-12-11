class_name Roller
extends RefCounted
## Rolls parts and weapons. Every roll is independent. `mods` holds relic changes:
## star_chance, rainbow_chance, lucky (bool).


static func default_mods() -> Dictionary:
	return {"star_chance": Cfg.STAR_CHANCE, "rainbow_chance": Cfg.RAINBOW_CHANCE, "lucky": false}


static func roll_shape(rng: RandomNumberGenerator, star_chance: float) -> int:
	if rng.randf() < star_chance:
		return Cfg.Shape.STAR
	return rng.randi_range(0, 2)  # circle, square, triangle equally


static func roll_color(rng: RandomNumberGenerator, rainbow_chance: float) -> int:
	if rng.randf() < rainbow_chance:
		return Cfg.Col.RAINBOW
	return rng.randi_range(0, 3)


static func roll_weighted(rng: RandomNumberGenerator, weights: Array[float]) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var x := rng.randf() * total
	for i in weights.size():
		x -= weights[i]
		if x < 0.0:
			return i
	return weights.size() - 1


static func roll_part(rng: RandomNumberGenerator, mods: Dictionary) -> Part:
	var p := Part.new()
	p.shape = roll_shape(rng, mods.star_chance)
	p.color = roll_color(rng, mods.rainbow_chance)
	p.rarity = roll_weighted(rng, Cfg.RARITY_WEIGHTS)
	if rng.randf() < Cfg.DOUBLE_CHANCE:
		p.shape2 = roll_shape(rng, mods.star_chance)
		p.color2 = roll_color(rng, mods.rainbow_chance)
	return p


## A whole weapon. `forge_number` is the forge's count (1 = first), for Lucky Anvil.
static func roll_weapon(rng: RandomNumberGenerator, mods: Dictionary, forge_number: int) -> Array:
	var w: Array = []
	for i in 3:
		w.append(roll_part(rng, mods))
	if mods.lucky and forge_number % Cfg.LUCKY_ANVIL_EVERY == 0:
		var lucky := false
		for p: Part in w:
			if p.rarity >= Cfg.Rarity.RARE:
				lucky = true
		if not lucky:
			var weights: Array[float] = [0.0, 0.0, Cfg.RARITY_WEIGHTS[2], Cfg.RARITY_WEIGHTS[3], Cfg.RARITY_WEIGHTS[4], Cfg.RARITY_WEIGHTS[5]]
			(w[rng.randi_range(0, 2)] as Part).rarity = roll_weighted(rng, weights)
	return w


## A shop part: better odds for rarity and specials, shown fully before buying.
static func roll_shop_part(rng: RandomNumberGenerator) -> Part:
	var p := Part.new()
	p.shape = roll_shape(rng, Cfg.SHOP_STAR_CHANCE)
	p.color = roll_color(rng, Cfg.SHOP_RAINBOW_CHANCE)
	p.rarity = roll_weighted(rng, Cfg.SHOP_RARITY_WEIGHTS)
	if rng.randf() < Cfg.SHOP_DOUBLE_CHANCE:
		p.shape2 = roll_shape(rng, Cfg.SHOP_STAR_CHANCE)
		p.color2 = roll_color(rng, Cfg.SHOP_RAINBOW_CHANCE)
	p.from_shop = true
	return p


static func shop_price(p: Part) -> int:
	return maxi(Cfg.SHOP_PRICE_MIN, p.value() * Cfg.SHOP_PRICE_MULT)
