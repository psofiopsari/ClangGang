class_name ShapeArt
extends RefCounted
## The user's pixel art for the part shapes, drawn crisp at whole-number scales.
##   32 px set (art/shapes/<shape>.png)        anvil and shop at 3x, bench at 2x
##   blink (art/shapes/<shape>_blink.png)   the same with the eyes closed (single 32 px parts)
##   16 px set (art/shapes/<shape>_small.png)  pyramid (shelf) and Hall at 2x
## Colours are made from the red art: only red pixels are recoloured, by brightness,
## so the black outline and the dark faces stay as drawn. Rainbow parts get fading
## diagonal stripes sliding 1 px at a time; the wild shape plays its morph strip.
## Rarity is a glow of 1 px rings, each an exact copy of the outline one pixel further
## out (8-neighbour growth), fading 100/62/36/16/8 %, the faded ones breathing.
## Missing files: callers fall back to the old code-drawn shapes (has_art()).

const NAMES := ["circle", "square", "triangle", "star"]
const ART_RED := 203.0                       # the art's main red (cb0000): brightness 1
# Target colours for the recolour (the user's red art is RED itself).
const TINTS: Array[Color] = [Color("cb0000"), Color("285fd7"), Color("28a032"), Color("e6aa00")]

# Rainbow: diagonal stripes STRIPE_W px wide, colours fading into each other, sliding.
const RAINBOW: Array[Color] = [Color("cb0000"), Color("e6aa00"), Color("28a032"), Color("285fd7")]
const STRIPE_W := 5
const STRIPE_SPEED := 15.0                   # art pixels per second

# Wild: the morph strip (frames of the 32 px art), every frame this long.
const WILD_STRIP := "res://art/shapes/drafts/wild_morph.png"
const WILD_FRAME := 0.15
const WILD_SMALL_HOLD := 0.45                # 16 px set has no in-betweens: each shape this long

# Rarity rings.
const RING_PAD := 9                          # room around the art for rings and flames
const RING_ALPHA: Array[float] = [1.0, 0.62, 0.36, 0.16, 0.08]
const RINGS_BY_RARITY: Array[int] = [0, 1, 2, 3, 4, 5]
const BREATHE: Array[float] = [1.0, 0.85, 0.7, 0.55, 0.55, 0.7, 0.85, 1.0]
const BREATHE_STEP := 0.2

# Mythic: red with lighter streaks flowing diagonally, flame tips, embers.
const MYTHIC_BAND: Array[Color] = [Color("ff2a3d"), Color("ff2a3d"), Color("ff6e78"), Color("ffc8cd")]
const MYTHIC_EMBERS: Array[Color] = [Color("ffc8cd"), Color("ff6e78"), Color("ff2a3d")]
const FLAME_STEP := 0.11
const SPARKLE_PALE := Color("ffe6a0")

static var _src: Dictionary = {}       # "circle" / "circle_small" -> Image (RGBA8) or null
static var _tex: Dictionary = {}       # key -> ImageTexture
static var _rings: Dictionary = {}     # image key -> PackedByteArray ring index (0 = art, 255 = none)
static var _wild: Array[Image] = []


static func _load_image(path: String) -> Image:
	var img: Image = null
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			img = t.get_image()
	if img == null and FileAccess.file_exists(path):
		img = Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null:
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	return img


static func source(shape: int, small: bool) -> Image:
	if shape < 0 or shape >= NAMES.size():
		return null
	var key: String = NAMES[shape] + ("_small" if small else "")
	if not _src.has(key):
		_src[key] = _load_image("res://art/shapes/%s.png" % key)
	return _src[key]


## The three lost kids (the user's art, 32x32 at every size): drawn as shape LOST + 1..3.
const LOST := 100


static func _lost_image(k: int) -> Image:
	var key := "lost_%d" % k
	if not _src.has(key):
		_src[key] = _load_image("res://art/shapes/%s.png" % key)
	return _src[key]


