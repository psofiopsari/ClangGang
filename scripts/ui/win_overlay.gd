class_name WinOverlay
extends Control
## The run is won (or lost: out of forges): the total forges as the score (fewer is
## better), the best so far, each stage against its forge limit, the time, and Play again. The run is saved by
## Game.save_run() (user://forge_runs.json) for leaderboards later.

var _card: Panel
var _forges: Label
var _best: Label
var _rows: GridContainer
var _foot: Label
var _t := 0.0
var _title: Label
var _sub: Label
var _caption: Label


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.size = size
	add_child(dim)
	_card = Panel.new()
	_card.size = Vector2(960, 900)   # wide enough for the title and the first-win line (user, 2026-12-20)
	_card.position = (size - _card.size) * 0.5
	_card.pivot_offset = _card.size * 0.5
	_card.add_theme_stylebox_override("panel", Ui.frame_style(30))
	add_child(_card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.position = Vector2(40, 0)
	v.size = _card.size - Vector2(80, 0)
	_card.add_child(v)
	_title = _centred(Main.label("", 48, Cfg.GOLD))
	v.add_child(_title)
	_sub = _centred(Main.label("", 20, Cfg.MUTED))
	v.add_child(_sub)
	_forges = _centred(Main.label("", 110, Cfg.TEXT))
	v.add_child(_forges)
	_caption = _centred(Main.label("", 18, Cfg.MUTED))
	v.add_child(_caption)
	_best = _centred(Main.label("", 26, Cfg.GOLD))
	v.add_child(_best)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	_rows = GridContainer.new()
	_rows.columns = 4
	_rows.add_theme_constant_override("h_separation", 40)
	_rows.add_theme_constant_override("v_separation", 4)
	_rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_rows)
	_foot = _centred(Main.label("", 18, Cfg.MUTED))
	v.add_child(_foot)
	var b := Button.new()
	b.text = "Play again   (Enter)"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(340, 76)
	b.add_theme_font_size_override("font_size", Ui.fs(28))
	b.add_theme_color_override("font_color", Color("241504"))
	b.add_theme_color_override("font_hover_color", Color("241504"))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Ui.chunky_button(b, Cfg.GOLD, Color("8a6414"), 12)
	b.pressed.connect(_again)
	v.add_child(b)
	Game.changed.connect(func() -> void:
		if not Game.is_won and not Game.lost:
			visible = false)
	Game.won.connect(_show)
	Game.run_lost.connect(_show)


func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _again() -> void:
	visible = false
	Game.new_run()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_again()


func _show() -> void:
	var rec: Dictionary = Game.last_record if Game.is_won else {}
	_forges.text = str(Game.forges)
	if Game.lost:
		_title.text = "The forge goes cold"
		_title.add_theme_color_override("font_color", Cfg.BAD)
		_sub.text = "Out of forges on stage %d of %d, %d of %d slots filled" % [Game.stage, Stages.COUNT, Game.filled_count(), Game.shelf.size()]
		_caption.text = "FORGES  -  a lost run is not recorded"
	else:
		_title.text = "The forge is mastered!"
		_title.add_theme_color_override("font_color", Cfg.GOLD)
		_sub.text = "All %d stages cleared" % Stages.COUNT
		_caption.text = "FORGES  -  fewer is better"
	var best_before: int = rec.get("best_before", 0)
	if Game.lost:
		_best.text = ""
	elif rec.get("new_best", false) and best_before > 0:
		_best.text = "New best!  (was %d)" % best_before
	elif rec.get("new_best", false):
		_best.text = "Your first win: this is the score to beat."
	else:
		_best.text = "Best: %d forges" % best_before
	_best.add_theme_color_override("font_color", Cfg.GOLD if rec.get("new_best", false) else Cfg.MUTED)
	for c in _rows.get_children():
		c.queue_free()
	for h in ["Stage", "Forges", "Limit", "Bonus"]:
		_rows.add_child(Main.label(h, 16, Cfg.MUTED))
	for s: Dictionary in Game.stage_log:
		var under: bool = s.forges < s.get("limit", 0)
		_rows.add_child(Main.label(str(s.stage), 20, Cfg.TEXT))
		_rows.add_child(Main.label(str(s.forges), 20, Cfg.GOOD if under else Cfg.BAD))
		_rows.add_child(Main.label(str(s.get("limit", 0)), 20, Cfg.MUTED))
		_rows.add_child(Main.label("+%d" % s.bonus if s.bonus > 0 else "-", 20, Cfg.GOLD if s.bonus > 0 else Cfg.MUTED))
	_foot.text = "Time %s  -  Run #%d" % [Main.clock(Game.elapsed), Game.seed_value]
	visible = true
	_t = 0.0
	if Game.is_won:
		Burst.spawn(self, size * 0.5 + Vector2(0, -260), Cfg.GOLD, 70, 1.4)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var k := clampf(_t / 0.3, 0.0, 1.0)
	var s := lerpf(0.85, 1.0, 1.0 - pow(1.0 - k, 3.0))
	_card.scale = Vector2(s, s)
	modulate.a = k
