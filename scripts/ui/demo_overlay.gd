class_name DemoOverlay
extends Control
## The playable tutorial (user, 2026-12-30): the real game screen with three slots and fixed
## rolls, one lesson each: strikes, moving, the bench. Everyone gets exactly the same.
## Each step says one short thing beside what it is about, the rest is dimmed, and only the right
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

## One step: what it says, the only moves that work, and when it is done (checked every frame).
enum { GOAL, FORGE1, STRIKES, HIT1, FILL1, FORGE2, SWAP, FILL2, FORGE3, SAVE, FORGE4, HIT2, HIT3, BACK, FILL3, END }

# The three slots, easiest first (indexes in the pyramid: 0 is the top one).
const SLOT_RED := 1
const SLOT_STAR := 2
const SLOT_TOP := 0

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
	var slots := [
		{"conds": [{"t": "count", "kind": "shape", "value": Cfg.Shape.CIRCLE, "n": 3},
			{"t": "count", "kind": "rarity", "value": Cfg.Rarity.RARE, "n": 1}], "odds": 0.0147},
		{"conds": [{"t": "count", "kind": "color", "value": Cfg.Col.RED, "n": 2}], "odds": 0.1841},
		{"conds": [{"t": "shape_at", "pos": 0, "shape": Cfg.Shape.STAR},
			{"t": "count", "kind": "color", "value": Cfg.Col.BLUE, "n": 1}], "odds": 0.0434}]
	var out: Array = []
	for i in Stages.COUNT:
		out.append(slots)
	return out


## The fixed rolls (user, 2026-12-30: the same every time, all calculated): four totems, three strikes.
static func deal() -> void:
	const S := Cfg.Shape
	const C := Cfg.Col
	Game.demo_rolls = [
		[Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)],
		[Part.make(S.CIRCLE, C.BLUE, 0), Part.make(S.STAR, C.YELLOW, 0), Part.make(S.SQUARE, C.GREEN, 0)],
		[Part.make(S.CIRCLE, C.YELLOW, 2), Part.make(S.SQUARE, C.RED, 0), Part.make(S.TRIANGLE, C.GREEN, 0)],
		[Part.make(S.CIRCLE, C.BLUE, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.TRIANGLE, C.GREEN, 0)]]
	Game.demo_strikes = [Part.make(S.STAR, C.RED, 0), Part.make(S.TRIANGLE, C.YELLOW, 0), Part.make(S.CIRCLE, C.RED, 0)]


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
		GOAL: return "This is your pyramid. Fill every slot to win the stage.\n\nStart here: this slot wants 2 red parts."
		FORGE1: return "Press Forge to get three parts."
		STRIKES: return "One red part. You need one more.\n\nThese are your strikes. A strike changes your totem, and every forge gives you %d free ones." % Cfg.FREE_CHARGES
		HIT1: return "Click the square to strike it. Only that part changes."
		FILL1: return "Two red parts! Click the slot to fill it."
		FORGE2: return "Next slot: a star on top and a blue part. Forge again."
		SWAP: return "You got both, but the star must be on top. Drag it there.\n\nMoving a part uses a strike too."
		FILL2: return "It fits! Click the slot to fill it."
		FORGE3: return "Last slot: 3 circles, and one part must be rare or better. Rare parts have a yellow outline.\n\nForge again."
		SAVE: return "A rare circle! The other two don't help, so save it. Drag it to your bench.\n\nThis uses a strike."
		FORGE4: return "Forge again. The anvil is sold for gold, but your bench is safe."
		HIT2: return "One circle here, one on your bench. Strike the square."
		HIT3: return "A triangle. Bad luck! Strike it again."
		BACK: return "A circle! Now drag your rare circle onto the last triangle.\n\nYour free strikes are gone, so this one costs %d gold. Each one after costs more, until you forge again." % Game.gold_strike_cost()
		FILL3: return "3 circles and a rare part! Fill it."
		END: return "That's it!\n\nIn a real run every forge and every strike is pure luck.\n\nFill the whole pyramid before your forges run out."
	return ""


## The moves that work in a step.
func _moves(s: int) -> Array:
	match s:
		FORGE1, FORGE2, FORGE3, FORGE4: return [["forge"]]
		HIT1, HIT2, HIT3: return [["strike", 1]]
		SWAP: return [["swap", 0, 1]]
		SAVE: return [["to_bench", 0]]
		BACK: return [["to_anvil", 2]]
		FILL1, FILL2, FILL3: return [["fill", _slot(s)]]
	return []


