class_name MenuTitle
extends Control
## The menu's title (user art, 2026-12-23): art/menu/title.png, grey with a purple outline, shown
## in cream at 3x. The c, a and n of both words spin like the Reel through the title's own letters
## and stop left to right; then a glow passes over the title and a star twinkles at the top right
## of the last g. It plays when the menu opens, then again at random times. Everything moves in
## whole art pixels.

const ART := "res://art/menu/title.png"
const SCALE := 3
const FILL := Color("f4e8c8")
const GLOW_FILL := Color("ffffff")
const GLOW_LINE := Color("f0c8ff")     # the outline inside the glow
# Each letter's first column, width, and its place in the stopping order (-1 = never spins).
const LETTERS := [[4, 19, 0], [24, 9, -1], [34, 21, 1], [56, 22, 2], [79, 21, -1],
	[114, 21, -1], [135, 21, 3], [157, 22, 4], [180, 21, -1]]
const OWN := [0, 2, 3, 2, 3]           # which of the first five letters each spinning one is
const PITCH := 44                      # rows between letters on the reel
const RATE := 6.0                      # letters passing per second
const SPIN := 1.1                      # the first letter's spin; each later one STAGGER longer
const STAGGER := 0.28
const LAND := 0.15
const GLOW_WAIT := 0.35                # after the last letter has landed
const GLOW_TIME := 0.8
const GLOW_W := 14                     # art px
const TWINKLE_STEP := 0.07
const TWINKLE_AT := Vector2i(201, 9)   # art px: the top right of the last g
const TWINKLE := [0, 1, 2, 4, 5, 4, 5, 3, 1, 0]   # arm length per step
const AGAIN := Vector2(8.0, 20.0)      # seconds between spins

var _t := -0.4
var _next := 0.0
var _tex: Texture2D
var _lit: Texture2D
var _h := 48


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var img := (load(ART) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	_h = img.get_height()
	size = Vector2(img.get_size()) * SCALE
	var lit := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				var fill := absf(c.r - c.g) < 0.05
				if fill:
					img.set_pixel(x, y, FILL)
				lit.set_pixel(x, y, GLOW_FILL if fill else GLOW_LINE)
	_tex = ImageTexture.create_from_image(img)
	_lit = ImageTexture.create_from_image(lit)
	_next = randf_range(AGAIN.x, AGAIN.y)


func _spin(k: int) -> float:
	return SPIN + k * STAGGER


func _glow_from() -> float:
	return _spin(OWN.size() - 1) + LAND + GLOW_WAIT


func _process(dt: float) -> void:
	_t += dt
	if _t > _glow_from() + GLOW_TIME + TWINKLE.size() * TWINKLE_STEP + _next:
		_t = 0.0
		_next = randf_range(AGAIN.x, AGAIN.y)
	queue_redraw()


## The letter at reel place `i` of spinning letter `k` (never its own right before it lands).
func _passing(i: int, k: int, slots: int) -> int:
	var j := (i * 2 + k) % 5
	return (j + 1) % 5 if (i == 1 or i == slots - 1) and j == OWN[k] else j


func _letter(x: int, w: int, from: int, y: int) -> void:
	draw_texture_rect_region(_tex, Rect2(x * SCALE, y * SCALE, w * SCALE, _h * SCALE), Rect2(from, 0, w, _h))


func _draw() -> void:
	for l: Array in LETTERS:
		var x: int = l[0]
		var w: int = l[1]
		var k: int = l[2]
		if k < 0 or _t <= 0.0:
			_letter(x, w, x, 0)
			continue
		var d := _spin(k)
		if _t >= d:
			_letter(x, w, x, roundi(sin((_t - d) / LAND * PI) * 2.0) if _t < d + LAND else 0)
			continue
		var slots := roundi(d * RATE)
		var q := 1.0 - _t / d
		var pos := slots * (1.0 - q * q)   # fast, easing to a stop
		for i in [floori(pos), floori(pos) + 1]:
			if i > slots:
				continue
			var y := roundi((pos - i) * PITCH)
			if i == 0 or i == slots:
				_letter(x, w, x, y)
			else:
				var p: Array = LETTERS[_passing(i, k, slots)]
				_letter(x + floori((w - int(p[1])) / 2.0), p[1], p[0], y)
	var g := _t - _glow_from()
	if g >= 0.0 and g < GLOW_TIME:
		_draw_glow(g / GLOW_TIME)
	var s := floori((g - GLOW_TIME) / TWINKLE_STEP)
	if s >= 0 and s < TWINKLE.size():
		_draw_twinkle(TWINKLE[s])


## A slanted band, left to right, in which the letters are white and their outline bright.
func _draw_glow(k: float) -> void:
	var aw := _tex.get_width()
	var lean := _h / 2
	var x0 := roundi(lerpf(-GLOW_W, aw + lean, k))
	for y in _h:
		var a := x0 - y / 2
		var from := maxi(a, 0)
		var to := mini(a + GLOW_W, aw)
		if to > from:
			draw_texture_rect_region(_lit, Rect2(from * SCALE, y * SCALE, (to - from) * SCALE, SCALE), Rect2(from, y, to - from, 1))


## A four-pointed star with arms `r` art px long, thick near its middle when it is big.
func _draw_twinkle(r: int) -> void:
	var c := Vector2(TWINKLE_AT) * SCALE
	var px := Vector2.ONE * SCALE
	draw_rect(Rect2(c - Vector2(r, 0) * SCALE, Vector2(2 * r + 1, 1) * SCALE), Color.WHITE)
	draw_rect(Rect2(c - Vector2(0, r) * SCALE, Vector2(1, 2 * r + 1) * SCALE), Color.WHITE)
	if r >= 3:
		for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_rect(Rect2(c + d * SCALE, px), Color("ffe6a0"))
