class_name TooltipCard
extends VBoxContainer
## A designed tooltip (user, 2026-12-16: no lines, grouped, minimal): the name, a small tag
## line, then groups of text split by space only. The name has its own size (TITLE); the rest
## uses BIG for main text; secondary text (tags, notes, breakdowns, controls) is the same size, darker.
##
## spec = {
##   title, color, tag (one line) or tags (a list), tag_color,
##   sections: [[item, ...], ...]   item = {row: [left, right, right_color]}  (main; SUB colour = secondary)
##                                         {sub: [left, right]}          (secondary, indented)
##                                         {text: "...", color: c}       (paragraph; SUB colour = secondary)
##   controls: [[key, action], ...]  e.g. ["Click", "Strike"]; STRIKES = the strikes left, or the price of the next
## }

const WIDTH := 360.0
const SUB := Color("7d7a88")
const TITLE := 48      # Monogram at 3x: the name (its own size)
const BIG := 32        # Monogram at 2x: the main text
const SMALL := 32      # (user, 2026-12-16: 16 was too small) secondary text, same size as the main text
const TAG := 32         # a part's tags (user, 2026-12-24: 16 was too small)
const DIM := Color(0.55, 0.55, 0.55)   # secondary text: the same colours, darker (grey becomes darker grey)
const GROUP_GAP := 14  # space between groups (no divider lines)
const STRIKES := ["strikes"]   # the controls line that shows the strikes left (user, 2026-12-25)
const MAX_BOLTS := 10     # more free strikes than this: one bolt and a number


static func build(spec: Dictionary) -> Control:
	var c := TooltipCard.new()
	c._fill(spec)
	return c


func _fill(spec: Dictionary) -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_constant_override("separation", 4)
	# The title and its tag are all in the rarity colour, no keyword colours, not dimmed (user, 2026-12-20).
	add_child(_plain(spec.get("title", ""), TITLE, spec.get("color", Cfg.TEXT)))
	if spec.has("tag"):
		add_child(_plain(String(spec.tag).to_upper(), SMALL, spec.get("tag_color", SUB)))
	if spec.has("tags"):
		add_child(_tags(spec.tags))
	for section: Array in spec.get("sections", []):
		if section.is_empty():
			continue
		_gap(GROUP_GAP)
		for item: Dictionary in section:
			if item.has("row"):
				var rc: Color = item.row[2] if item.row.size() > 2 else Cfg.TEXT
				var minor := rc == SUB
				add_child(_row(item.row[0], item.row[1], rc, SMALL if minor else BIG, SUB if minor else Cfg.TEXT, minor))
			elif item.has("sub"):
				var r := _row(item.sub[0], item.sub[1], Cfg.TEXT, SMALL, Cfg.TEXT, true)
				r.add_theme_constant_override("margin_left", 14)
				add_child(r)
			elif item.has("text"):
				var col: Color = item.get("color", Cfg.TEXT)
				var minor := col == SUB
				add_child(_text(item.text, SMALL if minor else BIG, Cfg.TEXT if minor else col, minor))
	var controls: Array = spec.get("controls", [])
	if not controls.is_empty():
		_gap(GROUP_GAP)
		for k: Array in controls:
			if k == STRIKES:
				if Game.has_totem():
					add_child(_strikes())
				continue
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			h.add_child(_label(k[0], SMALL, Cfg.TEXT))   # no box (user, 2026-12-24)
			var act := _label(k[1], SMALL, Cfg.TEXT)
			act.modulate = DIM
			act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(act)
			add_child(h)