func _done() -> bool:
	match step:
		FORGE1: return Game.forges == 1
		HIT1: return Game.demo_strikes.size() == 2
		FILL1, FILL2, FILL3: return Game.shelf[_slot(step)].totem != null
		FORGE2: return Game.forges == 2
		SWAP: return Game.anvil[0].shape == Cfg.Shape.STAR
		FORGE3: return Game.forges == 3
		SAVE: return Game.anvil[0] == null
		FORGE4: return Game.forges == 4
		HIT2: return Game.demo_strikes.size() == 1
		HIT3: return Game.demo_strikes.is_empty()
		BACK: return Game.anvil[2].rarity == Cfg.Rarity.RARE
	return false


## The slot a step is about.
static func _slot(s: int) -> int:
	return SLOT_RED if s <= FILL1 else SLOT_STAR if s <= FILL2 else SLOT_TOP


## The bench slot the saved part is in.
func _saved_at() -> int:
	for b in Game.bench.size():
		if Game.bench[b] is Part:
			return b
	return 0


## The framed spots of a step: one to press, or two to drag between.
func aims() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if step < 0 or _wait > 0.0:
		return out
	match step:
		GOAL, FILL1, FILL2, FILL3:
			out.append(main._shelf_slots[_slot(step)].get_global_rect())
		FORGE1, FORGE2, FORGE3, FORGE4:
			out.append(main._forge_btn.get_global_rect())
		STRIKES:
			out.append(_strikes_rect())
		HIT1, HIT2, HIT3:
			out.append(_tile(main._anvil_tiles[1]))
		SWAP:
			out.append(_tile(main._anvil_tiles[1]))
			out.append(_tile(main._anvil_tiles[0]))
		SAVE:
			out.append(_tile(main._anvil_tiles[0]))
			out.append(_bench_tile(0))
		BACK:
			out.append(_bench_tile(_saved_at()))
			out.append(_tile(main._anvil_tiles[2]))
	return out


func _strikes_rect() -> Rect2:
	return main._meter.get_global_rect().grow_individual(6, 0, 6, -8)


func _tile(t: PartTile) -> Rect2:
	return t.get_global_rect().grow(6)


func _bench_tile(b: int) -> Rect2:
	var r := main._bench.tiles[b].get_global_rect()
	return r.grow((BenchRow.BORDER_PX - r.size.x) * 0.5)


## What stays bright: the framed spots, the slot being filled, the anvil once it has parts, and the strikes.
func _bright() -> Array[Rect2]:
	var out := aims()
	if step == GOAL:
		for s in main._shelf_slots:
			out.append(s.get_global_rect())
	elif step > GOAL and step < END:
		out.append(main._shelf_slots[_slot(step)].get_global_rect())
		if Game.has_totem():
			out.append(main._anvil_panel.get_global_rect())
			out.append(_strikes_rect())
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
	_wait = {FORGE1: 1.1, FORGE2: 1.1, FORGE3: 1.1, FORGE4: 1.1, HIT1: 0.7, HIT2: 0.7, HIT3: 0.7, FILL1: 0.9, FILL2: 0.9, FILL3: 0.9}.get(step, 0.25)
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
	_button.text = {GOAL: "OK", STRIKES: "OK", END: "Play"}.get(step, "")
	_button.visible = _button.text != ""
	var w := CARD_W
	_text.size = Vector2(w - PAD * 2, 0)
	var lines := _text.get_line_count()
	var h := roundf(lines * _text.get_line_height() + (lines - 1) * _text.get_theme_constant("line_spacing")) + PAD * 2 - 6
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
		GOAL, FILL1, FILL2, FILL3:   # under the pyramid
			return Vector2(Main.LEFT.position.x + 36, main._shelf_slots[SLOT_RED].get_global_rect().end.y + 30)
		END:
			return ((Main.SCREEN - Vector2(CARD_W, h)) * 0.5).round()
	var r := aims()[0]
	return Vector2(CARD_X, clampf(roundf(r.get_center().y - h * 0.5), 24, 960 - h))


func _on_button() -> void:
	if step in [GOAL, STRIKES]:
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
		var tile: PartTile = main._bench.tiles[_saved_at()] if step == BACK else main._anvil_tiles[0 if step == SAVE else 1]
		_ghost_part = tile.part()
		var k := clampf(fmod(_t, GHOST_TIME + 0.5) / GHOST_TIME, 0.0, 1.0)
		_ghost.position = (spots[0].get_center().lerp(spots[1].get_center(), smoothstep(0.0, 1.0, k)) - _ghost.size * 0.5).round()
		_ghost.queue_redraw()
