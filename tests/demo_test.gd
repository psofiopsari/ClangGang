extends SceneTree
## Plays the tutorial with real mouse events and checks that the real run and its save are untouched.
##   Godot --headless --path . -s res://tests/demo_test.gd
## With a window and `-- --shots` it also saves a picture of every step in user://
var ok := true
var G
var main
var d
var shots := false
var last := Vector2.ZERO
func _initialize(): go.call_deferred()
func ck(n: String, c: bool): 
	print(("  ok   " if c else "  FAIL ") + n)
	ok = ok and c
func wait(s: float): await create_timer(s).timeout
func ev(p: Vector2, down, btn := true):
	var e
	if btn:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = 1 if down else 0
	else:
		e = InputEventMouseMotion.new()
		e.relative = p - last
		e.button_mask = 1 if down else 0
	last = p
	e.position = p
	e.global_position = p
	root.push_input(e, true)
	await process_frame
func click(p: Vector2):
	await ev(p, false, false)
	await ev(p, true)
	await ev(p, false)
func drag(a: Vector2, b: Vector2):
	await ev(a, false, false)
	await ev(a, true)
	for k in 6: await ev(a.lerp(b, (k + 1) / 6.0), true, false)
	await ev(b, true, false)
	await ev(b, false)
	await process_frame
func shot(n: String):
	await wait(0.4)
	if shots:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://demo_%s.png" % n)
## The totem in short: shape (Circle, sQuare, Triangle, Star) and colour, and the free strikes left.
func looks(want: String, free: int) -> bool:
	return " ".join(G.anvil.map(func(p): return "CQTS"[p.shape] + "RBGY"[p.color])) == want and G.charges == free
func aim(i: int) -> Vector2: return at(d.aims()[i])
func at(r: Rect2) -> Vector2: return r.get_center()
func until(s: int):
	for i in 400:
		if d.step == s and d._wait <= 0.0: return
		await process_frame
	ck("reached step %d (at %d)" % [s, d.step], false)
func go():
	shots = "--shots" in OS.get_cmdline_user_args()
	G = root.get_node("Game")
	load("res://scripts/hall.gd").enabled = false
	G.save_records = false
	G.odds_in_background = false
	G.new_run(5)
	G.gain_relic(&"beach_ball")
	G.cooldown_left = 0.0
	G.forge()
	G.gold = 123
	var run: Dictionary = RunSave.grab(G)
	G.start_demo()
	ck("no relics or their rules in the tutorial", G.relics.is_empty() and not Part.rainbow_wild)
	change_scene_to_file("res://scenes/main.tscn")
	await wait(0.6)
	main = current_scene
	for c in main.get_children():
		if isdemo(c): d = c
	ck("it opens", d != null)
	await until(0); await shot("00")
	ck("three slots", G.shelf.size() == 3)
	ck("forge is off", not G.try_forge())
	await click(d._button.get_global_rect().get_center())
	await until(1); await shot("01")
	await click(aim(0))
	await until(2); await shot("02")
	await click(at(main._anvil_tiles[1].get_global_rect()))
	ck("no striking before the lesson says so", G.anvil[1].color == Cfg.Col.BLUE and G.charges == 2)
	await click(d._button.get_global_rect().get_center())
	await until(3); await shot("03")
	await click(at(main._anvil_tiles[0].get_global_rect()))
	ck("only the framed part can be struck", G.charges == 2)
	await click(aim(0))
	await until(4); await shot("04")
	ck("a red star, one strike used", looks("CR SR TG", 1))
	await click(at(main._shelf_slots[2].get_global_rect()))
	await click(aim(0))
	await until(5); await shot("05")
	ck("slot 1 filled", G.shelf[1].totem != null)
	await click(aim(0))
	await until(6); await shot("06")
	await drag(aim(0), at(main._anvil_tiles[2].get_global_rect()))
	ck("only the framed spot takes it", looks("CB SY QG", 2))
	await drag(aim(0), aim(1))
	await until(7); await shot("07")
	ck("the star is on top, one strike used", looks("SY CB QG", 1))
	await click(aim(0))
	await until(8); await shot("08")
	ck("slot 2 filled", G.shelf[2].totem != null)
	await click(aim(0))
	await until(9); await shot("09")
	await drag(at(main._anvil_tiles[1].get_global_rect()), aim(1))
	ck("the wrong part stays", G.bench[0] == null)
	await drag(aim(0), at(main._bench.tiles[1].get_global_rect()))
	ck("only the framed bench spot takes it", G.bench[1] == null)
	await drag(aim(0), aim(1))
	await until(10); await shot("10")
	ck("the rare circle is saved", G.bench[0] is Part and G.bench[0].rarity == 2)
	await click(aim(0))
	await until(11); await shot("11")
	await click(aim(0))
	await until(12); await shot("12")
	ck("bad luck: a triangle", looks("CB TY TG", 1))
	await click(aim(0))
	await until(13); await shot("13")
	ck("then a circle, no free strikes left", looks("CB CR TG", 0))
	var g: int = G.gold
	await drag(aim(0), aim(1))
	await until(14); await shot("14")
	ck("the last move costs 5 gold", G.gold == g - 5 and G.slot_fits(0))
	await click(aim(0))
	await until(15); await shot("15")
	ck("all filled, and no stage card", G.shelf.all(func(s): return s.totem != null) and not G.stage_done and G.forges == 4)
	print("  chances ", G.shelf.map(func(s): return snappedf(s.odds, 0.0001)), " gold ", G.gold)
	d._button.pressed.emit()
	await wait(0.4)
	ck("the real run is back exactly", not G.demo and same(run) and G.gold == 123 and G.relics.size() == 1 and Part.rainbow_wild)
	ck("the game screen has no tutorial", not current_scene.get_children().any(func(c): return isdemo(c)))
	await shot("16")
	await saves()
	print("DEMO ", "PASSED" if ok else "FAILED")
	quit()
