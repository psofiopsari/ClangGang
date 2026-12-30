class_name ShelfSlot
extends Control
## One shelf slot as a card: the requirement on top, a dark well holding the totem,
## the chance per forge as a big number coloured by difficulty. A Pristine slot shows
## an icy badge. Glows green while the totem on the anvil fits; click to place.

var index := 0
var _text: RichTextLabel
var _hover := false
var _placed_t := 10.0     # seconds since a totem was placed here (a little stamp)
var _base := Vector2.INF  # where main put it; the lift moves it from here
var _was_fitting := false
var _fit_t := 10.0         # seconds since it started fitting (the pop)
var _nudge_t := 10.0       # seconds since a held-back press (the hop)
var _lift := 0.0           # eased 0..1 while it fits
var _sky: ColorRect
var _sky_mat: ShaderMaterial
var _met_lines: Array[String] = []   # the text lines of requirements already met (struck through)
var _met_from := 0                 # the line they start on
var _dash_lines: Array[int] = []    # the text lines that start a point

const LIFT_PX := 6.0       # how far a fitting slot rises
const LIFT_SCALE := 0.035  # and how much it grows
const POP_TIME := 0.35
const NUDGE_TIME := 0.32
const NUDGE_PX := 10.0
const SHAKE_TIME := 0.3

const TEXT_H := 117   # 5 lines, ending above the box art's window (screen y 129)
const WELL_Y := 117
const WELL_H := 117
const BOX_ART := "pyramid_box_a_68x104"
const WINDOW := Rect2(33, 132, 138, 138)   # the art's see-through window (art 11..56, 44..89)


func _init(i: int, sz: Vector2) -> void:
	index = i
	custom_minimum_size = sz
	size = sz
	tooltip_text = " "
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF   # wrapped by ShelfData.point_lines
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text.position = Vector2(TEXT_X, 12)
	_text.size = Vector2(sz.x - 24, TEXT_H)
	_text.add_theme_font_size_override("normal_font_size", Ui.fs(18))
	_text.add_theme_constant_override("line_separation", -4)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)
	_text.draw.connect(_draw_dashes)
	_text.draw.connect(_strike_met)
	# The window in the user's box shows the moving background (drawn behind the box art).
	_sky = ColorRect.new()
	_sky.show_behind_parent = true
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := WINDOW.grow(3)
	_sky.position = r.position
	_sky.size = r.size
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_window.gdshader")
	mat.set_shader_parameter("rect_size", r.size)
	_sky.material = mat
	_sky_mat = mat
	add_child(_sky)
	Game.placed.connect(_on_placed)
	Game.fit_warned.connect(_on_fit_warned)


func _on_fit_warned() -> void:
	if Game.slot_fits(index):
		_nudge_t = 0.0


func _on_placed(s: int) -> void:
	if s == index:
		_placed_t = 0.0


func _exit_tree() -> void:
	if Game.placed.is_connected(_on_placed):
		Game.placed.disconnect(_on_placed)
	if Game.fit_warned.is_connected(_on_fit_warned):
		Game.fit_warned.disconnect(_on_fit_warned)


func _process(delta: float) -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if Game.slot_fits(index) else Control.CURSOR_ARROW
	if _sky != null:
		_sky.visible = Ui.art(BOX_ART) != null
		_sky.color = Color.BLACK
		var see := not Ui.PLAIN_BLACK and NightSky.current != null
		_sky.material = _sky_mat if see else null
		if see:
			_sky_mat.set_shader_parameter("sky", NightSky.current.get_texture())
			_sky_mat.set_shader_parameter("rect_pos", _sky.get_global_rect().position)
	if index >= Game.shelf.size():
		return
	var s: Dictionary = Game.shelf[index]
	_text.text = _points_text(s.def)
	_text.queue_redraw()
	_text.add_theme_color_override("default_color", Cfg.TEXT)
	_text.modulate.a = 0.55 if s.totem != null else 1.0
	_placed_t += delta
	_animate_fit(delta)
	queue_redraw()


