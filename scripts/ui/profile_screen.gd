class_name ProfileScreen
extends Control
## The start screen's profile picker (user, 2026-12-24): three boxes in the Hall's look, each with
## its name, its rarest forge in a window onto the sky and how far it is. Also asks for the name.

signal done            # a profile was opened (or the screen closed)

const SCREEN := Vector2(1920, 1080)
const BOX := Vector2(400, 600)
const GAP := 60.0
const BOX_Y := 220.0
const FAINT := Color(Cfg.MUTED, 0.7)

var _list := Control.new()
var _ask := Control.new()
var _ask_title: Label
var _edit := LineEdit.new()
var _naming := 0          # the profile being named
var _fresh := false       # ...is a new one (naming it opens it)
var _must := false        # a name is needed before anything else (the very first start)


func _init() -> void:
	size = SCREEN
	visible = false
	var th := Theme.new()
	th.default_font = Ui.pixel_font()
	th.default_font_size = 32
	theme = th
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.size = size
	add_child(dim)
	for c: Control in [_list, _ask]:
		c.size = size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_build_ask()


## The three boxes.
func open() -> void:
	Game.save_progress()   # so this profile's box is up to date
	visible = true
	_must = false
	_show_list()


## Asks for the name of the profile playing now (the first start ever).
func ask_first() -> void:
	visible = true
	_must = true
	_list.visible = false
	_ask_name(Profiles.current, false)


## Esc: one step back. False when there is nothing to go back from.
func back() -> bool:
	if not visible:
		return false
	if _must:
		return true
	if _ask.visible:
		_show_list()
	else:
		_close()
	return true


func _close() -> void:
	visible = false
	done.emit()


func _show_list() -> void:
	_ask.visible = false
	_list.visible = true
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_title(_list, "WHO IS PLAYING?", 130)
	var x0 := (SCREEN.x - BOX.x * Profiles.COUNT - GAP * (Profiles.COUNT - 1)) * 0.5
	for i in range(1, Profiles.COUNT + 1):
		var x := x0 + (i - 1) * (BOX.x + GAP)
		var b := Box.new(i)
		b.position = Vector2(x, BOX_Y)
		b.picked.connect(_pick)
		_list.add_child(b)
		if b.used:
			_foot(i, x)
	_link(_list, "Back", Vector2(SCREEN.x * 0.5 - 100, 960), 200).pressed.connect(func() -> void: back())


## Rename, Delete and Unlock all under a box; the last two ask first.
func _foot(i: int, x: float) -> void:
	var y := BOX_Y + BOX.y + 16
	var ren := _link(_list, "Rename", Vector2(x + 40, y), 150)
	var del := _link(_list, "Delete", Vector2(x + BOX.x - 190, y), 150)
	var all := _link(_list, "Unlock all", Vector2(x + 100, y + 40), 200)
	var has_all := Unlocks.has_all(i)
	var sure := Main.label("", 20, Cfg.BAD)
	sure.position = Vector2(x, y)
	sure.size = Vector2(BOX.x, 40)
	sure.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.add_child(sure)
	var yes := _link(_list, "", Vector2(x + 40, y + 40), 150)
	var no := _link(_list, "", Vector2(x + BOX.x - 190, y + 40), 150)
	var todo := [Callable()]
	# `what`: [question, yes, no, what yes does], or [] for the plain links.
	var asking := func(what: Array) -> void:
		var on := not what.is_empty()
		ren.visible = not on
		del.visible = not on
		all.visible = not on and not has_all
		sure.visible = on
		yes.visible = on
		no.visible = on
		if on:
			sure.text = what[0]
			yes.text = what[1]
			no.text = what[2]
			todo[0] = what[3]
	asking.call([])
	ren.pressed.connect(func() -> void: _ask_name(i, false))
	del.pressed.connect(func() -> void: asking.call(["Erase it for good?", "Erase", "Keep", Profiles.erase.bind(i)]))
	all.pressed.connect(func() -> void: asking.call(["Unlock everything?", "Unlock", "No", Unlocks.unlock_all.bind(i)]))
	no.pressed.connect(func() -> void: asking.call([]))
	yes.pressed.connect(func() -> void:
		(todo[0] as Callable).call()
		_show_list())


func _pick(i: int) -> void:
	if Profiles.name_of(i) == "":
		_ask_name(i, true)
		return
	if i != Profiles.current:
		Profiles.select(i)
	_close()


# --- The name --------------------------------------------------------------

