extends SceneTree
## A clean screenshot of the main screen (no overlays or tooltips), for checking layout.
## Run without --headless: -s res://tests/clean_shot.gd -- --shot=C:/abs/path.png

func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	var G = root.get_node("Game")
	G.new_run(1234)
	var S := Cfg.Shape
	var C := Cfg.Col
	G.debug_clear_stage()
	G.next_stage()
	for id: StringName in [&"lucky_anvil", &"star_seeker", &"wild_card"]:
		G.gain_relic(id)
	for k in [0, 1]:
		var d: Dictionary = [{"conds": [{"pos": 1, "min": 1, "t": "rarity_at"}, {"color": 2, "pos": 2, "t": "color_at"}], "pristine": true}, {"conds": [{"pos": 0, "shape": 3, "t": "shape_at"}, {"min": 4, "pos": 1, "t": "rarity_at"}]}][k]
		G.shelf[k].def = d
		G.shelf[k].text = ShelfData.text_of(d)
	G.shelf[2].weapon = [Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.TRIANGLE, C.GREEN, 0), Part.make(S.SQUARE, C.RED, 2)]
	G.bench = [Part.make(S.STAR, C.YELLOW, 3), Part.make(S.CIRCLE, C.RED, 5), Part.make(S.SQUARE, C.BLUE, 1)]
	G.bench_changed.emit()
	G.anvil = [null, null, null]
	G.anvil[0] = Part.make(S.TRIANGLE, C.GREEN, Cfg.Rarity.LEGENDARY)
	G.anvil[1] = Part.make(S.WILD, C.BLUE, Cfg.Rarity.EPIC)
	G.anvil[2] = Part.make(S.STAR, C.RED, Cfg.Rarity.MYTHIC)
	G.changed.emit()
	for i in 60:
		await process_frame
	var main := current_scene
	if main.get("_fluke") != null:
		main._fluke.visible = false
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(path)
	# Press the forge button: the hammer mid-swing.
	main._forge_btn.smack()
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_swing.png"))
	print("saved ", path)
	quit()
