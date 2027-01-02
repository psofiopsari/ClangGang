class_name Ui
extends RefCounted
## The look: one place for panel, card, pill and button styles, so every box matches.
## Dark slate panels with a soft shadow and a thin light edge on top, gold accents.

const RADIUS := 12
const PANEL_FILL := Color("15141c")
const PANEL_EDGE := Color("2c2a38")
const PANEL_TOP := Color("3a3748")       # the lit top edge
const CARD_FILL := Color("1c1b25")
const CARD_FILL_DONE := Color("141319")
const WELL := Color("0d0c12")
const PRISTINE := Color("70a8f6")   # the main blue of the user's Pristine icon
const EMBER := Color("e8742a")
const EMBER_DARK := Color("8a3a12")


static func style(fill: Color, edge: Color, radius: int = RADIUS, border: int = 1, shadow: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.anti_aliasing_size = 0.8
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.35)
	return s


## A big section panel: dark fill, a soft shadow, a lighter top edge.
static func panel_style() -> StyleBoxFlat:
	var s := style(PANEL_FILL, PANEL_EDGE, RADIUS, 1, 18)
	s.border_width_top = 2
	s.border_color = PANEL_EDGE
	return s


## Draws a panel (with its lit top edge) on a CanvasItem.
static func draw_panel(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_style_box(panel_style(), r)
	var top := style(Color(0, 0, 0, 0), Color(PANEL_TOP, 0.7), RADIUS, 0)
	top.border_width_top = 2
	ci.draw_style_box(top, r)


## A rounded pill with text, centred at `c`. Returns its rect.
static func pill(ci: CanvasItem, c: Vector2, text: String, fs: int, fg: Color, bg: Color, edge: Color = Color(0, 0, 0, 0)) -> Rect2:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs)).x
	var r := Rect2(roundf(c.x - w * 0.5 - 9), roundf(c.y - fs * 0.5 - 4), roundf(w + 18), fs + 8)
	ci.draw_style_box(style(bg, edge, int(r.size.y * 0.5), 1 if edge.a > 0 else 0), r)
	ci.draw_string(font, Vector2(r.position.x + 9, r.position.y + fs + 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), fg)
	return r


## Centred text at baseline y.
## Like text_c, at an exact pixel size (no Ui.fs step).
static func text_px(ci: CanvasItem, x: float, y: float, text: String, px: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(font, Vector2(roundf(x - w * 0.5), roundf(y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func text_c(ci: CanvasItem, x: float, y: float, text: String, fs: int, col: Color, outline := 0) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs)).x
	var at := Vector2(roundf(x - w * 0.5), roundf(y))
	if outline > 0:
		ci.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), outline, Color(0, 0, 0, 0.8))
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), col)


## How hard odds are, as a colour: easy green, then yellow, orange, red, purple.
static func difficulty_color(odds: float) -> Color:
	var d := -log(maxf(odds, 1e-12)) / log(10.0)
	var stops: Array[Color] = [Color("6ee07f"), Color("c8e05a"), Color("f2c14a"), Color("f2873a"), Color("e8504a"), Color("c45cff"), Color("ff6ad5")]
	var k := clampf(d / 1.0, 0.0, stops.size() - 1.001)
	var i := floori(k)
	return stops[i].lerp(stops[i + 1], k - i)


## A chunky game button: a bevel along the bottom, lighter on hover, pushed in when pressed.
static func chunky_button(b: Button, fill: Color, dark: Color, radius: int = 12) -> void:
	var st := chunky_styles(fill, dark, radius)
	for k in st:
		b.add_theme_stylebox_override(k, st[k])


static func chunky_styles(fill: Color, dark: Color, radius: int = 12) -> Dictionary:
	var n := style(fill, dark, radius, 0)
	n.border_width_bottom = 6
	n.border_color = dark
	n.set_content_margin_all(10)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = fill.lightened(0.12)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = fill.darkened(0.08)
	p.border_width_bottom = 2
	p.border_width_top = 4
	p.border_color = Color(dark, 0.0)
	var d := n.duplicate() as StyleBoxFlat
	d.bg_color = Color("2a2830")
	d.border_color = Color("1a1920")
	return {"normal": n, "hover": h, "pressed": p, "disabled": d, "focus": StyleBoxEmpty.new()}


