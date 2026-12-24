extends SceneTree
## Works out the exact odds again for the slots of data/slot_pool.json that use the given rule
## kinds, after such a rule changed (a full build_pool takes over an hour). In parts, then joined:
##   Godot --headless --path . -s res://tools/redo_pool.gd -- --kinds=different_colors,different_shapes --part=0/4
##   Godot --headless --path . -s res://tools/redo_pool.gd -- --join=0,1,2,3   (a part that takes too long: 3/4 = 3/16 + 7/16 + 11/16 + 15/16)
const POOL := "res://data/slot_pool.json"
const PART := "user://pool_redo_%d.json"


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var kinds: PackedStringArray = []
	var part := 0
	var parts := 1
	var join: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds = a.substr(8).split(",")
		elif a.begins_with("--part="):
			part = int(a.substr(7).get_slice("/", 0))
			parts = int(a.substr(7).get_slice("/", 1))
		elif a.begins_with("--join="):
			join = a.substr(7).split(",")
	var pool: Array = JSON.parse_string(FileAccess.get_file_as_string(POOL))
	if not join.is_empty():
		var n := 0
		for k in join:
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PART % int(k)))
			for i: String in d:
				var e: Dictionary = pool[int(i)]
				if JSON.stringify(e.conds) != JSON.stringify(d[i].conds):
					push_error("part %s doesn't belong to this pool" % k)
					quit(1)
					return
				e.odds = d[i].odds
				n += 1
		pool.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.odds > y.odds)
		var out := FileAccess.open(POOL, FileAccess.WRITE)
		out.store_string(JSON.stringify(pool, "\t"))
		out.close()
		print("joined %d slots of %d" % [n, pool.size()])
		quit()
		return
	var m := Roller.default_mods()
	var outcomes := Odds.part_outcomes(m)
	var done := {}
	var seen := -1
	for i in pool.size():
		var conds: Array = pool[i].conds
		if not conds.any(func(c: Dictionary) -> bool: return kinds.has(c.t)):
			continue
		seen += 1
		if seen % parts == part:
			done[str(i)] = {"conds": conds, "odds": Odds.slot_odds(conds, m, outcomes), "old": pool[i].odds}
	var f := FileAccess.open(PART % part, FileAccess.WRITE)
	f.store_string(JSON.stringify(done))
	f.close()
	print("part %d: %d slots in %.0f s" % [part, done.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	quit()
