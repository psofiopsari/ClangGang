extends RefCounted
## How the robot thinks about one slot: the chance to finish it from a totem with k strikes.
## Parts that look the same to the slot are one group (Odds.signature), so it is exact for
## most slots; slots with very many groups are estimated.

const EXACT_2 := 14    # up to this many groups: two strikes ahead exactly
const EXACT_3 := 8     # ... three or more

var conds: Array
var pristine := false
var n := 0                          # groups
var reps: Array = []                # one part per group
var w := PackedFloat64Array()       # chance of each group on a strike
var _of_outcome := PackedInt32Array()
var _gid := {}                      # part key -> group
var _sig := {}                      # signature -> group
var _v0 := {}
var _v: Array = [{}, {}, {}, {}, {}, {}, {}, {}, {}]
var _rate := {}
var _some: Array = []               # a few drawn groups, for the estimates
var samples: Array = []             # random forges, as group triples


func setup(c: Array, outcomes: Array) -> void:
	conds = c.duplicate(true)
	for o in outcomes:
		_of_outcome.append(group(o[0]))
	n = reps.size()


func set_odds(outcomes: Array, totems: Array, rng: RandomNumberGenerator) -> void:
	w = PackedFloat64Array()
	w.resize(reps.size())
	for i in outcomes.size():
		w[_of_outcome[i]] += float(outcomes[i][1])
	n = reps.size()
	for d: Dictionary in _v:
		d.clear()
	_rate.clear()
	_some.clear()
	if n > EXACT_2:
		for i in 12:
			var x := rng.randf()
			var k := 0
			while k < n - 1 and x >= w[k]:
				x -= w[k]
				k += 1
			_some.append(k)
	samples = totems.map(func(t: Array) -> Array: return [group(t[0]), group(t[1]), group(t[2])])


func group(p: Part) -> int:
	if p == null:
		return -1
	var key := p.shape + p.color * 8 + p.rarity * 64 + (p.shape2 + 1) * 512 + (p.color2 + 1) * 4096
	if _gid.has(key):
		return _gid[key]
	var s := Odds.signature(p, conds, false)
	if not _sig.has(s):
		_sig[s] = reps.size()
		reps.append(p.copy())
		w.append(0.0)
	_gid[key] = _sig[s]
	return _sig[s]


func _key(a: int, b: int, c: int) -> int:
	return a * 1048576 + b * 1024 + c


func fits(a: int, b: int, c: int) -> bool:
	if a < 0 or b < 0 or c < 0:
		return false
	var k := _key(a, b, c)
	if not _v0.has(k):
		_v0[k] = ShelfData.matches([reps[a], reps[b], reps[c]], conds)
	return _v0[k]


## Best chance to finish within k strikes (rerolls) from this totem. An empty spot (-1) must
## be struck first.
func v(k: int, a: int, b: int, c: int) -> float:
	if fits(a, b, c):
		return 1.0
	if k <= 0:
		return 0.0
	k = mini(k, 8)
	var key := _key(a + 1, b + 1, c + 1)
	var memo: Dictionary = _v[k]
	if memo.has(key):
		return memo[key]
	var out := 0.0
	if k == 1 or n <= EXACT_3 or k == 2 and n <= EXACT_2:
		for i in 3:
			out = maxf(out, strike_v(k, a, b, c, i))
	else:
		var one := v(1, a, b, c)
		if one > 0.0:
			out = 1.0 - pow(1.0 - one, k)
		else:
			for i in 3:
				var s := 0.0
				for x: int in _some:
					s += v(k - 1, x if i == 0 else a, x if i == 1 else b, x if i == 2 else c)
				out = maxf(out, s / _some.size())
	memo[key] = out
	return out


## The same when the first of the k strikes hits part `i`.
func strike_v(k: int, a: int, b: int, c: int, i: int) -> float:
	var gap := 0 if a < 0 else 1 if b < 0 else 2 if c < 0 else -1
	if gap >= 0 and gap != i and k < 2:
		return 0.0
	var s := 0.0
	if k == 1 or n <= EXACT_2:
		for x in n:
			if w[x] > 0.0:
				s += w[x] * v(k - 1, x if i == 0 else a, x if i == 1 else b, x if i == 2 else c)
		return s
	for x: int in _some:
		s += v(k - 1, x if i == 0 else a, x if i == 1 else b, x if i == 2 else c)
	return s / maxi(1, _some.size())


## Chance that one new forge ends in this slot filled: `strikes` free strikes and these
## bench parts (groups) to put in, at most `installs` of them.
func rate(strikes: int, bench: Array, installs: int) -> float:
	var b := bench.duplicate()
	b.sort()
	var key := "%d|%d|%s" % [strikes, installs, b]
	if _rate.has(key):
		return _rate[key]
	var sum := 0.0
	for t: Array in samples:
		var best := v(strikes, t[0], t[1], t[2])
		if best < 1.0 and installs > 0 and strikes > 0:
			for i in b.size():
				if i > 0 and b[i] == b[i - 1]:
					pass
				for pos in 3:
					var u := t.duplicate()
					u[pos] = b[i]
					best = maxf(best, v(strikes - 1, u[0], u[1], u[2]))
					if installs > 1 and strikes > 1:
						for j in range(i + 1, b.size()):
							for q in 3:
								if q != pos:
									var x := u.duplicate()
									x[q] = b[j]
									best = maxf(best, v(strikes - 2, x[0], x[1], x[2]))
		sum += best
	_rate[key] = sum / maxi(1, samples.size())
	return _rate[key]
