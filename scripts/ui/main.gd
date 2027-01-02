class_name Main
extends Control
## Builds the screen in three panels: the shelf (this stage's pyramid) on the left; the
## stats bar, anvil, forge and bench in the centre; live chances and relics on the right.
## Overlays: shop, stage cleared, win, debug (F1).

const SCREEN := Vector2(1920, 1080)
# A 16-art-pixel grid at 3x (the user's border art): 24 + 672 + 24 + 480 + 24 + 672 + 24 = 1920.
const LEFT := Rect2(24, 12, 672, 1056)
const CENTRE := Rect2(720, 12, 480, 1056)
const RIGHT := Rect2(1224, 12, 672, 1056)

var _gold: Label
var _stats_bar: Panel
var _stats_glow: Control
var _forges: Label
var _stage_forges: Label
var _time: Label
var _shop_in: Label
var _seed: Label
var _hint: Label
var _toast: Label
var _odds_line: OddsLine   # shares its spot with the toast: hidden while one shows
var _help: HelpOverlay
var _stage_ov: StageOverlay
var _toast_t := 0.0
var _stage_title: Label
var _filled: Label
var _pristine_tag: Label
var _pristine_icon: PristineBadge
var _anvil_tiles: Array[PartTile] = []
var _bench: BenchRow
var _bench_tip: Label
var _meter: Control
var _colour_lock: ColourLockOverlay
var _fluke: FlukeOverlay
var _hall: HallScreen
var _lost: FoundScreen
var _bg: TextureRect
var _anvil_panel: Panel
var _anvil_pristine: Control   # (user, 2026-12-16) the anvil border in the Pristine colour with a soft glow, shown while the totem is Pristine
var _sparks: CPUParticles2D
var _gold_frame: Control
var _relic_row: HFlowContainer
var _relic_scroll: ScrollContainer
var _forge_btn: ForgeButton
var _fx: Control
var _debug: DebugPanel
var _shelf_slots: Array[ShelfSlot] = []
var _shelf_box: Control
var _flash: ColorRect
var _odds_panel: OddsPanel
var _show: TriggerShow     # relics act one after another
var _quake := 0.0
var _quake_power := 0.0