func _pristine() -> bool:
	return Game.shelf[index].def.get("pristine", false)


func _make_custom_tooltip(_for_text: String) -> Object:
	var s: Dictionary = Game.shelf[index]
	var status: Dictionary
	var controls: Array = []
	if s.totem != null:
		status = {"text": "Filled.", "color": Cfg.MUTED}
	elif Game.slot_fits(index):
		status = {"text": "Your totem fits this slot.", "color": Cfg.GOOD}
		controls.append(["Click", "Place the totem here"])
	elif Game.slot_needs_pristine(index):
		status = {"text": "It matches, but it isn't Pristine until the next forge.", "color": Ui.PRISTINE}
	elif Game.has_totem():
		status = {"text": "Your totem doesn't fit yet.", "color": Cfg.MUTED}
	else:
		status = {"text": "Forge a totem that fits.", "color": Cfg.MUTED}
	var odds: Array = [
		{"row": ["Chance each forge", Odds.pct(s.odds), Ui.difficulty_color(s.odds)]},
		{"sub": ["Roughly", Game.odds_text(s.odds).replace(" per forge", "").replace("about ", "")]},
		{"text": "Counted before strikes" + (", with your relics." if _odds_relics() else "."), "color": TooltipCard.SUB},
	]
	var sections: Array = [odds]
	sections.append([{"row": ["Pays when filled", "%d gold" % s.get("gold", 0), Cfg.GOLD]},
		{"text": "Higher slots and later stages pay more.", "color": TooltipCard.SUB}])
	if _pristine():
		sections.append([
			{"row": ["Pristine", "required", Ui.PRISTINE]},
			{"text": "No bench or shop part may touch the totem. Strikes are fine.", "color": TooltipCard.SUB},
			{"text": "A new forge is always Pristine, so its chance is the same %s." % Odds.pct(s.odds), "color": TooltipCard.SUB},
		])
	sections.append([status])
	if not (s.def.get("met", []) as Array).is_empty():
		var met: Array = []
		for c: Dictionary in s.def.met:
			met.append({"text": "Already met: %s" % ShelfData.cond_text(c), "color": Cfg.GOOD})
		sections.append(met)
	sections.append([{"text": "\"+\" means that rarity or better. Rainbow counts as every colour. A double counts as both shapes.", "color": TooltipCard.SUB}])
	return TooltipCard.build({"title": s.text, "color": Cfg.GOOD if Game.slot_fits(index) else Cfg.TEXT,
		"tag": "Stage %d - %s row%s" % [Game.stage, _row_name(), "  -  Pristine" if _pristine() else ""],
		"tag_color": Ui.PRISTINE if _pristine() else Cfg.MUTED,
		"sections": sections, "controls": controls})


func _get_tooltip(_at: Vector2) -> String:
	if Game.demo:
		return ""
	return Game.shelf[index].text if index < Game.shelf.size() else ""


func _row_name() -> String:
	return "top" if index == 0 else ("middle" if index <= 2 else "bottom")


func _odds_relics() -> bool:
	for id in Game.relics:
		if Cfg.relic(id).get("odds", false):
			return true
	return false


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		Game.place(index)