static func _wild_frames() -> Array[Image]:
	if _wild.is_empty():
		var strip := _load_image(WILD_STRIP)
		if strip != null:
			var n := strip.get_width() / strip.get_height()
			for i in n:
				_wild.append(strip.get_region(Rect2i(i * strip.get_height(), 0, strip.get_height(), strip.get_height())))
	return _wild


## The art set and scale for a part drawn in a tile `px` wide: null = too small for art.
static func pick(px: float) -> Array:
	if px >= 96.0:
		return [false, 3]
	if px >= 64.0:
		return [false, 2]
	if px >= 32.0:
		return [true, 2]
	return []


static func has_art(shape: int, small: bool) -> bool:
	if shape >= LOST:
		return _lost_image(shape - LOST) != null
	if shape == Cfg.Shape.WILD:
		return (small and source(Cfg.Shape.CIRCLE, true) != null) or (not small and not _wild_frames().is_empty())
	return source(shape, small) != null


## The base (red) image of `shape` right now: the wild shape animates.
static func frame_image(shape: int, small: bool, t: float) -> Dictionary:
	if shape >= LOST:
		return {"img": _lost_image(shape - LOST), "key": "lost_%d" % (shape - LOST)}
	if shape == Cfg.Shape.WILD:
		if small:
			var i := floori(t / WILD_SMALL_HOLD) % NAMES.size()
			return {"img": source(i, true), "key": NAMES[i] + "_small"}
		var frames := _wild_frames()
		var f := floori(t / WILD_FRAME) % frames.size()
		return {"img": frames[f], "key": "wild%d" % f}
	return {"img": source(shape, small), "key": NAMES[shape] + ("_small" if small else "")}


static func _is_red(c: Color) -> bool:
	return c.a > 0.0 and c.r8 > c.g8 + 30


static func _recolour(src: Image, target: Color) -> Image:
	var out := src.duplicate() as Image
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if _is_red(c):
				var k := c.r8 / ART_RED
				out.set_pixel(x, y, Color(minf(1.0, target.r * k), minf(1.0, target.g * k), minf(1.0, target.b * k), c.a))
	return out


static func _rainbow(src: Image, offset: int) -> Image:
	var out := src.duplicate() as Image
	var period := STRIPE_W * RAINBOW.size()
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if _is_red(c):
				var p := float(posmod(x + y - offset, period)) / STRIPE_W
				var i := floori(p)
				var col := RAINBOW[i].lerp(RAINBOW[(i + 1) % RAINBOW.size()], p - i)
				var k := c.r8 / ART_RED
				out.set_pixel(x, y, Color(minf(1.0, col.r * k), minf(1.0, col.g * k), minf(1.0, col.b * k), c.a))
	return out


## The shape with its eyes closed (the user's art, 2026-12-23), or null: the wild shape has none.
static func _shut(shape: int) -> Image:
	if shape < 0 or shape >= NAMES.size():
		return null
	var key: String = NAMES[shape] + "_blink"
	if not _src.has(key):
		_src[key] = _load_image("res://art/shapes/%s.png" % key)
	return _src[key]


## The coloured texture of a shape (cached per frame and colour).
static func texture(shape: int, color: int, small: bool, t: float, blink := false) -> Dictionary:
	var fr := frame_image(shape, small, t)
	var img: Image = fr.img
	if img == null:
		return {}
	var key: String = fr.key
	var shut := _shut(shape) if blink and not small else null
	if shut != null:
		img = shut
	var tkey := "%s%s|%d" % [key, "_blink" if shut != null else "", color]
	if color == Cfg.Col.RAINBOW:
		var off := floori(t * STRIPE_SPEED) % (STRIPE_W * RAINBOW.size())
		tkey += "|%d" % off
		if not _tex.has(tkey):
			_tex[tkey] = ImageTexture.create_from_image(_rainbow(img, off))
	elif not _tex.has(tkey):
		var c := TINTS[clampi(color, 0, TINTS.size() - 1)]
		_tex[tkey] = ImageTexture.create_from_image(img if color == Cfg.Col.RED else _recolour(img, c))
	return {"tex": _tex[tkey], "img": img, "key": key}