func _ready() -> void:
	Music.start("stage")   # a run starts, or goes on, here
	if Profiles.first_day():
		Game.start_demo()   # a new player learns by playing (user, 2026-12-30)
	# Monogram for all text (sizes snap to its 16 px grid through Ui.fs).
	ThemeDB.fallback_font = Ui.pixel_font()
	var th := Theme.new()
	th.default_font = Ui.pixel_font()
	th.default_font_size = Ui.fs(20)
	th.set_color("font_color", "Label", Cfg.TEXT)
	var bs := Ui.chunky_styles(Color("2d2b3a"), Color("15141c"), 10)
	for k in bs:
		th.set_stylebox(k, "Button", bs[k])
	th.set_color("font_color", "Button", Cfg.TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	var tip := Ui.frame_style(18)   # the user's border (9-slice), like every box
	tip.content_margin_left = 30    # room on the sides (user, 2026-12-24)
	tip.content_margin_right = 30
	tip.content_margin_bottom = 27
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_font_size("font_size", "TooltipLabel", Ui.fs(19))
	th.set_color("font_color", "TooltipLabel", Cfg.TEXT)
	get_tree().root.theme = th
	_show = TriggerShow.new()
	add_child(_show)   # first, so the tiles and relics below can follow it

	_build_background()
	_build_shelf()
	_build_centre()
	_build_right()
	_build_crt()

	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.size = SCREEN
	add_child(_fx)
	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.size = SCREEN
	_flash.color = Color(1, 0.8, 0.3, 0)
	_fx.add_child(_flash)
	var shop := ShopOverlay.new()
	add_child(shop)
	_colour_lock = ColourLockOverlay.new()
	add_child(_colour_lock)
	_fluke = FlukeOverlay.new()
	_hall = HallScreen.new()
	_lost = FoundScreen.new()
	_help = HelpOverlay.new()
	_stage_ov = StageOverlay.new()
	var win_ov := WinOverlay.new()
	add_child(_stage_ov)
	add_child(win_ov)
	add_child(_fluke)
	add_child(_hall)
	add_child(_lost)
	add_child(_help)
	# Overlays sit above the hammer (z 5, so its wind-up reaches over the right panel).
	for ov: Control in [shop, _colour_lock, _stage_ov, win_ov, _fluke, _hall, _lost, _help]:
		ov.z_index = 10
	_apply_cosmetics()
	Game.album_found.connect(func(_c: Array) -> void: _apply_cosmetics())
	var note := UnlockNote.new()
	note.z_index = 11   # over the shop and the other overlays
	add_child(note)
	_debug = DebugPanel.new()
	add_child(_debug)

	Game.sold.connect(_on_sold)
	Game.slot_paid.connect(_on_slot_paid)
	Game.paid.connect(_on_paid)
	Game.denied.connect(_on_denied)
	Game.relic_gained.connect(func(_id: StringName) -> void: _rebuild_relics())
	Game.changed.connect(_on_changed)
	_show.aimed.connect(_on_relic_aimed)
	_show.played.connect(_on_relic_fired)
	Game.hatched.connect(_on_hatched)
	Game.forged.connect(func(_w: Array) -> void:
		for i in 3:
			_celebrate(i, i * PartTile.POP_STAGGER))
	Game.struck.connect(func(pos: int) -> void: _celebrate(pos, 0.0))
	Game.potion_used.connect(_on_potion_used)
	Game.forged.connect(func(_w: Array) -> void: _truth_check(2))
	Game.forged.connect(func(_w: Array) -> void: _totem_tip())
	Game.struck.connect(func(_p: int) -> void: _truth_check(0))
	_rebuild_relics()
	_on_changed()
	# A run that goes on: whatever screen it was on when you left.
	if Game.stage_done:
		_stage_ov.show_card(Game.stage, int(Game.stage_log[-1].bonus))
	if Game.shop_is_open:
		shop.reopen()
	if Game.colour_lock < 0 and Game.has_relic(&"colour_lock"):
		_colour_lock.ask()
	if Game.demo:
		var demo := DemoOverlay.new()
		demo.main = self
		demo.z_index = 10
		add_child(demo)


# --- Helpers ---------------------------------------------------------------

static func box(fill: Color, line: Color, w: int, margin: int) -> StyleBoxFlat:
	var s := Ui.style(fill, line, 10, w)
	s.set_content_margin_all(margin)
	return s


static func label(t: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", Ui.fs(fs))
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func clock(s: float) -> String:
	var t := int(s)
	return "%d:%02d" % [t / 60, t % 60]


static func shake(c: Control) -> void:
	var start := c.position
	var tw := c.create_tween()
	for i in 6:
		tw.tween_property(c, "position:x", start.x + (8.0 if i % 2 == 0 else -8.0) * (1.0 - i / 6.0), 0.035)
	tw.tween_property(c, "position:x", start.x, 0.035)


func _place(c: Control, p: Vector2) -> Control:
	c.position = p
	add_child(c)
	return c


func _panel(r: Rect2, art := "") -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := Ui.art(art) if art != "" else null
	if tex != null:
		# The user's border, at exactly 3x (its size times 3 is the panel's size).
		p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var tr := TextureRect.new()
		tr.texture = tex
		tr.size = tex.get_size() * Ui.ART_SCALE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(tr)
	else:
		p.add_theme_stylebox_override("panel", Ui.panel_style())
	add_child(p)
	return p


# --- Layout --------------------------------------------------------------

func _build_background() -> void:
	# The screen background: NightSky draws it at art size, shown here 3x (B switches the
	# night sky, the rainbow swirl and the day sky; remembered).
	var sky := NightSky.new()
	sky.mode = _bg_mode()
	add_child(sky)
	Ui.bg_mode = _bg_mode()
	var bg := TextureRect.new()
	bg.texture = sky.get_texture()
	bg.size = SCREEN
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = not Ui.PLAIN_BLACK
	add_child(bg)
	_bg = bg


## The CRT screen (C toggles it; remembered in settings, off by default). A ColorRect
## over everything on its own top layer, reading the finished screen.
var _crt: CanvasLayer


func _build_crt() -> void:
	_crt = CanvasLayer.new()
	_crt.layer = 128
	var r := ColorRect.new()
	r.size = SCREEN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crt.gdshader")
	r.material = mat
	_crt.add_child(r)
	add_child(_crt)
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	_crt.visible = bool(cf.get_value("look", "crt", false))




func _build_shelf() -> void:
	_panel(LEFT, "side_panel_224x352")
	_stage_title = _place(label("", 30, Cfg.GOLD), LEFT.position + Vector2(24, 16)) as Label
	_filled = _place(label("", 18, Cfg.MUTED), LEFT.position + Vector2(470, 26)) as Label
	_filled.size = Vector2(170, 24)
	_filled.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var track := StageTrack.new()
	track.visible = not Game.demo
	_place(track, LEFT.position + Vector2(184, 23))   # beside the stage name
	_shelf_box = Control.new()
	_shelf_box.position = LEFT.position + Vector2(0, 76)
	add_child(_shelf_box)
	_build_slots()


func _build_slots() -> void:
	for c in _shelf_box.get_children():
		_shelf_box.remove_child(c)
		c.queue_free()
	_shelf_slots.clear()
	var sz := Vector2(204, 312)     # 68 x 104 art at 3x
	var gap := 12.0
	var row_gap := 12.0
	var y := 0.0
	for row: Array in ShelfData.rows(Game.shelf.size()):
		var w := row.size() * sz.x + (row.size() - 1) * gap
		var x := (LEFT.size.x - w) * 0.5
		for i: int in row:
			var s := ShelfSlot.new(i, sz)
			s.position = Vector2(x, y)
			_shelf_box.add_child(s)
			_shelf_slots.append(s)
			x += sz.x + gap
		y += sz.y + row_gap


func _build_centre() -> void:
	var cx := CENTRE.get_center().x
	# Stats bar: five blocks, number over caption.
	var bar := _panel(Rect2(CENTRE.position, Vector2(CENTRE.size.x, 96)), "top_of_anvil_160x32")
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_bar = bar
	# 5 or fewer forges left: the bar's border glows red, pulsing (user, 2026-12-20).
	_stats_glow = StatsGlow.new()
	_stats_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_stats_glow)
	var red_line := _border_glow(_stats_glow, "top_of_anvil_160x32", DANGER_RED, DANGER_ALPHA)
	if red_line != null:
		red_line.visible = true
	var blocks: Array[Label] = []
	var captions := ["GOLD", "FORGES", "LEFT", "TIME", "SHOP"]
	var bw := CENTRE.size.x / float(captions.size())
	for i in captions.size():
		var x := CENTRE.position.x + bw * i
		var n := label("", 20, Cfg.GOLD if i == 0 else Cfg.TEXT)
		n.position = Vector2(x, CENTRE.position.y + 20)
		n.size = Vector2(bw, 40)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(n)
		blocks.append(n)
		var cap := label(captions[i], 13, Cfg.MUTED)
		cap.position = Vector2(x, CENTRE.position.y + 50)
		cap.size = Vector2(bw, 18)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(cap)
	_gold = blocks[0]
	_forges = blocks[1]
	_stage_forges = blocks[2]
	# Umbrella: the forges carried into this stage, as small icons under LEFT.
	var carried := CarryIcons.new()
	carried.position = Vector2(CENTRE.position.x + bw * 2, CENTRE.position.y + 70)
	carried.size = Vector2(bw, 16)
	carried.visible = false   # (user, 2026-12-19) not shown: the carry is already in LEFT
	add_child(carried)
	_time = blocks[3]
	_shop_in = blocks[4]

	# The anvil.
	var top := CENTRE.position.y + 112
	_anvil_panel = _panel(Rect2(CENTRE.position.x, top, CENTRE.size.x, 432), "anvil_panel_160x144")
	_anvil_pristine = _border_glow(_anvil_panel, "anvil_panel_160x144", Ui.PRISTINE, GLOW_ALPHA)
	var h := Ui.heading("Anvil")
	_place(h, Vector2(CENTRE.position.x + 22, top + 16))
	_pristine_tag = _place(label("", 15, Ui.PRISTINE), Vector2(CENTRE.position.x + 200, top + 20)) as Label   # caps centred on the icon
	_pristine_tag.size = Vector2(CENTRE.size.x - 222, 24)
	_pristine_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# The user's Pristine icon, no word, a small glow; hover
	# explains Pristine (user, 2026-12-21).
	_pristine_icon = PristineBadge.new()
	_pristine_icon.position = Vector2(CENTRE.end.x - 22 - 27, top + 20)
	_pristine_icon.visible = false
	add_child(_pristine_icon)
	var tile := 96
	for i in 3:
		var t := PartTile.new("anvil", i, tile)
		t.position = Vector2(roundf(cx - tile * 0.5), top + 48 + i * (tile + 24))
		t.chance_right = CENTRE.end.x - 22 - t.position.x   # the Pristine tag's right edge
		add_child(t)
		_anvil_tiles.append(t)

	_hint = _place(label("", 19, Cfg.TEXT), Vector2(CENTRE.position.x + 64, top + 440)) as Label
	_hint.size = Vector2(CENTRE.size.x - 128, 96)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var meter := ChargeMeter.new()
	_meter = meter
	add_child(meter)
	_forge_btn = ForgeButton.new()
	add_child(_forge_btn)
	_forge_btn.size = _forge_btn.custom_minimum_size
	_forge_btn.set_base(Vector2(roundf(cx - _forge_btn.size.x * 0.5), top + 655))   # (user, 2026-12-31) hammer, strikes and button sit midway between anvil and bench
	# "Strikes" lines up with the Forge button's left edge, just above it.
	meter.position = Vector2(roundf(cx - _forge_btn.size.x * 0.5) + 3, top + 617)   # +3: the art's outline starts 3 px in
	# The hammer beside it, swinging onto it when it is pressed.
	var hammer := ForgeHammer.new(_forge_btn)
	hammer.z_index = 5   # the 45 degree wind-up reaches over the right panel: stay in front
	add_child(hammer)
	var odds_line := OddsLine.new()
	odds_line.position = Vector2(CENTRE.position.x, top + 769)
	# The bench's bottom border lines up with the side panels' (user, 2026-12-31). Dragging a part
	# turns the Forge button into the bin.
	_bench = BenchRow.new(96, 522.0)   # borders reach from the left panel gap to the right one
	_bench.centre_x = cx
	_bench.with_bin = false   # the Forge button takes bench parts to recycle
	_bench.position = Vector2(CENTRE.position.x + 16, top + 830)
	add_child(_bench)
	_bench_tip = label("Each bench move is a strike.", 14, Cfg.MUTED)
	_bench_tip.size = Vector2(CENTRE.size.x, 20)
	_bench_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_bench_tip, Vector2(CENTRE.position.x, top + 769))
	odds_line.size = Vector2(CENTRE.size.x, 22)
	add_child(odds_line)
	_toast = _place(label("", 22, Cfg.BAD), Vector2(CENTRE.position.x, top + 769)) as Label
	_toast.size = Vector2(CENTRE.size.x, 32)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_odds_line = odds_line


