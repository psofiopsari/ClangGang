class_name Odds
extends RefCounted
## Exact odds of a slot per forge (before strikes), with the relics that change rolls.
## Parts roll independently, so: list every possible part with its chance, group parts
## that look the same to this slot's conditions, then add up every triple of groups.
## (Monte Carlo with 60,000 samples took about 11 s in GDScript and could not see the
## top slot at all; `sample()` keeps it for checking.)


## Every possible part with its chance: [[Part, chance], ...] (about 3,900 entries).
static func part_outcomes(m: Dictionary) -> Array:
	var sp: Array = m.shape
	var cp: Array = m.color
	var rr: Array = m.rarity
	var dbl: float = m.double
	var out: Array = []
	for r in rr.size():
		if rr[r] <= 0.0:
			continue
		for s in sp.size():
			for c in cp.size():
				var base: float = rr[r] * sp[s] * cp[c]
				if base <= 0.0:
					continue
				out.append([Part.make(s, c, r), base * (1.0 - dbl)])
				if dbl <= 0.0:
					continue
				# Gilded Edge: a double rolls one rarity higher.
				var r2 := mini(r + 1, Cfg.Rarity.MYTHIC) if m.get("gilded", false) else r
				for s2 in sp.size():
					for c2 in cp.size():
						if sp[s2] * cp[c2] > 0.0:
							out.append([Part.make(s, c, r2, s2, c2), base * dbl * sp[s2] * cp[c2]])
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
				var s: Array = []
				for j in p.shapes().size():
					s.append(-1 if p.counts_as_every_shape(j) else p.shapes()[j])
				s.sort()
				k.append(s)
			"double", "doubles": k.append(p.is_double())
			"mirror", "sandwich", "same_shape":
				for s in 4:
					k.append(p.shape_count(s) > 0)
				if c.t == "mirror":
					for col in 4:
						k.append(p.color_count(col) > 0)
			"rising", "same_rarity": k.append(p.rarity)
			"different_colors":
				var cs: Array = []
				for x in p.colors():
					cs.append(x)
				cs.sort()
				k.append(cs)
			"exact": k.append(ShelfData.has_exact(p, c.shape, c.color))
			"falling": k.append(p.rarity)
			"color_sandwich", "rainbow_order":
				for col in 4:
					k.append(p.color_count(col) > 0)
			"no_color": k.append(p.color_count(c.value) > 0)
			"no_shape": k.append(p.shape_count(c.value) > 0)
			"exactly": k.append(p.rarity == int(c.value) if c.kind == "rarity" else p.shape_count(c.value) if c.kind == "shape" else p.color_count(c.value))
			"rarity_max_at": k.append(p.rarity <= int(c.max))
			"rarity_max": k.append(p.rarity <= int(c.value))
			"rarity_mix": k.append(p.rarity)
	if lucky:
		k.append(p.rarity >= Cfg.Rarity.RARE)
	return str(k)


## `stop` (optional) is asked between rows; when it returns true the work is dropped
## and the result is -1 (a newer calculation replaced this one).
static func slot_odds(conds: Array, m: Dictionary, outcomes: Array = [], stop := Callable()) -> float:
	return slot_odds_slow(conds, m, outcomes, stop) if m.lucky else OddsFast.slot_odds(conds, m, stop)


