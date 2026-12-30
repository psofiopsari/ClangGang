class_name DemoOverlay
extends Control
## The playable tutorial (user, 2026-12-30): the real game screen with one slot and fixed rolls. Each
## step says one short thing beside what it is about, everything else is dimmed, and only the right
## move works (Game.demo_want). It opens by itself the first time a profile plays, and again from
## Settings or the Help window. No shop, relics, potions or Pristine.

const FS := 32
const SHADE := Color(0, 0, 0, 0.62)
const BLANK := Color("060408")   # the dimmed panel colour
const PAD := 30
const CARD_W := 600.0
const CARD_X := 1260.0          # beside the anvil, over the dimmed right panel
const SKIP := Rect2(1740, 992, 132, 48)
const GHOST_TIME := 1.5         # s for the ghost part to go from where you drag to where you drop

## One step: what it says, the only moves that work, and when it is done (checked after every change).
## "from" and "to" are the framed spots; "wait" is the pause before it shows (the roll is still spinning).
enum { GOAL, FORGE, SAVE, AGAIN, STRIKE, BACK, MOVE, FILL, END }

var main: Main
var step := -1
var _wait := 0.3
var _card: Panel
var _text: Label
var _button: Button
var _skip: Button
var _t := 0.0
var _ghost: Control      # the faint copy that shows a drag
var _ghost_part: Part


static func pyramids() -> Array:
	var slot := {"conds": [{"t": "shape_at", "pos": 0, "shape": Cfg.Shape.STAR}, {"t": "count", "kind": "shape", "value": Cfg.Shape.CIRCLE, "n": 2}], "odds": 0.005}
	var out: Array = []
	for i in Stages.COUNT:
		out.append([slot])
	return out


## The fixed rolls: two totems and what the strike makes.
static func deal() -> void:
	Game.demo_rolls = [
		[Part.make(Cfg.Shape.SQUARE, Cfg.Col.RED, 0), Part.make(Cfg.Shape.STAR, Cfg.Col.YELLOW, 1), Part.make(Cfg.Shape.TRIANGLE, Cfg.Col.GREEN, 0)],
		[Part.make(Cfg.Shape.CIRCLE, Cfg.Col.BLUE, 0), Part.make(Cfg.Shape.SQUARE, Cfg.Col.GREEN, 0), Part.make(Cfg.Shape.TRIANGLE, Cfg.Col.RED, 0)]]
	Game.demo_part = Part.make(Cfg.Shape.CIRCLE, Cfg.Col.RED, 0)


func _init() -> void:
	size = Main.SCREEN
	_ghost = Control.new()
	_ghost.size = Vector2(96, 96)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.modulate.a = 0.55
	_ghost.draw.connect(func() -> void:
		if _ghost_part != null:
			PartDraw.draw_part(_ghost, Rect2(Vector2.ZERO, _ghost.size), _ghost_part, false, 1.0, false))
	add_child(_ghost)
	_card = Panel.new()
	_card.add_theme_stylebox_override("panel", Ui.frame_style(0))
	_card.visible = false
	add_child(_card)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", FS)
	_text.add_theme_color_override("font_color", Cfg.TEXT)
	_text.position = Vector2(PAD, PAD - 6)
	_card.add_child(_text)
	_button = _word("", Cfg.GOLD, Color.WHITE)
	_button.pressed.connect(_on_button)
	_card.add_child(_button)
	var skip := _word("Skip", Cfg.TEXT, Cfg.GOLD)
	skip.position = SKIP.position
	skip.size = SKIP.size
	skip.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip.pressed.connect(_leave)
	add_child(skip)
	_skip = skip


## Plain words you can click, like the Help window's Close.
static func _word(text: String, col: Color, hover: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", FS)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", col)
	for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, hover)
	return b


func says(s: int) -> String:
	match s:
		GOAL: return "This is a slot. It wants a star on top and 2 circles."
		FORGE: return "Press Forge to get three shapes."
		SAVE: return "You need that star! Drag it to the bench to save it."
		AGAIN: return "Forge again. The shapes on the anvil get sold for gold."
		STRIKE: return "One circle. Click the square to strike it: that changes just this shape."
		BACK: return "Two circles! Now drag your star onto the triangle."
		MOVE: return "The star goes on top. Drag it there.\n\nYou get %d free strikes with every forge, and moving a shape uses one too. This move costs %d gold." % [Cfg.FREE_CHARGES, Game.gold_strike_cost()]
		FILL: return "It fits! Click the slot to fill it."
		END: return "That's it!\n\nIn a real run every forge and every strike is pure luck.\n\nFill the whole pyramid before your forges run out."
	return ""


## The moves that work in a step.
func _moves(s: int) -> Array:
	match s:
		FORGE, AGAIN: return [["forge"]]
		SAVE: return [["to_bench", 1]]
		STRIKE: return [["strike", 1]]
		BACK: return [["to_anvil", 2]]
		MOVE: return [["swap", 0, 2]]
		FILL: return [["fill"]]
	return []


func _done() -> bool:
	match step:
		FORGE: return Game.forges == 1
		SAVE: return _star_at() >= 0
		AGAIN: return Game.forges == 2
		STRIKE: return Game.anvil[1].shape == Cfg.Shape.CIRCLE
		BACK: return Game.anvil[2].shape == Cfg.Shape.STAR
		MOVE: return Game.anvil[0].shape == Cfg.Shape.STAR
		FILL: return Game.shelf[0].totem != null
	return false


## The bench slot the star is in, -1 = none.
func _star_at() -> int:
	for b in Game.bench.size():
		if Game.bench[b] is Part:
			return b
	return -1