func _build_right() -> void:
	_panel(RIGHT, "side_panel_224x352")
	# Everything lines up on the chance table, which is centred in the panel (user, 2026-12-15).
	var x := RIGHT.position.x + roundf((RIGHT.size.x - OddsPanel.TABLE_W) * 0.5)
	_place(Ui.heading("Chances"), Vector2(x, RIGHT.position.y + 18))
	_odds_panel = OddsPanel.new()
	_place(_odds_panel, Vector2(x, RIGHT.position.y + 72))
	_place(Ui.heading("Relics"), Vector2(x, RIGHT.position.y + 358))
	_relic_row = HFlowContainer.new()
	_relic_row.add_theme_constant_override("h_separation", RELIC_GAP)
	_relic_row.custom_minimum_size.x = OddsPanel.TABLE_W
	_relic_row.mouse_filter = Control.MOUSE_FILTER_PASS
	# (user, 2026-12-27) It scrolls only once it's full (more than RELIC_ROWS rows); the bar sits
	# right of the icons. RELIC_PAD: room for an icon's pop, which the scroll box would cut.
	_relic_scroll = ScrollContainer.new()
	_relic_scroll.position = Vector2(x - RELIC_PAD, RIGHT.position.y + 412 - RELIC_PAD)
	_relic_scroll.size = Vector2(RELIC_PAD + OddsPanel.TABLE_W + 14, RELIC_ROWS * 96 + (RELIC_ROWS - 1) * 8 + RELIC_PAD * 2)
	_relic_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Ui.style_scroll_bar(_relic_scroll)
	add_child(_relic_scroll)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	for side: String in ["left", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, RELIC_PAD)
	_relic_scroll.add_child(pad)
	pad.add_child(_relic_row)
	# The two quiet lines at the foot of the panel (user, 2026-12-23): plain faint words, no boxes.
	# The Hall of Fame is also on H, Lost and Found on L.
	var foot_y := RIGHT.end.y - 60
	_quiet_link("Hall of Fame", Vector2(x, foot_y - FOOT_H), 144).pressed.connect(func() -> void: _hall.open())
	_quiet_link("Lost and Found", Vector2(x + 172, foot_y - FOOT_H), 168).pressed.connect(func() -> void: _lost.open())
	_quiet_link("Help", Vector2(x, foot_y), 48).pressed.connect(func() -> void: _help.open())
	_sky_btn = _quiet_link("Night sky", Vector2(x + 76, foot_y), 108)   # says the sky it switches to
	_sky_btn.visible = not Ui.PLAIN_BLACK
	_sky_btn.pressed.connect(func() -> void: _set_background(NightSky.NIGHT if _bg_mode() == NightSky.DAY else NightSky.DAY))
	_sky_btn_look()
	# Testing: switch the background (also on B).
	_bg_btn = Button.new()
	_bg_btn.text = "BG: %s  (B)" % BG_NAMES[clampi(_bg_mode(), 0, BG_NAMES.size() - 1)]
	_bg_btn.focus_mode = Control.FOCUS_NONE
	_bg_btn.add_theme_font_size_override("font_size", Ui.fs(16))
	_bg_btn.size = Vector2(240, 36)
	_bg_btn.position = Vector2(x, RIGHT.end.y - 116)
	_bg_btn.pressed.connect(_next_background)
	_bg_btn.visible = SHOW_BG_BUTTON and not Ui.PLAIN_BLACK
	add_child(_bg_btn)
	_seed = _place(label("", 14, Cfg.MUTED), Vector2(x + OddsPanel.TABLE_W - 160, foot_y)) as Label   # right edge on the table's
	_seed.size = Vector2(160, FOOT_H)
	_seed.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_seed.modulate.a = FOOT_FADE


