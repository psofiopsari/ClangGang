class_name Odds
extends RefCounted
## Exact odds of a slot per forge (before strikes), with the relics that change rolls.
## Parts roll independently, so: list every possible part with its chance, group parts
## that look the same to this slot's conditions, then add up every triple of groups.
## (Monte Carlo with 60,000 samples took about 11 s in GDScript and could not see the
## top slot at all; `sample()` keeps it for checking.)


## Every possible part with its chance: [[Part, chance], ...] (about 2,100 entries).
static func part_outcomes(m: Dictionary) -> Array:
	var sp: Array[float] = []
	for s in 3:
		sp.append((1.0 - m.star_chance) / 3.0)
	sp.append(m.star_chance)
	var cp: Array[float] = []
	for c in 4:
		cp.append((1.0 - m.rainbow_chance) / 4.0)
	cp.append(m.rainbow_chance)
	var total := 0.0
	for w in Cfg.RARITY_WEIGHTS:
		total += w
	var out: Array = []
	for r in Cfg.RARITY_WEIGHTS.size():
		var rp := Cfg.RARITY_WEIGHTS[r] / total
		for s in 4:
			for c in 5:
				var base := rp * sp[s] * cp[c]
				out.append([Part.make(s, c, r), base * (1.0 - Cfg.DOUBLE_CHANCE)])
				for s2 in 4:
					for c2 in 5:
						out.append([Part.make(s, c, r, s2, c2), base * Cfg.DOUBLE_CHANCE * sp[s2] * cp[c2]])
	return out


## What a part means to these conditions; parts with the same key are interchangeable.
static func signature(p: Part, conds: Array, lucky: bool) -> String:
	var k: Array = []
	for c: Dictionary in conds:
		match c.t:
			"shape_at": k.append(p.shape_count(c.shape) > 0)
			"color_at": k.append(p.color_count(c.color) > 0)
			"rarity_at": k.append(p.rarity >= c.min)
			"count":
				match c.kind:
					"shape": k.append(p.shape_count(c.value))
					"color": k.append(p.color_count(c.value))
					"rarity": k.append(p.rarity >= c.value)
			"same_color":
				for col in 4:
					k.append(p.color_count(col) > 0)
			"different_shapes":
				var s := p.shapes()
				s.sort()
				k.append(s)
			"double": k.append(p.is_double())
	if lucky:
		k.append(p.rarity >= Cfg.Rarity.RARE)
	return str(k)


static func slot_odds(conds: Array, m: Dictionary, outcomes: Array = []) -> float:
	if outcomes.is_empty():
		outcomes = part_outcomes(m)
	var lucky: bool = m.lucky
	var groups: Dictionary = {}
	for o in outcomes:
		var key := signature(o[0], conds, lucky)
		if groups.has(key):
			groups[key][1] += o[1]
		else:
			groups[key] = [o[0], o[1]]
	var g: Array = groups.values()
	var plain := 0.0
	var boosted := 0.0
	var rare_w := Cfg.RARITY_WEIGHTS[2] + Cfg.RARITY_WEIGHTS[3] + Cfg.RARITY_WEIGHTS[4] + Cfg.RARITY_WEIGHTS[5]
	for a in g:
		for b in g:
			for c in g:
				var q: float = a[1] * b[1] * c[1]
				var w := [a[0], b[0], c[0]]
				var hit := ShelfData.matches(w, conds)
				if hit:
					plain += q
				if not lucky:
					continue
				if a[0].rarity >= Cfg.Rarity.RARE or b[0].rarity >= Cfg.Rarity.RARE or c[0].rarity >= Cfg.Rarity.RARE:
					if hit:
						boosted += q
					continue
				# Lucky Anvil: no rare part, so one random part becomes rare or better.
				for j in 3:
					for r in [Cfg.Rarity.RARE, Cfg.Rarity.EPIC, Cfg.Rarity.LEGENDARY, Cfg.Rarity.MYTHIC]:
						var lifted := w.duplicate()
						var p: Part = (w[j] as Part).copy()
						p.rarity = r
						lifted[j] = p
						if ShelfData.matches(lifted, conds):
							boosted += q / 3.0 * Cfg.RARITY_WEIGHTS[r] / rare_w
	if not lucky:
		return plain
	var every := float(Cfg.LUCKY_ANVIL_EVERY)
	return plain * (every - 1.0) / every + boosted / every


