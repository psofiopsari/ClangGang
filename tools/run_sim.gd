extends SceneTree
## ROBOT PLAYTESTER (user, 2026-12-24): plays whole runs with the real rules and writes one
## line per run. Nothing of yours is touched: no saves, no profiles, no Hall of Fame.
##   Godot --headless --path . -s res://tools/run_sim.gd -- --style=normal --shop=taste
##     --give=0 --runs=20 --from=0 --out=<file> [--log] [--minutes=30] [--taste=<file>]
## --give=N: N random relics at the start (each equally likely). Run again: it carries on.
func _init() -> void:
	_go.call_deferred()
func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return fallback
func _go() -> void:
	await process_frame
	load("res://scripts/hall.gd").set("enabled", false)
	load("res://scripts/profiles.gd").set("root", "user://robot_runs/")
	root.get_node("Game").save_records = false
	var g = load("res://tools/sim/sim_game.gd").new()
	g.save_records = false
	root.add_child(g)
	var bot = load("res://tools/sim/robot.gd").new()
	bot.g = g
	bot.style_name = _arg("style", "normal")
	bot.style = bot.STYLES[bot.style_name]
	bot.shop_mode = _arg("shop", "taste")
	var tf := _arg("taste", "res://tools/sim/taste.json")
	if FileAccess.file_exists(tf):
		bot.taste = JSON.parse_string(FileAccess.get_file_as_string(tf))
	if "--log" in OS.get_cmdline_user_args():
		bot.say = func(s: String) -> void: print(s)
	var out := _arg("out", "")
	var done := 0
	if out != "" and FileAccess.file_exists(out):
		done = FileAccess.get_file_as_string(out).split("\n", false).size()
	var give := int(_arg("give", "0"))
	var from := int(_arg("from", "0"))
	var stop := Time.get_ticks_msec() + int(float(_arg("minutes", "600")) * 60000.0)
	for i in range(done, int(_arg("runs", "1"))):
		if Time.get_ticks_msec() > stop:
			break
		var seed_v := from + i
		var r := RandomNumberGenerator.new()
		r.seed = hash("given:%d" % seed_v)
		var ids: Array = Cfg.RELICS.map(func(x: Dictionary) -> StringName: return x.id)
		var given: Array = []
		for k in give:
			given.append(ids.pop_at(r.randi_range(0, ids.size() - 1)))
		var t := Time.get_ticks_msec()
		var rec: Dictionary = bot.play_run(seed_v, given)
		rec.ms = Time.get_ticks_msec() - t
		if out != "":
			var f := FileAccess.open(out, FileAccess.READ_WRITE if FileAccess.file_exists(out) else FileAccess.WRITE)
			f.seek_end()
			f.store_line(JSON.stringify(rec))
			f.close()
		print("run %d %s: %s stage %d, %d slots, %d forges, gold %d, relics %d, refused %d, %.1f s" % [seed_v, bot.style_name, "WON" if rec.won else "lost", rec.stage, rec.filled, rec.forges, rec.gold, rec.relics.size(), rec.refused, rec.ms / 1000.0])
		await process_frame
	quit()
