class_name BinZone
extends Control
## The bin: shows up only while a bench part or potion is dragged. Drop it in to recycle it
## for its normal value. Hovering with a part shows what it pays.

var _hot := false          # a bench part is over it
var _price := 0
var _show := 0.0           # 0 hidden .. 1 shown (eases)
const BAR_H := 66           # the wide bar under a full bench: 22 art px
var wide := false           # the wide bar under the bench, not a tile at its end
var offset := Vector2.ZERO  # the bar's place from the bench row's top left


func _init(px: int = 96, bar := Vector2.ZERO) -> void:
	wide = bar != Vector2.ZERO
	custom_minimum_size = bar if wide else Vector2(px, px)
	size = custom_minimum_size
	# The bar sits outside the row's layout, placed from the row each frame.
	top_level = wide
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = " "


func _process(delta: float) -> void:
	if wide and get_parent() is Control:
		global_position = (get_parent() as Control).global_position + offset
	var dragging := _dragging_bench_part()
	_show = move_toward(_show, 1.0 if dragging else 0.0, delta * 8.0)
	if not dragging or not get_global_rect().has_point(get_global_mouse_position()):
		_hot = false
	mouse_filter = Control.MOUSE_FILTER_STOP if _show > 0.0 else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _dragging_bench_part() -> bool:
	if not get_viewport().gui_is_dragging():
		return false
	var d: Variant = get_viewport().gui_get_drag_data()
	return d is Dictionary and d.get("src", "") == "bench"


func _draw() -> void:
	if _show <= 0.0:
		return
	var a := _show
	if wide:
		_draw_bar(a)
		return
	# The user's art: the bench tile border with the 16 px bin icon at 3x in the middle.
	if Ui.art("bin_icon_16") != null:
		Ui.draw_art(self, "bench_tile_42x42", Vector2.ONE * roundf((size.x - BenchRow.BORDER_PX) * 0.5), Ui.ART_SCALE, Color(1, 1, 1, a))
		var ic := Color(1, 0.55, 0.55, a) if _hot else Color(1, 1, 1, a)
		Ui.draw_art(self, "bin_icon_16", Vector2(24, 24 - (6 if _hot else 0)), Ui.ART_SCALE, ic)
		if _hot:
			Ui.text_px(self, size.x * 0.5, size.y + 44, "Recycle %d" % _price, 32, Color(Cfg.GOLD, a))
		return
	var r := Rect2(Vector2.ZERO, size).grow(-4)
	var line := Cfg.BAD if _hot else Color("6a6478")
	draw_rect(r, Color(0.42, 0.08, 0.08, 0.35 * a) if _hot else Color(0.1, 0.1, 0.13, 0.9 * a))
	PartDraw._frame(self, r, Color(line, a), 2)
	# A simple bin: lid, body with three slats.
	var c := r.get_center() + Vector2(0, -8)
	var body := Rect2(c.x - 16, c.y - 8, 32, 34)
	var col := Color(Cfg.BAD if _hot else Cfg.MUTED, a)
	var lift := -5.0 if _hot else 0.0
	draw_rect(Rect2(c.x - 21, c.y - 16 + lift, 42, 5), col)
	draw_rect(Rect2(c.x - 6, c.y - 21 + lift, 12, 5), col)
	PartDraw._frame(self, body, col, 3)
	for k in 3:
		draw_rect(Rect2(body.position.x + 8 + k * 7, body.position.y + 7, 2, body.size.y - 14), col)
	var font := get_theme_default_font()
	var t := "Recycle %d" % _price if _hot else "Bin"
	var fs := 15
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs)).x
	draw_string(font, Vector2(roundf(r.get_center().x - w * 0.5), r.end.y - 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), Color(Cfg.GOLD if _hot else Cfg.MUTED, a))


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and data.get("src", "") == "bench" and int(data.i) < Game.bench.size() and Game.bench[data.i] != null
	_hot = ok
	_price = Game.bench_recycle_value(int(data.i)) if ok else 0
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	_hot = false
	Game.bin_bench(int(data.i))


func _get_tooltip(_at: Vector2) -> String:
	return "Bin: drop a bench part here to recycle it for its full value (a potion for %d)." % Cfg.POTION_RECYCLE if _show > 0.0 else ""


## The wide bar: the bench tile border stretched along (its corners kept whole), the bin icon in
## the middle and, while a part is over it, what recycling pays beside it.
func _draw_bar(a: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	var style := Ui.frame_style(0, "bench_tile_42x42")
	if style is StyleBoxTexture:
		(style as StyleBoxTexture).modulate_color = Color(1, 1, 1, a)
		draw_style_box(style, r)
	else:
		draw_rect(r.grow(-4), Color(0.1, 0.1, 0.13, 0.9 * a))
		PartDraw._frame(self, r.grow(-4), Color(Color("6a6478"), a), 2)
	if _hot:
		draw_rect(r.grow(-9), Color(0.42, 0.08, 0.08, 0.35 * a))
	var ic := Color(1, 0.55, 0.55, a) if _hot else Color(1, 1, 1, a)
	var icon_w := 16 * Ui.ART_SCALE
	var text := "Recycle %d" % _price if _hot else ""
	var font := ThemeDB.fallback_font
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x if text != "" else 0.0
	var space := 18.0 if text != "" else 0.0
	var x := roundf((size.x - icon_w - space - tw) * 0.5)
	var y := roundf((size.y - icon_w) * 0.5)
	if Ui.art("bin_icon_16") != null:
		Ui.draw_art(self, "bin_icon_16", Vector2(x, y - (3 if _hot else 0)), Ui.ART_SCALE, ic)
	if text != "":
		draw_string(font, Vector2(x + icon_w + space, roundf(size.y * 0.5 + 11)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(Cfg.GOLD, a))