## The plain way: tries every totem against the real rules. OddsFast must always agree with it (the
## tests compare them); still used for the old Lucky Anvil.
static func slot_odds_slow(conds: Array, m: Dictionary, outcomes: Array = [], stop := Callable()) -> float:
	if outcomes.is_empty():
		outcomes = part_outcomes(m)
	var lucky: bool = m.lucky
	var g := _groups(outcomes, conds, lucky)
	# The middle part is grouped only by what looks at it: "mirror" never does (fewer groups,
	# so a mirror slot takes well under a second). Bullseye: the middle part rolls from its
	# own (floored) chances.
	var mid_conds := conds.filter(func(c: Dictionary) -> bool: return c.t != "mirror")
	var gm := g if mid_conds.size() == conds.size() else _groups(outcomes, mid_conds, lucky)
	var mid_floor := int(m.get("mid_floor", -1))
	var twice: Array = m.get("twice", [])
	if mid_floor > 0 or twice.has(1):
		gm = _groups(part_outcomes(Roller.mods_for(m, 1)), mid_conds, lucky)
	# Top Hat / Old Boot: the top or bottom part rolls from its own (best-of-two) chances.
	var gt := g if not twice.has(0) else _groups(part_outcomes(Roller.mods_for(m, 0)), conds, lucky)
	var gb := g if not twice.has(2) else _groups(part_outcomes(Roller.mods_for(m, 2)), conds, lucky)
	var plain := 0.0
	var boosted := 0.0
	var rw: Array = m.rarity
	var rare_w: float = rw[2] + rw[3] + rw[4] + rw[5]
	var fast := not lucky and mid_floor <= 0 and twice.is_empty() and _order_free(conds)
	if fast:
		plain = _order_free_odds(g, conds, stop)
		if plain < 0.0:
			return -1.0
	# Top/bottom kinds (mirror, sandwich): skip top/bottom pairs that can never fit, before the
	# middle loop (a mirror slot went from 84 s to a few seconds). Not with the Lucky Anvil,
	# which can change a part's rarity only.
	var pair_check := not lucky and conds.any(func(c: Dictionary) -> bool: return c.t in ["mirror", "sandwich", "color_sandwich"])
	for a in ([] if fast else gt):
		if stop.is_valid() and stop.call():
			return -1.0
		for c in gb:
			if pair_check and not _pair_ok(a[0], c[0], conds):
				continue
			for b in gm:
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
				# Lucky Anvil (old): no rare part, so one random part becomes rare or better.
				for j in 3:
					for r in [Cfg.Rarity.RARE, Cfg.Rarity.EPIC, Cfg.Rarity.LEGENDARY, Cfg.Rarity.MYTHIC]:
						var lifted := w.duplicate()
						var p: Part = (w[j] as Part).copy()
						p.rarity = r
						lifted[j] = p
						if ShelfData.matches(lifted, conds):
							boosted += q / 3.0 * rw[r] / rare_w
	var mirror: float = m.get("mirror", 0.0)
	if mirror > 0.0:
		# Matchbox: sometimes the bottom part is a copy of the top part.
		var copied := 0.0
		for a in gt:
			for b in gm:
				if ShelfData.matches([a[0], b[0], a[0]], conds):
					copied += a[1] * b[1]
		plain = plain * (1.0 - mirror) + copied * mirror
	if not lucky:
		return plain
	var every := float(Cfg.LUCKY_ANVIL_EVERY)
	return plain * (every - 1.0) / every + boosted / every


## The top/bottom part of the mirror and sandwich conditions (the middle is checked later).
static func _pair_ok(top: Part, bottom: Part, conds: Array) -> bool:
	for c: Dictionary in conds:
		if c.t == "mirror" and not (ShelfData._share_shape(top, bottom) and ShelfData._share_color(top, bottom)):
			return false
		if c.t == "sandwich" and not ShelfData._share_shape(top, bottom):
			return false
		if c.t == "color_sandwich" and not ShelfData._share_color(top, bottom):
			return false
	return true


## True when no condition looks at a position: the order of the three parts doesn't matter.
static func _order_free(conds: Array) -> bool:
	for c: Dictionary in conds:
		match c.t:
			"same_color", "different_shapes", "count", "same_shape", "same_rarity", "different_colors", "exact", "doubles", "no_color", "no_shape", "exactly", "rarity_mix", "rarity_max":
				pass
			"double":
				if int(c.pos) >= 0:
					return false
			_:
				return false
	return true


## Order-free conditions: add up each unordered triple once, times its orderings.
## Same Colour prunes pairs that share no colour. Returns -1 when `stop` says so.
static func _order_free_odds(g: Array, conds: Array, stop: Callable) -> float:
	var same_col := conds.any(func(c: Dictionary) -> bool: return c.t == "same_color")
	var masks: Array[int] = []
	for e in g:
		var mk := 0
		for col in 4:
			if (e[0] as Part).color_count(col) > 0:
				mk |= 1 << col
		masks.append(mk)
	var n := g.size()
	var total := 0.0
	for i in n:
		if stop.is_valid() and stop.call():
			return -1.0
		for j in range(i, n):
			var ij := masks[i] & masks[j]
			if same_col and ij == 0:
				continue
			for k in range(j, n):
				if same_col and (ij & masks[k]) == 0:
					continue
				if not ShelfData.matches([g[i][0], g[j][0], g[k][0]], conds):
					continue
				var ways := 6.0
				if i == j and j == k:
					ways = 1.0
				elif i == j or j == k:
					ways = 3.0
				total += g[i][1] * g[j][1] * g[k][1] * ways
	return total


