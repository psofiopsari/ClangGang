class_name ForgeButton
extends Button
## The big Forge button: the user's 128x32 stone plate (art/ui/forge_button.png) at 3x,
## written on in Monogram (one font pixel = one art pixel). It says what happens when
## pressed: the totem on the anvil is sold (+N) and the forge costs gold, or it's free.
## Pressing swings the hammer beside it (ForgeHammer); the forge happens when it lands.
## A dark cover sinks over it while the forge cools down.

const ART := "res://art/ui/forge_button.png"
const FONT := "res://fonts/monogram/monogram-extended.ttf"
const PX := 3                      # screen px per art pixel
const FONT_SIZE := 16 * PX         # Monogram is drawn on a 16 px grid
const INNER := Rect2i(2, 2, 124, 28)   # inside the plate's rim, art pixels
const LINE1_BASE := 13             # baselines in art pixels (caps are 7 tall)
const LINE2_BASE := 23
const SHOP_BASE := 19              # one line alone: the middle of the plate
const INK := Color("fff4e6")
const INK2 := Color("c9c3b8")
const INK_OFF := Color("6a6672")
const SHADOW := Color("1a1a1a")
const SHOP_LOCK := 1.0             # s after a roll before Shop can be pressed, so the roll is seen
const GOLD_SWAP := {"515656": "d29a28", "626768": "e6b443", "9c9fa0": "ffe9a0", "9e7f92": "ffe9a0", "66495a": "a86a1a", "735668": "a86a1a", "3d1c2e": "5a3413"}
const INK_GOLD := Color("2a1608")
const SHADOW_GOLD := Color("f0c860")
const SHINE_EVERY := 3.0           # s between two passes of the shine
const SHINE_TIME := 0.7            # s one pass takes

var hammer: ForgeHammer = null     # set by Main; null = forge on the press itself
var push := 0                      # art pixels the plate is pressed down (the hammer's hit)
var flash := false                 # a white flash on the plate (the hammer's hit)
var shake_px := Vector2i.ZERO      # whole art pixels of shake from the hit

var _shake := 0.0
var _base := Vector2.ZERO
var _shop_lock := 0.0      # just forged: a press can't go into the shop yet
var _end_armed := 0.0     # out of forges: the first press arms "End run", a second within 2 s ends it
static var _tex: Texture2D
static var _gold_tex: Texture2D
var _shine := 0.0         # seconds since the plate turned gold



func _init() -> void:
	text = ""
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(128 * PX, 32 * PX)
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	pressed.connect(smack)
	Game.forged.connect(func(_w: Array) -> void: _shop_lock = SHOP_LOCK)


static func plate() -> Texture2D:
	if _tex == null and ResourceLoader.exists(ART):
		_tex = load(ART) as Texture2D
	return _tex


## The plate in gold, for when the shop is due (user, 2026-12-26): the same art, each stone
## colour swapped for a gold one.
static func gold_plate() -> Texture2D:
	if _gold_tex == null and plate() != null:
		var im := plate().get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y).to_html(false)
				if GOLD_SWAP.has(c) and im.get_pixel(x, y).a > 0.0:
					im.set_pixel(x, y, Color(GOLD_SWAP[c]))
		_gold_tex = ImageTexture.create_from_image(im)
	return _gold_tex


static func pixel_font() -> Font:
	return Ui.pixel_font()


## A press (click or Space): the hammer swings and the forge happens when it lands.
func smack() -> void:
	if Game.demo_blocks(["forge"]):
		return
	if Game.shop_waiting():
		if _shop_lock <= 0.0 and Game.cooldown_left <= 0.0:
			Game.open_shop()
		return
	if hammer == null:
		_act()
	else:
		hammer.swing(_act)