## Ring index per pixel of the padded grid: 0 = the art, 1.. = rings, 255 = nothing.
static func rings(key: String, img: Image) -> PackedByteArray:
	if _rings.has(key):
		return _rings[key]
	var w := img.get_width() + RING_PAD * 2
	var h := img.get_height() + RING_PAD * 2
	var r := PackedByteArray()
	r.resize(w * h)
	r.fill(255)
	var front: Array[int] = []
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				var k := (y + RING_PAD) * w + x + RING_PAD
				r[k] = 0
				front.append(k)
	for ring in range(1, RING_PAD):
		var next: Array[int] = []
		for k in front:
			var x0 := k % w
			var y0 := k / w
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var x1: int = x0 + dx
					var y1: int = y0 + dy
					if x1 < 0 or y1 < 0 or x1 >= w or y1 >= h:
						continue
					var j := y1 * w + x1
					if r[j] == 255:
						r[j] = ring
						next.append(j)
		front = next
	_rings[key] = r
	return r


static var _ring_pts: Dictionary = {}


## The ring pixels grouped by ring: [ring] -> PackedInt32Array of x, y pairs (padded grid).
static func ring_points(key: String, img: Image) -> Array:
	if _ring_pts.has(key):
		return _ring_pts[key]
	var r := rings(key, img)
	var w := img.get_width() + RING_PAD * 2
	var out: Array = []
	for ring in RING_PAD:
		var list := PackedInt32Array()
		if ring > 0:
			for k in r.size():
				if r[k] == ring:
					list.append(k % w)
					list.append(k / w)
		out.append(list)
	_ring_pts[key] = out
	return out


