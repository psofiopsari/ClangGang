class_name RarityLegend
extends Control
## The five rarities with their frames and chances: per part, and per forge
## (at least one of the weapon's 3 parts). Built from the config weights.

const ROW := 40.0


func _init() -> void:
	custom_minimum_size = Vector2(560, 46 + ROW * 6)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()  # the legendary swatch pulses


func _draw() -> void:
	var font := get_theme_default_font()
	_right(font, "Each part", 300, 22, 16, Cfg.MUTED)
	_right(font, "Each forge", 470, 22, 16, Cfg.MUTED)
	for r in Cfg.RARITY_WEIGHTS.size():
		var y := 40.0 + r * ROW
		var sw := Rect2(10, y, 26, 26)
		draw_rect(sw, Color("1b1b23"))
		PartDraw.draw_rarity(self, sw, r)
		var col := Cfg.RARITY_COLORS[r] if r > 0 else Color("b8b8c4")
		draw_string(font, Vector2(52, y + 20), Cfg.RARITY_NAMES[r].capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
		var p := Odds.rarity_chance(r)
		_right(font, Odds.pct(p), 300, y + 20, 20, Cfg.TEXT)
		var any := 1.0 - pow(1.0 - p, 3.0)
		_right(font, Odds.pct(any), 470, y + 20, 20, Cfg.TEXT)


func _right(font: Font, t: String, x: float, y: float, fs: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(roundf(x - w), y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
