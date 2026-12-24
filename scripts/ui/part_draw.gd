class_name PartDraw
extends RefCounted
## Draws parts procedurally on any CanvasItem: tile, rarity frame and glow, shapes,
## rainbow swirl (a hue fan that turns with time), doubles side by side.


static func time() -> float:
	return Time.get_ticks_msec() / 1000.0


## The whole part inside `rect` (a square tile). `part` may be null (an empty tile).
static func draw_part(ci: CanvasItem, rect: Rect2, part: Part, dim := false, pop := 1.0, blink := false) -> void:
	if part != null and _draw_part_art(ci, rect, part, dim, pop, blink):
		return
	# Tile: dark, a touch lighter at the top.
	ci.draw_rect(rect, Color("191820"))
	ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.45)), Color(1, 1, 1, 0.025))
	if part == null:
		_frame(ci, rect, Color("2c2c36"), 2)
		return
	draw_rarity(ci, rect, part.rarity)
	var c := rect.get_center()
	var s := rect.size.x
	if part.is_double():
		var r := s * 0.2 * pop
		draw_shape(ci, part.shape, part.color, c + Vector2(-s * 0.22, 0), r)
		draw_shape(ci, part.shape2, part.color2, c + Vector2(s * 0.22, 0), r)
	else:
		draw_shape(ci, part.shape, part.color, c, s * 0.32 * pop)
	if dim:
		ci.draw_rect(rect, Color(0, 0, 0, 0.55))


## The user's pixel art (ShapeArt): no tile, no frame, the rarity is a glow of rings.
## False when the art is missing or the tile is too small, so the code shapes draw instead.
static func _draw_part_art(ci: CanvasItem, rect: Rect2, part: Part, dim: bool, pop: float, blink := false) -> bool:
	var s := rect.size.x
	var c := rect.get_center()
	var seed_ := int(part.get_instance_id() % 997)
	if part.lost > 0:
		# A lost kid: always the 32 px art, 1:1 where the others use their small art (user, 2026-12-24).
		var pk := ShapeArt.pick(s)
		if pop > 0.0 and not pk.is_empty():
			ShapeArt.draw(ci, ShapeArt.LOST + part.lost, Cfg.Col.RED, part.rarity, c, false, 1 if pk[0] else pk[1], seed_)
		if dim:
			ci.draw_rect(rect, Color(0, 0, 0, 0.55))
		return true
	if part.is_double():
		if s < 40.0 or not ShapeArt.has_art(part.shape, true) or not ShapeArt.has_art(part.shape2, true):
			return false
		if pop > 0.0:
			var k := 3 if s >= 96.0 else 2
			ShapeArt.draw(ci, part.shape, part.color, part.rarity, c + Vector2(-s * 0.22, 0).round(), true, k, seed_)
			ShapeArt.draw(ci, part.shape2, part.color2, part.rarity, c + Vector2(s * 0.22, 0).round(), true, k, seed_ + 1)
	else:
		var pk := ShapeArt.pick(s)
		if pk.is_empty() or not ShapeArt.has_art(part.shape, pk[0]):
			return false
		if pop > 0.0:
			ShapeArt.draw(ci, part.shape, part.color, part.rarity, c, pk[0], pk[1], seed_, blink)
	if dim:
		ci.draw_rect(rect, Color(0, 0, 0, 0.55))
	return true


static func draw_rarity(ci: CanvasItem, rect: Rect2, rarity: int) -> void:
	var col := Cfg.RARITY_COLORS[rarity]
	match rarity:
		Cfg.Rarity.COMMON:
			_frame(ci, rect, col, 2)
		Cfg.Rarity.UNCOMMON:
			_frame(ci, rect, col, 2)
		Cfg.Rarity.RARE:
			_glow(ci, rect, col, 3, 0.18)
			_frame(ci, rect, col, 3)
		Cfg.Rarity.EPIC:
			_glow(ci, rect, col, 6, 0.28)
			_frame(ci, rect, col, 4)
		Cfg.Rarity.LEGENDARY:
			var t := time()
			var pulse := 0.5 + 0.5 * sin(t * 4.0)
			# Molten: the orange runs hot toward yellow-white as it breathes.
			var bright := col.lerp(Color("ffe9a0"), 0.6 * pulse)
			# A warm orange wash inside, a wide breathing glow outside, a thick bright frame.
			ci.draw_rect(rect.grow(-4), Color(col, 0.10 + 0.08 * pulse))
			_glow(ci, rect, col, 10 + roundi(6 * pulse), 0.35 + 0.25 * pulse)
			_frame(ci, rect, bright, 5)
			_sparkles(ci, rect, col, t)
		Cfg.Rarity.MYTHIC:
			var t := time()
			# A heartbeat: two quick pulses, then a rest.
			var ph := fposmod(t * 1.1, 1.0)
			var beat := maxf(exp(-pow((ph - 0.08) * 14.0, 2.0)), 0.7 * exp(-pow((ph - 0.3) * 14.0, 2.0)))
			var bright := col.lerp(Color.WHITE, 0.5 * beat)
			ci.draw_rect(rect.grow(-4), Color(col, 0.12 + 0.12 * beat))
			_glow(ci, rect, col, 14 + roundi(8 * beat), 0.45 + 0.35 * beat)
			_frame(ci, rect, Color("2a0004"), 7)
			_frame(ci, rect.grow(-1), bright, 5)
			_embers(ci, rect, col, t)


