class_name ForgeButton
extends Button
## The big Forge button: the user's 128x32 stone plate (art/ui/forge_button.png) at 3x,
## written on in Monogram (one font pixel = one art pixel). It says what happens when
## pressed: the weapon on the anvil is sold (+N) and the forge costs gold, or it's free.
## Pressing swings the hammer beside it (ForgeHammer); the forge happens when it lands.
## A dark cover sinks over it while the forge cools down.

const ART := "res://art/ui/forge_button.png"
const FONT := "res://fonts/monogram/monogram-extended.ttf"
const PX := 3                      # screen px per art pixel
const FONT_SIZE := 16 * PX         # Monogram is drawn on a 16 px grid
const INNER := Rect2i(2, 2, 124, 28)   # inside the plate's rim, art pixels
const LINE1_BASE := 13             # baselines in art pixels (caps are 7 tall)
const LINE2_BASE := 23
const INK := Color("fff4e6")
const INK2 := Color("c9c3b8")
const INK_OFF := Color("6a6672")
const SHADOW := Color("1a1a1a")

var hammer: ForgeHammer = null     # set by Main; null = forge on the press itself
var push := 0                      # art pixels the plate is pressed down (the hammer's hit)
var flash := false                 # a white flash on the plate (the hammer's hit)
var shake_px := Vector2i.ZERO      # whole art pixels of shake from the hit

var _shake := 0.0
var _base := Vector2.ZERO
var _end_armed := 0.0     # out of forges: the first press arms "End run", a second within 2 s ends it
static var _tex: Texture2D



func _init() -> void:
	text = ""
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(128 * PX, 32 * PX)
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	pressed.connect(smack)


static func plate() -> Texture2D:
	if _tex == null and ResourceLoader.exists(ART):
		_tex = load(ART) as Texture2D
	return _tex


static func pixel_font() -> Font:
	return Ui.pixel_font()


## A press (click or Space): the hammer swings and the forge happens when it lands.
func smack() -> void:
	if hammer == null:
		_act()
	else:
		hammer.swing(_act)


## What a press does, run when the hammer hits.
func _act() -> void:
	if Game.out_of_forges() and Game.can_forge():
		if _end_armed > 0.0:
			Game.end_run()
		else:
			_end_armed = 2.0
		return
	if not Game.try_forge():
		if Game.last_guarded:
			return
		if Game.shop_is_open or Game.is_won or Game.stage_done:
			return
		shake()


func shake() -> void:
	_shake = 0.3


func set_base(p: Vector2) -> void:
	_base = p
	position = p


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	_end_armed = maxf(0.0, _end_armed - delta)
	disabled = Game.shop_is_open or Game.is_won or Game.lost or Game.stage_done
	var sx := 0.0
	if _shake > 0.0:
		sx = roundf(sin(_shake * 70.0) * 3.0 * _shake / 0.3) * PX
	position = _base + Vector2(sx + shake_px.x * PX, shake_px.y * PX)
	queue_redraw()


func _draw() -> void:
	var down := push
	if is_pressed() and is_hovered() and hammer == null:
		down = 1
	var y0 := float(down * PX)
	var tex := plate()
	if tex != null:
		draw_texture_rect(tex, Rect2(0, y0, 128 * PX, 32 * PX), false)
	else:
		draw_style_box(Ui.style(Ui.EMBER, Ui.EMBER_DARK, 14, 3), Rect2(0, y0, size.x, size.y))
	var inner := Rect2(Vector2(INNER.position * PX), Vector2(INNER.size * PX))
	inner.position.y += y0
	if is_hovered() and not disabled:
		draw_rect(inner, Color(1, 1, 1, 0.06))
	var ink := INK if not disabled else INK_OFF
	var ink2 := INK2 if not disabled else INK_OFF
	var line1 := "FORGE"
	var line2: String
	if Game.out_of_forges() and not disabled:
		line1 = "END RUN"
		line2 = "Again to end" if _end_armed > 0.0 else "No forges left"
	elif Game.fit_confirm_waiting():
		line2 = "Fits! Press again"
		ink2 = Color("eaffe9")
	else:
		var parts: Array[String] = []
		var cost := mini(Game.forge_cost(), Game.gold + (Game.weapon_price() if Game.has_weapon() else 0))
		if Game.has_weapon():
			parts.append("Sell +%d" % Game.weapon_price())
		if cost > 0:
			parts.append("Pay %d" % cost)
		elif parts.is_empty():
			parts.append("Free")
		line2 = "  ".join(parts)
	_text(line1, LINE1_BASE, y0, ink)
	_text(line2, LINE2_BASE, y0, ink2)
	# Cooldown: a dark cover sinking from the top, in whole art pixels.
	var k := Game.cooldown_left / Game.forge_cooldown() if Game.forge_cooldown() > 0.0 else 0.0
	if k > 0.0:
		var rows := ceili(INNER.size.y * k)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, rows * PX)), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(inner.position + Vector2(0, (rows - 1) * PX), Vector2(inner.size.x, PX)), Color(1, 0.85, 0.6, 0.3))
	if flash:
		draw_rect(inner, Color(1, 1, 1, 0.85))


## One line of Monogram, centred on whole art pixels, with a 1 px shadow below.
func _text(t: String, base_art: int, y0: float, col: Color) -> void:
	var f := pixel_font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var x := float(roundi((size.x - w) * 0.5 / PX) * PX)
	var y := float(base_art * PX) + y0
	draw_string(f, Vector2(x, y + PX), t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, SHADOW)
	draw_string(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
