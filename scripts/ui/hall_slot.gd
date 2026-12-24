class_name HallSlot
extends Control
## One box in the Hall of Fame, in the pyramid's slot art: a saved trophy, an album combo
## (found: its totem; not yet: dark shapes), a lost kid's poster or empty.

const SIZE := Vector2(204, 312)
const DARK := Color("4a4762")       # an unfound shape
const NAME_MAX := 14                # longer names take two lines
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

static var _dark := {}
static var _frame: StyleBoxTexture

var _trophy := {}
var _combo := {}
var _kid := 0                       # 1-3: a poster of that lost kid
var _found := false
var _parts: Array = []


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS   # the wheel scrolls the page
	var sky := SkyWindow.new()
	var r := ShelfSlot.WINDOW.grow(3)
	sky.position = r.position
	sky.size = r.size
	add_child(sky)


func show_trophy(t: Dictionary) -> void:
	_trophy = t
	_parts = t.parts.map(func(d: Dictionary) -> Part: return Hall.part_from_dict(d))
	tooltip_text = " "


func show_combo(c: Dictionary) -> void:
	_combo = c
	_found = Hall.is_found(c.id)
	if _found:
		_parts = Hall.found_totem(c)
	tooltip_text = " "


## A poster of lost kid `k`: a dark face, no explanation, until it turns up.
func show_kid(k: int) -> void:
	_kid = k


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## "2026-12-24..." as "24 Dec".
static func day(date: String) -> String:
	var p := date.substr(0, 10).split("-")
	return "%d %s" % [int(p[2]), MONTHS[clampi(int(p[1]) - 1, 0, 11)]] if p.size() == 3 else ""


func _make_custom_tooltip(_t: String) -> Object:
	if not _trophy.is_empty():
		return trophy_card(_trophy)
	return combo_card(_combo) if not _combo.is_empty() else null   # empty boxes and posters: none


static func trophy_card(t: Dictionary) -> Control:
	return TooltipCard.build({"title": "1 in %s" % Game.one_in(float(t.odds)), "color": Cfg.GOLD,
		"sections": [[{"row": ["Saved", day(t.date)]}, {"row": ["Run", "#%d" % int(t.get("seed", 0))]}]]})


static func combo_card(c: Dictionary) -> Control:
	var points: Array = Hall.points(c).map(func(s: String) -> Dictionary: return {"text": "- " + s})
	var last: Array = [{"row": ["Chance now", "1 in %s" % Game.one_in(Hall.combo_odds(c, Game.mods()))]}]
	if Hall.is_found(c.id):
		last.append({"row": ["Found", day(Hall.found_date(c.id))]})
	return TooltipCard.build({"title": c.name, "color": Cfg.GOLD if Hall.is_found(c.id) else Cfg.TEXT,
		"sections": [points, last, [{"text": "Straight from the forge: no strikes, potions or bench parts.", "color": TooltipCard.SUB}]]})


func _draw() -> void:
	Ui.draw_art(self, ShelfSlot.BOX_ART, Vector2.ZERO)
	var x := SIZE.x * 0.5
	var faint := Color(Cfg.MUTED, HallScreen.FAINT)
	var win := ShelfSlot.WINDOW
	if not _trophy.is_empty():
		Ui.text_px(self, x, 60, "1 in", 32, Cfg.TEXT)
		Ui.text_px(self, x, 92, Game.one_in(float(_trophy.odds)), 32, Cfg.GOLD)
		Ui.text_px(self, x, 296, day(_trophy.date), 32, faint)
	elif not _combo.is_empty():
		var lines := [_combo.name]
		if String(_combo.name).length() > NAME_MAX:
			lines = String(_combo.name).split(" ", true, 1)
		for i in lines.size():
			Ui.text_px(self, x, (60 if lines.size() == 2 else 76) + i * 32, lines[i], 32, Cfg.GOLD if _found else Cfg.TEXT)
		if _found:
			Ui.text_px(self, x, 296, day(Hall.found_date(_combo.id)), 32, faint)
	elif _kid > 0:
		var date := Hall.kid_date(_kid)
		Ui.text_px(self, x, 76, "FOUND" if date != "" else "MISSING", 32, Cfg.GOLD if date != "" else Cfg.TEXT)
		Ui.text_px(self, x, 296, day(date), 32, faint)
		var fr := ShapeArt.frame_image(ShapeArt.LOST + _kid, false, 0.0)
		var t: Texture2D = ShapeArt.texture(ShapeArt.LOST + _kid, Cfg.Col.RED, false, 0.0).tex if date != "" else _dark_texture(fr)
		draw_texture_rect(t, Rect2((win.get_center() - t.get_size() * 1.5).round(), t.get_size() * 3.0), false)
		return
	else:
		Ui.text_px(self, x, 76, "Empty", 32, faint)
		return
	if not _parts.is_empty():
		PartDraw.draw_totem(self, Rect2(win.get_center().x - 22, win.position.y + 3, 44, 132), _parts)
		return
	for i in 3:
		_draw_dark(_combo.parts[i], Vector2(win.get_center().x, win.position.y + 25 + i * 44))


## An unfound part: its shape in one dark colour (the wild shape keeps changing), "?" for any.
func _draw_dark(spec: Dictionary, c: Vector2) -> void:
	var shape := int(Hall.SHAPES.get(spec.get("shape", "any"), -1))
	if shape < 0:
		Ui.text_px(self, c.x, c.y + 10, "?", 32, DARK.lightened(0.25))
		return
	var fr := ShapeArt.frame_image(shape, true, PartDraw.time())
	if fr.img == null:
		return
	var t := _dark_texture(fr)
	draw_texture_rect(t, Rect2((c - t.get_size()).round(), t.get_size() * 2.0), false)


static func _dark_texture(fr: Dictionary) -> Texture2D:
	if not _dark.has(fr.key):
		var im := (fr.img as Image).duplicate() as Image
		for y in im.get_height():
			for px in im.get_width():
				if im.get_pixel(px, y).a > 0.1:
					im.set_pixel(px, y, DARK)
		_dark[fr.key] = ImageTexture.create_from_image(im)
	return _dark[fr.key]


## The slot art's window border alone, stretchable (for a bigger window).
static func window_frame() -> StyleBox:
	if _frame == null:
		var k := Ui.ART_SCALE
		var img := Ui.art(ShelfSlot.BOX_ART).get_image().get_region(Rect2i(Rect2(ShelfSlot.WINDOW.position / k, ShelfSlot.WINDOW.size / k).grow(1)))
		img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
		_frame = StyleBoxTexture.new()
		_frame.texture = ImageTexture.create_from_image(img)
		_frame.set_texture_margin_all(6 * k)
	return _frame
