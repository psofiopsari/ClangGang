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
var _met_starts: Array[int] = []   # where each met requirement starts in the label's plain text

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
const PRISTINE_RING := Color("100b16")   # the panel's background behind the boxes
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
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.position = Vector2(12, 12)
	_text.size = Vector2(sz.x - 24, TEXT_H)
	_text.add_theme_font_size_override("normal_font_size", Ui.fs(18))
	_text.add_theme_constant_override("line_separation", -4)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)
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
	var t := Words.colorize(_fitting_text(s.text, s.def.get("met", [])))
	# Head Start: the requirements already met, greyed out and struck through (the line is
	# drawn by _strike_met, through the middle of the letters; the font's own sits too low).
	_met_starts.clear()
	var plain := Words.colorize(_fitting_text(s.text, s.def.get("met", [])))
	var n := _plain_len(plain)
	for c: Dictionary in s.def.get("met", []):
		_met_starts.append(n + 1)
		var ct := ShelfData.cond_text(c)
		t += "\n[color=#55505f]%s[/color]" % ct
		n += 1 + ct.length()
	_text.text = t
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
		status = {"text": "It matches, but it isn't Pristine: it has a bench or shop part.", "color": Ui.PRISTINE}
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
		{"text": "Harder slots pay more.", "color": TooltipCard.SUB}])
	if _pristine():
		sections.append([
			{"row": ["Pristine", "required", Ui.PRISTINE]},
			{"text": "No bench or shop parts in the totem. Strikes are fine.", "color": TooltipCard.SUB},
			{"text": "A new forge is always Pristine, so its chance is the same %s." % Odds.pct(s.odds), "color": TooltipCard.SUB},
		])
	sections.append([status])
	if not (s.def.get("met", []) as Array).is_empty():
		var met: Array = []
		for c: Dictionary in s.def.met:
			met.append({"text": "Already met: %s" % ShelfData.cond_text(c), "color": Cfg.GOOD})
		sections.append(met)
	sections.append([{"text": "\"+\" means that rarity or better. Rainbow counts as any colour. A double counts as both shapes.", "color": TooltipCard.SUB}])
	return TooltipCard.build({"title": s.text, "color": Cfg.GOOD if Game.slot_fits(index) else Cfg.TEXT,
		"tag": "Stage %d - %s row%s" % [Game.stage, _row_name(), "  -  Pristine" if _pristine() else ""],
		"tag_color": Ui.PRISTINE if _pristine() else Cfg.MUTED,
		"sections": sections, "controls": controls})


func _get_tooltip(_at: Vector2) -> String:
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
		draw_texture_rect(tex, Rect2(Vector2.ZERO, tex.get_size() * Ui.ART_SCALE), false, Color(1, 1, 1, 0.6) if done else Color.WHITE)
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
		# The user's Pristine icon at 1x (true size), sitting on the top edge; else the old pill.
		# At 2x (32 px), its middle ON the box's top line (art row 2 = screen y 6..9 at 3x), so
		# the line cuts it in half (user, 2026-12-21; was 6 px high); a 2 px outline in the panel's
		# background colour.
		var ring := Ui.outline_of("pristine_icon_16", PRISTINE_RING)
		if ring != null:
			draw_texture_rect(ring, Rect2(Vector2(roundf(size.x * 0.5) - 18, -10), ring.get_size() * 2), false)
		if not Ui.draw_art(self, "pristine_icon_16", Vector2(roundf(size.x * 0.5) - 16, -8), 2):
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


## The slot text must never be cut off (a hidden "in the middle" changes the rule).
## Full text if it fits; else a shorter wording ("Star on top, a legendary+ in the
## middle"); else the shorter wording at Monogram's small size.
var _fit_cache := {}

func _fitting_text(full: String, met: Array) -> String:
	# Biggest size first; a long requirement uses its shorter wording, then steps down
	# to the next pixel-perfect size, so nothing is ever cut off.
	var key := "%s|%s" % [full, str(met)]
	if not _fit_cache.has(key):
		var font := _text.get_theme_font("normal_font")
		var w := _text.size.x
		var short := ShelfData.short_text(full)
		var pick := [short, Ui.SMALL]
		for fs: int in [Ui.fs(18), Ui.SMALL]:
			var room := int(MAX_LINES * Ui.fs(18) / fs)
			for c: Dictionary in met:   # met requirements wrap too
				room -= _lines_h(font, ShelfData.cond_text(c), w, fs)
			var hit := false
			for s: String in [full, short]:
				if _lines_h(font, s, w, fs) <= room:
					pick = [s, fs]
					hit = true
					break
			if hit:
				break
		_fit_cache[key] = pick
	var got: Array = _fit_cache[key]
	_text.add_theme_font_size_override("normal_font_size", got[1])
	return got[0]


const MAX_LINES := 5


## How many lines `s` wraps to.
static func _lines_h(font: Font, s: String, w: float, fs: int) -> int:
	# Measured the way the label wraps (word-smart), so the count is exact.
	var p := TextParagraph.new()
	p.add_string(s, font, fs)
	p.width = w
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return p.get_line_count()


## Length of BBCode text once the tags are gone.
static func _plain_len(bb: String) -> int:
	var re := RegEx.create_from_string("\\[[^\\]]*\\]")
	return re.sub(bb, "", true).length()


## A grey line exactly through the middle of each met requirement's letters.
func _strike_met() -> void:
	if _met_starts.is_empty():
		return
	var font := _text.get_theme_font("normal_font")
	var fs := _text.get_theme_font_size("normal_font_size")
	# Monogram's lower-case letters sit between the baseline and about 0.3 em above it.
	var mid := font.get_ascent(fs) - fs * 0.125   # measured: the middle of the x-height
	# The label centres its text vertically; line offsets leave that out.
	var vofs := maxf(0.0, (_text.size.y - _text.get_content_height()) * 0.5)
	var done := {}
	for start in _met_starts:
		var first := _text.get_character_line(start)
		if first < 0:
			continue
		var last := _text.get_line_count() - 1
		var nxt := _met_starts.find(start) + 1
		if nxt < _met_starts.size():
			last = _text.get_character_line(_met_starts[nxt]) - 1
		for line in range(first, last + 1):
			if done.has(line):
				continue
			done[line] = true
			var w := _text.get_line_width(line)
			var y := roundf(_text.get_line_offset(line) + mid + vofs)
			var x := roundf((_text.size.x - w) * 0.5)
			_text.draw_rect(Rect2(x, y, roundf(w), 2), Color("55505f"))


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
