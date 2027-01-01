class_name OddsFast
extends RefCounted
## A slot's exact chance, quickly (2027-01-01: the plain count took seconds after every gold gain
## and made late runs lag). What never changes is worked out once per set of conditions and kept:
## which parts look the same to them (groups), and for each condition which three kinds of part fit
## (a yes/no table made by asking the real rules, ShelfData). A new chance then only adds up numbers.

static var _plans := {}
static var _tables := {}
static var _lock := Mutex.new()   # the background count and the screen both use these


static func slot_odds(conds: Array, m: Dictionary, stop := Callable()) -> float:
	var mid := Roller.mods_for(m, 1)
	var top := Roller.mods_for(m, 0)
	var bottom := Roller.mods_for(m, 2)
	var plan := _plan(conds, m)
	var a := _weights(plan, top)
	var b := a if mid.rarity == top.rarity else _weights(plan, mid)
	var c := a if bottom.rarity == top.rarity else _weights(plan, bottom)
	var p := _any_order(plan, a, b, c, stop) if plan.free else _in_order(plan, a, b, c, stop)
	if p < 0.0:
		return -1.0
	var mirror: float = m.get("mirror", 0.0)
	if mirror > 0.0:   # Matchbox: sometimes the bottom part is a copy of the top part
		p = p * (1.0 - mirror) + _copied(plan, a, b) * mirror
	return p


## Parts are listed in the same order as Odds.part_outcomes with nothing left out.
static func _plan(conds: Array, m: Dictionary) -> Dictionary:
	var rules := "|%s%s%s%s" % [m.get("gilded", false), Part.red_triangle_wild, Part.rainbow_wild, Part.circle_wild]
	var key := JSON.stringify(conds) + rules
	_lock.lock()
	var known: Dictionary = _plans.get(key, {})
	_lock.unlock()
	if not known.is_empty():
		return known
	var all := {"rarity": _even(6), "shape": _even(5), "color": _even(5), "double": 0.5, "gilded": m.get("gilded", false)}
	var group_of := PackedInt32Array()
	var ids := {}
	var looks: Array = []      # a part of each group
	for o: Array in Odds.part_outcomes(all):
		var k := Odds.signature(o[0], conds, false)
		if not ids.has(k):
			ids[k] = looks.size()
			looks.append(o[0])
		group_of.append(ids[k])
	var kinds: Array = []      # per condition: each group's kind
	var tables: Array = []
	for c: Dictionary in conds:
		var kind := PackedInt32Array()
		var kid := {}
		var reps: Array = []
		for p: Part in looks:
			var k := Odds.signature(p, [c], false)
			if not kid.has(k):
				kid[k] = reps.size()
				reps.append(p)
			kind.append(kid[k])
		kinds.append(kind)
		tables.append(_table(c, reps, JSON.stringify(c) + rules + str(kid.keys())))
	var plan := {"n": looks.size(), "group_of": group_of, "kinds": kinds, "tables": tables, "free": Odds._order_free(conds)}
	_lock.lock()
	_plans[key] = plan
	_lock.unlock()
	return plan


static func _even(n: int) -> Array[float]:
	var out: Array[float] = []
	out.resize(n)
	out.fill(1.0 / n)
	return out


## {"size", "fit": [(top, bottom, middle)] yes/no, "pair": [(top, bottom)] does any middle fit}
static func _table(c: Dictionary, reps: Array, key: String) -> Dictionary:
	_lock.lock()
	var known: Dictionary = _tables.get(key, {})
	_lock.unlock()
	if not known.is_empty():
		return known
	var n := reps.size()
	var no_middle: bool = c.t == "mirror"   # only looks at the top and bottom: one question per pair
	var fit := PackedByteArray()
	var pair := PackedByteArray()
	for top in n:
		for bottom in n:
			var some := 0
			var ok := 0
			for mid in n:
				if mid == 0 or not no_middle:
					ok = 1 if ShelfData.cond_ok([reps[top], reps[mid], reps[bottom]], c) else 0
				some |= ok
				fit.append(ok)
			pair.append(some)
	var t := {"size": n, "fit": fit, "pair": pair}
	_lock.lock()
	_tables[key] = t
	_lock.unlock()
	return t


## The chance of each group with these chances.
static func _weights(plan: Dictionary, m: Dictionary) -> PackedFloat64Array:
	var w := PackedFloat64Array()
	w.resize(plan.n)
	var group_of: PackedInt32Array = plan.group_of
	var one := PackedFloat64Array()    # a shape and colour
	for s: float in m.shape:
		for c: float in m.color:
			one.append(s * c)
	var dbl: float = m.double
	var i := 0
	for r: float in m.rarity:
		for x in one:
			var base := r * x
			w[group_of[i]] += base * (1.0 - dbl)
			i += 1
			for y in one:
				w[group_of[i]] += base * dbl * y
				i += 1
	return w


## The order doesn't matter: each set of three once, with the chance of all its orders.
static func _any_order(plan: Dictionary, a: PackedFloat64Array, b: PackedFloat64Array, c: PackedFloat64Array, stop: Callable) -> float:
	var n: int = plan.n
	var total := 0.0
	for i in n:
		if stop.is_valid() and stop.call():
			return -1.0
		for j in range(i, n):
			var fits := _middles(plan, i, j, j)
			for k in fits:
				if i == j and j == k:
					total += a[i] * b[i] * c[i]
				elif i == j:
					total += a[i] * b[i] * c[k] + a[i] * b[k] * c[i] + a[k] * b[i] * c[i]
				elif j == k:
					total += a[i] * b[j] * c[j] + a[j] * b[i] * c[j] + a[j] * b[j] * c[i]
				else:
					total += a[i] * (b[j] * c[k] + b[k] * c[j]) + a[j] * (b[i] * c[k] + b[k] * c[i]) + a[k] * (b[i] * c[j] + b[j] * c[i])
	return total


static func _in_order(plan: Dictionary, a: PackedFloat64Array, b: PackedFloat64Array, c: PackedFloat64Array, stop: Callable) -> float:
	var n: int = plan.n
	var total := 0.0
	for i in n:
		if stop.is_valid() and stop.call():
			return -1.0
		for j in n:
			var sum := 0.0
			for k in _middles(plan, i, j, 0):
				sum += b[k]
			total += a[i] * c[j] * sum
	return total


static func _copied(plan: Dictionary, a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	var total := 0.0
	for i in int(plan.n):
		for k in _middles(plan, i, i, 0):
			total += a[i] * b[k]
	return total


## The groups (from `from` on) that fit between top `i` and bottom `j`.
static func _middles(plan: Dictionary, i: int, j: int, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var kinds: Array = plan.kinds
	var tables: Array = plan.tables
	for x in tables.size():
		var t: Dictionary = tables[x]
		if t.pair[kinds[x][i] * int(t.size) + kinds[x][j]] == 0:
			return out
	for x in tables.size():
		var t: Dictionary = tables[x]
		var size: int = t.size
		var fit: PackedByteArray = t.fit
		var kind: PackedInt32Array = kinds[x]
		var at := (kind[i] * size + kind[j]) * size
		if x == 0:
			for k in range(from, kind.size()):
				if fit[at + kind[k]] == 1:
					out.append(k)
		else:
			var left := PackedInt32Array()
			for k in out:
				if fit[at + kind[k]] == 1:
					left.append(k)
			out = left
	return out