## Section heading: small caps title with a short gold underline.
static func heading(text: String, sub: String = "") -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Main.label(text.to_upper(), 22, Cfg.GOLD)
	t.add_theme_constant_override("outline_size", 0)
	c.add_child(t)   # (user, 2026-12-15: no underline)
	if sub != "":
		var s := Main.label(sub, 15, Cfg.MUTED)
		s.position = Vector2(0, 42)
		c.add_child(s)
	return c


# --- The pixel font (Monogram) for ALL text ------------------------------
# Monogram is drawn on a 16 px grid: crisp only at whole multiples of 16, so every
# text size goes through fs(). The sizes written in the code are the old sizes.

const PIXEL_FONT := "res://fonts/monogram/monogram-extended.ttf"
const SMALL := 16                  # Monogram at 1:1, for tiny labels only
static var _pixel: FontFile


static func pixel_font() -> FontFile:
	if _pixel == null:
		_pixel = (load(PIXEL_FONT) as FontFile).duplicate() as FontFile
		_pixel.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_pixel.hinting = TextServer.HINTING_NONE
		_pixel.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_pixel.generate_mipmaps = false
	return _pixel


## The Monogram size for an old text size: 32 (body), 48, 64, ... always a multiple of 16.
static func fs(old: float) -> int:
	if old <= 22.0:
		return 32
	if old <= 34.0:
		return 48
	return 16 * maxi(4, roundi(old * 1.6 / 16.0))


# --- The user's border art (art/borders/<name>.png), drawn at a whole scale ---------
const ART_SCALE := 3          # border art: one art pixel = 3 screen pixels, like the anvil shapes
const ICON_SCALE := 2         # 16 px icons sit beside 32 px text, whose pixels are 2 px
static var _art := {}

## The texture art/borders/<name>.png, or null when the file is missing.
static func art(name: String) -> Texture2D:
	if _art.has(name):
		return _art[name]
	if name.ends_with("_green") and not FileAccess.file_exists("res://art/borders/%s.png" % name) and not ResourceLoader.exists("res://art/borders/%s.png" % name):
		_art[name] = _greened(art(name.trim_suffix("_green")))
		return _art[name]
	var path := "res://art/borders/%s.png" % name
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			t = ImageTexture.create_from_image(img)
	_art[name] = t
	return t


## Draws a border or icon at `pos` (top left), at a whole-number scale. False if missing.
static func draw_art(ci: CanvasItem, name: String, pos: Vector2, scale := ART_SCALE, mod := Color.WHITE) -> bool:
	var t := art(name)
	if t == null:
		return false
	ci.draw_texture_rect(t, Rect2(pos.round(), t.get_size() * scale), false, mod)
	return true


