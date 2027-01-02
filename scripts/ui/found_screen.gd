class_name FoundScreen
extends Control
## LOST AND FOUND (the foot link or L; user, 2026-12-26): every relic and every potion, by rarity.
## Found ones in colour, the rest dark shapes. The one under the pointer shows big on the right.

const KINDS := ["relic", "potion"]
const COLS := 14
const PITCH := 68
const ICON := 64
const LEFT := 50.0
const TOP := 130.0
const SIDE := Rect2(1022, 130, 328, 800)
const SIDE_FILL := Color("1a1622")
const VIEW_H := 760.0               # the list scrolls in this height, above the "found" line
const PAD := 6.0                    # room for the outlines and the frame, which the scroll box would cut
const DARK := Color("2c2638")       # an icon not found yet
const LOCK_COL := Color("4a4258")

var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _icons := [[], []]              # per page: its icons
var _page := 0
var _picks: Array[StringName] = [&"", &""]   # per page: the last one looked at
var _side: Control


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = size
	add_child(dim)
	var card := Panel.new()
	card.position = HallScreen.PANEL.position
	card.size = HallScreen.PANEL.size
	card.add_theme_stylebox_override("panel", Ui.frame_style(0))
	add_child(card)
	var title := Main.label("LOST AND FOUND", 30, Cfg.GOLD)
	title.position = Vector2(LEFT, 40)
	card.add_child(title)
	for i in 2:
		var b := HallScreen.link(card, ["Relics", "Potions"][i], Vector2(card.size.x * 0.5 - 160 + i * 160, 40))
		b.pressed.connect(func() -> void: _show_page(i))
		_tabs.append(b)
	HallScreen.link(card, "Close", Vector2(SIDE.end.x - 150, 40), HORIZONTAL_ALIGNMENT_RIGHT).pressed.connect(func() -> void: visible = false)
	for i in 2:
		var p := Control.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(p)
		_pages.append(p)
	var back := ColorRect.new()
	back.color = SIDE_FILL
	back.position = SIDE.position
	back.size = SIDE.size
	card.add_child(back)
	_side = Control.new()
	_side.position = SIDE.position
	_side.size = SIDE.size
	card.add_child(_side)


func open() -> void:
	for i in 2:
		_build(i)
	_show_page(_page)
	visible = true


static func rows(page: int) -> Array:
	return Cfg.RELICS if page == 0 else Cfg.POTIONS


static func art(page: int, id: StringName) -> Texture2D:
	return RelicIcon.art(id) if page == 0 else Ui.art("potion_" + String(Cfg.potion(id).get("art", id)))


static var _dark := {}

## The same icon as one flat dark shape.
static func shape(page: int, id: StringName) -> Texture2D:
	var key := "%d%s" % [page, id]
	if not _dark.has(key):
		var t := art(page, id)
		if t == null:
			return null
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 if img.get_pixel(x, y).a > 0.5 else 0.0))
		_dark[key] = ImageTexture.create_from_image(img)
	return _dark[key]


func _show_page(i: int) -> void:
	_page = i
	for k in 2:
		_pages[k].visible = k == i
		_tabs[k].add_theme_color_override("font_color", Cfg.TEXT if k == i else Color(Cfg.MUTED, HallScreen.FAINT))
	if _picks[i] == &"":
		# Start on something found, so the page never opens on a "???" when it can help it.
		_picks[i] = rows(i)[0].id
		for r: Dictionary in rows(i):
			if Found.has(KINDS[i], r.id):
				_picks[i] = r.id
				break
	_show_pick(_picks[i])