## Little molten twinkles around a legendary tile: plus-shaped pixels popping in and out.
static func _sparkles(ci: CanvasItem, rect: Rect2, col: Color, t: float) -> void:
	for i in 6:
		var phase := fposmod(t * 0.9 + i * 0.37, 1.0)
		var a := sin(phase * PI)
		if a <= 0.05:
			continue
		var seed_ := floori(t * 0.9 + i * 0.37) * 7 + i * 13
		var side := seed_ % 4
		var k := fposmod(seed_ * 0.618, 1.0)
		var p: Vector2
		match side:
			0: p = Vector2(rect.position.x + rect.size.x * k, rect.position.y - 6)
			1: p = Vector2(rect.end.x + 6, rect.position.y + rect.size.y * k)
			2: p = Vector2(rect.position.x + rect.size.x * k, rect.end.y + 6)
			_: p = Vector2(rect.position.x - 6, rect.position.y + rect.size.y * k)
		p = p.round()
		var arm := roundf(2.0 + 3.0 * a)
		var c := col.lerp(Color("fff0b8"), 0.65)
		c.a = a
		ci.draw_rect(Rect2(p.x - arm, p.y - 1, arm * 2 + 1, 3), c)
		ci.draw_rect(Rect2(p.x - 1, p.y - arm, 3, arm * 2 + 1), c)


## Filled rect border, whole pixels, drawn inside the rect.
static func _frame(ci: CanvasItem, r: Rect2, col: Color, w: int) -> void:
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, w), Vector2(w, r.size.y - 2 * w)), col)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - w, w), Vector2(w, r.size.y - 2 * w)), col)


## Soft glow: rings outside the rect, fading out.
static func _glow(ci: CanvasItem, r: Rect2, col: Color, depth: int, alpha: float) -> void:
	for i in depth:
		var k := 1.0 - float(i) / depth
		var c := Color(col, alpha * k * k)
		_frame(ci, r.grow(i + 1), c, 1)


static func shape_points(shape: int, center: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match shape:
		Cfg.Shape.CIRCLE:
			for i in 32:
				var a := TAU * i / 32.0
				pts.append(center + Vector2(cos(a), sin(a)) * r)
		Cfg.Shape.SQUARE:
			var h := r * 0.84
			pts.append_array([center + Vector2(-h, -h), center + Vector2(h, -h), center + Vector2(h, h), center + Vector2(-h, h)])
		Cfg.Shape.TRIANGLE:
			var c := center + Vector2(0, r * 0.12)
			for i in 3:
				var a := -PI / 2 + TAU * i / 3.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 1.08)
		Cfg.Shape.STAR:
			var c := center + Vector2(0, r * 0.06)
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				var rr := r * 1.1 if i % 2 == 0 else r * 0.47
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
		Cfg.Shape.WILD:
			pts = wild_points(center, r, time())
	return pts


