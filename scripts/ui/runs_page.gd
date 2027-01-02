class_name RunsPage
extends Control
## The Hall of Fame's third page (user, 2027-01-02): every finished run on the left, newest first
## (your best score in gold); on the right the one you click, with its numbers and its relics.
## A relic's card says what it did in that run.

const LIST_W := 420.0
const ROW_H := 60.0
const PITCH := 64
const HEIGHT := 800.0
const X := 464.0                  # the picked run
const W := 848.0
const COLS := 11
const ICON := 64
const ICON_PITCH := 78
const RELICS_Y := 312.0
const PAD := 4.0                  # room for the relics' outlines, which the scroll box would cut
const PICKED := Color("241e30")
const MID := HORIZONTAL_ALIGNMENT_CENTER

var runs: Array = []
var picked := 0
var _rows: Array[Row] = []
var _right := Control.new()


func open() -> void:
	for c in get_children():
		remove_child(c)
		if c != _right:
			c.queue_free()
	_rows = []
	runs = Game.load_runs()
	runs.reverse()
	picked = 0
	if runs.is_empty():
		_put(self, "Finish a run to see it here", 16, Cfg.MUTED, Vector2(0, 300), X + W, MID)
		return
	var sc := ScrollContainer.new()
	sc.size = Vector2(LIST_W + 18, HEIGHT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Ui.style_scroll_bar(sc)
	add_child(sc)
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.custom_minimum_size = Vector2(LIST_W, runs.size() * PITCH)
	sc.add_child(list)
	var top := 0
	for r: Dictionary in runs:
		top = maxi(top, score_of(r))
	for i in runs.size():
		var row := Row.new()
		row.position.y = i * PITCH
		row.size = Vector2(LIST_W, ROW_H)
		row.setup(runs[i], top)
		row.picked.connect(pick.bind(i))
		list.add_child(row)
		_rows.append(row)
	_right.position = Vector2(X, 0)
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right)
	pick(0)


static func score_of(r: Dictionary) -> int:
	return int(r.get("score", 0))


## A number of a run; runs from before it was counted show a dash.
static func number(r: Dictionary, key: String) -> String:
	return str(int(r[key])) if r.has(key) else "-"


func pick(i: int) -> void:
	picked = i
	for k in _rows.size():
		_rows[k].on = k == i
		_rows[k].queue_redraw()
	for c in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	var r: Dictionary = runs[i]
	_put(_right, "YOU WON" if Game.won_run(r) else "YOU LOST", 30, Cfg.TEXT, Vector2.ZERO, W, MID)
	_put(_right, number(r, "score"), 40, Cfg.GOLD, Vector2(0, 52), W, MID)
	var t := int(r.get("time", 0))
	var stats := [["%d:%02d" % [t / 60, t % 60], "TIME"], [number(r, "forges"), "FORGES"],
		[number(r, "strikes"), "STRIKES"], [number(r, "gold"), "GOLD"]]
	var w := W / stats.size()
	for k in stats.size():
		_put(_right, stats[k][0], 16, Cfg.TEXT, Vector2(k * w, 152), w, MID)
		_put(_right, stats[k][1], 16, Cfg.MUTED, Vector2(k * w, 186), w, MID)
	var n := {}   # in the order they were bought
	for id: String in r.get("relics", []):
		if not Cfg.relic(StringName(id)).is_empty():   # not one the game no longer has
			n[id] = int(n.get(id, 0)) + 1
	if n.is_empty():
		return
	_put(_right, "RELICS", 22, Cfg.GOLD, Vector2(0, 262))
	var sc := ScrollContainer.new()
	sc.position = Vector2(-PAD, RELICS_Y - PAD)
	sc.size = Vector2(W + PAD + 18, HEIGHT - RELICS_Y + PAD)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Ui.style_scroll_bar(sc)
	_right.add_child(sc)
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.custom_minimum_size = Vector2(W + PAD, ceili(n.size() / float(COLS)) * ICON_PITCH + PAD)
	sc.add_child(box)
	var did: Dictionary = r.get("relic_stats", {})
	for k in n.size():
		var id: String = n.keys()[k]
		var ic := RunRelic.new(StringName(id), ICON)
		ic.count = n[id]
		ic.did = did.get(id, {})
		ic.position = Vector2(k % COLS, k / COLS) * ICON_PITCH + Vector2.ONE * PAD
		box.add_child(ic)


static func _put(on: Control, t: String, fs: int, col: Color, at: Vector2, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var l := Main.label(t, fs, col)
	l.position = at
	if w > 0.0:
		l.size.x = w
		l.horizontal_alignment = align
	on.add_child(l)


## One run in the list: its day, Won or the stage it ended on, and its score.
class Row extends Control:
	signal picked
	var on := false
	var _over := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS   # the wheel scrolls the list
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hover(true))
		mouse_exited.connect(func() -> void: _hover(false))

	func setup(r: Dictionary, top: int) -> void:
		var won := Game.won_run(r)
		var s := RunsPage.score_of(r)
		RunsPage._put(self, HallSlot.day(r.get("date", "")), 16, Cfg.MUTED, Vector2(16, 12))
		RunsPage._put(self, "Won" if won else "Stage %d" % int(r.get("stage", 1)), 16, Cfg.GOOD if won else Cfg.MUTED, Vector2(150, 12))
		RunsPage._put(self, RunsPage.number(r, "score"), 16, Cfg.GOLD if s == top and s > 0 else Cfg.TEXT, Vector2(250, 12), 154, HORIZONTAL_ALIGNMENT_RIGHT)

	func _hover(over: bool) -> void:
		_over = over
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picked.emit()
			accept_event()

	func _draw() -> void:
		if on or _over:
			draw_rect(Rect2(Vector2.ZERO, size), RunsPage.PICKED if on else Color(RunsPage.PICKED, 0.5))


## A relic of a finished run: how many, and what it did then (nothing of the run being played).
class RunRelic extends RelicIcon:
	var count := 1
	var did := {}

	func _init(relic_id: StringName, px := 64) -> void:
		super(relic_id, px)
		shop_preview = true
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		super()
		if count > 1:
			_badge("x%d" % count, true, Cfg.GOLD)

	func tip_card(_for_text: String) -> Object:
		var r := Cfg.relic(id)
		var col: Color = Cfg.TIER_COLORS[int(r.get("tier", 0))]
		var sections: Array = [[{"text": Cfg.relic_text(id)}]]
		var lines := Game.gains_of(did)
		if not lines.is_empty():
			sections.append(lines.map(func(l: String) -> Dictionary: return {"text": l, "color": Cfg.GOLD}))
		return TooltipCard.build({"title": r.name, "color": col, "tag": Cfg.relic_tag(id), "tag_color": col, "sections": sections})
