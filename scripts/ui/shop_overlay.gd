class_name ShopOverlay
extends Control
## The shop that opens every N forges (Handoff 2, 8c, first version): ONE panel in the side
## panel border art, fixed width for SHELF_ITEMS tiles a row, growing taller. Sections, top
## to bottom: the header ("THE SHOP", waving, and your gold), the Relics shelf, the Parts and
## potions shelf, your bench with the bin, and Close (Esc). A shelf with more items than fit
## a row wraps onto another shelf; rows are centred and only show what is on offer. Tiles
## have no border: the art at 3x on a soft glow in the rarity colour, the name, the price.
## Hover (or keyboard focus) tints the tile, outlines it and shows its card; click buys.
## The pyramid stays visible beside it; the rest of the screen blurs (shaders/shop_blur).
## Peek: hold Tab, or click the eye under the shop to see the whole screen and again to come back.

# Sizes and colours (tweak freely).
const SHELF_ITEMS := 5          # tiles a row, then the shelf wraps
const TILE_W := 200
const TILE_GAP := 16
const PAD := 44                 # the panel's inner margin: PANEL_W 1176 = 392 art px at 3x
# From the anvil panel's left edge to the relic panel's right edge (user, 2027-01-02).
const PANEL_X := 720            # Main.CENTRE
const PANEL_W := 1176           # to the end of Main.RIGHT; 392 art px at 3x
const EYE := Vector2(72, 48)      # eye_icon_24x16 at 3x
const PANEL_H := 852            # 284 art px at 3x: the shop border art's base size is 384 x 284 (template art/templates/shop_panel_draw_384x284.png; the finished art goes in art/borders/shop_panel_384x284.png)
const SHOP_ART := "shop_panel_384x284"
const ICON_PX := 96             # 32 px art at 3x
const NAME_PX := 32             # Monogram at 2x
const LABEL_PX := 32            # section labels
const TITLE_PX := 64            # "THE SHOP": the same size as your gold (user, 2026-12-24)
const GOLD_PX := 64             # your gold: digits 28 px tall, the same as the 2x coin (user)
const HINT_PX := 16
# Shelf lines: the panel border's own two lines (user, 2026-12-18), 1 art px each.
const LEDGE_TOP := Color("c28bb2")
const LEDGE_BODY := Color("4a2f45") if DARK else Color("21231e")
const LEDGE_UNDER := Color("4a2f45") if DARK else Color("21231e")
const LEDGE_H := [3, 3, 0]      # pink, dark (px)
const POTION_NAME := Color("c98bff")
const SECTION_GAP := 18
# The paper (user, 2026-12-18): a light milky beige inside the border, softly dithered (a
# 4x4 ordered dither in 3 px art pixels, a little denser toward the bottom). Text on it is ink.
const PAPER := Color("b9aa8c")      # (user: f1e8d6 was far too bright)
const PAPER_DOT := Color("aa9a7b")
const DITHER_TOP := 0.05        # share of dark dots at the top ...
const DITHER_BOTTOM := 0.35     # ... and at the bottom
const PAPER_INSET := 12         # inside the border's pink and dark lines (4 art px)
# DARK (user asked for a mockup, 2026-12-19): the panels' own dark background instead of the
# paper, light text, and forge sparks flying behind the shelves. false = the beige paper.
const DARK := true
const DARK_BG := Color("100b16")   # the game's panel background
const OUTLINE := Color("21231e")
const INK := Color("e6e3da") if DARK else Color("21231e")    # plain text (paper: the border's dark line, user)
const INK_MUTED := Color("8a8794") if DARK else Color("21231e")
const INK_GOLD := Color("ffcf4a") if DARK else Color("21231e")
const INK_BAD := Color("ff5a5a") if DARK else Color("9a1f14")
const INK_POTION := Color("5a2590")

var _cards: Dictionary = {}   # "relic:i" / "part:i" / "potion:i" -> ShopTile
var _gold: Label
var _reroll_price: Label
var _box: VBoxContainer
var _panel: PanelContainer
var _dim: ColorRect
var _eye: Eye
var _own_art := false