func _draw() -> void:
	if index >= Game.shelf.size():
		return
	var s: Dictionary = Game.shelf[index]
	var r := Rect2(Vector2.ZERO, size)
	# Glows green while the totem fits, or while a slot potion (Wish, Mulligan) could go here.
	var fits := Game.slot_fits(index) or _potion_target()
	var done: bool = s.totem != null
	var dc := Ui.difficulty_color(s.odds)
	var t := Time.get_ticks_msec() / 1000.0
	var art := Ui.art(BOX_ART) != null

	# Glow while the totem fits.
	# Raised: a soft shadow left on the shelf below it.
	if _lift > 0.0 and not art:
		for i in 6:
			var sh := r.grow(i - 2)
			sh.position.y += LIFT_PX * _lift + 2.0
			draw_style_box(Ui.style(Color(0, 0, 0, 0.07 * _lift), Color(0, 0, 0, 0), Ui.RADIUS + i, 0), sh)
	# Glow while the totem fits: wider and brighter than before, flaring on the pop and hop.
	if fits and art:
		# A soft glow hugging the green box, made from the art's own outline (rounded corners too).
		var pulse := 0.5 + 0.5 * sin(t * 3.0)
		var gl := Ui.glow_of(BOX_ART, Color(0.55, 0.95, 0.55), 4)
		draw_texture_rect(gl, Rect2(Vector2(-12, -12), gl.get_size() * Ui.ART_SCALE), false, Color(1, 1, 1, 0.45 + 0.15 * pulse))
	elif fits:
		var pulse := 0.5 + 0.5 * sin(t * 5.0)
		var flare := _flare()
		var depth := 14 + roundi(6 * flare)
		for i in depth:
			var k := 1.0 - float(i) / depth
			draw_style_box(Ui.style(Color(0, 0, 0, 0), Color(Cfg.GOOD, (0.16 + 0.22 * pulse + 0.35 * flare) * k * k), Ui.RADIUS + i, 1), r.grow(i + 1))
	# The card: the user's box art at 3x when it exists (its window shows the well).
	var fill := Ui.CARD_FILL_DONE if done else (Ui.CARD_FILL.lightened(0.04) if _hover else Ui.CARD_FILL)
	var edge := Cfg.GOOD if fits else (Color("3a3848") if _hover else Color("2a2836"))
	if art:
		var tex := Ui.art(BOX_ART + "_green") if fits else Ui.art(BOX_ART)
		draw_texture_rect(tex, Rect2(Vector2.ZERO, tex.get_size() * Ui.ART_SCALE), false)   # filled slots keep the full pink (user, 2026-12-22)
	else:
		draw_style_box(Ui.style(fill, edge, Ui.RADIUS, 2 if fits else 1, 10), r)
		# Accent along the top: how hard it is (gold when filled).
		var accent := Cfg.GOLD if done else dc
		var acc := Ui.style(Color(0, 0, 0, 0), Color(accent, 0.9), Ui.RADIUS, 0)
		acc.border_width_top = 3
		draw_style_box(acc, r)

	# The well holding the totem.
	var well := WINDOW if art else Rect2(12, WELL_Y, size.x - 24, WELL_H)
	if not art:
		draw_style_box(Ui.style(Ui.WELL, Color("24222e"), 8, 1), well)
	# 3 cells: in the art's window 44 px each (the small 16 px shapes at 2x).
	var col := Rect2(well.get_center().x - 22, well.position.y + 3, 44, 132) if art else Rect2(well.get_center().x - 16.5, well.position.y + 9, 33, 99)
	if done:
		var stamp := 1.0
		if _placed_t < 0.25:
			var k := _placed_t / 0.25
			stamp = 1.0 + 0.25 * (1.0 - k) * (1.0 - k)
		draw_set_transform(col.get_center() * (1.0 - stamp), 0.0, Vector2(stamp, stamp))
		PartDraw.draw_totem(self, col, s.totem)
		draw_set_transform(Vector2.ZERO)
	elif not art:
		var tile := minf(col.size.x, col.size.y / 3.0)
		var y := col.position.y + (col.size.y - tile * 3.0) * 0.5
		for i in 3:
			var tr := Rect2(col.position.x, y + i * tile, tile, tile).grow(-3)
			draw_style_box(Ui.style(Color("15141b"), Color("23212c"), 4, 1), tr)
	# (user, 2026-12-16) no coin or gold number in the slot: the tooltip shows the pay.
	if _pristine():
		var pc := Ui.PRISTINE if not done else Color(Ui.PRISTINE, 0.45)
		# The user's slot icon at its true size (user, 2026-12-22): its widest pink row (rows 15-17)
		# lies exactly on the box's 3 px top line (y 6..8), so the line runs into its two points.
		# The dark edge that parts it from the line is in the art.
		if not Ui.draw_art(self, "pristine_slot_33x30", Vector2(floorf((size.x - 33) * 0.5), -9), 1):
			Ui.pill(self, Vector2(size.x * 0.5, 1), "◆ PRISTINE", 12, Color("0b1a20"), pc)

	# The chance: big, coloured by difficulty, with "1 in N" under it.
	var big := Odds.pct(s.odds)
	# Small on purpose (Monogram 32 and 16, crisp): the slot text above gets the room.
	if art:
		# The art's bottom band (art rows 91-100) holds one line; "1 in N" is in the tooltip.
		Ui.text_px(self, size.x * 0.5, 296, big, 32, Color(dc, 0.5) if done else dc)
		return
	Ui.text_px(self, size.x * 0.5, WELL_Y + WELL_H + 26, big, 32, Color(dc, 0.5) if done else dc)
	var sub := Game.odds_text(s.odds).replace("about ", "").replace(" per forge", "")
	Ui.text_px(self, size.x * 0.5, WELL_Y + WELL_H + 44, sub, 16, Cfg.MUTED)


