class_name HallScreen
extends Control
## The Hall of Fame (the foot link or H), two pages in the look of the pyramid (user, 2026-12-24).
## TROPHIES: the forges you saved, the rarest one big on the left, your best run along the bottom.
## ALBUM: the named totems to find; dark shapes until then, hover for the requirements. Its
## bottom bar will hold the prizes (empty boxes for now). Only the slots scroll. Esc closes.

const PANEL := Rect2(260, 52, 1400, 976)
const LEFT := 44.0                 # the content's edges inside the panel
const WIDE := 1312.0
const TOP := 130.0
const ROWS_H := 648.0              # two rows of slots
const HERO := Vector2(400, 648)
const GAP := 24
const TROPHY_COLS := 4
const ALBUM_COLS := 5
const ALBUM_GAP := 48
const BAR_W := 18.0                # room for the scroll bar, right of the slots
const PRIZE_BOXES := 8
const FAINT := 0.6

var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _page := 0


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = size
	add_child(dim)
	var card := Panel.new()
	card.size = PANEL.size
	card.position = PANEL.position
	card.add_theme_stylebox_override("panel", Ui.frame_style(0))
	add_child(card)
	var title := Main.label("HALL OF FAME", 30, Cfg.GOLD)
	title.position = Vector2(LEFT + 6, 40)
	card.add_child(title)
	for i in 2:
		var b := link(card, ["Trophies", "Album"][i], Vector2(PANEL.size.x * 0.5 - 160 + i * 160, 40))
		b.pressed.connect(func() -> void: _show_page(i))
		_tabs.append(b)
	link(card, "Close", Vector2(LEFT + WIDE - 154, 40), HORIZONTAL_ALIGNMENT_RIGHT).pressed.connect(func() -> void: visible = false)
	for i in 2:
		var p := Control.new()
		p.position = Vector2(LEFT, TOP)
		p.size = Vector2(WIDE, PANEL.size.y - TOP)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(p)
		_pages.append(p)


## A word that works as a button (like the foot line of the game).
static func link(on: Control, text: String, at: Vector2, align := HORIZONTAL_ALIGNMENT_CENTER) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = align
	b.add_theme_font_size_override("font_size", 32)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(Cfg.MUTED, FAINT))
	for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Cfg.TEXT)
	b.position = at
	b.size = Vector2(150, 40)
	on.add_child(b)
	return b


func open() -> void:
	_build_trophies()
	_build_album()
	_show_page(_page)
	visible = true


func _show_page(i: int) -> void:
	_page = i
	for k in 2:
		_pages[k].visible = k == i
		_tabs[k].add_theme_color_override("font_color", Cfg.TEXT if k == i else Color(Cfg.MUTED, FAINT))


func _clear(p: Control) -> void:
	for c in p.get_children():
		p.remove_child(c)
		c.queue_free()


## The scrolling grid of slots: `x` from the page's left, `cols` wide.
func _grid(p: Control, x: float, w: float, cols: int, gap: int) -> GridContainer:
	var sc := ScrollContainer.new()
	sc.position = Vector2(x, 0)
	sc.size = Vector2(w + BAR_W, ROWS_H)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size.x = 9
	for s: String in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(s, _flat(Color("24222e")))
	for s: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(s, _flat(Color("c78fb4") if s == "grabber" else Color("f0b8dc")))
	p.add_child(sc)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_left", floori((w - cols * HallSlot.SIZE.x - (cols - 1) * gap) * 0.5))
	sc.add_child(m)
	var g := GridContainer.new()
	g.mouse_filter = Control.MOUSE_FILTER_PASS
	g.columns = cols
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", GAP)
	m.add_child(g)
	return g


