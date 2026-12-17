class_name ShopOverlay
extends Control
## The shop that opens every N forges: 3 relics, 3 parts and a potion, your bench with the bin, a
## Peek button (hold, or hold Tab) and Close.

var _cards: Dictionary = {}   # "relic:i" / "part:i" -> Control
var _gold: Label
var _bench: Label
var _box: VBoxContainer
var _peek := false      # held: the shop fades so you can see the shelf, bench and bin behind it

const PANEL_W := 1284          # 3 cards of CARD_W, 2 gaps, 2 x 30 padding
const PANEL_X := (1920 - PANEL_W) / 2
const CARD_W := 392
const CARD_GAP := 24
const CARD_PAD := 18
const POTION_W := 300         # the potion card beside the bench


func _init() -> void:
	size = Vector2(1920, 1080)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.size = size
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.frame_style(30))
	panel.position = Vector2(PANEL_X, 72)
	panel.custom_minimum_size = Vector2(PANEL_W, 0)
	panel.size = Vector2(PANEL_W, 0)
	add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	panel.add_child(_box)
	Game.shop_opened.connect(_rebuild)
	Game.shop_closed.connect(func() -> void:
		visible = false
		_peek = false
		modulate.a = 1.0)
	Game.changed.connect(_refresh)
	Game.bench_changed.connect(_refresh)
	Game.denied.connect(_on_denied)


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	_cards.clear()
	var head := HBoxContainer.new()
	head.add_child(Main.label("The Shop", 44, Cfg.GOLD))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var peek := Button.new()
	peek.text = "Peek (hold Tab)"
	peek.focus_mode = Control.FOCUS_NONE
	peek.custom_minimum_size = Vector2(220, 48)
	peek.add_theme_font_size_override("font_size", Ui.fs(20))
	peek.tooltip_text = "Hold to see the shelf behind the shop."
	peek.button_down.connect(func() -> void: _peek = true)
	peek.button_up.connect(func() -> void: _peek = false)
	head.add_child(peek)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	head.add_child(gap)
	_gold = Main.label("", 30, Cfg.GOLD)
	head.add_child(_gold)
	_box.add_child(head)
	_bench = Main.label("", 18, Cfg.MUTED)
	_box.add_child(_bench)
	_box.add_child(Main.label("Relics", 24, Cfg.TEXT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", CARD_GAP)
	for i in Game.shop_relics.size():
		var c := _relic_card(i)
		row.add_child(c)
		_cards["relic:%d" % i] = c
	if Game.shop_relics.is_empty():
		row.add_child(Main.label("You own every relic.", 20, Cfg.MUTED))
	_box.add_child(row)
	_box.add_child(Main.label("Parts (go to your bench)", 24, Cfg.TEXT))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", CARD_GAP)
	for i in Game.shop_parts.size():
		var c := _part_card(i)
		row2.add_child(c)
		_cards["part:%d" % i] = c
	_box.add_child(row2)
	# Bottom row: your bench and the bin (usable here, to make room before buying), then Close.
	var bottom := HBoxContainer.new()
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bv.add_child(Main.label("Your bench: drag a part into the bin to sell it", 18, Cfg.MUTED))
	# The bench borders reach 15 px past each tile: room for them above, below and left.
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_top", 18)
	bm.add_theme_constant_override("margin_bottom", 15)
	bm.add_theme_constant_override("margin_left", 15)
	bm.add_child(BenchRow.new(96, 700))
	bv.add_child(bm)
	bottom.add_child(bv)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(fill)
	# Potions (one-time actives for the bench), beside the bench they go to.
	for i in Game.shop_potions.size():
		var pc := _potion_card(i)
		bottom.add_child(pc)
		_cards["potion:%d" % i] = pc
		var g2 := Control.new()
		g2.custom_minimum_size = Vector2(CARD_GAP, 0)
		bottom.add_child(g2)
	var close := Button.new()
	close.text = "Close   (Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(260, 64)
	close.add_theme_font_size_override("font_size", Ui.fs(26))
	close.size_flags_vertical = Control.SIZE_SHRINK_END
	close.pressed.connect(Game.close_shop)
	bottom.add_child(close)
	_box.add_child(bottom)
	visible = true
	for key: String in _cards:
		if _cards[key].has_meta("glow"):
			Sfx.relic_active_ready()   # a rare or legendary offer: a short sound
			break
	_refresh()


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(CARD_W, 0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", Ui.frame_style(CARD_PAD))
	return p


func _relic_card(i: int) -> Control:
	var o := Game.shop_relics[i]
	var r := Cfg.relic(o.id)
	var c := _card()
	if int(r.tier) >= Cfg.Tier.RARE:
		# Rare and legendary offers feel special: a slow glow in the tier colour around the
		# card, and a flourish (a bright flash fading out) when the shop opens.
		var glow := Control.new()
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		var born := Time.get_ticks_msec() / 1000.0
		var col: Color = Cfg.TIER_COLORS[r.tier]
		glow.draw.connect(func() -> void:
			var t := Time.get_ticks_msec() / 1000.0
			var flash := clampf(1.0 - (t - born) / 0.8, 0.0, 1.0)
			var a := 0.35 + 0.25 * sin(t * 3.0) + 0.6 * flash
			var rr := Rect2(Vector2.ZERO, glow.size)
			for k in 3:
				PartDraw._frame(glow, rr.grow(CARD_PAD - 6 + k * 3), Color(col, a / (k + 1)), 2)
			if flash > 0.0:
				glow.draw_rect(rr, Color(col, 0.25 * flash)))
		c.add_child(glow)
		c.set_meta("glow", glow)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var icon := RelicIcon.new(o.id, 96)   # same size as the relic row (32 px art at 3x)
	icon.shop_preview = true
	h.add_child(icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	var tier_col: Color = Cfg.TIER_COLORS[r.tier]
	var nw := CARD_W - CARD_PAD * 2 - 108
	var nm := Main.label(r.name, 26, tier_col)
	nm.custom_minimum_size.x = nw
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(nm)
	var tag := Cfg.relic_tag(o.id)
	if r.stack and Game.relic_count(o.id) > 0:
		tag += "  -  you own %d" % Game.relic_count(o.id)
	var tg := Main.label(tag.replace("  -  ", ", "), 14, Cfg.MUTED)
	tg.custom_minimum_size.x = nw
	tg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(tg)
	h.add_child(names)
	v.add_child(h)
	var t := Words.label(Cfg.relic_text(o.id), 18, Cfg.MUTED, CARD_W - CARD_PAD * 2)
	t.custom_minimum_size.y = 52
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.name = "Buy"
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", Ui.fs(22))
	b.pressed.connect(func() -> void: Game.buy_relic(i))
	v.add_child(b)
	return c


func _part_card(i: int) -> Control:
	var o := Game.shop_parts[i]
	var c := _card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.add_child(PartTile.new("shop", i, 96, o.part))
	var sp: Part = o.part
	var t := Words.label("%s\nSells for %d gold\nDrop chance %s" % [sp.title(), sp.value(), Odds.pct(Odds.notable_chance(sp, Game.mods()))], 17, Cfg.TEXT, CARD_W - CARD_PAD * 2 - 96 - 14)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	v.add_child(h)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.name = "Buy"
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", Ui.fs(22))
	b.pressed.connect(func() -> void: Game.buy_part(i))
	v.add_child(b)
	return c


func _potion_card(i: int) -> Control:
	var o := Game.shop_potions[i]
	var c := _card()
	c.custom_minimum_size = Vector2(POTION_W, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var pic := PartTile.new("preview", 0, 96)   # the 32 px art at exactly 3x
	pic.fixed_potion = Potion.make(o.id)
	h.add_child(pic)
	var tw := POTION_W - CARD_PAD * 2 - 96 - 12
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	var tier := int(Cfg.potion(o.id).get("tier", 0))
	var nm := Main.label(String(Cfg.potion(o.id).name), 24, Cfg.TIER_COLORS[tier])
	nm.custom_minimum_size.x = tw
	names.add_child(nm)
	names.add_child(Main.label("%s potion, goes to your bench" % Cfg.TIER_NAMES[tier], 14, Cfg.MUTED))
	h.add_child(names)
	v.add_child(h)
	v.add_child(Words.label(Cfg.potion_text(o.id), 17, Cfg.MUTED, POTION_W - CARD_PAD * 2))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.name = "Buy"
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", Ui.fs(22))
	b.pressed.connect(func() -> void: Game.buy_potion(i))
	v.add_child(b)
	return c


func _refresh() -> void:
	if not visible or _gold == null:
		return
	_gold.text = "Gold %d" % Game.gold
	var free := 0
	for p in Game.bench:
		if p == null:
			free += 1
	_bench.text = "Bench: %d of %d slots free%s" % [free, Game.bench.size(), "" if free > 0 else " (bench full: free a slot to buy parts)"]
	for key: String in _cards:
		var i := int(key.get_slice(":", 1))
		var list: Array = Game.shop_relics if key.begins_with("relic") else (Game.shop_potions if key.begins_with("potion") else Game.shop_parts)
		if i >= list.size():
			continue   # the shop was emptied under the overlay (a new run)
		var o: Dictionary = list[i]
		var b: Button = _cards[key].find_child("Buy", true, false)
		if o.sold:
			b.text = "Bought"
			b.disabled = true
			_cards[key].modulate = Color(1, 1, 1, 0.45)
		else:
			var price := Game.offer_price(o)
			b.text = "Buy: free" if price == 0 else "Buy: %d gold" % price
			b.add_theme_color_override("font_color", Cfg.GOLD if Game.gold >= price else Cfg.BAD)


func _on_denied(reason: String, where: String) -> void:
	if _cards.has(where):
		Main.shake(_cards[where])


func _process(delta: float) -> void:
	if not visible:
		return
	var held := _peek or Input.is_key_pressed(KEY_TAB)
	modulate.a = move_toward(modulate.a, 0.06 if held else 1.0, delta * 9.0)
	for key: String in _cards:
		if _cards[key].has_meta("glow"):
			(_cards[key].get_meta("glow") as Control).queue_redraw()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Game.close_shop()
		get_viewport().set_input_as_handled()
