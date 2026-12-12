extends SceneTree
## Writes every synthesised sound to .sfx_preview/<name>.wav for listening.
## Run: --headless --path . -s res://tools/export_sfx.gd

func _initialize() -> void:
	await process_frame
	var sfx = root.get_node("Sfx")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.sfx_preview"))
	var f := FileAccess.open("res://.sfx_preview/.gdignore", FileAccess.WRITE)
	f.close()
	for name in sfx._clips:
		(sfx._clips[name] as AudioStreamWAV).save_to_wav("res://.sfx_preview/%s.wav" % name)
	print("exported %d sounds" % sfx._clips.size())
	quit()