## A fitting slot pops up (overshoot), then stays raised and a touch bigger while it
## fits; a held-back press makes it hop. Drawn by moving and scaling the whole card.
func _animate_fit(delta: float) -> void:
	if _base == Vector2.INF:
		_base = position
	var fits := Game.slot_fits(index)
	if fits and not _was_fitting:
		_fit_t = 0.0
	_was_fitting = fits
	_fit_t += delta
	_nudge_t += delta
	_lift = move_toward(_lift, 1.0 if fits else 0.0, delta / 0.18)
	var k := _lift * _lift * (3.0 - 2.0 * _lift)
	var pop := 0.0
	if fits and _fit_t < POP_TIME:
		pop = sin(_fit_t / POP_TIME * PI) * 0.6       # a little overshoot on arrival
	var hop := 0.0
	if _nudge_t < NUDGE_TIME:
		hop = sin(_nudge_t / NUDGE_TIME * PI)
	if Ui.art(BOX_ART) != null:
		# With the user's art: no lift or growth, just a quick shake in whole art pixels
		# when it starts fitting or on a held-back press.
		var sx := 0.0
		var st := minf(_fit_t if fits else 10.0, _nudge_t)
		if st < SHAKE_TIME:
			sx = [3.0, -3.0, 3.0, -3.0, 3.0, 0.0][mini(int(st / 0.05), 5)]
		scale = Vector2.ONE
		position = Vector2(_base.x + sx, _base.y)
		z_index = 1 if fits else 0
		return
	var up := LIFT_PX * (k + pop) + NUDGE_PX * hop
	var s := 1.0 + LIFT_SCALE * (k + pop) + 0.02 * hop
	pivot_offset = size * 0.5
	scale = Vector2(s, s)
	position = Vector2(_base.x, roundf(_base.y - up))
	z_index = 1 if k > 0.0 or hop > 0.0 else 0


## Extra glow strength right after the pop or a hop (0..1).
func _flare() -> float:
	var a := 1.0 - clampf(_fit_t / 0.6, 0.0, 1.0)
	var b := 1.0 - clampf(_nudge_t / 0.5, 0.0, 1.0)
	return maxf(a, b)


## The requirements as points, each with a dash (user, 2026-12-22). They must never be cut off: normal
## size if they fit the room above the window, else Monogram's small size.
## Head Start: requirements already met come last, greyed out and struck through (_strike_met).
var _points_cache := {}