func _put(on: Control, t: String, fs: int, col: Color, at: Vector2, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Main.label(t, fs, col)
	l.position = at
	if w > 0.0:
		l.size.x = w
		l.horizontal_alignment = align
	on.add_child(l)
	return l


func _clear(p: Control) -> void:
	for c in p.get_children():
		p.remove_child(c)
		c.queue_free()


func _build(i: int) -> void:
	var p := _pages[i]
	_clear(p)
	_icons[i].clear()
	var sc := ScrollContainer.new()
	sc.position = Vector2(LEFT - PAD, TOP)
	sc.size = Vector2(PAD + COLS * PITCH + 18, VIEW_H)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Ui.style_scroll_bar(sc)
	p.add_child(sc)
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(list)
	var y := 0.0
	for t in Cfg.TIER_NAMES.size():
		var of_tier := rows(i).filter(func(r: Dictionary) -> bool: return r.tier == t)
		if of_tier.is_empty():
			continue
		_put(list, String(Cfg.TIER_NAMES[t]).to_upper(), 16, Cfg.TIER_COLORS[t], Vector2(PAD, y))
		_put(list, "%d / %d" % [Found.count(KINDS[i], of_tier), of_tier.size()], 16, Cfg.MUTED, Vector2(PAD + COLS * PITCH - 200, y), 200, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 38
		for k in of_tier.size():
			var ic := Icon.new(self, i, of_tier[k].id)
			ic.position = Vector2(PAD + (k % COLS) * PITCH, y + (k / COLS) * PITCH)
			list.add_child(ic)
			_icons[i].append(ic)
		y += ceili(of_tier.size() / float(COLS)) * PITCH + 18
	list.custom_minimum_size = Vector2(PAD + COLS * PITCH, y)
	_put(p, "%d / %d found" % [Found.count(KINDS[i], rows(i)), rows(i).size()], 22, Cfg.TEXT, Vector2(LEFT, 908))


func _show_pick(id: StringName) -> void:
	_picks[_page] = id
	for c: Icon in _icons[_page]:
		c.queue_redraw()
	_clear(_side)
	var known := Found.has(KINDS[_page], id)
	var r: Dictionary = Cfg.relic(id) if _page == 0 else Cfg.potion(id)
	var big := Icon.new(self, _page, id, 6)
	big.position = Vector2(roundf((SIDE.size.x - big.size.x) * 0.5), 42)
	_side.add_child(big)
	var m := 14.0
	var w := SIDE.size.x - m * 2
	var centre := HORIZONTAL_ALIGNMENT_CENTER
	_put(_side, r.name if known else "???", 30, Cfg.TIER_COLORS[r.tier], Vector2(m, 266), w, centre)
	_put(_side, Cfg.TIER_NAMES[r.tier], 16, Cfg.MUTED, Vector2(m, 310), w, centre)
	var says := "Not found yet."
	if known:
		says = Cfg.relic_text(id) if _page == 0 else Cfg.potion_text(id)
	var y := 370.0
	var locked := not Unlocks.is_open(KINDS[_page], id)
	if locked:
		_put(_side, "Locked", 16, Cfg.GOLD, Vector2(m, y), w, centre)
		_put(_side, Unlocks.progress(KINDS[_page], id), 16, Cfg.MUTED, Vector2(m, 520), w, centre)
		says = Unlocks.goal(KINDS[_page], id)
		y = 420.0
	var body := _put(_side, says, 16, Cfg.TEXT if known or locked else Cfg.MUTED, Vector2(m, y), w, centre)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = w
	body.set_deferred("size", Vector2(w, 0))


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		visible = false


class Icon extends Control:
	const LOCK := ["..####..", ".#....#.", ".#....#.", "########", "########", "###..###", "###..###", "########"]
	var id: StringName
	var _s: FoundScreen
	var _i := 0
	var _k := 2        # whole-number scale
	var _big := false

	func _init(s: FoundScreen, page: int, of: StringName, k := 2) -> void:
		_s = s
		_i = page
		id = of
		_k = k
		_big = k > 2
		size = Vector2.ONE * 32 * k
		mouse_filter = Control.MOUSE_FILTER_IGNORE if _big else Control.MOUSE_FILTER_PASS
		if not _big:
			mouse_entered.connect(func() -> void: _s._show_pick(id))

	func _draw() -> void:
		var known := Found.has(KINDS[_i], id)
		var locked := not Unlocks.is_open(KINDS[_i], id)
		if locked:
			var px := _k * 2
			var at := (size - Vector2.ONE * 8 * px) * 0.5
			for y in 8:
				for x in 8:
					if LOCK[y][x] == "#":
						draw_rect(Rect2(at + Vector2(x, y) * px, Vector2.ONE * px), LOCK_COL)
		var t := FoundScreen.art(_i, id) if known else FoundScreen.shape(_i, id)
		if t != null and not locked:
			var k := maxi(1, mini(_k, int(size.x / t.get_width())))
			var sz := t.get_size() * k
			var at := ((size - sz) * 0.5).round()
			if known and _i == 0:
				RelicIcon.draw_outlined(self, id, t, at, k)
			else:
				draw_texture_rect(t, Rect2(at, sz), false, Color.WHITE if known else DARK)
		if not _big and _s._picks[_i] == id:
			PartDraw._frame(self, Rect2(Vector2.ZERO, size).grow(4), Cfg.TEXT, 2)