## The same border with its pink outline turned light green (a fitting pyramid box).
static func _greened(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			# Pink / mauve outline pixels: bright, red and blue above green. The dark fill is skipped.
			if c.a > 0.0 and c.v > 0.3 and c.r > c.g + 0.06 and c.b > c.g + 0.03:
				var k := c.v / 0.85
				img.set_pixel(x, y, Color(0.55 * k, 0.95 * k, 0.55 * k, c.a))
	return ImageTexture.create_from_image(img)


## Which background is on (0 night, 1 swirl); main sets it, the pyramid windows follow it.
static var bg_mode := 0

## Text that sits right on the sky: `night` as always, `day` (darker) on the day sky.
static func on_sky(night: Color, day: Color) -> Color:
	return day if bg_mode == NightSky.DAY else night

const PLAIN_BLACK := false   # true = pure black, no background (user turned the night sky back on, 2026-12-19)


## A soft glow around a border's OUTSIDE, built from its own pixels so it follows the
## rounded corners: `reach` art pixels wide, fading out; never inside the box (its window).
## Drawn at ART_SCALE from (-reach, -reach) art pixels. `step`: the glow's own pixel size, for art
## already at screen size (3 = the borders' pixels).
static func glow_of(name: String, col: Color, reach := 4, step := 1) -> Texture2D:
	var key := "%s|glow|%s|%d|%d" % [name, col.to_html(), reach, step]
	if _art.has(key):
		return _art[key]
	var t := art(name)
	if t == null:
		return null
	var src := t.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width() + reach * 2
	var h := src.get_height() + reach * 2
	var solid := func(x: int, y: int) -> bool:
		var sx := x - reach
		var sy := y - reach
		return sx >= 0 and sy >= 0 and sx < src.get_width() and sy < src.get_height() and src.get_pixel(sx, sy).a > 0.5
	# Outside = transparent pixels reachable from the edge of the padded canvas.
	var outside := PackedByteArray()
	outside.resize(w * h)
	var stack: Array[Vector2i] = [Vector2i(0, 0)]
	outside[0] = 1
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := p + d
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or outside[q.y * w + q.x] == 1 or solid.call(q.x, q.y):
				continue
			outside[q.y * w + q.x] = 1
			stack.append(q)
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			if outside[y * w + x] == 0:
				continue
			var best := 99.0
			for dy in range(-reach, reach + 1):
				for dx in range(-reach, reach + 1):
					if solid.call(x + dx, y + dy):
						best = minf(best, Vector2(ceilf(absf(dx) / step), ceilf(absf(dy) / step)).length())
			if best * step <= reach:
				var k := 1.0 - (best - 1.0) * step / reach
				out.set_pixel(x, y, Color(col, clampf(k * k, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(out)
	_art[key] = tex
	return tex


## A panel style cut from the user's side panel border (9-slice, at 3x like the rest), so
## boxes of any size get the same pink pixel edge and rounded corners. Falls back to code.
static func frame_style(margin := 18, name := "side_panel_224x352") -> StyleBox:
	var key := "%s|frame3x" % name
	var tex: Texture2D = _art.get(key)
	if tex == null and art(name) != null:
		var img := art(name).get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(img.get_width() * ART_SCALE, img.get_height() * ART_SCALE, Image.INTERPOLATE_NEAREST)
		tex = ImageTexture.create_from_image(img)
		_art[key] = tex
	if tex == null:
		return panel_style()
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.set_texture_margin_all(6 * ART_SCALE)     # the whole rounded corner (6 art px), so no curve pixel is stretched
	s.set_content_margin_all(margin)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return s


## A 1 art-pixel outline around a piece of art (4 neighbours: even on slopes), in one colour, on a canvas
## 1 px bigger on every side; draw it 1 art px up-left of the art. Cached.
static func outline_of(name: String, col: Color) -> Texture2D:
	var key := "%s|outline|%s" % [name, col.to_html()]
	if _art.has(key):
		return _art[key]
	var t := art(name)
	if t == null:
		return null
	var src := t.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width() + 2
	var h := src.get_height() + 2
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var hit := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var sx := x - 1 + dx
					var sy := y - 1 + dy
					if absi(dx) + absi(dy) <= 1 and sx >= 0 and sy >= 0 and sx < src.get_width() and sy < src.get_height() and src.get_pixel(sx, sy).a > 0.5:
						hit = true
			if hit:
				out.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(out)
	_art[key] = tex
	return tex


## The box of every tooltip, on the game's theme and the menu's.
static func style_tips(th: Theme) -> void:
	var tip := frame_style(18)      # the user's border (9-slice), like every box
	tip.content_margin_left = 30    # room on the sides (user, 2026-12-24)
	tip.content_margin_right = 30
	tip.content_margin_bottom = 27
	th.set_stylebox("panel", "TooltipPanel", tip)


## The thin pink scroll bar (Hall of Fame, the relics panel).
static func style_scroll_bar(sc: ScrollContainer) -> void:
	var flat := func(c: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.content_margin_left = 4.5
		s.content_margin_right = 4.5
		return s
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size.x = 9
	for s: String in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(s, flat.call(Color("24222e")))
	for s: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(s, flat.call(Color("c78fb4") if s == "grabber" else Color("f0b8dc")))
