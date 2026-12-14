class_name TooltipCard
extends VBoxContainer
## A designed tooltip: coloured accent line, title, a small tag line, sections split
## by thin dividers, aligned label / value rows, and muted controls at the bottom.
##
## spec = {
##   title, color, tag, tag_color,
##   sections: [[item, ...], ...]   item = {row: [left, right, right_color]}
##                                         {sub: [left, right]}          (small, indented, muted)
##                                         {text: "...", color: c}       (wrapped paragraph)
##   controls: [[key, action], ...]  e.g. ["Click", "Strike - free"]
## }

const WIDTH := 360.0
const DIVIDER := Color("2a2a36")
const SUB := Color("7d7a88")


static func build(spec: Dictionary) -> Control:
	var c := TooltipCard.new()
	c._fill(spec)
	return c


func _fill(spec: Dictionary) -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_constant_override("separation", 6)
	var accent := ColorRect.new()
	accent.color = spec.get("color", Cfg.TEXT)
	accent.custom_minimum_size = Vector2(WIDTH, 3)
	add_child(accent)
	_gap(2)
	add_child(Words.label(spec.get("title", ""), 24, spec.get("color", Cfg.TEXT), WIDTH))
	if spec.has("tag"):
		add_child(Words.label(String(spec.tag).to_upper(), 14, spec.get("tag_color", SUB), WIDTH))
	for section: Array in spec.get("sections", []):
		if section.is_empty():
			continue
		_divider()
		for item: Dictionary in section:
			if item.has("row"):
				add_child(_row(item.row[0], item.row[1], item.row[2] if item.row.size() > 2 else Cfg.TEXT, 18, Cfg.TEXT))
			elif item.has("sub"):
				var r := _row(item.sub[0], item.sub[1], SUB, 15, SUB)
				r.add_theme_constant_override("margin_left", 14)
				add_child(r)
			elif item.has("text"):
				add_child(Words.label(item.text, 17, item.get("color", Cfg.TEXT), WIDTH))
	var controls: Array = spec.get("controls", [])
	if not controls.is_empty():
		_divider()
		for k: Array in controls:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var key := _label(k[0], 14, Cfg.TEXT)
			var kb := PanelContainer.new()
			kb.add_theme_stylebox_override("panel", Main.box(Color("23232c"), Color("3d3d4a"), 1, 4))
			kb.add_child(key)
			h.add_child(kb)
			h.add_child(_label(k[1], 16, SUB))
			add_child(h)


func _gap(px: int) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, px)
	add_child(g)


func _divider() -> void:
	_gap(2)
	var d := ColorRect.new()
	d.color = DIVIDER
	d.custom_minimum_size = Vector2(WIDTH, 1)
	add_child(d)
	_gap(2)


