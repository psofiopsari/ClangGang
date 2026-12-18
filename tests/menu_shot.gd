extends SceneTree
## A screenshot of the main menu: -s res://tests/menu_shot.gd -- --shot=C:/abs/path.png
func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
	change_scene_to_file("res://scenes/menu.tscn")
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved")
	quit()