## Parts that look the same to these conditions, merged: [[Part, chance], ...].
static func _groups(outcomes: Array, conds: Array, lucky: bool) -> Array:
	var groups: Dictionary = {}
	for o in outcomes:
		var key := signature(o[0], conds, lucky)
		if groups.has(key):
			groups[key][1] += o[1]
		else:
			groups[key] = [o[0], o[1]]
	return groups.values()

## Monte Carlo check (debug): share of `n` random forges that fit each slot.
static func sample(shelf_conds: Array, m: Dictionary, n: int) -> Array[float]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hits: Array[float] = []
	hits.resize(shelf_conds.size())
	hits.fill(0.0)
	for k in n:
		var w := Roller.roll_totem(rng, m, k + 1)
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
	return m.shape[s]


static func color_chance(c: int, m: Dictionary) -> float:
	return m.color[c]


static func rarity_chance(r: int, m: Dictionary = {}) -> float:
	return (m if not m.is_empty() else Chances.base()).rarity[r]


## The chance of this part's rarity as the forge rolls it. With Gilded Edge a double
## rolled one tier lower and was lifted, so a mythic double is epic or mythic.
static func rarity_p(p: Part, m: Dictionary) -> float:
	if not (p.is_double() and m.get("gilded", false)) or p.rarity == Cfg.Rarity.COMMON:
		return rarity_chance(p.rarity, m)
	var rr: Array = m.rarity
	if p.rarity == Cfg.Rarity.MYTHIC:
		return rr[Cfg.Rarity.LEGENDARY] + rr[Cfg.Rarity.MYTHIC]
	return rr[p.rarity - 1]


## The chance a forge rolls exactly this part on one position:
## rarity x shape x colour x (no double, or double x second shape x second colour).
static func part_chance(p: Part, m: Dictionary) -> float:
	var x := rarity_p(p, m) * shape_chance(p.shape, m) * color_chance(p.color, m)
	if p.is_double():
		return x * m.double * shape_chance(p.shape2, m) * color_chance(p.color2, m)
	return x * (1.0 - m.double)


## "Chance to roll: 4.49% (common 60.00% x red 23.75% x circle 31.67% x single 99.50%)"
static func chance_text(p: Part, m: Dictionary) -> String:
	var bits: Array[String] = [
		"%s %s" % [Cfg.RARITY_NAMES[p.rarity], pct(rarity_chance(p.rarity, m))],
		"%s %s" % [Cfg.COLOR_NAMES[p.color], pct(color_chance(p.color, m))],
		"%s %s" % [Cfg.SHAPE_NAMES[p.shape], pct(shape_chance(p.shape, m))],
	]
	if p.is_double():
		bits.append("double %s" % pct(m.double))
		bits.append("%s %s" % [Cfg.COLOR_NAMES[p.color2], pct(color_chance(p.color2, m))])
		bits.append("%s %s" % [Cfg.SHAPE_NAMES[p.shape2], pct(shape_chance(p.shape2, m))])
	else:
		bits.append("single %s" % pct(1.0 - m.double))
	return "Chance to roll: %s (%s)" % [pct(part_chance(p, m)), " × ".join(bits)]


## How rare a part this good is: only what matters in play. Its rarity, plus each star,
## wild shape, rainbow and the double it has. Plain shapes and colours don't count (any red circle is
## as good as any blue square). A common plain part is simply 60%.
static func notable_chance(p: Part, m: Dictionary) -> float:
	var x := rarity_p(p, m)
	for i in p.shapes().size():
		var s: int = p.shapes()[i]
		var c: int = p.colors()[i]
		if s == Cfg.Shape.STAR or s == Cfg.Shape.WILD:
			x *= m.shape[s]
		if c == Cfg.Col.RAINBOW:
			x *= m.color[c]
	if p.is_double():
		x *= m.double
	return x


## The factors of notable_chance as [name, chance] pairs, for tooltips.
static func notable_factors(p: Part, m: Dictionary) -> Array:
	var f: Array = [[Cfg.RARITY_NAMES[p.rarity].capitalize(), rarity_p(p, m)]]
	for i in p.shapes().size():
		if p.shapes()[i] == Cfg.Shape.STAR:
			f.append(["Star", m.shape[Cfg.Shape.STAR]])
		if p.shapes()[i] == Cfg.Shape.WILD:
			f.append(["Wild shape", m.shape[Cfg.Shape.WILD]])
		if p.colors()[i] == Cfg.Col.RAINBOW:
			f.append(["Rainbow", m.color[Cfg.Col.RAINBOW]])
	if p.is_double():
		f.append(["Double", m.double])
	return f
