extends SceneTree
## A screenshot of the shop: -s res://tests/shop_shot.gd -- --shot=C:/abs/path.png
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
	G.new_run(920205)
	G.gold = 140
	G.open_shop()
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved")
	quit()