## Monte Carlo check (debug): share of `n` random forges that fit each slot.
static func sample(shelf_conds: Array, m: Dictionary, n: int) -> Array[float]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hits: Array[float] = []
	hits.resize(shelf_conds.size())
	hits.fill(0.0)
	for k in n:
		var w := Roller.roll_weapon(rng, m, k + 1)
		for i in shelf_conds.size():
			if ShelfData.matches(w, shelf_conds[i]):
				hits[i] += 1.0
	for i in hits.size():
		hits[i] /= n
	return hits


# --- Percentages -----------------------------------------------------------

## A chance as a percentage with 2 decimals ("12.34%"). Below 0.01% it keeps 2
## significant digits, so a tiny chance never reads as 0.00% ("0.0015%").
static func pct(p: float) -> String:
	var v := p * 100.0
	if v >= 0.01 or v <= 0.0:
		return "%.2f%%" % v
	var digits := int(ceil(-log(v) / log(10.0))) + 1
	return String.num(v, digits) + "%"


static func shape_chance(s: int, m: Dictionary) -> float:
	return m.star_chance if s == Cfg.Shape.STAR else (1.0 - m.star_chance) / 3.0


static func color_chance(c: int, m: Dictionary) -> float:
	return m.rainbow_chance if c == Cfg.Col.RAINBOW else (1.0 - m.rainbow_chance) / 4.0


static func rarity_chance(r: int) -> float:
	var total := 0.0
	for w in Cfg.RARITY_WEIGHTS:
		total += w
	return Cfg.RARITY_WEIGHTS[r] / total


## The chance a forge rolls exactly this part on one position:
## rarity x shape x colour x (no double, or double x second shape x second colour).
static func part_chance(p: Part, m: Dictionary) -> float:
	var x := rarity_chance(p.rarity) * shape_chance(p.shape, m) * color_chance(p.color, m)
	if p.is_double():
		return x * Cfg.DOUBLE_CHANCE * shape_chance(p.shape2, m) * color_chance(p.color2, m)
	return x * (1.0 - Cfg.DOUBLE_CHANCE)


## "Chance to roll: 4.49% (common 60.00% x red 23.75% x circle 31.67% x single 99.50%)"
static func chance_text(p: Part, m: Dictionary) -> String:
	var bits: Array[String] = [
		"%s %s" % [Cfg.RARITY_NAMES[p.rarity], pct(rarity_chance(p.rarity))],
		"%s %s" % [Cfg.COLOR_NAMES[p.color], pct(color_chance(p.color, m))],
		"%s %s" % [Cfg.SHAPE_NAMES[p.shape], pct(shape_chance(p.shape, m))],
	]
	if p.is_double():
		bits.append("double %s" % pct(Cfg.DOUBLE_CHANCE))
		bits.append("%s %s" % [Cfg.COLOR_NAMES[p.color2], pct(color_chance(p.color2, m))])
		bits.append("%s %s" % [Cfg.SHAPE_NAMES[p.shape2], pct(shape_chance(p.shape2, m))])
	else:
		bits.append("single %s" % pct(1.0 - Cfg.DOUBLE_CHANCE))
	return "Chance to roll: %s (%s)" % [pct(part_chance(p, m)), " × ".join(bits)]


## How rare a part this good is: only what matters in play. Its rarity, plus each star,
## rainbow and the double it has. Plain shapes and colours don't count (any red circle is
## as good as any blue square). A common plain part is simply 60%.
static func notable_chance(p: Part, m: Dictionary) -> float:
	var x := rarity_chance(p.rarity)
	for i in p.shapes().size():
		var s: int = p.shapes()[i]
		var c: int = p.colors()[i]
		if s == Cfg.Shape.STAR:
			x *= m.star_chance
		if c == Cfg.Col.RAINBOW:
			x *= m.rainbow_chance
	if p.is_double():
		x *= Cfg.DOUBLE_CHANCE
	return x


## The factors of notable_chance as [name, chance] pairs, for tooltips.
static func notable_factors(p: Part, m: Dictionary) -> Array:
	var f: Array = [[Cfg.RARITY_NAMES[p.rarity].capitalize(), rarity_chance(p.rarity)]]
	for i in p.shapes().size():
		if p.shapes()[i] == Cfg.Shape.STAR:
			f.append(["Star", m.star_chance])
		if p.colors()[i] == Cfg.Col.RAINBOW:
			f.append(["Rainbow", m.rainbow_chance])
	if p.is_double():
		f.append(["Double", Cfg.DOUBLE_CHANCE])
	return f
