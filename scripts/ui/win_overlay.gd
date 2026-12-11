class_name WinOverlay
extends Control
## Every slot filled: forges, time, Play again.

var _stats: Label


func _init() -> void:
	size = Vector2(1920, 1080)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.size = size
	add_child(dim)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	v.position = Vector2(560, 330)
	v.size = Vector2(800, 420)
	add_child(v)
	var t := Main.label("The forge is mastered!", 64, Cfg.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_stats = Main.label("", 30, Cfg.TEXT)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_stats)
	var b := Button.new()
	b.text = "Play again"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 80)
	b.add_theme_font_size_override("font_size", 32)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		visible = false
		Game.new_run())
	v.add_child(b)
	Game.changed.connect(func() -> void:
		if not Game.is_won:
			visible = false)
	Game.won.connect(func() -> void:
		_stats.text = "All %d stages cleared\n%d forges in %s\nSeed %d" % [Stages.COUNT, Game.forges, Main.clock(Game.elapsed), Game.seed_value]
		visible = true)
