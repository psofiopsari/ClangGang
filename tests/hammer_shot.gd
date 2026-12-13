extends SceneTree
## Screenshots of the hammer at a few moments of the swing: -- --shot=<abs dir>
func _initialize() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			dir = a.substr(7)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 20:
		await process_frame
	var hammers := current_scene.find_children("*", "ForgeHammer", true, false)
	var h: Variant = hammers[0]
	h.set_process(false)
	for t in [0.5, 0.03, 0.08]:
		h._t = t
		h.queue_redraw()
		await process_frame
		await process_frame
		var img := root.get_texture().get_image()
		img.get_region(Rect2i(1080, 500, 220, 260)).save_png(dir + "/ham_%d.png" % int(t * 100))
	print("saved")
	quit()