func _init() -> void:
	size = Vector2(1920, 1080)
	visible = false
	_dim = ColorRect.new()
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/shop_blur.gdshader")
	_dim.material = blur
	_dim.size = size
	add_child(_dim)
	_panel = PanelContainer.new()
	# The user's own shop border (art/borders/shop_panel_384x284.png, drawn at 3x) when it exists,
	# else the side panel border with the beige paper drawn in code.
	_own_art = Ui.art(SHOP_ART) != null
	_panel.add_theme_stylebox_override("panel", Ui.frame_style(PAD, SHOP_ART if _own_art else "side_panel_224x352"))
	_panel.position = Vector2(PANEL_X, 40)
	_panel.custom_minimum_size = Vector2(PANEL_W, PANEL_H)
	_panel.size = Vector2(PANEL_W, 0)
	add_child(_panel)
	_panel.draw.connect(_draw_paper)
	if DARK:
		var sparks := ForgeSparks.new()
		sparks.margin = PAD
		sparks.inset = PAPER_INSET + 3
		_panel.add_child(sparks)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_panel.add_child(_box)
	_eye = Eye.new()
	_eye.pressed.connect(func() -> void: _looking = not _looking)
	add_child(_eye)
	Game.shop_opened.connect(_rebuild)
	Game.shop_closed.connect(func() -> void:
		visible = false
		_looking = false
		get_tree().call_group(&"foot_link", &"show"))
	Game.changed.connect(_refresh)
	Game.bench_changed.connect(_refresh)
	Game.denied.connect(_on_denied)


static func _lbl(t: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A colour made dark enough to read on the paper.
static func ink(c: Color) -> Color:
	return c.darkened(0.62) if c.get_luminance() > 0.35 else c.darkened(0.3)


static func coin(font_px := 32) -> Control:
	# The coin matches its DIGITS (user): Monogram digits are 7/16 of the font size tall, the
	# coin art is 16 px with a 14 px coin, so a whole scale of font_px / 32 makes them the same
	# height. It is placed so its middle sits on the digits' middle, in a box as tall as the label.
	var s := maxi(1, roundi(font_px / 32.0))
	var font: Font = load(Ui.PIXEL_FONT)
	var box := Control.new()
	box.custom_minimum_size = Vector2(16 * s, font.get_height(font_px))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := TextureRect.new()
	t.texture = Ui.art("coin_icon_16")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = Vector2(16, 16) * s
	var mid := font.get_ascent(font_px) - font_px * 7.0 / 32.0
	t.position = Vector2(0, roundf(mid - 8 * s))
	box.add_child(t)
	return box


func _gap(px: int) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, px)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(g)


func _rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)   # at once, so a reroll's rebuild never measures the old rows too
		c.queue_free()
	_cards.clear()
	# Header: the waving title, your gold on the right.
	var head := HBoxContainer.new()
	var title := TextFx.new()
	title.text = "THE SHOP"
	title.mode = TextFx.Mode.WAVE
	title.font_size = TITLE_PX
	title.color = INK_GOLD
	title.custom_minimum_size = Vector2(360, TITLE_PX)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(coin(GOLD_PX))   # the coin is the same height as its digits (user)
	var g2 := Control.new()
	g2.custom_minimum_size = Vector2(6, 0)
	head.add_child(g2)
	_gold = _lbl("", GOLD_PX, INK_GOLD)
	head.add_child(_gold)
	_box.add_child(head)
	_gap(SECTION_GAP)
	# Relics.
	_box.add_child(_lbl("RELICS", LABEL_PX, INK_MUTED))
	var relics: Array[Control] = []
	for i in Game.shop_relics.size():
		var t := ShopTile.new(&"relic", i)
		relics.append(t)
		_cards["relic:%d" % i] = t
	if relics.is_empty():
		var none := _lbl("You own every relic.", NAME_PX, INK_MUTED)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		relics.append(none)
	_shelf(relics)
	_gap(SECTION_GAP)
	# Parts and potions share the second shelf.
	_box.add_child(_lbl("SHAPES AND POTIONS", LABEL_PX, INK_MUTED))
	var wares: Array[Control] = []
	for i in Game.shop_parts.size():
		var t := ShopTile.new(&"part", i)
		wares.append(t)
		_cards["part:%d" % i] = t
	for i in Game.shop_potions.size():
		var t := ShopTile.new(&"potion", i)
		wares.append(t)
		_cards["potion:%d" % i] = t
	_shelf(wares)
	_gap(SECTION_GAP)
	# The bench with the bin (usable here, to make room before buying), then Close.
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 24)
	bh.add_child(_lbl("BENCH", LABEL_PX, INK_MUTED))
	var hint := _lbl("drag a part to the bin to recycle it", NAME_PX, Color(INK_MUTED, 0.45))   # relic-name size, faded (user)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(hint)
	_box.add_child(bh)
	var bottom := HBoxContainer.new()
	var bm := MarginContainer.new()
	# The bench borders reach 15 px past each tile: room for them above, below and left.
	bm.add_theme_constant_override("margin_top", 18)
	bm.add_theme_constant_override("margin_bottom", 15)
	bm.add_theme_constant_override("margin_left", 15)
	bm.add_child(BenchRow.new(96, 700))
	bottom.add_child(bm)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(fill)
	# Reroll: new relics, parts and potions. Pricey on purpose (50, doubling each time; resets every shop).
	var reroll := HBoxContainer.new()
	reroll.add_theme_constant_override("separation", 8)
	reroll.size_flags_vertical = Control.SIZE_SHRINK_END
	reroll.mouse_filter = Control.MOUSE_FILTER_STOP
	reroll.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rl := _lbl("REROLL (R)", LABEL_PX, INK)
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reroll.add_child(rl)
	var rc := coin(NAME_PX)
	rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reroll.add_child(rc)
	_reroll_price = _lbl(_reroll_text(), LABEL_PX, INK)
	_reroll_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reroll.add_child(_reroll_price)
	reroll.mouse_entered.connect(func() -> void: rl.add_theme_color_override("font_color", INK_GOLD))
	reroll.mouse_exited.connect(func() -> void: rl.add_theme_color_override("font_color", INK))
	reroll.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Game.reroll_shop())
	bottom.add_child(reroll)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(24, 0)
	bottom.add_child(spacer)
	var close := _lbl("CLOSE (Esc)", LABEL_PX, INK)
	close.mouse_filter = Control.MOUSE_FILTER_STOP
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close.size_flags_vertical = Control.SIZE_SHRINK_END
	close.mouse_entered.connect(func() -> void: close.add_theme_color_override("font_color", INK_GOLD))
	close.mouse_exited.connect(func() -> void: close.add_theme_color_override("font_color", INK))
	close.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Game.close_shop())
	bottom.add_child(close)
	_box.add_child(bottom)
	visible = true
	get_tree().call_group(&"foot_link", &"hide")   # they don't work while the shop is open, and the eye sits there
	for key: String in _cards:
		if (_cards[key] as ShopTile).special:
			Sfx.relic_active_ready()   # a rare or legendary offer: a short sound
			break
	_refresh()
	_centre.call_deferred()