func _points_text(def: Dictionary) -> String:
	var met: Array = def.get("met", [])
	var key := str(def.conds) + str(met)
	if not _points_cache.has(key):
		var font := _text.get_theme_font("normal_font")
		for fs: int in [Ui.fs(18), Ui.SMALL]:
			var width := int(_text.size.x / font.get_string_size("a", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			var todo := ShelfData.point_lines(ShelfData.points_of(def.conds), width)
			var done: Array[String] = []
			for c: Dictionary in met:
				done.append_array(ShelfData.point_lines(ShelfData.points_of([c]), width))
			_points_cache[key] = [todo, done, fs]
			if (todo.size() + done.size()) * fs <= MAX_LINES * Ui.fs(18):
				break
	var got: Array = _points_cache[key]
	_text.add_theme_font_size_override("normal_font_size", got[2])
	_met_lines = got[1]
	_met_from = (got[0] as Array).size()
	_dash_lines.clear()
	var all: Array = got[0] + _met_lines
	for i in all.size():
		if String(all[i]).begins_with("-"):
			_dash_lines.append(i)
	# Two requirements: every slot's first line sits at the same height (a full 5 lines start
	# higher). One alone sits in the middle of the room above the window (user, 2026-12-22).
	var lines := ceili(all.size() * int(got[2]) / float(Ui.fs(18)))
	_text.position.y = 12.0 if lines > 4 else 23.0 + (11.0 * (4 - lines) if _dash_lines.size() == 1 else 0.0)
	# The dash is drawn by _draw_dashes; the text only leaves its room.
	var t := Words.colorize("\n".join((got[0] as Array).map(_undash)))
	for line: String in _met_lines:
		t += "\n[color=#%s]%s[/color]" % [MET_GREY.to_html(false), _undash(line)]
	return t


static func _undash(line: String) -> String:
	return " " + line.substr(1)


const MAX_LINES := 5
const TEXT_X := 6.0               # so the letters start exactly at the window's pink edge (x 30)
const MET_GREY := Color("55505f")
const DASH := Vector2(9, 2)       # as thick as the letters' lines (2 px)
const BORDER_END := 9.0           # where the box's left pink line ends


## The y of the middle of a text line's lower-case letters.
func _line_mid(line: int) -> float:
	var font := _text.get_theme_font("normal_font")
	var fs := _text.get_theme_font_size("normal_font_size")
	# Monogram's lower-case letters sit between the baseline and about 0.3 em above it.
	return roundf(_text.get_line_offset(line) + font.get_ascent(fs) - fs * 0.125)


func _letter_w() -> float:
	return _text.get_theme_font("normal_font").get_string_size("a", HORIZONTAL_ALIGNMENT_LEFT, -1, _text.get_theme_font_size("normal_font_size")).x


## A dash per point, exactly halfway between the pink line and the first letter.
func _draw_dashes() -> void:
	var first := _text.position.x + _letter_w() * 2
	var x := floorf(BORDER_END + (first - BORDER_END - DASH.x) * 0.5) - _text.position.x
	for line in _dash_lines:
		# Beside the first letter, a capital or a digit: its middle is 4 px above the small letters'.
		_text.draw_rect(Rect2(Vector2(x, _line_mid(line) - 4), DASH), Cfg.TEXT if line < _met_from else MET_GREY)


## A grey line exactly through the middle of each met requirement's small letters (not its dash).
func _strike_met() -> void:
	if _met_lines.is_empty():
		return
	var w := _letter_w()
	for i in _met_lines.size():
		_text.draw_rect(Rect2(w * 2, _line_mid(_met_from + i) - 2, roundf(w * (_met_lines[i].length() - 2)), 2), MET_GREY)


## A slot potion (Wish, Mulligan) is being dragged and could be used on this slot.
func _potion_target() -> bool:
	if not is_inside_tree() or not get_viewport().gui_is_dragging():
		return false
	var d: Variant = get_viewport().gui_get_drag_data()
	return d is Dictionary and d.get("potion", false) and Game.potion_can_slot(int(d.i), index)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("potion", false) and Game.potion_can_slot(int(data.i), index)


func _drop_data(_at: Vector2, data: Variant) -> void:
	Game.use_potion_slot(int(data.i), index)