func _build_ask() -> void:
	var card := Panel.new()
	card.size = Vector2(720, 340)
	card.position = ((SCREEN - card.size) * 0.5).round()
	card.add_theme_stylebox_override("panel", Ui.frame_style(0))
	_ask.add_child(card)
	_ask_title = _title(_ask, "", card.position.y + 48)
	_edit.position = card.position + Vector2(120, 134)
	_edit.size = Vector2(480, 72)
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.max_length = Profiles.NAME_MAX
	_edit.context_menu_enabled = false
	_edit.caret_blink = true
	_edit.add_theme_font_size_override("font_size", 48)
	_edit.add_theme_constant_override("caret_width", 3)
	_edit.add_theme_color_override("font_color", Cfg.TEXT)
	_edit.add_theme_color_override("caret_color", Cfg.GOLD)
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0, 0, 0, 0)
	line.border_color = Color("c28bb2")
	line.border_width_bottom = 3
	for s: String in ["normal", "focus", "read_only"]:
		_edit.add_theme_stylebox_override(s, line)
	_edit.gui_input.connect(func(e: InputEvent) -> void:   # the text field would swallow Esc
		if e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE and not _must:
			_edit.accept_event()
			back())
	_edit.text_submitted.connect(func(_t: String) -> void: _name_done())
	_ask.add_child(_edit)
	_link(_ask, "OK", card.position + Vector2(260, 250), 200).pressed.connect(_name_done)
	_ask.visible = false


func _ask_name(i: int, fresh: bool) -> void:
	_naming = i
	_fresh = fresh
	_list.visible = false
	_ask.visible = true
	_ask_title.text = "WHAT'S YOUR NAME?" if Profiles.name_of(i) == "" else "NEW NAME"
	_edit.text = Profiles.name_of(i)
	_edit.caret_column = _edit.text.length()
	_edit.grab_focus.call_deferred()


func _name_done() -> void:
	if _edit.text.strip_edges() == "":
		Main.shake(_edit)
		return
	Profiles.rename(_naming, _edit.text)
	_edit.release_focus()
	if _fresh:
		Profiles.select(_naming)
	if _fresh or _must:
		_must = false
		_ask.visible = false
		_close()
	else:
		_show_list()


# --- Pieces ----------------------------------------------------------------

func _title(on: Control, text: String, y: float) -> Label:
	var l := Main.label(text, 30, Cfg.GOLD)
	l.position = Vector2(0, y)
	l.size = Vector2(SCREEN.x, 48)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	on.add_child(l)
	return l


func _link(on: Control, text: String, at: Vector2, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 32)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Cfg.MUTED)
	for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Cfg.GOLD)
	b.position = at
	b.size = Vector2(w, 40)
	on.add_child(b)
	return b


## One profile.
class Box extends Control:
	signal picked(i: int)
	const WIN := Rect2(56, 92, 288, 336)
	var index := 0
	var used := false
	var _s := {}
	var _parts: Array = []
	var _hover := false
	var _top := Control.new()

	func _init(i: int) -> void:
		index = i
		used = Profiles.exists(i)
		_s = Profiles.summary(i)
		_parts = _s.rarest.map(func(d: Dictionary) -> Part: return Hall.part_from_dict(d))
		size = BOX
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hover = true)
		mouse_exited.connect(func() -> void: _hover = false)
		var sky := SkyWindow.new()
		sky.position = WIN.position + Vector2(3, 3)
		sky.size = WIN.size - Vector2(6, 6)
		sky.show_behind_parent = false
		add_child(sky)
		_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top.draw.connect(_draw_top)
		add_child(_top)

	func _process(_d: float) -> void:
		queue_redraw()
		_top.queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(index)

	func _draw() -> void:
		draw_style_box(Ui.frame_style(0), Rect2(Vector2.ZERO, size))
		var x := size.x * 0.5
		if not used:
			Ui.text_px(self, x, 62, "New", 48, Cfg.GOLD if _hover else FAINT)
			return
		var n: String = _s.name if _s.name != "" else "No name"
		Ui.text_px(self, x, 62, n, 48, Cfg.GOLD if _hover or index == Profiles.current else Cfg.TEXT)
		Ui.text_px(self, x, 476, "Album %d / %d" % [_s.found, Hall.combos().size()], 32, Cfg.TEXT)
		Ui.text_px(self, x, 516, "%d run%s won" % [_s.wins, "" if _s.wins == 1 else "s"], 32, Cfg.TEXT)
		var run := "Stage %d, %d forge%s" % [_s.stage, _s.forges, "" if _s.forges == 1 else "s"] if _s.forges > 0 else "No run started"
		Ui.text_px(self, x, 556, run, 32, FAINT)

	func _draw_top() -> void:
		_top.draw_style_box(HallSlot.window_frame(), WIN)
		for i in _parts.size():
			PartDraw.draw_part(_top, Rect2(size.x * 0.5 - 48, WIN.position.y + 12 + i * 108, 96, 96), _parts[i])
