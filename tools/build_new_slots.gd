extends SceneTree
## NEW SLOTS (user, 2026-12-28: more variety): three requirements at once, wild shapes, five of a
## shape or colour, and two shapes (or two colours) in one slot. Each part writes its slots with
## their exact odds; --pick then keeps about 2000, spread over difficulty and kinds of rule.
##   Godot --headless --path . -s res://tools/build_new_slots.gd -- --part=0/4 --secs=50
##   Godot --headless --path . -s res://tools/build_new_slots.gd -- --pick=2000
const LINES := 5          # a slot's points must fit in normal size
const MAX_GROUPS := 40    # order-free slots; positions: MAX_GROUPS_AT (bigger ones take too long)
const MAX_GROUPS_AT := 24
var rng := RandomNumberGenerator.new()
var width := 15


func _init() -> void:
	var part := 0
	var parts := 1
	var secs := 50
	var pick := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = int(a.substr(7).get_slice("/", 0))
			parts = int(a.substr(7).get_slice("/", 1))
		if a.begins_with("--secs="):
			secs = int(a.substr(7))
		if a.begins_with("--pick="):
			pick = int(a.substr(7))
	if pick > 0:
		_pick(pick)
	else:
		_build(part, secs)
	quit()


func n_of(kind: String, v: int, n: int) -> Dictionary:
	return {"t": "count", "kind": kind, "value": v, "n": n}


func one(a: Array) -> Variant:
	return a[rng.randi_range(0, a.size() - 1)]


func _shape() -> Array:
	match rng.randi_range(0, 9):
		0, 1, 2, 3: return [n_of("shape", rng.randi_range(0, 3), one([2, 3, 3, 4, 4]))]
		4: return [n_of("shape", 3, one([1, 1, 2]))]
		5: return [n_of("shape", 4, one([1, 1, 2, 2, 3]))]
		6, 7: return _two("shape")
		8: return [{"t": "same_shape"}]
	return [{"t": "shape_at", "pos": rng.randi_range(0, 2), "shape": rng.randi_range(0, 3)}]


func _color() -> Array:
	match rng.randi_range(0, 9):
		0, 1, 2, 3: return [n_of("color", rng.randi_range(0, 3), one([2, 3, 3, 4, 4]))]
		4: return [n_of("color", 4, one([1, 1, 2, 3]))]
		5, 6, 7: return _two("color")
		8: return [{"t": "same_color"}]
	return [{"t": "color_at", "pos": rng.randi_range(0, 2), "color": rng.randi_range(0, 4)}]


## "2 circles" and "a star": two shapes or two colours, 2 to 5 in all.
func _two(kind: String) -> Array:
	var a := rng.randi_range(0, 3)
	var b := (a + rng.randi_range(1, 3)) % 4
	var ns: Array = one([[2, 1], [2, 1], [2, 2], [3, 1], [3, 2]])
	return [n_of(kind, a, ns[0]), n_of(kind, b, ns[1])]


func _rarity() -> Array:
	match rng.randi_range(0, 9):
		0, 1, 2, 3, 4: return [n_of("rarity", rng.randi_range(2, 5), rng.randi_range(1, 3))]
		5, 6: return [{"t": "rarity_at", "pos": rng.randi_range(0, 2), "min": rng.randi_range(2, 5)}]
		7: return [{"t": "exactly", "kind": "rarity", "value": rng.randi_range(0, 4), "n": rng.randi_range(1, 3)}]
		8: return [{"t": "same_rarity"}]
	return [{"t": one(["rising", "falling"])}]


func _double() -> Array:
	return [one([{"t": "double", "pos": -1}, {"t": "double", "pos": -1}, {"t": "double", "pos": rng.randi_range(0, 2)}, {"t": "doubles", "n": 2}])]


func _five() -> Array:
	return [n_of("shape", rng.randi_range(0, 3), 5)] if rng.randf() < 0.5 else [n_of("color", rng.randi_range(0, 3), 5)]


func _wild() -> Array:
	return [n_of("shape", 4, one([1, 1, 2, 2, 3]))]


func _candidate() -> Array:
	var x := rng.randf()
	if x < 0.45:
		return _shape() + _color() + _rarity()
	if x < 0.56:
		return _shape() + _rarity() + _double()
	if x < 0.67:
		return _color() + _rarity() + _double()
	if x < 0.73:
		return _shape() + _color() + _double()
	if x < 0.80:
		return _two(one(["shape", "color"])) + _rarity()
	if x < 0.84:
		return _two("shape") + _two("color")
	if x < 0.86:
		return _two(one(["shape", "color"]))
	if x < 0.91:
		return _wild() + one([_color(), _rarity(), _double()])
	if x < 0.92:
		return _wild()
	if x < 0.93:
		return _five()
	var f := _five()
	return f + (one([_rarity(), _color()]) if f[0].kind == "shape" else one([_rarity(), _shape()]))


