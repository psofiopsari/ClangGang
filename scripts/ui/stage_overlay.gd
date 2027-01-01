class_name StageOverlay
extends Control
## The win screen of a stage (user, 2027-01-01, like Balatro's): STAGE N CLEARED pops in, the forges
## you didn't use tick down one by one while the gold climbs, the gold lands big, then NEXT.
## No help text. A click or Enter during the count jumps to its end; then NEXT (or Enter) goes on.

const BOX := Rect2(660, 290, 600, 500)
const MID := 960.0
const TITLE_Y := 378.0      # text baselines
const CLEARED_Y := 434.0
const FORGES_Y := 522.0
const GOLD_Y := 608.0
const BUTTON_AT := Vector2(840, 656)
const TITLE_PX := 64        # Monogram: whole steps of 16
const FORGES_PX := 48
const GOLD_PX := 80
# When each thing comes, in seconds.
const AT_TITLE := 0.2
const AT_CLEARED := 0.38
const AT_FORGES := 0.8
const AT_COUNT := 1.15
const TICK := 0.06          # one forge; faster when many are left ...
const COUNT_MAX := 1.2      # ... so the whole count never takes longer than this
const LAND := 0.15          # after the last tick, the gold lands
const AT_BUTTON := 0.35     # after the landing

var button: NextButton
var left := 0
var gold := 0
var _stage := 1
var _t := 0.0
var _ticked := 0
var _heard := 0             # how many of the sounds and sparks have played


func _init() -> void:
	size = Main.SCREEN
	visible = false
	button = NextButton.new()
	button.position = BUTTON_AT
	button.pressed.connect(go)
	add_child(button)
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not done():
			go())
	Game.stage_cleared.connect(show_card)
	Game.changed.connect(func() -> void:
		if not Game.stage_done:
			visible = false)


func show_card(stage: int, bonus: int) -> void:
	_stage = stage
	gold = bonus
	left = roundi(float(bonus) / Stages.LEFTOVER_BONUS)
	_t = 0.0
	_ticked = 0
	_heard = 0
	button.visible = false
	visible = true
	queue_redraw()


func _tick() -> float:
	return minf(TICK, COUNT_MAX / maxi(1, left))


func _land_at() -> float:
	return AT_COUNT + left * _tick() + LAND


func done() -> bool:
	return _t >= _land_at() + AT_BUTTON


## Enter, NEXT or a click: the end of the count first, then the next stage.
func go() -> void:
	if not visible:
		return
	if done():
		Game.next_stage()
	else:
		_t = _land_at() + AT_BUTTON
		_ticked = left
		_step()


func _process(delta: float) -> void:
	if not visible or button.visible:
		return
	_t += delta
	_step()


func _step() -> void:
	var n := clampi(floori((_t - AT_COUNT) / _tick()), 0, left)
	if n > _ticked:
		_ticked = n
		Sfx.play(&"gold_pop", 0.9 + 0.5 * n / left, 0.05)
	if _heard == 0 and _t >= _land_at():
		_heard = 1
		Sfx.soft_hammer()
		if gold > 0:
			Burst.spawn(self, Vector2(MID, GOLD_Y - 24), Cfg.GOLD, 50, 1.2, false)
	button.visible = done()
	queue_redraw()


## Text that lands: two sizes bigger for a blink, then one, then its own (whole font steps, so
## the pixels stay even).
func _pop(px: int, at: float) -> int:
	return px + (32 if _t < at + 0.05 else 16 if _t < at + 0.1 else 0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.7 * clampf(_t / 0.2, 0.0, 1.0)))
	draw_style_box(Ui.frame_style(30), BOX)
	if _t >= AT_TITLE:
		_text(MID, TITLE_Y, "STAGE %d" % _stage, _pop(TITLE_PX, AT_TITLE), Color("fff4e6"))
	if _t >= AT_CLEARED:
		_text(MID, CLEARED_Y, "CLEARED", _pop(TITLE_PX, AT_CLEARED), Cfg.GOLD)
	if _t >= AT_FORGES:
		var now := left - _ticked
		_text(MID, FORGES_Y, "%d %s left" % [now, "forge" if now == 1 else "forges"], _pop(FORGES_PX, AT_FORGES), Cfg.TEXT)
	if _t >= AT_COUNT:
		var landed := _t >= _land_at()
		_text(MID, GOLD_Y, "+%d gold" % (gold if landed else _ticked * Stages.LEFTOVER_BONUS), _pop(GOLD_PX, _land_at()) if landed else GOLD_PX, Cfg.GOLD)


func _text(x: float, y: float, s: String, px: int, col: Color) -> void:
	var f := Ui.pixel_font()
	x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	var q := px / 16
	x = roundf(x / q) * q
	draw_string(f, Vector2(x, y + q), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ForgeButton.SHADOW)
	draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## The Forge button's plate, narrower: both ends kept, the middle left out.
class NextButton extends Button:
	const PX := ForgeButton.PX
	const WIDE := 80          # art pixels (the Forge button is 128)
	const TALL := 32

	func _init() -> void:
		size = Vector2(WIDE * PX, TALL * PX)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func _draw() -> void:
		var y0 := float(PX) if is_pressed() and is_hovered() else 0.0
		var half := WIDE / 2
		var tex := ForgeButton.plate()
		if tex != null:
			draw_texture_rect_region(tex, Rect2(0, y0, half * PX, TALL * PX), Rect2(0, 0, half, TALL))
			draw_texture_rect_region(tex, Rect2(half * PX, y0, half * PX, TALL * PX), Rect2(tex.get_width() - half, 0, half, TALL))
		if is_hovered():
			draw_rect(Rect2(2 * PX, 2 * PX + y0, (WIDE - 4) * PX, (TALL - 4) * PX), Color(1, 1, 1, 0.06))
		var f := Ui.pixel_font()
		var w := f.get_string_size("NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, ForgeButton.FONT_SIZE).x
		var at := Vector2(roundf((size.x - w) * 0.5 / PX) * PX, ForgeButton.SHOP_BASE * PX + y0)
		draw_string(f, at + Vector2(0, PX), "NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, ForgeButton.FONT_SIZE, ForgeButton.SHADOW)
		draw_string(f, at, "NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, ForgeButton.FONT_SIZE, ForgeButton.INK)