func isdemo(c) -> bool: return c.get_script() != null and c.get_script().resource_path.ends_with("demo_overlay.gd")
func same(run: Dictionary) -> bool:
	var now: Dictionary = RunSave.grab(G)
	var good := true
	for k in run:
		if not k in ["elapsed", "cooldown_left"] and now[k] != run[k]:
			print("    differs: ", k)
			if k == "shelf": print(run[k][0].keys().filter(func(x): return run[k][0][x] != now[k][0][x]))
			good = false
	return good


## With a profile of its own (a test folder): a new one starts with the tutorial, and a run waiting
## in the save survives a tutorial, also one left with Esc.
func saves():
	var P = load("res://scripts/profiles.gd")
	P.root = "user://test_demo_%d/" % OS.get_process_id()
	P.begin()
	change_scene_to_file("res://scenes/main.tscn")
	await wait(0.3)
	ck("a new profile starts with the tutorial", G.demo and G.shelf.size() == 3)
	G.end_demo()
	change_scene_to_file("res://scenes/main.tscn")
	await wait(0.3)
	ck("only once", not G.demo and G.shelf.size() == 6)
	G.cooldown_left = 0.0
	G.forge()
	G.save_progress()
	var file: String = P.path("run.dat")
	var before := FileAccess.get_md5(file)
	G.start_demo()
	before = FileAccess.get_md5(file)
	change_scene_to_file("res://scenes/main.tscn")
	await wait(0.3)
	G.demo_want = [["forge"]]
	G.forge()
	await wait(0.7)
	G.save_progress()
	ck("the tutorial saves nothing", G.forges == 1 and FileAccess.get_md5(file) == before)
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)
	await wait(0.3)
	ck("Esc leaves it for the menu, the run waits", not G.demo and G.in_menu and G.forges == 1 and G.shelf.size() == 6 and G.anvil.size() == 3)
	G.stop_saving()
	P.current = 0
	for i in [1]:
		for f in DirAccess.get_files_at(P.dir(i)): DirAccess.remove_absolute(P.dir(i) + f)
		DirAccess.remove_absolute(P.dir(i))
	for f in DirAccess.get_files_at(P.root): DirAccess.remove_absolute(P.root + f)
	DirAccess.remove_absolute(P.root + "profiles")
	DirAccess.remove_absolute(P.root)