const RELIC_ROWS := 5
const RELICS_BIG := 30   # 6 in a row x 5 rows; the small ones: 8 x 7 = 56
const RELIC_PAD := 8
const FOOT_H := 36.0
const FOOT_FADE := 0.6   # how faint the foot line is until the pointer is on a word


## A word that works as a button: faint, bright under the pointer.
func _quiet_link(text: String, pos: Vector2, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", Ui.fs(14))
	for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(Cfg.MUTED, FOOT_FADE))
	for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Cfg.TEXT)
	b.position = pos
	b.size = Vector2(w, FOOT_H)
	add_child(b)
	return b



func _rebuild_relics() -> void:
	var had := _relic_row.get_child_count()
	for c in _relic_row.get_children():
		_relic_row.remove_child(c)
		c.queue_free()
	if Game.relics.is_empty():
		_relic_row.add_child(label("None yet.", 18, Cfg.MUTED))
	# One badge per relic (stacks show their count). Smaller ones once the big ones no longer all
	# fit, so you see every relic that goes off (user, 2027-01-02).
	var ids := _relic_ids()
	var px := 96 if ids.size() <= RELICS_BIG else 64   # 32 px relic art at 3x or 2x
	_relic_row.add_theme_constant_override("v_separation", 8)
	_relic_row.add_theme_constant_override("h_separation", RELIC_GAP if px == 96 else 12)   # 8 small ones fill the width
	for id in ids:
		_relic_row.add_child(RelicIcon.new(id, px))
	if _relic_row.get_child_count() > maxi(had, 1):
		_show_last_relic.call_deferred()


## A new relic goes at the end of the list: scroll down to it (when the list is full).
func _show_last_relic() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_relic_scroll.scroll_vertical = int(_relic_scroll.get_v_scroll_bar().max_value)


func _relic_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in Game.relics:
		if not ids.has(id):
			ids.append(id)
	return ids


# --- Updates -------------------------------------------------------------

func _on_changed() -> void:
	if _gold == null:
		return
	if _shelf_slots.size() != Game.shelf.size():
		_build_slots()
	if _relic_row.get_child_count() != maxi(1, _relic_ids().size()):
		_rebuild_relics()
	_stage_title.text = "STAGE %d" % Game.stage if not Game.demo else "FIRST DAY"
	_gold.text = str(TriggerShow.gold())
	# Forges left of this stage's limit: amber when few, red at none.
	var left := Game.forges_left()
	_forges.text = str(Game.forges)
	_stage_forges.text = "%d / %d" % [left, Game.forge_limit()]
	_stage_forges.add_theme_color_override("font_color", Cfg.BAD if left <= 0 else (Cfg.GOLD if left <= Stages.LOW_FORGES else Cfg.TEXT))
	_stats_glow.visible = left <= Stages.LOW_FORGES
	_shop_in.text = "Open" if Game.shop_is_open or Game.shop_waiting() else str(Game.forges_to_shop())
	_seed.text = "Run #%d" % Game.seed_value
	_filled.text = "%d / %d filled" % [Game.filled_count(), Game.shelf.size()]
	_pristine_tag.text = ""
	_pristine_icon.visible = false
	if _anvil_pristine != null:
		_anvil_pristine.visible = not Game.demo and Game.has_totem() and ShelfData.complete(Game.anvil) and Game.is_pristine()
	if Game.has_totem() and not ShelfData.complete(Game.anvil):
		_pristine_tag.text = "Missing a part"
		_pristine_tag.add_theme_color_override("font_color", Cfg.BAD)
	elif Game.has_totem():
		if Game.is_pristine() and not Game.demo:
			_pristine_icon.visible = Ui.art(PristineBadge.ART) != null
			_pristine_tag.text = "" if _pristine_icon.visible else "◆ PRISTINE"
			_pristine_tag.add_theme_color_override("font_color", Ui.PRISTINE)
	if Game.wild_card_armed:
		_hint.text = "Wild Card: click a part on the anvil to make it the wild shape."
	elif Game.has_totem() and not ShelfData.complete(Game.anvil) and not Game.demo:
		_hint.text = "A spot is empty: drag a bench part in, or click it to forge a part there."
	else:
		# The everyday hints are gone (user): the glow, the forge button and its price say it.
		# Only moments that need an action you can't see keep a line (above).
		_hint.text = ""


func _needs_pristine() -> bool:
	for i in Game.shelf.size():
		if Game.slot_needs_pristine(i):
			return true
	return false


func _process(delta: float) -> void:
	_time.text = clock(Game.elapsed)
	if _quake > 0.0:
		_quake = maxf(0.0, _quake - delta)
		var k := _quake_power * (_quake / 0.45)
		position = Vector2(randf_range(-k, k), randf_range(-k, k)).round()
		if _quake <= 0.0:
			position = Vector2.ZERO
			_quake_power = 0.0
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.add_theme_color_override("font_color", Ui.on_sky(Cfg.BAD, Cfg.DAY_BAD))
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
	_odds_line.visible = _toast_t <= 0.0 or _toast.text == ""
	_bench_tip.visible = false   # (user: the tooltip says it)