## "Strikes" and a bolt per free strike left on this totem; with none left, the next one's price
## (the same words as above the Forge button).
func _strikes() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_label("Strikes", SMALL, Cfg.TEXT))
	var left := Game.charges
	if left <= 0:
		var cost: int = Game.gold_strike_cost()
		h.add_child(_label("Next: %d gold" % cost, SMALL, Cfg.GOLD if Game.gold >= cost else Cfg.BAD))
		return h
	# The 16 px icon has 3 px of space on its left; 2 px lower puts it in the middle of the letters.
	h.add_theme_constant_override("separation", 7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for i in (left if left <= MAX_BOLTS else 1):
		var t := TextureRect.new()
		t.texture = Ui.art("strike_icon_16")
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		var low := MarginContainer.new()
		low.add_theme_constant_override("margin_top", 4)
		low.add_child(t)
		row.add_child(low)
	if left > MAX_BOLTS:
		row.add_child(_label("x%d" % left, SMALL, Cfg.GOOD))
	h.add_child(row)
	return h


## Many tags in a row, wrapping between tags (never inside one). Colours in their own colour, the
## rest (the rarity too: the title shows it) in the normal text colour (user, 2026-12-24).
func _tags(list: Array) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.custom_minimum_size.x = WIDTH
	f.add_theme_constant_override("h_separation", 24)
	f.add_theme_constant_override("v_separation", 0)
	for t: String in list:
		var l := Words.label(t.to_upper(), 0, Cfg.TEXT)
		l.add_theme_font_size_override("normal_font_size", TAG)
		if Cfg.RARITY_NAMES.has(t.to_lower()):
			l.text = t.to_upper()
		f.add_child(l)
	f.sort_children.connect(f.queue_redraw)
	f.draw.connect(_draw_dots.bind(f))
	return f


## A 2x2 dot between two tags on the same line (user, 2026-12-24), exactly in the middle: the
## letters end 2 px before their label does (12 px free on each side) and are 14 px tall from y 8.
static func _draw_dots(f: HFlowContainer) -> void:
	for i in range(1, f.get_child_count()):
		var a: Control = f.get_child(i - 1)
		var b: Control = f.get_child(i)
		if a.position.y == b.position.y:
			f.draw_rect(Rect2(a.position.x + a.size.x + 10, a.position.y + 14, 2, 2), Cfg.TEXT)


func _gap(px: int) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, px)
	add_child(g)


## A wrapped paragraph at an exact pixel size (keywords keep their colours); dimmed if minor.
func _text(t: String, px: int, col: Color, minor := false) -> RichTextLabel:
	var l := Words.label(t, 0, col, WIDTH)
	l.add_theme_font_size_override("normal_font_size", px)
	if minor:
		l.modulate = DIM
	return l


## One colour only (titles and tags): keyword colours left out.
func _plain(t: String, px: int, col: Color) -> RichTextLabel:
	var l := _text(t, px, col)
	l.text = t.replace("[", "[lb]")
	return l


func _row(left: String, right: String, right_col: Color, px: int, left_col: Color, minor := false) -> MarginContainer:
	var m := MarginContainer.new()
	var h := HBoxContainer.new()
	m.add_child(h)
	var l := Words.label(left, 0, left_col)
	l.add_theme_font_size_override("normal_font_size", px)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var r := _label(right, px, right_col)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(r)
	if minor:
		m.modulate = DIM
	return m


