class_name Roller
extends RefCounted
## Rolls parts and weapons. Gilded Edge and Mirror Anvil work on forges only: strikes roll
## with them switched off (Game.strike). Every roll is independent. `mods` holds every chance the roll
## uses (see Chances): rarity, shape, colour, double, lucky.


static func default_mods() -> Dictionary:
	return Chances.base()


static func roll_weighted(rng: RandomNumberGenerator, weights: Array[float]) -> int:
	return Chances.pick(rng, Chances.normalized(weights))


static func roll_part(rng: RandomNumberGenerator, mods: Dictionary) -> Part:
	var p := Part.new()
	p.shape = Chances.pick(rng, mods.shape)
	p.color = Chances.pick(rng, mods.color)
	p.rarity = Chances.pick(rng, mods.rarity)
	if rng.randf() < mods.double:
		p.shape2 = Chances.pick(rng, mods.shape)
		p.color2 = Chances.pick(rng, mods.color)
		if mods.get("gilded", false):
			p.rarity = mini(p.rarity + 1, Cfg.Rarity.MYTHIC)
			p.gilded = true
	return p


## A whole weapon. `forge_number` is the forge's count (1 = first), for Lucky Anvil (old).
static func roll_weapon(rng: RandomNumberGenerator, mods: Dictionary, forge_number: int) -> Array:
	var w: Array = []
	for i in 3:
		if i == 1 and int(mods.get("mid_floor", -1)) > 0:
			# Bullseye: the middle part rolls its floor or better.
			var m: Dictionary = mods.duplicate()
			m.rarity = Chances.floored(mods.rarity, int(mods.mid_floor))
			var p := roll_part(rng, m)
			p.floored = true
			w.append(p)
		else:
			w.append(roll_part(rng, mods))
	# Matchbox (Mirror Anvil): the bottom part copies the whole top part.
	if mods.get("mirror", 0.0) > 0.0 and rng.randf() < mods.mirror:
		w[2] = (w[0] as Part).copy()
		(w[2] as Part).mirrored = true
	if mods.lucky and forge_number % Cfg.LUCKY_ANVIL_EVERY == 0:
		var lucky := false
		for p: Part in w:
			if p.rarity >= Cfg.Rarity.RARE:
				lucky = true
		if not lucky:
			var r: Array = mods.rarity
			var weights: Array[float] = [0.0, 0.0, r[2], r[3], r[4], r[5]]
			(w[rng.randi_range(0, 2)] as Part).rarity = roll_weighted(rng, weights)
	return w


## A shop part: better odds for rarity and specials, shown fully before buying.
static func roll_shop_part(rng: RandomNumberGenerator) -> Part:
	var p := roll_part(rng, Chances.shop())
	p.from_shop = true
	return p


static func shop_price(p: Part) -> int:
	return maxi(Cfg.SHOP_PRICE_MIN, p.value() * Cfg.SHOP_PRICE_MULT)