## `tint` (if not transparent) replaces the part colour, e.g. a neutral grey for legends.
static func draw_shape(ci: CanvasItem, shape: int, color: int, center: Vector2, r: float, tint := Color(0, 0, 0, 0)) -> void:
	if tint.a <= 0.0:
		var pk := ShapeArt.pick(r * 2.0)
		if not pk.is_empty() and ShapeArt.has_art(shape, pk[0]) and ShapeArt.draw(ci, shape, color, Cfg.Rarity.COMMON, center, pk[0], pk[1]):
			return
	var pts := shape_points(shape, center, r)
	# The wild shape, and a red triangle with Triangle Truth, shimmer: they count as every shape.
	if shape == Cfg.Shape.WILD or (Part.red_triangle_wild and shape == Cfg.Shape.TRIANGLE and color == Cfg.Col.RED):
		_wild_glow(ci, pts, center, color)
	var mid := center
	if shape == Cfg.Shape.TRIANGLE:
		mid = center + Vector2(0, r * 0.12)
	var t := time()
	var n := pts.size()
	var rainbow := color == Cfg.Col.RAINBOW and tint.a <= 0.0
	var base := tint if tint.a > 0.0 else Cfg.PART_COLORS[mini(color, 3)]
	if r < 1.0:
		return
	# A soft shadow under the shape instead of an outline.
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, maxf(2.0, r * 0.09)))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	# Fan of triangles from the middle: lighter centre, or a turning hue swirl.
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var ca: Color
		var cb: Color
		var cm: Color
		if rainbow:
			ca = _hue(mid, a, t)
			cb = _hue(mid, b, t)
			cm = Color.from_hsv(fposmod(t * 0.25, 1.0), 0.25, 1.0)
		else:
			# Lit from above: lighter toward the top, deeper toward the bottom.
			ca = _shade(base, a, mid, r)
			cb = _shade(base, b, mid, r)
			cm = base.lightened(0.22)
		ci.draw_polygon(PackedVector2Array([mid, a, b]), PackedColorArray([cm, ca, cb]))


static func _shade(base: Color, p: Vector2, mid: Vector2, r: float) -> Color:
	var k := clampf((p.y - mid.y) / r, -1.0, 1.0)
	return base.darkened(0.18 * k) if k > 0.0 else base.lightened(-0.12 * k)


static func _hue(mid: Vector2, p: Vector2, t: float) -> Color:
	var a := (p - mid).angle() / TAU
	return Color.from_hsv(fposmod(a + t * 0.35, 1.0), 0.8, 1.0)


## A totem as a small column of three tiles inside `rect` (the shelf shows placed totems this way).
static func draw_totem(ci: CanvasItem, rect: Rect2, totem: Array) -> void:
	var tile := minf(rect.size.x, rect.size.y / 3.0)
	var x := rect.position.x + (rect.size.x - tile) * 0.5
	var y := rect.position.y + (rect.size.y - tile * 3.0) * 0.5
	for i in 3:
		var p: Part = totem[i] if i < totem.size() else null
		draw_part(ci, Rect2(x, y + i * tile, tile, tile).grow(-2), p)


## Embers rising off a mythic tile: small red-orange squares drifting up and fading.
static func _embers(ci: CanvasItem, rect: Rect2, col: Color, t: float) -> void:
	for i in 10:
		var life := fposmod(t * 0.7 + i * 0.137, 1.0)
		var seed_ := floori(t * 0.7 + i * 0.137) * 11 + i * 17
		var x := rect.position.x + rect.size.x * fposmod(seed_ * 0.6180339, 1.0)
		x += sin(t * 3.0 + i) * 4.0
		var y := rect.position.y + 6 - life * 46.0
		var c := col.lerp(Color("ffb347"), fposmod(seed_ * 0.37, 1.0) * 0.7)
		c.a = (1.0 - life) * 0.9
		var s := 2.0 + 3.0 * (1.0 - life)
		ci.draw_rect(Rect2(Vector2(x, y).round(), Vector2(s, s)), c)


# --- The wild shape --------------------------------------------------------
# A blob that slowly morphs circle -> square -> triangle -> star and round again,
# WILD_HOLD s on each shape plus WILD_MORPH s of melting between them, with a soft glow.

const WILD_ORDER := [Cfg.Shape.CIRCLE, Cfg.Shape.SQUARE, Cfg.Shape.TRIANGLE, Cfg.Shape.STAR]
const WILD_HOLD := 1.4
const WILD_MORPH := 0.8
const WILD_RAYS := 48
const WILD_BLOB := 0.3     # always this much rounder than the real shape, so it never passes for one
const WILD_WOBBLE := 0.05


