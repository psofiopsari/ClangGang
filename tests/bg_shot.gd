extends SceneTree
## Screenshots of both backgrounds: -- --shot=<abs dir>
func _initialize() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			dir = a.substr(7)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 20:
		await process_frame
	var main := current_scene
	for m in 2:
		(main._bg.material as ShaderMaterial).set_shader_parameter("mode", m)
		load("res://scripts/ui/ui.gd").bg_mode = m
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/bg%d.png" % m)
	print("saved")
	quit()
