class_name WinOverlay
extends Control
## The end of a run, won or lost (user, 2026-12-27): on the open sky, no box. The title, the run's
## numbers, what earned points, the score (higher is better), Play again and Main menu.
## Every run is saved by Game.save_run() (user://forge_runs.json).

const FADE := 0.3
const MID := 960.0
const LEFT := 640.0      # the names
const NUMBERS := 1070.0  # the numbers end here
const POINTS := 1280.0   # the points end here
const ROWS_Y := 330.0
const ROW_H := 48.0
const GROUP_GAP := 24.0
const BUTTON_Y := 950.0

var play_again: Label
var main_menu: Label
var _t := 0.0


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var sky := SkyWindow.new()
	sky.size = size
	add_child(sky)
	play_again = _word("Play again", MID - 180, _again)
	main_menu = _word("Main menu", MID + 180, _to_menu)
	Game.changed.connect(func() -> void:
		if not Game.is_won and not Game.lost:
			visible = false)
	Game.won.connect(_show)
	Game.run_lost.connect(_show)


## A clickable word, like the main menu's.
func _word(text: String, x: float, on_click: Callable) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 48)
	l.size = Vector2(280, 64)
	l.position = Vector2(x - 140, BUTTON_Y)
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	l.mouse_entered.connect(func() -> void: l.add_theme_color_override("font_color", _gold()))
	l.mouse_exited.connect(func() -> void: l.add_theme_color_override("font_color", _text()))
	l.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			on_click.call())
	add_child(l)
	return l


func _text() -> Color:
	return Ui.on_sky(Color("f4e8c8"), Cfg.DAY_TEXT)


func _soft() -> Color:
	return Ui.on_sky(Color("a79fc0"), Color(Cfg.DAY_TEXT, 0.75))


func _gold() -> Color:
	return Ui.on_sky(Cfg.GOLD, Cfg.DAY_GOLD)


func _again() -> void:
	visible = false
	Game.new_run()


## The run is over, so the menu offers Start Game on a fresh one.
func _to_menu() -> void:
	Game.new_run()
	Game.in_menu = true
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.pressed or e.echo:
		return
	match (e as InputEventKey).keycode:
		KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			_again()
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_to_menu()


func _show() -> void:
	for l: Label in [play_again, main_menu]:
		l.add_theme_color_override("font_color", _text())
	visible = true
	_t = 0.0
	modulate.a = 0.0
	queue_redraw()
	if Game.is_won:
		Burst.spawn(self, Vector2(MID, 170), Cfg.GOLD, 70, 1.4)


## The lines: [name, number, points] ([] = a gap).
func rows() -> Array:
	return [["Time", Main.clock(Game.elapsed), ""], ["Forges", str(Game.forges), ""],
		["Strikes", str(Game.strikes_run), ""], ["Gold earned", str(Game.gold_earned), ""], [],
		["Your totems", "", "+%d" % Game.totem_points],
		["Forges left", str(Game.spare_forges), "+%d" % (Game.spare_forges * Cfg.SCORE_FORGE)]]


func best_line() -> String:
	var before := int(Game.last_record.get("best_before", 0))
	if Game.last_record.get("new_best", false):
		return "New best! It was %d" % before if before > 0 else "New best!"
	return "Best: %d" % before if before > 0 else ""


func _draw() -> void:
	var f := get_theme_default_font()
	_mid(f, "YOU WON" if Game.is_won else "YOU LOST", 200, 128, _text())
	if not Game.is_won:
		_mid(f, "Stage %d of %d" % [Game.stage, Stages.COUNT], 256, 48, _soft())
	var y := ROWS_Y
	for r: Array in rows():
		if r.is_empty():
			y += GROUP_GAP
			continue
		draw_string(f, Vector2(LEFT, y), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, _soft())
		_ends(f, r[1], NUMBERS, y, _text())
		_ends(f, r[2], POINTS, y, _gold())
		y += ROW_H
	_mid(f, "SCORE", 740, 32, _soft())
	_mid(f, str(Game.score()), 838, 128, _gold())
	_mid(f, best_line(), 892, 32, _gold() if Game.last_record.get("new_best", false) else _soft())


func _mid(f: Font, t: String, y: float, fs: int, col: Color) -> void:
	draw_string(f, Vector2(roundf(MID - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0), y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _ends(f: Font, t: String, x: float, y: float, col: Color) -> void:
	draw_string(f, Vector2(x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, col)


func _process(delta: float) -> void:
	if visible and modulate.a < 1.0:
		_t += delta
		modulate.a = clampf(_t / FADE, 0.0, 1.0)