static func wild_points(center: Vector2, r: float, t: float) -> PackedVector2Array:
	var step := WILD_HOLD + WILD_MORPH
	var k := fposmod(t, step * WILD_ORDER.size())
	var i := floori(k / step)
	var into := k - i * step
	var w := 0.0 if into < WILD_HOLD else (into - WILD_HOLD) / WILD_MORPH
	w = w * w * (3.0 - 2.0 * w)  # ease in and out
	var a := _radial(WILD_ORDER[i], center, r)
	var b := _radial(WILD_ORDER[(i + 1) % WILD_ORDER.size()], center, r)
	var round_ := _radial(Cfg.Shape.CIRCLE, center, r * 0.95)
	var out := PackedVector2Array()
	for j in WILD_RAYS:
		# A wobble so it never sits still: it is alive.
		var wob := 1.0 + WILD_WOBBLE * sin(t * 3.0 + j * 0.9) * sin(t * 1.7 + j * 0.37)
		var p := a[j].lerp(b[j], w).lerp(round_[j], WILD_BLOB)
		out.append(center + (p - center) * wob)
	return out


## The shape's outline as WILD_RAYS points, one per ray from the centre, so any two
## shapes line up point for point and can be blended.
static func _radial(shape: int, center: Vector2, r: float) -> PackedVector2Array:
	var poly := shape_points(shape, center, r)
	var out := PackedVector2Array()
	for j in WILD_RAYS:
		var ang := -PI / 2 + TAU * j / WILD_RAYS
		var d := Vector2(cos(ang), sin(ang))
		var best := INF
		for e in poly.size():
			var hit = Geometry2D.segment_intersects_segment(center, center + d * r * 3.0, poly[e], poly[(e + 1) % poly.size()])
			if hit != null:
				best = minf(best, (hit as Vector2).distance_to(center))
		out.append(center + d * (r if best == INF else best))
	return out


## A soft halo in the part's colour behind the wild shape, breathing slowly.
static func _wild_glow(ci: CanvasItem, pts: PackedVector2Array, center: Vector2, color: int) -> void:
	var t := time()
	var col := Color.from_hsv(fposmod(t * 0.25, 1.0), 0.5, 1.0) if color == Cfg.Col.RAINBOW else Cfg.PART_COLORS[mini(color, 3)]
	for ring in 4:
		var grow := 1.08 + 0.07 * ring + 0.03 * sin(t * 2.2)
		var halo := PackedVector2Array()
		for p in pts:
			halo.append(center + (p - center) * grow)
		ci.draw_colored_polygon(halo, Color(col, 0.09 - 0.02 * ring))


# --- Potions -------------------------------------------------------------
# A potion's art: art/borders/potion_<id>.png (16 px, drawn at a whole-number scale), else a
# small pixel flask drawn here. The Wild Card's liquid cycles through the colours.
const _FLASK := [
	"....####....",
	"....#..#....",
	"....#..#....",
	"...##..##...",
	"..#......#..",
	".#........#.",
	"#..........#",
	"#..........#",
	"#..........#",
	"#..........#",
	".#........#.",
	"..########..",
]


static func draw_potion(ci: CanvasItem, rect: Rect2, id: StringName, pop := 1.0) -> void:
	if pop <= 0.0:
		return
	var t := Ui.art("potion_%s" % Cfg.potion(id).get("art", id))
	if t != null:
		# Exactly Ui.ART_SCALE (3x, like the relics), smaller only when the rect is too small;
		# the pop-in steps through whole scales.
		var fit := mini(Ui.ART_SCALE, maxi(1, int(rect.size.x / t.get_width())))
		var k := maxi(1, roundi(fit * pop))
		var sz := t.get_size() * k
		ci.draw_texture_rect(t, Rect2((rect.get_center() - sz * 0.5).round(), sz), false)
		return
	var k := maxi(1, int(rect.size.x * 0.6 * pop / 12.0))
	var at := (rect.get_center() - Vector2(12, 12) * k * 0.5).round()
	var hue := fmod(time() * 0.25, 1.0)
	for y in _FLASK.size():
		var row: String = _FLASK[y]
		for x in row.length():
			var px := Rect2(at + Vector2(x, y) * k, Vector2(k, k))
			if row[x] == "#":
				ci.draw_rect(px, Color("d9d4e6"))
			elif y >= 5 and y <= 10 and x > 0 and x < 11 and row.find("#") < x and row.rfind("#") > x:
				var liquid := Color.from_hsv(fmod(hue + x * 0.06 + y * 0.03, 1.0), 0.7, 0.95)
				ci.draw_rect(px, liquid)
			elif y >= 1 and y <= 3 and row.find("#") < x and row.rfind("#") > x:
				ci.draw_rect(px, Color(1, 1, 1, 0.12))
	# A glint on the glass.
	ci.draw_rect(Rect2(at + Vector2(3, 6) * k, Vector2(k, k * 2)), Color(1, 1, 1, 0.7))