func _row(left: String, right: String, right_col: Color, fs: int, left_col: Color) -> MarginContainer:
	var m := MarginContainer.new()
	var h := HBoxContainer.new()
	m.add_child(h)
	var l := Words.label(left, fs, left_col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var r := _label(right, fs, right_col)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(r)
	return m


static func _label(t: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Ui.fs(fs))
	l.add_theme_color_override("font_color", col)
	return l


# --- Specs for the game's things ---------------------------------------------

static func rarity_name(r: int) -> String:
	return Cfg.RARITY_NAMES[r].capitalize()


## The text colour of a part colour (rainbow shows in white).
static func color_of(c: int) -> Color:
	return Cfg.PART_COLORS[mini(c, 3)] if c != Cfg.Col.RAINBOW else Color("f4f0ff")


static func part_spec(p: Part, controls: Array = []) -> Dictionary:
	var m: Dictionary = Game.mods()
	var rc := Cfg.RARITY_COLORS[p.rarity] if p.rarity > 0 else Color("b8b8c4")
	var title: String
	if p.is_double():
		title = "%s Double" % rarity_name(p.rarity)
	else:
		title = "%s %s %s" % [rarity_name(p.rarity), Cfg.COLOR_NAMES[p.color].capitalize(), Cfg.SHAPE_NAMES[p.shape].capitalize()]
	var tags: Array[String] = [rarity_name(p.rarity)]
	if p.is_double():
		tags.append("Double")
	if p.star_count() > 0:
		tags.append("Star")
	if p.rainbow_count() > 0:
		tags.append("Rainbow")
	if p.from_shop:
		tags.append("From the shop")
	var shapes: Array = []
	if p.is_double():
		shapes.append({"text": "%s + %s" % [p.shape_text(0).capitalize(), p.shape_text(1).capitalize()]})
	var value: Array = [{"row": ["Sell value", "%d gold" % p.value(), Cfg.GOLD]},
		{"text": "The rarer the part, the more it sells for." + ("" if is_equal_approx(p.rare_chance(), Odds.notable_chance(p, m)) else " Relics don't change its price."), "color": SUB}]
	# The drop chance of a part this good (what the tile shows), then the exact combination.
	var chance: Array = [{"row": ["Drop chance", Odds.pct(Odds.notable_chance(p, m)), rc]}]
	for f: Array in Odds.notable_factors(p, m):
		chance.append({"sub": [f[0], Odds.pct(f[1])]})
	chance.append({"row": ["This exact part", Odds.pct(Odds.part_chance(p, m)), SUB]})
	chance.append({"text": "Same shape, colour and rarity: any one exact part is unlikely.", "color": SUB})
	var notes: Array = []
	if p.rainbow_count() > 0:
		notes.append({"text": "Rainbow counts as any colour.", "color": SUB})
	if p.is_double():
		notes.append({"text": "A double counts as both shapes.", "color": SUB})
	return {"title": title, "color": rc, "tag": "  -  ".join(tags), "tag_color": rc,
		"sections": [shapes, value, chance, notes], "controls": controls}


## A potion's card: name, "Potion" tag, what it does, its price (in the shop) and controls.
static func potion_spec(id: StringName, price: int = -1, controls: Array = []) -> Dictionary:
	var d := Cfg.potion(id)
	var col := Color("c98bff")
	var sections: Array = [[{"text": Cfg.potion_text(id)}],
		[{"text": "One use. Takes one bench slot.", "color": SUB}]]
	if price >= 0:
		sections.append([{"row": ["Price", "%d gold" % price, Cfg.GOLD]}])
	return {"title": String(d.get("name", id)), "color": col, "tag": "Potion", "tag_color": col,
		"sections": sections, "controls": controls}


static func relic_spec(id: StringName, price: int = -1) -> Dictionary:
	var r := Cfg.relic(id)
	var col: Color = Cfg.TIER_COLORS[int(r.get("tier", 0))] if r.has("tier") else Cfg.GOLD
	var sections: Array = [[{"text": Cfg.relic_text(id)}]]
	var more: Array = []
	if r.get("stack", false) and Game.relic_count(id) > 0:
		more.append({"row": ["You own", "x%d" % Game.relic_count(id), Cfg.TEXT]})
	if id == &"pocket_furnace" and Game.relic_count(id) > 0:
		more.append({"sub": ["Chance now", Odds.pct(Game.furnace_chance())]})
	if id == &"growing_anvil" and Game.has_relic(id):
		more.append({"sub": ["Pays now", "+%d gold per sale" % Game.growing_bonus]})
	if id in [&"lucky_anvil", &"fine_metal"] and Game.has_relic(id) and Chances.common_maxed(Game.mods()):
		more.append({"row": ["Maxed", "more copies do nothing", Cfg.BAD]})
	if price >= 0:
		more.append({"row": ["Price", "%d gold" % price, Cfg.GOLD]})
	if not more.is_empty():
		sections.append(more)
	return {"title": r.name, "color": col, "tag": Cfg.relic_tag(id), "tag_color": col, "sections": sections}