static func _label(t: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


# --- Specs for the game's things ---------------------------------------------

static func rarity_name(r: int) -> String:
	return Cfg.RARITY_NAMES[r].capitalize()


## The text colour of a part colour (rainbow shows in white).
static func color_of(c: int) -> Color:
	return Cfg.PART_COLORS[mini(c, 3)] if c != Cfg.Col.RAINBOW else Color("f4f0ff")


## Everything a part counts as right now, relics included (user, 2026-12-24): the same counts
## the slots and relics use, so a tag is never wrong.
static func part_tags(p: Part) -> Array[String]:
	var out: Array[String] = [rarity_name(p.rarity)]
	if p.is_double():
		out.append("Double")
	if p.rainbow_count() > 0:
		out.append("Rainbow")
	if p.wild_count() > 0:
		out.append("Wild shape")
	for s in 4:
		if p.shape_count(s) > 0:
			out.append(Cfg.SHAPE_NAMES[s])
	for c in 4:
		if p.color_count(c) > 0:
			out.append(Cfg.COLOR_NAMES[c])
	if p.from_shop:
		out.append("From the shop")
	return out


## The owned relics that make this part count as every shape.
static func _shape_relics(p: Part) -> Array[StringName]:
	var out: Array[StringName] = []
	for k in p.shapes().size():
		var s := p.shapes()[k]
		if s == Cfg.Shape.WILD:
			continue
		if Part.rainbow_wild and p.colors()[k] == Cfg.Col.RAINBOW and not out.has(&"beach_ball"):
			out.append(&"beach_ball")
		if Part.circle_wild and s == Cfg.Shape.CIRCLE and not out.has(&"disco_ball"):
			out.append(&"disco_ball")
		if Part.red_triangle_wild and s == Cfg.Shape.TRIANGLE and p.colors()[k] == Cfg.Col.RED and not out.has(&"triangle_truth"):
			out.append(&"triangle_truth")
	return out


static func part_spec(p: Part, controls: Array = []) -> Dictionary:
	if p.lost > 0:
		return {"title": p.title(), "color": Cfg.TEXT, "tag": "???", "tag_color": SUB,
			"sections": [[{"text": "Counts as every shape and every colour."}],
				[{"row": ["Sell value", "%d gold" % Game.part_sell_value(p), Cfg.GOLD]}]], "controls": controls}
	var m: Dictionary = Game.mods()
	var rc := Cfg.RARITY_COLORS[p.rarity] if p.rarity > 0 else Color("b8b8c4")
	var title: String
	if p.is_double():
		title = "%s Double" % rarity_name(p.rarity)
	else:
		title = "%s %s %s" % [rarity_name(p.rarity), Cfg.COLOR_NAMES[p.color].capitalize(), Cfg.SHAPE_NAMES[p.shape].capitalize()]
	var shapes: Array = []
	if p.is_double():
		shapes.append({"text": "%s + %s" % [p.shape_text(0).capitalize(), p.shape_text(1).capitalize()]})
	var value: Array = [{"row": ["Sell value", "%d gold" % Game.part_sell_value(p), Cfg.GOLD]},
		{"text": "Price Tag: %d times as much." % Cfg.PRICE_TAG_MULT, "color": Cfg.GOLD} if Game.part_sell_value(p) != p.value() else {}]
	# The drop chance of a part this good (what the tile shows), and what it is made of when that is more than its rarity.
	var chance: Array = [{"row": ["Drop chance", Odds.pct(Odds.notable_chance(p, m)), rc]}]
	var factors := Odds.notable_factors(p, m)
	if factors.size() > 1:
		for f: Array in factors:
			chance.append({"sub": [f[0], Odds.pct(f[1])]})
	var notes: Array = []
	# The tags show WHAT it counts as; this says which relic did it.
	for id: StringName in _shape_relics(p):
		notes.append({"text": "%s: counts as every shape." % Cfg.relic(id).name, "color": SUB})
	return {"title": title, "color": rc, "tags": part_tags(p), "tag_color": rc,
		"sections": [shapes, value, chance, notes], "controls": controls}


## A potion's card: name, "Potion" tag, what it does, its price (in the shop) and controls.
static func potion_spec(id: StringName, price: int = -1, controls: Array = []) -> Dictionary:
	var d := Cfg.potion(id)
	var col: Color = Cfg.TIER_COLORS[int(d.get("tier", 0))]
	var sections: Array = [[{"text": Cfg.potion_text(id)}],
		[{"text": "One use. Takes one bench slot.", "color": SUB}]]
	if price < 0 and Game.potion_breaks_pristine(id):   # (user, 2026-12-31) only while the totem is Pristine
		sections.insert(1, [{"text": "Breaks Pristine", "color": Ui.PRISTINE}])
	if price >= 0:
		sections.append([{"row": ["Price", "%d gold" % price, Cfg.GOLD]}])
	return {"title": "%s Potion" % String(d.get("name", id)), "color": col, "tag": Cfg.TIER_NAMES[int(d.get("tier", 0))], "tag_color": col,
		"sections": sections, "controls": controls}


## A relic's running number as one tooltip line ("" when it has none, or isn't owned).
static func counter_line(id: StringName) -> String:
	if not Game.has_relic(id):
		return ""
	match id:
		&"metronome":
			var left := Game.metronome_left()
			return "Next trigger in %d forge%s" % [left, "" if left == 1 else "s"]
		&"growing_anvil":
			return "Now: +%d gold on sell" % Game.growing_bonus
		&"hourglass":
			return "Now: epic +%s%% this stage" % String.num(Game.hourglass_pts * 100.0, 1)
		&"fortune_cookie":
			return "Now: epic +%s%%" % String.num(Game.cookie_pts * 100.0, 1) if Game.cookie_pts > 0.0 else ""
		&"grapes":
			return "Now: epic +%s%%" % String.num(Game.grapes_pts * 100.0, 1) if Game.grapes_pts > 0.0 else ""
		&"party_hat":
			var left := Game.party_left()
			return "Next wild part in %d forge%s" % [left, "" if left == 1 else "s"]
		&"lava_lamp":
			return "Now: wild shape +%s%%" % String.num(Game.lava_pts() * 100.0, 1)
		&"egg":
			return "Hatches after this stage" if Game.egg_left <= 1 else "Hatches in %d stages" % Game.egg_left
		&"wishing_well":
			return "Now: wild shape +%s%%" % String.num(Game.well_pts * 100.0, 2)
		&"wishbone":
			return "Now: legendary +%s%%" % String.num(Game.wish_pts * 100.0, 1) if Game.wish_pts > 0.0 else ""
		&"toaster":
			return "Now: legendary +%s%%, mythic +%s%%" % [String.num(Cfg.TOASTER_LEGENDARY * Game.toaster_n * 100.0, 2), String.num(Cfg.TOASTER_MYTHIC * Game.toaster_n * 100.0, 2)] if Game.toaster_n > 0 and Game.has_relic(&"toaster") else ""
		&"snowball":
			return "Now: mythic +%s%%" % String.num(Game.snow_pts * 100.0, 1) if Game.snow_pts > 0.0 else ""
		&"cash_register":
			var left := Game.register_left()
			return "The next sale pays x%d" % Cfg.CASH_REGISTER_MULT if left == 1 else "x%d in %d sales" % [Cfg.CASH_REGISTER_MULT, left]
		&"fishing_rod":
			return "Now: %d%% chance" % roundi(Game.rod_chance() * 100.0)
		&"birthday_cake":
			return "Your next forge has a double" if Game.cake_ready else ""
		&"lantern":
			return "Now: mythic +%s%%" % String.num(Game.lantern_pts * 100.0, 2)
		&"worm":
			var fed: Array[String] = []
			for i in Game.worm_pts.size():
				if Game.worm_pts[i] > 0.0:
					fed.append("%s +%s%%" % [Cfg.RARITY_NAMES[i], String.num(Game.worm_pts[i] * 100.0, 1)])
			return "Now: " + ", ".join(fed) if not fed.is_empty() else ""
		&"cherries":
			return "Now: double shapes +%s%%" % String.num(Game.cherries_pts() * 100.0, 1)
		&"treasure_map":
			return "Now: mythic +%s%%" % String.num(Game.treasure_pts() * 100.0, 2)
		&"umbrella":
			return "Now: %d forges carried into this stage" % Game.carry if Game.carry > 0 else ""
	return ""


static func relic_spec(id: StringName, price: int = -1) -> Dictionary:
	var r := Cfg.relic(id)
	var col: Color = Cfg.TIER_COLORS[int(r.get("tier", 0))] if r.has("tier") else Cfg.GOLD
	var sections: Array = [[{"text": Cfg.relic_text(id)}]]
	var more: Array = []
	if r.get("stack", false) and Game.relic_count(id) > 0:
		more.append({"row": ["You own", "x%d" % Game.relic_count(id), Cfg.TEXT]})
	if id == &"pocket_furnace" and Game.relic_count(id) > 0:
		more.append({"sub": ["Chance now", Odds.pct(Game.furnace_chance())]})
	# Counters (Handoff 2): any running number shows here, never on the icon.
	var now := counter_line(id)
	if now != "":
		more.append({"text": now, "color": Cfg.GOLD})
	if Game.has_relic(id):
		for g: String in Game.relic_gains(id):
			more.append({"text": g, "color": Cfg.GOLD})
	if id in [&"lucky_anvil", &"fine_metal"] and Game.has_relic(id) and Chances.common_maxed(Game.mods()):
		more.append({"row": ["Maxed", "more copies do nothing", Cfg.BAD]})
	if price >= 0:
		more.append({"row": ["Price", "%d gold" % price, Cfg.GOLD]})
	if not more.is_empty():
		sections.append(more)
	return {"title": r.name, "color": col, "tag": Cfg.relic_tag(id), "tag_color": col, "sections": sections}