## A potion was spent: its word pops where it acted, with a small burst.
func _on_potion_used(_id: StringName, where: String, text: String) -> void:
	var at := _where_pos(where)
	if at == Vector2.INF:
		return
	FloatText.spawn(_fx, at, text, Color("c98bff"), 30)
	Burst.spawn(_fx, at, Color("c98bff"), 18, 0.6)


## A relic is about to act: its laser shoots out of it at everything it changes.
func _on_relic_aimed(id: StringName, where: String, hit_in: float) -> void:
	var from := _relic_pos(id)
	if from == Vector2.INF:
		return
	var at := _aims(id, where)
	for to in at:
		RelicLaser.shoot(_fx, from, to, RelicLaser.colour(id), hit_in, maxf(1.0, Settings.rate()))
	if not at.is_empty():
		Sfx.relic_laser()


## The middle of a relic in the list. One scrolled out of sight shoots from the edge of the list.
func _relic_pos(id: StringName) -> Vector2:
	for c in _relic_row.get_children():
		if c is RelicIcon and (c as RelicIcon).id == id:
			var at: Vector2 = c.get_global_transform() * (c.size * 0.5)
			at.y = clampf(at.y, _relic_scroll.global_position.y, _relic_scroll.global_position.y + _relic_scroll.size.y)
			return at
	return Vector2.INF


# What a relic without a place of its own changes: lines of the chance table [column, row], the
# relics it sets off (their trigger), or the gold.
const AIM_ODDS := {
	&"hourglass": [[0, 3]], &"fortune_cookie": [[0, 3]], &"grapes": [[0, 3]], &"wishbone": [[0, 4]], &"snowball": [[0, 5]],
	&"lantern": [[0, 5]], &"toaster": [[0, 4], [0, 5]], &"wishing_well": [[1, 4]],
}
const AIM_RELICS := {&"metronome": &"forge", &"dirty_sock": &"fill", &"jackpot": &"stage", &"four_leaf_clover": &""}
const AIM_GOLD: Array[StringName] = [&"coin_magnet", &"hoarders_bench", &"growing_anvil", &"price_tag"]