static func _hash(a: int, b: int, c: int) -> float:
	var h := (a * 374761393 + b * 668265263 + c * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


## Draws a shape centred on `center`, `scale` screen px per art pixel, with its rarity glow.
## `seed_` keeps the sparkles and embers of different parts apart.
static func draw(ci: CanvasItem, shape: int, color: int, rarity: int, center: Vector2, small: bool, scale: int, seed_ := 0, blink := false) -> bool:
	var t := PartDraw.time()
	var d := texture(shape, color, small, t, blink)
	if d.is_empty():
		return false
	var img: Image = d.img
	var size := Vector2(img.get_width(), img.get_height()) * scale
	var origin := (center - size * 0.5).round()
	var n: int = RINGS_BY_RARITY[clampi(rarity, 0, RINGS_BY_RARITY.size() - 1)]
	if n > 0:
		_draw_rings(ci, d.key, img, origin, scale, n, rarity, t)
	ci.draw_texture_rect(d.tex, Rect2(origin, size), false)
	if rarity == Cfg.Rarity.LEGENDARY:
		_sparkles(ci, d.key, img, origin, scale, t, seed_, 3, Color.WHITE, SPARKLE_PALE)
	elif rarity == Cfg.Rarity.MYTHIC:
		_sparkles(ci, d.key, img, origin, scale, t, seed_, 4, Color.WHITE, Color("ffc8cd"))
		_embers(ci, d.key, img, origin, scale, t, seed_)
	return true


static func _draw_rings(ci: CanvasItem, key: String, img: Image, origin: Vector2, s: int, n: int, rarity: int, t: float) -> void:
	var mythic := rarity == Cfg.Rarity.MYTHIC
	var h := img.get_height() + RING_PAD * 2
	var b: float = BREATHE[floori(t / BREATHE_STEP) % BREATHE.size()]
	var col: Color = Cfg.RARITY_COLORS[clampi(rarity, 0, 5)]
	var step := floori(t / FLAME_STEP)
	var off := floori(t * STRIPE_SPEED)
	var pts := ring_points(key, img)
	var last := mini(n + (3 if mythic else 0), pts.size() - 1)
	for ring in range(1, last + 1):
		var list: PackedInt32Array = pts[ring]
		for e in range(0, list.size(), 2):
			var x: int = list[e]
			var y: int = list[e + 1]
			var reach := n
			if mythic:
				var up := float(h - y) / h
				if up > 0.35:
					var cx := x >> 1
					reach = n + roundi((_hash(cx, 0, step) + _hash(cx + 1, 0, step)) * up * 1.4)
			if ring > reach:
				continue
			var ri := mini(ring, 5) - 1
			var a := 1.0 if ring == 1 else RING_ALPHA[ri] * b * (0.7 if ring > 5 else 1.0)
			var c := col
			if mythic:
				c = _band(x + y - off)
			ci.draw_rect(Rect2(origin + Vector2(x - RING_PAD, y - RING_PAD) * s, Vector2(s, s)), Color(c, a))


static func _band(pos: int) -> Color:
	var period := STRIPE_W * MYTHIC_BAND.size()
	var p := float(posmod(pos, period)) / STRIPE_W
	var i := floori(p)
	return MYTHIC_BAND[i].lerp(MYTHIC_BAND[(i + 1) % MYTHIC_BAND.size()], p - i)


## A ring pixel picked by hash for sparkle `slot` in life cycle `cycle` (rings 3..7).
static func _ring_spot(key: String, img: Image, a: int, b: int) -> Vector2i:
	var r := rings(key, img)
	var w := img.get_width() + RING_PAD * 2
	for tries in 40:
		var k := floori(_hash(a, b, tries) * r.size()) % r.size()
		if r[k] >= 3 and r[k] <= 7:
			return Vector2i(k % w, k / w)
	return Vector2i(-1, -1)


## Plus-shaped sparkles popping in and out on the outer rings.
static func _sparkles(ci: CanvasItem, key: String, img: Image, origin: Vector2, s: int, t: float, seed_: int, slots: int, core: Color, arm: Color) -> void:
	const LIFE := 0.6
	for i in slots:
		var phase := t / LIFE + float(i) / slots + seed_ * 0.173
		var cycle := floori(phase)
		var age := (phase - cycle) * LIFE
		var p := _ring_spot(key, img, seed_ * 31 + i, cycle)
		if p.x < 0:
			continue
		var at := origin + Vector2(p.x - RING_PAD, p.y - RING_PAD) * s
		ci.draw_rect(Rect2(at, Vector2(s, s)), core)
		if age > 0.15 and age < 0.45:
			for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				ci.draw_rect(Rect2(at + dv * s, Vector2(s, s)), Color(arm, 0.9))


## Embers rising off the top of a mythic shape: pale pink -> light red -> red.
static func _embers(ci: CanvasItem, key: String, img: Image, origin: Vector2, s: int, t: float, seed_: int) -> void:
	const LIFE := 1.1
	const SLOTS := 6
	var r := rings(key, img)
	var w := img.get_width() + RING_PAD * 2
	for i in SLOTS:
		var phase := t / LIFE + float(i) / SLOTS + seed_ * 0.291
		var cycle := floori(phase)
		var a := phase - cycle
		# Start on a top edge pixel of the art.
		var start := Vector2i(-1, -1)
		for tries in 40:
			var x := floori(_hash(seed_ * 17 + i, cycle, tries) * img.get_width())
			for y in img.get_height():
				if img.get_pixel(x, y).a > 0.0:
					start = Vector2i(x + RING_PAD, y + RING_PAD)
					break
			if start.x >= 0:
				break
		if start.x < 0:
			continue
		var drift := (1 if _hash(i, cycle, 7) < 0.5 else -1) if floori(a * LIFE / 0.25) % 2 == 1 else 0
		var px := start.x + drift
		var py := start.y - roundi(a * 14.0)
		if py < 0 or (py < r.size() / w and r[py * w + px] == 0):
			continue
		var c: Color = MYTHIC_EMBERS[0 if a < 0.4 else (1 if a < 0.75 else 2)]
		ci.draw_rect(Rect2(origin + Vector2(px - RING_PAD, py - RING_PAD) * s, Vector2(s, s)), Color(c, 1.0 - a * 0.6))
