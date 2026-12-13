class_name OddsPanel
extends Control
## The live chances of one part of a forge, in three columns: rarity, shape, colour
## (the rare extras, wild shape, rainbow and double, are their own lines). Read from
## Game.mods() every redraw, so a relic's change shows the moment it is bought: a raised
## chance is green with ▲, a shrunk one dimmer with ▼, and common shows "floor" once rarity
## relics have pushed it down to Cfg.COMMON_FLOOR. Hover a line for the base chance and
## the chance of at least one in a forge of 3.

const COL_W := 208.0
const ROW := 36.0
const TOP := 34.0
const FS := 16
const NEUTRAL := Color("b9b6c4")


func _init() -> void:
	custom_minimum_size = Vector2(COL_W * 3, TOP + ROW * 6)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = " "  # any text, so _get_tooltip is asked


func _ready() -> void:
	Game.odds_changed.connect(queue_redraw)
	Game.relic_gained.connect(func(_id: StringName) -> void: queue_redraw())
	Game.changed.connect(queue_redraw)


func _process(_d: float) -> void:
	queue_redraw()  # the wild shape morphs, the rainbow turns


## Every line: [column, row, kind, index, name, now, base].
func _lines() -> Array:
	var m := Game.mods()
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
	var heads := ["Rarity", "Shape", "Colour"]
	for i in 3:
		draw_string(font, Vector2(i * COL_W, 20), heads[i], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(16), Cfg.MUTED)
	var floor_hit := Chances.common_maxed(Game.mods())
	for l: Array in _lines():
		var x: float = l[0] * COL_W
		var y: float = TOP + l[1] * ROW
		var icon := Rect2(x, y + 4, 26, 26)
		_icon(l[2], l[3], icon)
		var name_col := NEUTRAL
		if l[2] == "rarity":
			name_col = Cfg.RARITY_COLORS[l[3]] if l[3] > 0 else NEUTRAL
		draw_string(font, Vector2(x + 32, y + 23), l[4], HORIZONTAL_ALIGNMENT_LEFT, COL_W - 92, Ui.fs(FS), name_col)
		var now: float = l[5]
		var base: float = l[6]
		var txt := "%.1f%%" % (now * 100.0) if now >= 0.001 else Odds.pct(now)
		var col := Cfg.TEXT
		var mark := ""
		if now > base + 1e-9:
			col = Cfg.GOOD
			mark = "▲"
		elif now < base - 1e-9:
			col = Color(Cfg.TEXT, 0.55)
			mark = "▼"
		var right := x + COL_W - 14
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS)).x
		draw_string(font, Vector2(roundf(right - w), y + 23), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(FS), col)
		if mark != "":
			draw_string(font, Vector2(right + 3, y + 22), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(11), col)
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


func _get_tooltip(at: Vector2) -> String:
	for l: Array in _lines():
		var rect := Rect2(l[0] * COL_W, TOP + l[1] * ROW, COL_W - 8, ROW)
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