## Every spot a relic's laser hits.
func _aims(id: StringName, where: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if where.contains(","):
		for i in where.get_slice(":", 1).split(","):
			out.append(_where_pos("anvil:" + i))
	elif where == "gold" or (where == "" and AIM_GOLD.has(id)):
		out.append(_gold_pos() + Vector2(0, _gold.size.y * 0.5))
	elif where == "forges":
		out.append(_stage_forges.global_position + _stage_forges.size * 0.5)
	elif where != "":
		out.append(_where_pos(where))
	elif AIM_ODDS.has(id):
		for l: Array in AIM_ODDS[id]:
			out.append(_odds_pos(l[0], l[1]))
	elif id == &"worm":
		out.append(_odds_pos(0, Game.worm_last))
	elif id == &"red_wine":
		out.append(_pristine_icon.global_position + _pristine_icon.size * 0.5)   # the Pristine mark it saved
	elif id == &"birthday_cake":
		out.append(_forge_btn.global_position + _forge_btn.size * 0.5)
	elif AIM_RELICS.has(id):
		for r in _relic_ids():
			if r != id and AIM_RELICS[id] in [&"", Cfg.relic(r).get("trigger", &"")]:
				out.append(_relic_pos(r))
	return out.filter(func(v: Vector2) -> bool: return v != Vector2.INF)


## The number on a line of the chance table.
func _odds_pos(col: int, row: int) -> Vector2:
	return _odds_panel.global_position + Vector2(OddsPanel.COL_X[col] + OddsPanel.COL_WIDTH[col] - 44.0, OddsPanel.TOP + (row + 0.5) * OddsPanel.ROW)


## A relic did something: its number or marker pops where it acted.
func _on_relic_fired(id: StringName, where: String, text: String) -> void:
	if id != &"wild_card":
		Sfx.relic_flash()
	_gold.text = str(TriggerShow.gold())   # the gold it gave appears with it
	if text == "":
		return
	if where.contains(","):
		# Several parts at once (Ladder, Blue Cheese): each says what it is now.
		for i in where.get_slice(":", 1).split_floats(","):
			_float_rarity(int(i))
		return
	if text == "Up":
		_float_rarity(int(where.get_slice(":", 1)))
		return
	var at := _where_pos(where)
	if where == "" and AIM_ODDS.has(id):
		at = _odds_pos(AIM_ODDS[id][0][0], AIM_ODDS[id][0][1])   # "+0.5%" by the chance it raised
	if at == Vector2.INF:
		return
	var big := id in [&"pocket_furnace", &"cash_register"]
	FloatText.spawn(_fx, at, text, Cfg.GOLD if big or where == "gold" else Cfg.TIER_COLORS[int(Cfg.relic(id).get("tier", 0))].lightened(0.3), 46 if big else 26)
	if big:
		Burst.spawn(_fx, at, Color("ff8a1e"), 26, 0.8)


## A part went up a rarity: its new one, in its colour, and the big moment if it earned one.
func _float_rarity(i: int) -> void:
	var p := _anvil_tiles[i].part()
	if p == null:
		return
	if p.rarity >= Cfg.Rarity.EPIC:
		_celebrate(i, 0.0)
	else:
		FloatText.spawn(_fx, _where_pos("anvil:%d" % i), Cfg.RARITY_NAMES[p.rarity].capitalize(), Cfg.RARITY_COLORS[p.rarity], 26)


## The Egg became a relic: the list scrolls to it and it says so.
func _on_hatched(id: StringName) -> void:
	for k in 3:
		await get_tree().process_frame   # the new icon finds its place first
	for c in _relic_row.get_children():
		if c is RelicIcon and (c as RelicIcon).id == id:
			(c as RelicIcon).flash()
			var at: Vector2 = c.global_position + c.size * 0.5
			Burst.spawn(_fx, at, Cfg.TIER_COLORS[Cfg.Tier.LEGENDARY], 40, 1.0)
			FloatText.spawn(_fx, at, "Hatched!", Cfg.TIER_COLORS[int(Cfg.relic(id).tier)], 36)


func _where_pos(where: String) -> Vector2:
	var i := int(where.get_slice(":", 1)) if where.contains(":") else -1
	match where.get_slice(":", 0):
		"gold":
			return _gold_pos() + Vector2(0, 96)
		"anvil":
			if i >= 0 and i < _anvil_tiles.size():
				return _anvil_tiles[i].global_position + _anvil_tiles[i].size * 0.5
		"slot":
			if i >= 0 and i < _shelf_slots.size():
				return _shelf_slots[i].global_position + _shelf_slots[i].size * 0.5
		"bench":
			if i >= 0 and i < _bench.tiles.size():
				return _bench.tiles[i].global_position + _bench.tiles[i].size * 0.5
		"charges":
			return _meter.global_position + _meter.size * 0.5
		"forges":
			return _stage_forges.global_position + _stage_forges.size * 0.5 + Vector2(0, 50)
	return Vector2.INF


## Triangle Truth: a red triangle arriving on the anvil says it counts as every shape.
func _truth_check(order: int) -> void:
	var w := Game.anvil.duplicate()
	if Settings.rate() > 0.0:   # once the parts have landed, like every relic
		await get_tree().create_timer(PartTile.arrive_time(order) / maxf(1.0, Settings.rate())).timeout
		if Game.anvil != w:
			return
	for i in Game.anvil.size():
		var p: Part = _anvil_tiles[i].part()
		if p == null or not p.is_true_triangle():
			continue
		# Which relic made it count as every shape (Disco Ball, Beach Ball or Ketchup).
		var id := &"triangle_truth"
		if Part.circle_wild and p.shapes().has(Cfg.Shape.CIRCLE):
			id = &"disco_ball"
		elif Part.rainbow_wild and p.rainbow_count() > 0:
			id = &"beach_ball"
		Game.relic_fired.emit(id, "anvil:%d" % i, "Counts as every shape")


## Album unlocks (cosmetic only): the workshop theme, the anvil skin, drifting sparks and
## the golden frame. The forge sound comes with the sounds (step 7).
func _apply_cosmetics() -> void:
	if Hall.unlocked("theme_ember"):
		# (by day no warm tint: it would turn the blue and pink orange)
		_bg.modulate = Color.WHITE if _bg_mode() == NightSky.DAY else Color(1.3, 0.95, 0.78)
	# (Only the old code-drawn panel gets the gold skin: the user's border art stays as drawn.)
	if Hall.unlocked("anvil_gold") and _anvil_panel != null and Ui.art("anvil_panel_160x144") == null:
		var st: StyleBoxFlat = (Ui.panel_style() as StyleBoxFlat).duplicate()
		st.border_color = Cfg.GOLD.darkened(0.15)
		st.set_border_width_all(3)
		_anvil_panel.add_theme_stylebox_override("panel", st)
	if Hall.unlocked("bg_sparks") and _sparks == null:
		_sparks = CPUParticles2D.new()
		_sparks.amount = 40
		_sparks.lifetime = 9.0
		_sparks.preprocess = 9.0
		_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_sparks.emission_rect_extents = Vector2(SCREEN.x * 0.5, 4)
		_sparks.position = Vector2(SCREEN.x * 0.5, SCREEN.y + 10)
		_sparks.direction = Vector2(0, -1)
		_sparks.spread = 12.0
		_sparks.gravity = Vector2.ZERO
		_sparks.initial_velocity_min = 30.0
		_sparks.initial_velocity_max = 80.0
		_sparks.scale_amount_min = 2.0
		_sparks.scale_amount_max = 4.0
		_sparks.color = Color(1.0, 0.6, 0.2, 0.35)
		add_child(_sparks)
		move_child(_sparks, _bg.get_index() + 1)
	if Hall.unlocked("golden_frame") and _gold_frame == null:
		_gold_frame = GoldFrame.new()
		add_child(_gold_frame)


func _gold_pos() -> Vector2:
	return _gold.position + Vector2(_gold.size.x * 0.5, 0)


func _on_slot_paid(i: int, amount: int) -> void:
	if i >= _shelf_slots.size():
		return
	var sl: Control = _shelf_slots[i]
	FloatText.spawn(_fx, sl.global_position + sl.size * 0.5, "+%d gold" % amount, Cfg.GOLD, 36)
	_on_sold(amount)


func _on_sold(amount: int) -> void:
	FloatText.spawn(_fx, _gold_pos() + Vector2(0, 40), "+%d" % amount, Cfg.GOLD, 40)
	Sfx.gold_pop()
	_gold.modulate = Color(1.6, 1.4, 0.8)
	create_tween().tween_property(_gold, "modulate", Color.WHITE, 0.4)


## The forge's cost: a red number under the counter, after the sale's "+N".
func _on_paid(amount: int) -> void:
	FloatText.spawn(_fx, _gold_pos() + Vector2(50, 96), "−%d" % amount, Cfg.BAD, 32)


## An epic or legendary part on the anvil gets its moment (when its pop lands): sparks,
## a ring, a title; a legendary also flashes the screen orange and shakes it.
func _celebrate(pos: int, delay: float) -> void:
	if not Game.has_totem() or Game.anvil[pos] == null:
		return
	var p: Part = _anvil_tiles[pos].part()
	if p.rarity < Cfg.Rarity.EPIC:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay + PartTile.POP_GROW).timeout
		if not Game.has_totem() or _anvil_tiles[pos].part() != p:
			return
	var tile := _anvil_tiles[pos]
	var c := tile.position + tile.size * 0.5
	if p.rarity == Cfg.Rarity.MYTHIC:
		var red := Cfg.RARITY_COLORS[Cfg.Rarity.MYTHIC]
		Burst.spawn(_fx, c, red, 120, 1.8)
		Burst.spawn(_fx, c, Color("ffb347"), 40, 1.1)
		FloatText.spawn(_fx, c + Vector2(0, -30), "MYTHIC!", red, 64)
		_flash.color = Color(1.0, 0.12, 0.15, 0.45)
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.0, 0.9)
		tw.tween_callback(func() -> void: _flash.color = Color(1, 0.8, 0.3, 0))
		_quake = 0.45
		_quake_power = 22.0
	elif p.rarity == Cfg.Rarity.LEGENDARY:
		Burst.spawn(_fx, c, Cfg.RARITY_COLORS[4], 70, 1.4)
		FloatText.spawn(_fx, c + Vector2(0, -30), "LEGENDARY!", Cfg.RARITY_COLORS[4], 56)
		_flash.color = Color(1.0, 0.5, 0.1, 0.35)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.6)
		_quake = 0.45
		_quake_power = 14.0
	else:
		Burst.spawn(_fx, c, Cfg.RARITY_COLORS[3], 26, 0.8)
		FloatText.spawn(_fx, c + Vector2(0, -30), "Epic", Cfg.RARITY_COLORS[3], 36)
		_quake = maxf(_quake, 0.15)
		_quake_power = maxf(_quake_power, 4.0)


