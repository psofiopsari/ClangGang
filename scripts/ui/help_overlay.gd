class_name HelpOverlay
extends Control
## The Help window (user, 2026-12-24): three pictures of the game's own art, each with a short
## caption, then one line about bending your luck and the keys. Esc, Close or a click outside
## shuts it.

const CARD := Rect2(300, 144, 1320, 792)
const WIN := Vector2(384, 336)
const FS := 32
const LINE := 32
const LUCK := ["Bad luck? Move them around, save one on the bench,", "drink something, buy something weird. There's always a way."]
const KEYS := "Space forge    H hall of fame    L lost and found    M mute    F11 fullscreen"
const ARROW := preload("res://art/ui/help_arrow.png")   # the user's, 15x8

var _pics: Control


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = size
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			visible = false)
	add_child(dim)
	var card := Panel.new()
	card.position = CARD.position
	card.size = CARD.size
	card.add_theme_stylebox_override("panel", Ui.frame_style(0))
	add_child(card)
	for i in 3:
		var sky := SkyWindow.new()
		sky.show_behind_parent = false
		sky.position = _win(i).position + Vector2(3, 3)
		sky.size = WIN - Vector2(6, 6)
		card.add_child(sky)
	_pics = Control.new()
	_pics.size = CARD.size
	_pics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pics.draw.connect(_draw_pics)
	card.add_child(_pics)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close.add_theme_font_size_override("font_size", FS)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		close.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	close.add_theme_color_override("font_color", Cfg.MUTED)
	for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		close.add_theme_color_override(c, Cfg.TEXT)
	close.size = Vector2(120, 48)
	close.position = Vector2(CARD.size.x - 48 - close.size.x, 39)
	close.pressed.connect(func() -> void: visible = false)
	card.add_child(close)
	# The playable tutorial again; the run waits.
	var play := close.duplicate(0) as Button
	play.text = "Play the tutorial"
	play.size = Vector2(300, 48)
	play.position = Vector2(close.position.x - 48 - play.size.x, close.position.y)
	play.pressed.connect(func() -> void:
		Game.start_demo()
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	card.add_child(play)


## Window `i` (0-2), in the card's own coordinates.
func _win(i: int) -> Rect2:
	return Rect2(Vector2(48 + i * 420, 126), WIN)


static func captions() -> Array:
	return [["Strike forge.", "Get three shapes."],
		["Fits a slot? Drop it in.", "Fill the pyramid before", "your forges run out."],
		["Hate one of them?", "Strike it again.", "The first %d are free." % Cfg.FREE_CHARGES]]


func _draw_pics() -> void:
	var font := ThemeDB.fallback_font
	_pics.draw_string(font, Vector2(50, 78), "FIRST DAY?", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Cfg.GOLD)
	for i in 3:
		_pics.draw_style_box(HallSlot.window_frame(), _win(i))
	var parts := [Part.make(Cfg.Shape.CIRCLE, Cfg.Col.YELLOW, 0), Part.make(Cfg.Shape.CIRCLE, Cfg.Col.GREEN, 0), Part.make(Cfg.Shape.SQUARE, Cfg.Col.RED, 1)]
	_draw_forge(_win(0), parts)
	_draw_slot(_win(1), parts)
	_draw_strike(_win(2), parts[2])
	var caps := captions()
	for i in 3:
		for k in caps[i].size():
			Ui.text_px(_pics, _win(i).get_center().x, _win(i).end.y + 44 + k * LINE, caps[i][k], FS, Cfg.TEXT)
	var mid := CARD.size.x * 0.5
	for k in LUCK.size():
		Ui.text_px(_pics, mid, 642 + k * LINE, LUCK[k], FS, Cfg.GOLD)
	Ui.text_px(_pics, mid, CARD.size.y - 42, KEYS, FS, Color(Cfg.MUTED, 0.6))


## 1: a new forge and the hammer.
func _draw_forge(w: Rect2, parts: Array) -> void:
	for i in 3:
		PartDraw.draw_part(_pics, Rect2(w.position + Vector2(78, 18 + i * 102), Vector2(96, 96)), parts[i])
	_draw_hammer("rest", w.position + Vector2(286, 262))


## 2: a slot of the pyramid that the forge fits (green, like in the game).
func _draw_slot(w: Rect2, parts: Array) -> void:
	var font := ThemeDB.fallback_font
	var at := Vector2(w.get_center().x - 96, w.position.y + 15)
	var glow := Ui.glow_of(ShelfSlot.BOX_ART, Color(0.55, 0.95, 0.55), 4)
	_pics.draw_texture_rect(glow, Rect2(at - Vector2(12, 12), glow.get_size() * Ui.ART_SCALE), false, Color(1, 1, 1, 0.55))
	var box := Ui.art(ShelfSlot.BOX_ART + "_green")
	_pics.draw_texture_rect(box, Rect2(at, box.get_size() * Ui.ART_SCALE), false)
	# The dash and the first letter exactly where a real slot has them (measured).
	_pics.draw_rect(Rect2(at + Vector2(15, 68), ShelfSlot.DASH), Cfg.TEXT)
	_pics.draw_string(font, at + Vector2(30, 76), "2 circles", HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Cfg.TEXT)
	var pane := ShelfSlot.WINDOW
	PartDraw.draw_totem(_pics, Rect2(at.x + pane.get_center().x - 22, at.y + pane.position.y + 3, 44, 132), parts)


## 3: a strike turns one shape into another.
func _draw_strike(w: Rect2, before: Part) -> void:
	var y := 180.0
	PartDraw.draw_part(_pics, Rect2(w.position + Vector2(54, y), Vector2(96, 96)), before)
	PartDraw.draw_part(_pics, Rect2(w.position + Vector2(240, y), Vector2(96, 96)), Part.make(Cfg.Shape.STAR, Cfg.Col.BLUE, 2))
	# The arrow sits halfway between the two shapes.
	_pics.draw_texture_rect(ARROW, Rect2(w.position + Vector2(171, y + 36), ARROW.get_size() * Ui.ART_SCALE), false)
	_draw_hammer("flat", w.position + Vector2(243, y - 30))


## The player's own hammer, by its pivot.
func _draw_hammer(frame: String, pivot: Vector2) -> void:
	var t := ForgeHammer.frame(frame)
	if t != null:
		_pics.draw_texture_rect(t, Rect2(pivot - ForgeHammer.PIV * Ui.ART_SCALE, t.get_size() * Ui.ART_SCALE), false)


func open() -> void:
	visible = true
	_pics.queue_redraw()


func _input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		visible = false
		get_viewport().set_input_as_handled()