## The framed spots of a step: one to press, or two to drag between.
func aims() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if step < 0 or _wait > 0.0:
		return out
	match step:
		GOAL, FILL:
			out.append(main._shelf_slots[0].get_global_rect())
		FORGE, AGAIN:
			out.append(main._forge_btn.get_global_rect())
		SAVE:
			out.append(_tile(main._anvil_tiles[1]))
			out.append(_bench_tile(0))
		STRIKE:
			out.append(_tile(main._anvil_tiles[1]))
		BACK:
			out.append(_bench_tile(maxi(0, _star_at())))
			out.append(_tile(main._anvil_tiles[2]))
		MOVE:
			out.append(_tile(main._anvil_tiles[2]))
			out.append(_tile(main._anvil_tiles[0]))
	return out


func _tile(t: PartTile) -> Rect2:
	return t.get_global_rect().grow(6)


func _bench_tile(b: int) -> Rect2:
	var r := main._bench.tiles[b].get_global_rect()
	return r.grow((BenchRow.BORDER_PX - r.size.x) * 0.5)


## What stays bright: the framed spots, the slot (its wish is the goal) and the anvil once it has shapes.
func _bright() -> Array[Rect2]:
	var out := aims()
	if step >= GOAL:
		out.append(main._shelf_slots[0].get_global_rect())
	if step >= FORGE and step < END and Game.has_totem():
		out.append(main._anvil_panel.get_global_rect())
	if step == MOVE:
		out.append(main._meter.get_global_rect().grow_individual(6, 0, 6, -8))
	return out


## The mouse reaches the game only through the bright spots.
func _has_point(p: Vector2) -> bool:
	if SKIP.has_point(p) or _card.visible and _card.get_rect().has_point(p):
		return true
	for r in _bright():
		if r.has_point(p):
			return false
	return true


func _process(d: float) -> void:
	_t += d
	if _wait > 0.0:
		_wait -= d
		if _wait <= 0.0:
			_show()
	elif _done():
		_next()
	queue_redraw()


func _next() -> void:
	# After a forge or a strike the shape is still spinning: let it land first.
	_wait = {FORGE: 1.1, AGAIN: 1.1, STRIKE: 0.7, FILL: 0.9}.get(step, 0.25)
	if Settings.speed == 0:
		_wait = minf(_wait, 0.4)
	step += 1
	Game.demo_want = []
	_card.visible = false


func _show() -> void:
	step = maxi(step, GOAL)
	Game.demo_want = _moves(step)
	_t = 0.0
	_text.text = says(step)
	_button.text = {GOAL: "OK", END: "Play"}.get(step, "")
	_button.visible = _button.text != ""
	var w := CARD_W
	_text.size = Vector2(w - PAD * 2, 0)
	var font := _text.get_theme_font("font")
	var h := roundf(font.get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, w - PAD * 2, FS).y) + PAD * 2 - 6
	_text.size.y = h - PAD * 2 + 12
	if _button.visible:
		_button.size = Vector2(120, 44)
		_button.position = Vector2(roundf((w - 120) * 0.5), h - 8)
		h += 54
	_card.size = Vector2(w, h)
	_card.position = _card_at(h)
	_card.visible = true
	_skip.visible = step != END


## Beside what the step is about.
func _card_at(h: float) -> Vector2:
	match step:
		GOAL, FILL:
			return Vector2(Main.LEFT.position.x + 36, main._shelf_slots[0].get_global_rect().end.y + 30)
		END:
			return ((Main.SCREEN - Vector2(CARD_W, h)) * 0.5).round()
	var r := aims()[0]
	return Vector2(CARD_X, clampf(roundf(r.get_center().y - h * 0.5), 24, 960 - h))


func _on_button() -> void:
	if step == GOAL:
		_next()
	else:
		_leave()


## Back to the real run (the one that was waiting, or a new one).
func _leave() -> void:
	Game.end_demo()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _draw() -> void:
	var holes := _bright()
	# The shade, cut into a grid by the edges of the bright spots.
	var xs: Array[float] = [0.0, size.x]
	var ys: Array[float] = [0.0, size.y]
	for r in holes:
		xs.append_array([r.position.x, r.end.x])
		ys.append_array([r.position.y, r.end.y])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		for k in ys.size() - 1:
			var cell := Rect2(xs[i], ys[k], xs[i + 1] - xs[i], ys[k + 1] - ys[k])
			if cell.has_area() and not holes.any(func(r: Rect2) -> bool: return r.has_point(cell.get_center())):
				draw_rect(cell, SHADE)
	# Only what the lesson uses: the chances, relics and links wait for the real run.
	draw_rect(Main.RIGHT.grow(-12), BLANK)
	var spots := aims()
	var pulse := 0.6 + 0.4 * sin(_t * 5.0)
	for r in spots:
		PartDraw._frame(self, r.grow(3), Color(Cfg.GOLD, pulse), 3)
	# A drag: a faint copy of the shape shows the way, until you pick it up.
	_ghost.visible = spots.size() == 2 and not get_viewport().gui_is_dragging()
	if _ghost.visible:
		var tile: PartTile = main._bench.tiles[maxi(0, _star_at())] if step == BACK else main._anvil_tiles[1 if step == SAVE else 2]
		_ghost_part = tile.part()
		var k := clampf(fmod(_t, GHOST_TIME + 0.5) / GHOST_TIME, 0.0, 1.0)
		_ghost.position = (spots[0].get_center().lerp(spots[1].get_center(), smoothstep(0.0, 1.0, k)) - _ghost.size * 0.5).round()
		_ghost.queue_redraw()