## A run that goes on with the shop open.
func reopen() -> void:
	_rebuild()


var _paper: Texture2D


## The paper: beige inside the border line (its rounded corners keep the frame's own pixels),
## the dither texture drawn at 3x over it, clear of the corners.
func _draw_paper() -> void:
	if _own_art:
		return
	var r := Rect2(Vector2.ZERO, _panel.size).grow(-PAPER_INSET)
	if DARK:
		_panel.draw_rect(Rect2(r.position + Vector2(3, 0), r.size - Vector2(6, 0)), DARK_BG)
		_panel.draw_rect(Rect2(r.position + Vector2(0, 3), r.size - Vector2(0, 6)), DARK_BG)
		return
	# Two rects leave each corner's single art pixel to the frame's dark line.
	_panel.draw_rect(Rect2(r.position + Vector2(3, 0), r.size - Vector2(6, 0)), PAPER)
	_panel.draw_rect(Rect2(r.position + Vector2(0, 3), r.size - Vector2(0, 6)), PAPER)
	var inner := r.grow(-3)
	var w := int(inner.size.x / 3)
	var h := int(inner.size.y / 3)
	if w <= 0 or h <= 0:
		return
	if _paper == null or _paper.get_width() != w or _paper.get_height() != h:
		var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			var d := lerpf(DITHER_TOP, DITHER_BOTTOM, float(y) / maxf(1.0, h - 1))
			for x in w:
				if (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0 < d:
					img.set_pixel(x, y, PAPER_DOT)
		_paper = ImageTexture.create_from_image(img)
	_panel.draw_texture_rect(_paper, Rect2(inner.position, Vector2(w, h) * 3), false)


## Keep the panel in the middle of the screen as it grows taller.
func _centre() -> void:
	_panel.reset_size()
	_panel.position.y = maxf(8.0, roundf((1080.0 - _panel.size.y) * 0.5))
	# The eye: centred under the shop, halfway to the screen's edge.
	var under := _panel.position.y + _panel.size.y - 6.0
	_eye.position = Vector2(PANEL_X + (PANEL_W - EYE.x) / 2, minf(roundf((under + 1080.0 - EYE.y) * 0.5), 1080.0 - EYE.y))


## One shelf: rows of up to SHELF_ITEMS tiles, each row centred on its own ledge.
func _shelf(items: Array[Control]) -> void:
	var i := 0
	while i < items.size() or i == 0:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", TILE_GAP)
		for k in SHELF_ITEMS:
			if i + k < items.size():
				row.add_child(items[i + k])
		_box.add_child(row)
		_box.add_child(Ledge.new())
		i += SHELF_ITEMS


func _reroll_text() -> String:
	return "free" if Game.reroll_price() == 0 else str(Game.reroll_price())


func _refresh() -> void:
	if not visible or _gold == null:
		return
	_gold.text = str(Game.gold)
	if _reroll_price != null and is_instance_valid(_reroll_price):
		_reroll_price.text = _reroll_text()
		_reroll_price.add_theme_color_override("font_color", INK if Game.gold >= Game.reroll_price() else INK_BAD)
	for key: String in _cards:
		(_cards[key] as ShopTile).refresh()


func _on_denied(_reason: String, where: String) -> void:
	if _cards.has(where):
		Main.shake(_cards[where])


var _peek := false
var _looking := false   # the eye was clicked: the shop stays away until it is clicked again


func _process(delta: float) -> void:
	if not visible:
		return
	# Peek: hold Tab and the shop is gone, so only the table shows (user, 2026-12-22).
	var peek := _peeking()
	_panel.modulate.a = move_toward(_panel.modulate.a, 0.0 if peek else 1.0, delta * 9.0)
	_dim.modulate.a = _panel.modulate.a
	_eye.on = peek
	# Its info cards go too: the hidden shop no longer feels the mouse, the table does.
	if peek != _peek:
		_peek = peek
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if peek else Control.MOUSE_BEHAVIOR_INHERITED
		# A nudge without moving the pointer, so a card that is already open closes at once.
		var e := InputEventMouseMotion.new()
		e.position = get_viewport().get_mouse_position()
		e.global_position = e.position
		e.relative = Vector2.ONE
		get_viewport().push_input.call_deferred(e, true)


func _peeking() -> bool:
	return _looking or Input.is_key_pressed(KEY_TAB)


## While the shop is hidden nothing in it can be bought or rerolled unseen.
func _input(e: InputEvent) -> void:
	if not visible or not _peeking():
		return
	if e is InputEventMouseButton and _eye.get_global_rect().has_point(e.position):
		return   # the eye itself still works
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed and e.keycode in [KEY_R, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		get_viewport().set_input_as_handled()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		if _looking:
			_looking = false   # back to the shop first
		else:
			Game.close_shop()
		get_viewport().set_input_as_handled()
	elif visible and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_R:
		Game.reroll_shop()
		get_viewport().set_input_as_handled()


## The eye under the shop: click to see the whole screen, click again for the shop.
class Eye extends TextureButton:
	var on := false:
		set(v):
			if on != v:
				on = v
				_tint()

	func _init() -> void:
		texture_normal = Ui.art("eye_icon_24x16")
		ignore_texture_size = true
		stretch_mode = TextureButton.STRETCH_SCALE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = EYE
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED   # it works while the hidden shop doesn't
		mouse_entered.connect(_tint)
		mouse_exited.connect(_tint)
		_tint()

	func _tint() -> void:
		self_modulate = Color.WHITE if on or is_hovered() else Color(0.72, 0.72, 0.72)


## A shelf's ledge: 3 px pixel blocks, light top edge, body, dark underside.
class Ledge extends Control:
	func _init() -> void:
		add_to_group(&"shop_ledge")   # sparks bounce and skid on it
		custom_minimum_size = Vector2(0, LEDGE_H[0] + LEDGE_H[1] + LEDGE_H[2])
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := 0
		var cols := [LEDGE_TOP, LEDGE_BODY, LEDGE_UNDER]
		for k in 3:
			draw_rect(Rect2(0, y, size.x, LEDGE_H[k]), cols[k])
			y += LEDGE_H[k]


## One offer: the icon on a soft glow, the name, the coin and price. No border.
class ShopTile extends Control:
	var kind: StringName
	var index := 0
	var special := false        # a rare or legendary relic: a glow and a flourish
	var col := Color.WHITE      # its rarity colour
	var _price: Label
	var _hover := false
	var _born := 0.0
	var _icon: Control
	var _icon_x := 0.0
	var _hover_t := 10.0      # time since the pointer came over it (the anvil's hover shake)

	func _init(k: StringName, i: int) -> void:
		kind = k
		index = i
		custom_minimum_size = Vector2(TILE_W, 0)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_born = Time.get_ticks_msec() / 1000.0
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.custom_minimum_size = Vector2(TILE_W, 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var icon: Control
		var nm_text := ""
		var name_col := INK
		match kind:
			&"relic":
				var r := Cfg.relic(_offer().id)
				col = Cfg.TIER_COLORS[int(r.tier)]
				special = int(r.tier) >= Cfg.Tier.RARE
				var ri := RelicIcon.new(_offer().id, ICON_PX)
				ri.shop_preview = true
				icon = ri
				nm_text = r.name
				name_col = col
			&"part":
				var p: Part = _offer().part
				col = Cfg.RARITY_COLORS[p.rarity] if p.rarity > 0 else Color("b8b8c4")
				icon = PartTile.new("preview", 0, ICON_PX, p)
				nm_text = Cfg.SHAPE_NAMES[p.shape].capitalize() if not p.is_double() else "Double"
				name_col = Cfg.RARITY_COLORS[p.rarity] if p.rarity > 0 else Words.COMMON_TEXT
			_:
				var d := Cfg.potion(_offer().id)
				col = Cfg.TIER_COLORS[int(d.get("tier", 0))]
				var pt := PartTile.new("preview", 0, ICON_PX)
				pt.fixed_potion = Potion.make(_offer().id)
				icon = pt
				nm_text = String(d.get("name", ""))
				name_col = col
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := Control.new()
		top.custom_minimum_size = Vector2(TILE_W, ICON_PX + 8)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2((TILE_W - ICON_PX) / 2, 8)
		_icon = icon
		_icon_x = icon.position.x
		top.add_child(icon)
		v.add_child(top)
		var nm := ShopOverlay._lbl(nm_text, NAME_PX, name_col)
		# Names keep the exact rarity colour everywhere (user); a dark outline makes them read on the paper.
		nm.add_theme_color_override("font_outline_color", OUTLINE)
		nm.add_theme_constant_override("outline_size", 0 if ShopOverlay.DARK else 2)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.custom_minimum_size = Vector2(TILE_W, 0)
		v.add_child(nm)
		var ph := HBoxContainer.new()
		ph.alignment = BoxContainer.ALIGNMENT_CENTER
		ph.add_theme_constant_override("separation", 8)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(ShopOverlay.coin(NAME_PX))
		_price = ShopOverlay._lbl("", NAME_PX, INK_GOLD)
		ph.add_child(_price)
		v.add_child(ph)
		var pad := Control.new()
		pad.custom_minimum_size = Vector2(0, 6)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pad)
		mouse_entered.connect(func() -> void:
			_hover = true
			_hover_t = 0.0)
		mouse_exited.connect(func() -> void: _hover = false)
		v.resized.connect(func() -> void: custom_minimum_size.y = v.size.y)

	func _offer() -> Dictionary:
		match kind:
			&"relic":
				return Game.shop_relics[index] if index < Game.shop_relics.size() else {}
			&"part":
				return Game.shop_parts[index] if index < Game.shop_parts.size() else {}
		return Game.shop_potions[index] if index < Game.shop_potions.size() else {}

	func refresh() -> void:
		var o := _offer()
		if o.is_empty():
			return
		if o.sold:
			_price.text = "Bought"
			_price.add_theme_color_override("font_color", INK_MUTED)
			modulate = Color(1, 1, 1, 0.4)
		else:
			var p := Game.offer_price(o)
			_price.text = "free" if p == 0 else str(p)
			_price.add_theme_color_override("font_color", INK_GOLD if Game.gold >= p else INK_BAD)
			modulate = Color.WHITE

	func _buy() -> void:
		match kind:
			&"relic":
				Game.buy_relic(index)
			&"part":
				Game.buy_part(index)
			_:
				Game.buy_potion(index)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_buy()
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			_buy()
			accept_event()

	func _process(d: float) -> void:
		# Hovered: no frame (user, 2026-12-20), the art shakes one art pixel each way, like the anvil.
		if _hover_t < 0.3:
			_hover_t += d
		var steps := [1, -1, 1, -1, 0, 0]   # 50 ms each
		var k: int = steps[mini(int(_hover_t / 0.05), steps.size() - 1)] if _hover_t < 0.3 else 0
		if _icon != null:
			_icon.position.x = _icon_x + k * Ui.ART_SCALE
		queue_redraw()

	func tip_card(_t: String) -> Object:
		var o := _offer()
		if o.is_empty():
			return null
		var price := Game.offer_price(o)
		match kind:
			&"relic":
				return TooltipCard.build(TooltipCard.relic_spec(o.id, price))
			&"part":
				var spec := TooltipCard.part_spec(o.part)
				(spec.sections as Array).append([{"row": ["Price", "%d gold" % price, Cfg.GOLD]},
					{"text": "Goes to your bench.", "color": TooltipCard.SUB}])
				return TooltipCard.build(spec)
		var ps := TooltipCard.potion_spec(o.id, price)
		(ps.sections as Array).insert(1, [{"text": "Goes to your bench.", "color": TooltipCard.SUB}])
		return TooltipCard.build(ps)