func _on_denied(reason: String, where: String) -> void:
	_toast.text = reason
	_toast_t = 1.6
	if where.begins_with("anvil:"):
		_anvil_tiles[int(where.get_slice(":", 1))].shake()
		Main.shake(_gold)
	elif where.begins_with("bench:"):
		var i := int(where.get_slice(":", 1))
		if i < _bench.tiles.size():
			_bench.tiles[i].shake()


const SETTINGS := "user://settings.cfg"


const BG_NAMES := ["Night sky", "Rainbow swirl", "Day sky"]
var _bg_btn: Button
var _sky_btn: Button
const SHOW_BG_BUTTON := false   # (2026-12-20) the B key still cycles the background


## Testing: cycles the backgrounds (B or the button); remembered in settings.
func _next_background() -> void:
	if Ui.PLAIN_BLACK:
		return
	_set_background((_bg_mode() + 1) % BG_NAMES.size())


func _sky_btn_look() -> void:
	_sky_btn.text = "Night sky" if _bg_mode() == NightSky.DAY else "Day sky"


func _set_background(m: int) -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("look", "sky", m)
	cf.save(SETTINGS)
	NightSky.current.mode = m
	Ui.bg_mode = m
	if Hall.unlocked("theme_ember"):
		_bg.modulate = Color.WHITE if m == NightSky.DAY else Color(1.3, 0.95, 0.78)
	_toast.text = "Background: " + String(BG_NAMES[m]).to_lower()
	_toast_t = 1.6
	if _bg_btn != null:
		_bg_btn.text = "BG: %s  (B)" % BG_NAMES[m]
	_sky_btn_look()


## Once ever: the first forge explains what a totem is (remembered in settings).
func _totem_tip() -> void:
	if Game.demo:
		return
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	if bool(cf.get_value("help", "totem_tip", false)):
		return
	cf.set_value("help", "totem_tip", true)
	cf.save(SETTINGS)
	_toast.text = Cfg.TOTEM_TIP
	_toast_t = Cfg.TOTEM_TIP_TIME


func _bg_mode() -> int:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	return int(cf.get_value("look", "sky", 0))


func _unhandled_input(e: InputEvent) -> void:
	if Game.demo and e is InputEventKey and not e.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_F11]:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				# Back to the start screen (settings, a new game); the run waits (user, 2026-12-20).
				if not Game.shop_is_open and not _fluke.visible and not _hall.visible and not _lost.visible and not _help.visible:
					Game.end_demo()
					Game.in_menu = true
					get_viewport().set_input_as_handled()
					get_tree().change_scene_to_file("res://scenes/menu.tscn")
			KEY_H:
				if not _fluke.visible:
					_hall.visible = not _hall.visible
					_lost.visible = false
					if _hall.visible:
						_hall.open()
			KEY_L:
				if not _fluke.visible:
					_lost.visible = not _lost.visible
					_hall.visible = false
					if _lost.visible:
						_lost.open()
			KEY_SPACE:
				if not Game.shop_is_open and not Game.is_won and not Game.stage_done and not _fluke.visible and not _hall.visible and not _lost.visible and not _help.visible:
					_forge_btn.smack()
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				if Game.stage_done:
					_stage_ov.go()
					get_viewport().set_input_as_handled()
			KEY_B:
				_next_background()
			KEY_C:
				_crt.visible = not _crt.visible
				var cf2 := ConfigFile.new()
				cf2.load(SETTINGS)
				cf2.set_value("look", "crt", _crt.visible)
				cf2.save(SETTINGS)
				_toast.text = "CRT: on" if _crt.visible else "CRT: off"
				_toast_t = 1.6
			KEY_F1:
				_debug.toggle()
			KEY_F11:
				var w := get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN else Window.MODE_FULLSCREEN


## Finishing the album: a thin golden frame around the whole workshop.
class GoldFrame extends Control:
	func _init() -> void:
		size = Main.SCREEN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		PartDraw._frame(self, Rect2(Vector2(4, 4), size - Vector2(8, 8)), Cfg.GOLD, 4)