func _build(part: int, secs: int) -> void:
	rng.seed = 1000 + part * 77
	var m := Roller.default_mods()
	var outcomes := Odds.part_outcomes(m)
	var seen := {}
	var out: Array = []
	var why := {"seen": 0, "text": 0, "groups": 0, "never": 0, "extra": 0}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000:
		var c := _candidate()
		if c.size() > 3:
			continue
		var ks: Array = c.map(func(x: Dictionary) -> String: return JSON.stringify(x))
		ks.sort()
		var key := "|".join(ks)
		if seen.has(key):
			why.seen += 1
			continue
		seen[key] = true
		if ShelfData.point_lines(ShelfData.points_of(c), width).size() > LINES:
			why.text += 1
			continue
		var p := _odds(c, outcomes)
		if p == -1.0:
			why.groups += 1
		elif p <= 1e-10:
			why.never += 1
		elif p == 2.0:
			why.extra += 1
		else:
			out.append({"conds": c, "odds": p})
	var f := FileAccess.open("res://new_part_%d.json" % part, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("part %d: %d slots, dropped %s" % [part, out.size(), why])


## The slot's odds per forge; -1 = too many kinds of part, 2 = one of its requirements hardly
## matters (the others nearly always bring it along), so it would only be clutter.
func _odds(conds: Array, outcomes: Array) -> float:
	var g := Odds._groups(outcomes, conds, false)
	var free := Odds._order_free(conds)
	if g.size() > (MAX_GROUPS if free else MAX_GROUPS_AT):
		return -1.0
	var all := 0.0
	var without: Array[float] = []
	without.resize(conds.size())
	without.fill(0.0)
	var n := g.size()
	for i in n:
		for j in range(i if free else 0, n):
			for k in range(j if free else 0, n):
				var w := [g[i][0], g[j][0], g[k][0]]
				var miss := -1
				for x in conds.size():
					if not ShelfData.cond_ok(w, conds[x]):
						if miss >= 0:
							miss = -2
							break
						miss = x
				if miss == -2:
					continue
				var q: float = g[i][1] * g[j][1] * g[k][1]
				if free:
					q *= 1.0 if i == j and j == k else (3.0 if i == j or j == k else 6.0)
				if miss == -1:
					all += q
				else:
					without[miss] += q
	if conds.size() > 1:
		for x in conds.size():
			if all > 0.0 and without[x] < all * 0.25:
				return 2.0
	return all


func _pick(want: int) -> void:
	rng.seed = 4242
	var all: Array = []
	var seen := {}
	for p in 4:
		for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://new_part_%d.json" % p)):
			var ks: Array = e.conds.map(func(x: Dictionary) -> String: return JSON.stringify(Stages._ints(x)))
			ks.sort()
			if seen.has("|".join(ks)):
				continue
			seen["|".join(ks)] = true
			all.append(e)
	# Bins of half a step of d; hard bins get more, as the tops need the variety.
	var bins := {}
	for e in all:
		var d := -log(float(e.odds)) / log(10.0)
		var b := floori(d * 2.0)
		if not bins.has(b):
			bins[b] = {}
		var kinds: Array = Stages._rule_kinds(e.conds)
		kinds.sort()
		var kk := "+".join(kinds)
		if not bins[b].has(kk):
			bins[b][kk] = []
		bins[b][kk].append(e)
	var out: Array = []
	var order := bins.keys()
	order.sort()
	var weight := func(b: int) -> float: return 0.4 if b < 4 else (0.8 if b < 7 else (1.5 if b < 13 else 0.7))
	var tot := 0.0
	for b in order:
		tot += weight.call(b)
	for b in order:
		var quota := int(want * weight.call(b) / tot)
		var got := 0
		var avail := 0
		for kk in bins[b]:
			avail += bins[b][kk].size()
		while got < quota and not bins[b].is_empty():
			for kk in bins[b].keys():
				var l: Array = bins[b][kk]
				out.append(l.pop_at(rng.randi_range(0, l.size() - 1)))
				got += 1
				if l.is_empty():
					bins[b].erase(kk)
				if got >= quota:
					break
		print("1 in 10^%.1f: %d kept of %d" % [b / 2.0, got, avail])
	var f := FileAccess.open("res://data/slot_new.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("kept ", out.size(), " of ", all.size())