func _flat(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.content_margin_left = 4.5
	s.content_margin_right = 4.5
	return s


func _strip(p: Control) -> Strip:
	var s := Strip.new()
	s.position = Vector2(0, ROWS_H + GAP)
	s.size = Vector2(WIDE, 130)
	p.add_child(s)
	return s


func _build_trophies() -> void:
	var p := _pages[0]
	_clear(p)
	var list := Hall.flukes()
	var hero := Hero.new()
	hero.size = HERO
	if not list.is_empty():
		hero.setup(list[0])
	p.add_child(hero)
	var x := HERO.x + GAP
	var g := _grid(p, x, WIDE - x, TROPHY_COLS, GAP)
	var rest := maxi(0, list.size() - 1)
	# Always two full rows, then whole rows.
	for i in maxi(TROPHY_COLS * 2, ceili(rest / float(TROPHY_COLS)) * TROPHY_COLS):
		var s := HallSlot.new()
		if i < rest:
			s.show_trophy(list[i + 1])
		g.add_child(s)
	var runs := Game.load_runs().filter(func(r: Dictionary) -> bool: return int(r.get("forges", 0)) > 0)
	var st := _strip(p)
	st.title = "BEST RUN"
	if runs.is_empty():
		st.note = "Win a run to see it here"
		return
	var best: Dictionary = runs[0]
	for r: Dictionary in runs:
		if int(r.forges) < int(best.forges):
			best = r
	var t := int(best.time)
	st.stats = [[str(int(best.forges)), "FORGES"], ["%d:%02d" % [t / 60, t % 60], "TIME"], [HallSlot.day(best.date), "DATE"], [str(runs.size()), "RUNS WON"]]


func _build_album() -> void:
	var p := _pages[1]
	_clear(p)
	var g := _grid(p, 0, WIDE, ALBUM_COLS, ALBUM_GAP)
	for c: Dictionary in Hall.combos():
		var s := HallSlot.new()
		s.show_combo(c)
		g.add_child(s)
	for i in Hall.blanks():
		g.add_child(HallSlot.new())
	# The last row, centred: posters of the three lost kids.
	for i in ALBUM_COLS:
		var k := i - (ALBUM_COLS - Cfg.LOST_KIDS.size()) / 2 + 1
		if k < 1 or k > Cfg.LOST_KIDS.size():
			var gap := Control.new()
			gap.mouse_filter = Control.MOUSE_FILTER_PASS
			g.add_child(gap)
			continue
		var s := HallSlot.new()
		s.show_kid(k)
		g.add_child(s)
	var st := _strip(p)
	st.stats = [["%d / %d" % [Hall.found_count(), Hall.combos().size()], "FOUND"]]
	st.boxes = PRIZE_BOXES


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		visible = false


## The big box of the rarest forge: its totem in a window onto the sky.
class Hero extends Control:
	const WIN := Rect2(56, 78, 288, 426)
	var _trophy := {}
	var _parts: Array = []
	var _top := Control.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		var sky := SkyWindow.new()
		sky.position = WIN.position + Vector2(3, 3)
		sky.size = WIN.size - Vector2(6, 6)
		sky.show_behind_parent = false   # over the box's fill, under the totem
		add_child(sky)
		_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top.draw.connect(_draw_top)
		add_child(_top)

	func setup(t: Dictionary) -> void:
		_trophy = t
		_parts = t.parts.map(func(d: Dictionary) -> Part: return Hall.part_from_dict(d))
		tooltip_text = " "

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			_top.queue_redraw()

	func _make_custom_tooltip(_t: String) -> Object:
		return HallSlot.trophy_card(_trophy) if not _trophy.is_empty() else null

	func _draw() -> void:
		draw_style_box(Ui.frame_style(0), Rect2(Vector2.ZERO, size))
		var x := size.x * 0.5
		Ui.text_px(self, x, 52, "Rarest forge", 32, Cfg.MUTED)
		if _trophy.is_empty():
			Ui.text_px(self, x, 576, "None saved yet", 32, Color(Cfg.MUTED, HallScreen.FAINT))
			return
		Ui.text_px(self, x, 546, "1 in", 32, Cfg.TEXT)
		Ui.text_px(self, x, 582, Game.one_in(float(_trophy.odds)), 48, Cfg.GOLD)
		Ui.text_px(self, x, 620, HallSlot.day(_trophy.date), 32, Color(Cfg.MUTED, HallScreen.FAINT))

	func _draw_top() -> void:
		_top.draw_style_box(HallSlot.window_frame(), WIN)
		for i in _parts.size():
			PartDraw.draw_part(_top, Rect2(size.x * 0.5 - 64, WIN.position.y + 11 + i * 138, 128, 128), _parts[i])


## The bar along the bottom: a title, numbers over their captions (like the bar above the
## anvil), or a row of empty prize boxes.
class Strip extends Control:
	var title := ""
	var note := ""
	var stats: Array = []
	var boxes := 0

	func _draw() -> void:
		draw_style_box(Ui.frame_style(0), Rect2(Vector2.ZERO, size))
		var x := 200.0 if title != "" else 120.0
		if title != "":
			Ui.text_px(self, 200, 76, title, 48, Cfg.GOLD)
			x = 526.0
		if note != "":
			Ui.text_px(self, 856, 74, note, 32, Cfg.MUTED)
		for i in stats.size():
			Ui.text_px(self, x + i * 228, 56, stats[i][0], 32, Cfg.TEXT)
			Ui.text_px(self, x + i * 228, 92, stats[i][1], 32, Cfg.MUTED)
		for i in boxes:
			Ui.draw_art(self, "bench_tile_32x32", Vector2(size.x - 24 - (boxes - i) * 120 + 12, 17), 3)
