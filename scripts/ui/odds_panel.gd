class_name OddsPanel
extends Control
## The live chances of one part of a forge, in three columns: rarity, shape, colour
## (the rare extras, wild shape, rainbow and double, are their own lines). Read from
## Game.mods() every redraw, so a relic's change shows the moment it is bought: a raised
## chance is green, a shrunk one red, and common shows "floor" once rarity
## relics have pushed it down to Cfg.COMMON_FLOOR. Hover a line for the base chance and
## the chance of at least one in a forge of 3.

const COL_W := 205.0                       # average, for the panel size
const TABLE_W := 601.0   # from the first column's left to the last number's right edge (COL_X[2] + COL_WIDTH[2] - 14)
const COL_X: Array[float] = [0.0, 219.0, 425.0]   # where each column starts (even gaps, no icons)
const COL_WIDTH: Array[float] = [216.0, 203.0, 190.0]  # rarity, shape, colour
const ROW := 36.0
const TOP := 0.0   # (user, 2026-12-16) no column titles: minimal, more air
const FS := 16
const NEUTRAL := Color("b9b6c4")


func _init() -> void:
	custom_minimum_size = Vector2(COL_W * 3, TOP + ROW * 6)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	Game.odds_changed.connect(queue_redraw)
	Game.relic_gained.connect(func(_id: StringName) -> void: queue_redraw())
	Game.changed.connect(queue_redraw)
	Game.bench_changed.connect(queue_redraw)


## Nothing here moves, and working the chances out every frame made late runs lag (2027-01-01):
## it redraws when something changes, and a few times a second for what no signal tells.
const LOOK := 0.25
var _look_t := 0.0


func _process(d: float) -> void:
	_look_t += d
	if _look_t >= LOOK:
		_look_t = 0.0
		queue_redraw()


## Every line: [column, row, kind, index, name, now, base].
func _lines(m: Dictionary = Game.mods()) -> Array:
	var b := Chances.base()
	var out: Array = []
	for r in 6:
		out.append([0, r, "rarity", r, Cfg.RARITY_NAMES[r].capitalize(), m.rarity[r], b.rarity[r]])
	for s in 5:
		out.append([1, s, "shape", s, "Wild" if s == Cfg.Shape.WILD else Cfg.SHAPE_NAMES[s].capitalize(), m.shape[s], b.shape[s]])
	out.append([1, 5, "double", 0, "Double", m.double, b.double])
	for c in 5:
		out.append([2, c, "color", c, Cfg.COLOR_NAMES[c].capitalize(), m.color[c], b.color[c]])
	return out


func _draw() -> void:
	var font := get_theme_default_font()
	var m := Game.mods()
	var floor_hit := Chances.common_maxed(m)
	for l: Array in _lines(m):
		var x: float = COL_X[l[0]]
		var y: float = TOP + l[1] * ROW
		# No icons (user, 2026-12-16): every line is just its name, in its colour.
		var name_x := x
		var name_col := NEUTRAL
		if l[2] == "rarity":
			name_col = Cfg.RARITY_COLORS[l[3]] if l[3] > 0 else NEUTRAL
		elif l[2] == "color" and l[3] != Cfg.Col.RAINBOW:
			name_col = Cfg.PART_COLORS[l[3]]
		if l[2] == "color" and l[3] == Cfg.Col.RAINBOW:
			var lx := name_x
			for k in l[4].length():
				draw_string(font, Vector2(lx, y + 23), l[4][k], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS), Words.RAINBOW[k % Words.RAINBOW.size()])
				lx += font.get_string_size(l[4][k], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS)).x
		else:
			draw_string(font, Vector2(name_x, y + 23), l[4], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS), name_col)
		var now: float = l[5]
		var base: float = l[6]
		var txt := "%.2f%%" % (now * 100.0) if now >= 0.0001 else Odds.pct(now)
		var col := Cfg.TEXT
		if now > base + 1e-9:
			col = Cfg.GOOD

		elif now < base - 1e-9:
			col = Cfg.BAD   # lower than its starting chance

		# No arrows: green = raised, dim = lowered. A gap before the next column.
		var right := x + COL_WIDTH[l[0]] - 14
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS)).x
		draw_string(font, Vector2(roundf(right - w), y + 23), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS), col)
		if l[2] == "rarity" and l[3] == 0 and floor_hit:
			draw_string(font, Vector2(x + 36, y + 36), "floor", HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(12), Cfg.BAD)


func _icon(kind: String, i: int, r: Rect2) -> void:
	var c := r.get_center()
	match kind:
		"rarity":
			draw_rect(r, Color("1b1b23"))
			PartDraw.draw_rarity(self, r, i)
		"shape":
			PartDraw.draw_shape(self, i, Cfg.Col.RAINBOW, c, 10.0, NEUTRAL)
		"double":
			PartDraw.draw_shape(self, Cfg.Shape.CIRCLE, 0, c + Vector2(-6, 0), 7.0, NEUTRAL)
			PartDraw.draw_shape(self, Cfg.Shape.SQUARE, 0, c + Vector2(6, 0), 7.0, NEUTRAL)
		"color":
			PartDraw.draw_shape(self, Cfg.Shape.CIRCLE, i, c, 10.0)


func tip_text(at: Vector2) -> String:
	for l: Array in _lines():
		var rect := Rect2(COL_X[l[0]], TOP + l[1] * ROW, COL_WIDTH[l[0]], ROW)
		if not rect.has_point(at):
			continue
		var now: float = l[5]
		var t := "%s: %s per part" % [l[4], Odds.pct(now)]
		if not is_equal_approx(now, float(l[6])):
			t += " (without relics %s)" % Odds.pct(l[6])
		t += "\nAt least one in a forge of 3: %s" % Odds.pct(1.0 - pow(1.0 - now, 3.0))
		match [l[2], l[3]]:
			["shape", Cfg.Shape.WILD]: t += "\nThe wild shape counts as every shape."
			["color", Cfg.Col.RAINBOW]: t += "\nRainbow counts as every colour."
			["double", 0]: t += "\nA double fills one spot and counts as both shapes."
			["rarity", 0]: t += "\nRarity relics take from common, never below %s." % Cfg.pct0(Cfg.COMMON_FLOOR)
		return t
	return ""