## Ten diamonds: cleared stages gold, the current one bright and outlined, the rest dim.
## Hover a diamond: that stage's top slot (all pyramids are dealt at the start of the run)
## and its odds, base and with your relics now.
class StageTrack extends Control:
	var _odds_cache := {}

	func _init() -> void:
		size = Vector2(290, 30)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _dot_at(at: Vector2) -> int:
		return clampi(int(at.x / (size.x / Stages.COUNT)), 0, Stages.COUNT - 1)

	func tip_text(at: Vector2) -> String:
		return str(_dot_at(at) + 1)

	func tip_card(for_text: String) -> Object:
		var st := int(for_text)
		if st < 1 or st > Game.pyramids.size():
			return null
		var top: Dictionary = Game.pyramids[st - 1][0]
		var base := float(top.get("odds", 0.0))
		var key := "%d|%s" % [st, JSON.stringify(Game.mods())]
		if not _odds_cache.has(key):
			_odds_cache[key] = Odds.slot_odds(top.conds, Game.mods())
		var now: float = _odds_cache[key]
		var state := "Cleared" if st < Game.stage or (st == Game.stage and Game.stage_done) else ("Now" if st == Game.stage else "Ahead")
		var rows: Array = [
			{"row": ["Odds per forge", "1 in %s" % Game.one_in(base), Cfg.TEXT]},
		]
		if not is_equal_approx(now, base):
			rows.append({"row": ["With your relics", "1 in %s" % Game.one_in(now), Cfg.GOOD if now > base else Cfg.BAD]})
		rows.append({"sub": ["Forge limit", str(Stages.limit(st))]})
		var lines: Array = [{"text": ShelfData.text_of(top), "color": Cfg.TEXT}]
		if top.get("pristine", false):
			lines.append({"text": "Pristine: no bench or shop parts.", "color": TooltipCard.SUB})
		return TooltipCard.build({"title": "Stage %d" % st, "color": Cfg.GOLD, "tag": "%s  -  top of the pyramid" % state,
			"sections": [lines, rows]})

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var n := Stages.COUNT
		var step := size.x / n
		for i in n:
			var c := Vector2(roundf(step * (i + 0.5)), 15)
			if i < n - 1:
				var col := Cfg.GOLD if i + 1 < Game.stage else Color("2e2c3a")
				draw_rect(Rect2(c.x + 10, 14, step - 20, 2), Color(col, 0.6))
			var s := 9.0 if i + 1 == Game.stage else 7.0
			var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)])
			if i + 1 < Game.stage or (i + 1 == Game.stage and Game.stage_done):
				draw_colored_polygon(pts, Cfg.GOLD)
			elif i + 1 == Game.stage:
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 3.0)
				draw_colored_polygon(pts, Color(Cfg.GOLD, 0.25 + 0.2 * pulse))
				pts.append(pts[0])
				draw_polyline(pts, Cfg.GOLD, 2.0, true)
			else:
				draw_colored_polygon(pts, Color("2e2c3a"))


## (user, 2026-12-16) A border glow (Pristine on the anvil, danger on the stats bar): the border
## art's pink line repainted in `col`, plus a soft glow around it (computed at art resolution, so it stays on the
## 3x pixel grid). Returns a hidden overlay on the panel, or null without the art.
const BORDER_PINK := Color("c28bb2")
const GLOW_REACH := 4        # art px
const GLOW_ALPHA := 0.32
const DANGER_RED := Color(1.0, 0.18, 0.15)
const DANGER_ALPHA := 0.6

func _border_glow(panel: Control, art: String, col: Color, strength: float) -> Control:
	var tex := Ui.art(art)
	if tex == null:
		return null
	var src := tex.get_image()
	if src.is_compressed():
		src.decompress()
	var w := src.get_width()
	var h := src.get_height()
	var pad := GLOW_REACH
	var line := Image.create(w + pad * 2, h + pad * 2, false, Image.FORMAT_RGBA8)
	var glow := Image.create(w + pad * 2, h + pad * 2, false, Image.FORMAT_RGBA8)
	var on := []
	for y in h:
		for x in w:
			if src.get_pixel(x, y).is_equal_approx(BORDER_PINK):
				on.append(Vector2i(x, y))
				line.set_pixel(x + pad, y + pad, col)
	var best := {}
	for p: Vector2i in on:
		for dy in range(-pad, pad + 1):
			for dx in range(-pad, pad + 1):
				var d := sqrt(dx * dx + dy * dy)
				if d < 0.5 or d > pad + 0.5:
					continue
				var k := Vector2i(p.x + dx + pad, p.y + dy + pad)
				var a := strength * pow(1.0 - d / (pad + 1.0), 2.0)
				if a > best.get(k, 0.0):
					best[k] = a
	for k: Vector2i in best:
		if line.get_pixelv(k).a == 0.0:
			glow.set_pixelv(k, Color(col, best[k]))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	panel.add_child(holder)
	for img: Image in [glow, line]:
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(img)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.size = Vector2(img.get_size()) * Ui.ART_SCALE
		tr.position = -Vector2(pad, pad) * Ui.ART_SCALE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
	return holder


## Six relics a row (user, 2026-12-20): 6 x 96 px + 5 gaps of 5 px = 601, exactly the chance
## table's width, so the row starts and ends with the table.
const RELIC_GAP := 5


## The stats bar's danger glow (a _border_glow inside it), pulsing.
class StatsGlow extends Control:
	func _process(_d: float) -> void:
		if visible:
			modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 0.8)


## The anvil's Pristine icon: the user's art, already at screen size (its pixels are 3 px, like the
## borders), with a small glow in the same 3 px pixels; hovering it explains Pristine (user, 2026-12-22).
class PristineBadge extends Control:
	const ART := "pristine_anvil_27x27"
	const GLOW_REACH := 6

	func _init() -> void:
		size = Vector2(27, 27)
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.0)
		var gl := Ui.glow_of(ART, Ui.PRISTINE, GLOW_REACH, 3)
		if gl != null:
			draw_texture_rect(gl, Rect2(Vector2.ONE * -GLOW_REACH, gl.get_size()), false, Color(1, 1, 1, 0.35 + 0.15 * pulse))
		Ui.draw_art(self, ART, Vector2.ZERO, 1)

	func tip_card(_t: String) -> Object:
		return TooltipCard.build({"title": "Pristine", "color": Ui.PRISTINE, "sections": [[
			{"text": "Only the forge and strikes have touched this totem.", "color": Cfg.TEXT},
			{"text": "A part that was on the bench or bought in the shop breaks it until the next forge." if Game.has_relic(&"red_wine") else "A part that was on the bench, bought in the shop, or a potion used on the totem breaks it until the next forge.", "color": TooltipCard.SUB},
			{"text": "Only a pristine totem can fill a Pristine slot.", "color": TooltipCard.SUB}]]})

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

