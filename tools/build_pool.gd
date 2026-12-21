extends SceneTree
## Builds data/slot_pool.json: every candidate slot (single conditions and pairs) with its
## exact odds per forge (no relics). Stages draw their slots from this pool by difficulty.
## Run: Godot --headless --path . -s res://tools/build_pool.gd
## Re-run after changing roll chances in cfg.gd.


const NEW_KINDS := ["rarity_mix", "rarity_max_at", "rarity_max"]

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var m := Roller.default_mods()
	var outcomes := Odds.part_outcomes(m)
	var singles := _singles()
	var single_odds: Array[float] = []
	for c in singles:
		single_odds.append(Odds.slot_odds([c], m, outcomes))
	var pool: Array = []
	# --add (2026-12-21): keep data/slot_pool.json and only compute singles and pairs that use a
	# condition kind listed in NEW_KINDS (a full rebuild takes over an hour).
	var add := "--add" in OS.get_cmdline_user_args()
	var part := 0
	var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = int(a.substr(7).get_slice("/", 0))
			parts = int(a.substr(7).get_slice("/", 1))
	if add:
		pool = JSON.parse_string(FileAccess.get_file_as_string("res://data/slot_pool.json"))
	var is_new := func(c: Dictionary) -> bool: return c.t in NEW_KINDS or (c.t == "exactly" and c.kind == "rarity")
	for i in singles.size():
		if add and (not is_new.call(singles[i]) or part != 0):
			continue
		if single_odds[i] > 0.0 and single_odds[i] < 0.9:
			pool.append({"conds": [singles[i]], "odds": single_odds[i]})
	for i in singles.size():
		for j in range(i + 1, singles.size()):
			var a: Dictionary = singles[i]
			var b: Dictionary = singles[j]
			if _clash(a, b):
				continue
			if add and not (is_new.call(a) or is_new.call(b)):
				continue
			if add and (Stages._kind(a) == Stages._kind(b) or i % parts != part):   # the stages drop same-kind pairs anyway
				continue
			var p := Odds.slot_odds([a, b], m, outcomes)
			var lo := minf(single_odds[i], single_odds[j])
			# Skip impossible pairs and pairs where one condition adds almost nothing.
			if p <= 0.0 or p > lo * 0.8:
				continue
			pool.append({"conds": [a, b], "odds": p})
	pool.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.odds > y.odds)
	if add and parts > 1:
		# Each part writes only what it found; tools/build_pool.gd -- --join adds them to the pool.
		pool = pool.filter(func(e: Dictionary) -> bool: return (e.conds as Array).any(is_new))
	var f := FileAccess.open("res://data/slot_pool.json" if parts == 1 else "user://pool_part_%d.json" % part, FileAccess.WRITE)
	f.store_string(JSON.stringify(pool, "\t"))
	f.close()
	print("pool: %d singles, %d slots in %d ms" % [singles.size(), pool.size(), Time.get_ticks_msec() - t0])
	# Coverage by difficulty: how many slots per 1-in-10^k band.
	var bands := {}
	for s: Dictionary in pool:
		var k := floori(-log(s.odds) / log(10.0) * 2.0) / 2.0
		bands[k] = bands.get(k, 0) + 1
	var keys := bands.keys()
	keys.sort()
	for k in keys:
		print("  1 in 10^%.1f: %d" % [k, bands[k]])
	quit()


func _singles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pos in 3:
		for s in 4:
			out.append({"t": "shape_at", "pos": pos, "shape": s})
		for c in 5:
			out.append({"t": "color_at", "pos": pos, "color": c})
		for r in range(1, 6):
			out.append({"t": "rarity_at", "pos": pos, "min": r})
		out.append({"t": "double", "pos": pos})
	# n 4: four of a shape or colour on three parts, only possible with a double (dream slots).
	for n in range(1, 5):
		for s in 4:
			if n > 1 or s == Cfg.Shape.STAR:
				out.append({"t": "count", "kind": "shape", "value": s, "n": n})
		for c in 5:
			if n > 1 or c == Cfg.Col.RAINBOW:
				out.append({"t": "count", "kind": "color", "value": c, "n": n})
		if n < 4:
			for r in range(1, 6):
				out.append({"t": "count", "kind": "rarity", "value": r, "n": n})
	out.append({"t": "same_color"})
	out.append({"t": "different_shapes"})
	out.append({"t": "double", "pos": -1})
	# New kinds (user, 2026-12-16).
	for t in ["mirror", "sandwich", "rising", "same_shape", "same_rarity", "different_colors"]:
		out.append({"t": t})
	for s in 4:
		for c in 5:
			out.append({"t": "exact", "shape": s, "color": c})
	out.append({"t": "doubles", "n": 2})
	out.append({"t": "doubles", "n": 3})   # (user, 2026-12-19) straight slots: 3 doubles
	# New kinds (user, 2026-12-19): more variety for late stages.
	for t in ["falling", "color_sandwich"]:   # rainbow_order removed (user, 2026-12-20)
		out.append({"t": t})
	for c in 4:
		out.append({"t": "no_color", "value": c})
	for s in 4:
		out.append({"t": "no_shape", "value": s})
	for n in range(1, 4):
		for s in 4:
			out.append({"t": "exactly", "kind": "shape", "value": s, "n": n})
		for c in 4:
			out.append({"t": "exactly", "kind": "color", "value": c, "n": n})
		for r in 5:   # (user, 2026-12-21) exactly n parts of exactly that rarity; mythic is the top, so "mythic+" says it
			out.append({"t": "exactly", "kind": "rarity", "value": r, "n": n})
	# Rarity kinds (user, 2026-12-21: every variation): mixes, a ceiling at a spot, a ceiling.
	for lo in range(1, 5):
		for hi in range(lo + 1, 6):
			for needs in [[hi, lo], [hi, hi, lo], [hi, lo, lo]]:
				out.append({"t": "rarity_mix", "needs": needs})
			for top in range(hi + 1, 6):
				out.append({"t": "rarity_mix", "needs": [top, hi, lo]})
	for pos in 3:
		for r in 4:
			out.append({"t": "rarity_max_at", "pos": pos, "max": r})
	for r in 5:
		out.append({"t": "rarity_max", "value": r})
	return out


## Pairs that read badly or overlap: two conditions on the same thing at the same place.
func _clash(a: Dictionary, b: Dictionary) -> bool:
	if a.t in ["rarity_at", "rarity_max_at"] and b.t in ["rarity_at", "rarity_max_at"] and a.pos == b.pos:
		return true
	if a.t == b.t and a.get("pos", -9) == b.get("pos", -9) and a.t != "count":
		return true
	if a.t in ["count", "exactly", "no_color", "no_shape"] and b.t in ["count", "exactly", "no_color", "no_shape"] and _cond_kind(a) == _cond_kind(b):
		return true
	if a.t in ["double", "doubles"] and b.t in ["double", "doubles"]:
		return true
	if a.t == "exact" and b.t == "exact":
		return true
	return false


func _cond_kind(c: Dictionary) -> String:
	match c.t:
		"no_color": return "color"
		"no_shape": return "shape"
	return c.kind