## What a press does, run when the hammer hits.
func _act() -> void:
	if Game.shop_waiting():
		return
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
	_shop_lock = maxf(0.0, _shop_lock - delta)
	_shine = _shine + delta if _gold() else 0.0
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
	var tex := gold_plate() if _gold() else plate()
	if tex != null:
		draw_texture_rect(tex, Rect2(0, y0, 128 * PX, 32 * PX), false)
	else:
		draw_style_box(Ui.style(Ui.EMBER, Ui.EMBER_DARK, 14, 3), Rect2(0, y0, size.x, size.y))
	var inner := Rect2(Vector2(INNER.position * PX), Vector2(INNER.size * PX))
	inner.position.y += y0
	if is_hovered() and not disabled:
		draw_rect(inner, Color(1, 1, 1, 0.06))
	if _bin_dragging():
		if not get_global_rect().has_point(get_global_mouse_position()):
			_bin_hot = false
		if _bin_hot:
			draw_rect(inner, Color(0.42, 0.08, 0.08, 0.45))
		_draw_bin(y0)
		return
	_bin_hot = false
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
		var cost := mini(Game.forge_cost(), Game.gold + (Game.totem_price() if Game.has_totem() else 0))
		if Game.has_totem():
			parts.append("Sell +%d" % Game.totem_price())
		if cost > 0:
			parts.append("Pay %d" % cost)
		elif parts.is_empty():
			parts.append("Free")
		line2 = "  ".join(parts)
	if _gold():
		_draw_shine(y0)
		_text("SHOP", SHOP_BASE, y0, INK_GOLD, SHADOW_GOLD)
	elif Game.shop_waiting():
		_text("SHOP", SHOP_BASE, y0, INK_OFF)
	else:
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


## The plate is gold: the shop is due and the roll has been seen.
func _gold() -> bool:
	return Game.shop_waiting() and _shop_lock <= 0.0 and not _bin_dragging()


## A slanted shine crossing the gold plate every few seconds, in whole art pixels.
func _draw_shine(y0: float) -> void:
	var t := fmod(_shine, SHINE_EVERY) / SHINE_TIME
	if t >= 1.0:
		return
	var at := roundi(lerpf(-16.0, INNER.size.x + 14.0, t))
	for row in INNER.size.y:
		for band: Vector2i in [Vector2i(0, 8), Vector2i(11, 3)]:   # a wide band and a thin one behind it
			var x0 := maxi(0, at - row / 2 + band.x)
			var x1 := mini(INNER.size.x, at - row / 2 + band.x + band.y)
			if x1 > x0:
				draw_rect(Rect2((INNER.position.x + x0) * PX, (INNER.position.y + row) * PX + y0, (x1 - x0) * PX, PX), Color(1, 0.96, 0.82, 0.45))


## One line of Monogram, centred on whole art pixels, with a 1 px shadow below.
func _text(t: String, base_art: int, y0: float, col: Color, shadow := SHADOW) -> void:
	var f := pixel_font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var x := float(roundi((size.x - w) * 0.5 / PX) * PX)
	var y := float(base_art * PX) + y0
	draw_string(f, Vector2(x, y + PX), t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, shadow)
	draw_string(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)


## THE BIN (user, 2026-12-19): outside the shop there is no separate bin; while a bench part
## or potion is dragged the plate shows the recycle icon, and dropping it here recycles it.
var _bin_hot := false
var _bin_price := 0


func _bin_dragging() -> bool:
	if Game.demo or Game.shop_is_open or not get_viewport().gui_is_dragging():
		return false
	var d: Variant = get_viewport().gui_get_drag_data()
	return d is Dictionary and d.get("src", "") == "bench"


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok: bool = not Game.shop_is_open and data is Dictionary and data.get("src", "") == "bench" \
		and int(data.i) < Game.bench.size() and Game.bench[data.i] != null
	_bin_hot = ok
	_bin_price = Game.bench_recycle_value(int(data.i)) if ok else 0
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	_bin_hot = false
	Game.bin_bench(int(data.i))


## The plate as the bin: the recycle icon (16 px art at PX) and what it pays while a part is over it.
func _draw_bin(y0: float) -> void:
	var icon := Ui.art("bin_icon_16")
	var col := Color(1, 0.55, 0.55) if _bin_hot else Color.WHITE
	var line := "Recycle +%d" % _bin_price if _bin_hot else "Recycle"
	var f := pixel_font()
	var tw := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var iw := 16 * PX
	var gap := 4 * PX
	var x := float(roundi((size.x - iw - gap - tw) * 0.5 / PX) * PX)
	var iy := float(roundi((size.y - iw) * 0.5 / PX) * PX) + y0 - (PX if _bin_hot else 0)
	if icon != null:
		draw_texture_rect(icon, Rect2(x, iy, iw, iw), false, col)
	var base := float(((32 + 7) / 2) * PX) + y0
	draw_string(f, Vector2(x + iw + gap, base + PX), line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, SHADOW)
	draw_string(f, Vector2(x + iw + gap, base), line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(Cfg.GOLD) if _bin_hot else INK)
