class_name RelicIcon
extends Control
## A small square relic badge (initials on a tile framed in its tier colour). Tooltip =
## name, tier, stack, trigger and rule. It flashes when the relic does something
## (Game.relic_fired), shows its count when stacked (running numbers are in its tooltip), and an active relic (Wild Card) is a button with a once-per-stage cover.
const BADGE_RING := Color("100b16")   # the anvil panel's background colour (count badge outline)

var id: StringName
var _flash := 0.0
var shop_preview := false     # in the shop: no count, no clicks


func _init(relic_id: StringName, px := 56) -> void:
	id = relic_id
	custom_minimum_size = Vector2(px, px)
	size = custom_minimum_size
	pivot_offset = size * 0.5


func _ready() -> void:
	if TriggerShow.live != null:
		# It shakes as it shoots; with the animation off, or when skipped, as it acts.
		TriggerShow.live.aimed.connect(func(fired: StringName, _w: String, _h: float) -> void: _did(fired))
		TriggerShow.live.played.connect(func(fired: StringName, _w: String, _t: String) -> void:
			if _flash <= 0.0:
				_did(fired))
	else:
		Game.relic_fired.connect(func(fired: StringName, _w: String, _t: String) -> void: _did(fired))


func _did(fired: StringName) -> void:
	if fired == id and not shop_preview:
		_flash = 0.6


func flash() -> void:
	_flash = 0.6


func tip_text(_at: Vector2) -> String:
	return "%s\n%s" % [Cfg.relic(id).name, Cfg.relic_text(id)]


func _is_active() -> bool:
	return not shop_preview and Cfg.relic(id).get("trigger", &"") == &"active"


func _gui_input(e: InputEvent) -> void:
	if _is_active() and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		Game.arm_wild_card()
		accept_event()


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	var k := _flash / 0.6
	scale = Vector2.ONE * (1.0 + 0.18 * k * k)
	# A brief shake when it does something (every relic, so the UI feels alive).
	rotation = sin(_flash * 60.0) * 0.16 * k
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _is_active() else Control.CURSOR_ARROW
	queue_redraw()


static var _art := {}


## (Loaded up front: loading while drawing shows a white square.)
const EGG_CRACKED := preload("res://art/relics/egg_cracked.png")


## The Egg cracks before its last stage (shop previews never do).
static func _art_now(relic_id: StringName, preview: bool) -> Texture2D:
	if relic_id == &"egg" and not preview and Game.has_relic(&"egg") and Game.egg_left <= 1:
		return EGG_CRACKED
	return art(relic_id)


## A relic's art: art/relics/<name>.png, its name in lower case with underscores
## ("coupon", "tip_jar"). Null when there is none (the code badge draws instead).
static func art(relic_id: StringName) -> Texture2D:
	if _art.has(relic_id):
		return _art[relic_id]
	var file := String(Cfg.relic(relic_id).get("art", String(Cfg.relic(relic_id).get("name", relic_id)).to_lower().replace("'", "").replace(" ", "_")))
	var path := "res://art/relics/%s.png" % file
	var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_art[relic_id] = t
	return t


## A relic's art `k` times its size with its top left at `at`, and around it an outline in its
## rarity colour, one art pixel thick (user, 2027-01-02). The art itself stays as it is.
static func draw_outlined(ci: CanvasItem, relic_id: StringName, tex: Texture2D, at: Vector2, k: int) -> void:
	var line := Ui.outline_of(tex, Cfg.TIER_COLORS[int(Cfg.relic(relic_id).get("tier", 0))])
	ci.draw_texture_rect(line, Rect2(at - Vector2.ONE * k, line.get_size() * k), false)
	ci.draw_texture_rect(tex, Rect2(at, tex.get_size() * k), false)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var rel := Cfg.relic(id)
	var col: Color = Cfg.TIER_COLORS[int(rel.get("tier", 0))] if rel.has("tier") else Cfg.MUTED
	if rel.has("crayon"):
		col = Cfg.PART_COLORS[int(rel.crayon)]   # the four crayons: one icon, recoloured
	var font := get_theme_default_font()
	var tex := _art_now(id, shop_preview)
	if tex != null:
		# The user's relic art (32 px) at a whole-number scale: 2x when there is room.
		var k := maxi(1, int(size.x / tex.get_width()))
		var sz := tex.get_size() * k
		draw_outlined(self, id, tex, ((size - sz) * 0.5).round(), k)
	else:
		draw_rect(r, col.darkened(0.75))
		PartDraw._frame(self, r, col, 2)
		var words: PackedStringArray = String(rel.name).split(" ")
		var ini := ""
		for w in words:
			ini += w.substr(0, 1)
		var fs := int(size.y * 0.42)
		var w := font.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs)).x
		draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 + fs * 0.35), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), Color.WHITE)
	if not shop_preview:
		# Bottom right: the count of a stacked relic. Bottom left, green: Metronome's countdown
		# (user, 2026-12-23). Other running numbers live in the tooltip (Handoff 2).
		if Game.relic_count(id) > 1:
			_badge("x%d" % Game.relic_count(id), true, Cfg.GOLD)
		if id == &"metronome":
			_badge(str(Game.metronome_left()), false, Cfg.GOOD)
		if id == &"party_hat":
			_badge(str(Game.party_left()), false, Cfg.GOOD)
		# (user, 2026-12-27) and the Fishing Rod's chance, the Cash Register's sales to go.
		if id == &"fishing_rod" and Game.has_relic(id):
			_badge("%d%%" % roundi(Game.rod_chance() * 100.0), false, Cfg.GOOD)
		if id == &"cash_register" and Game.has_relic(id):
			_badge(str(Game.register_left()), false, Cfg.GOOD)
		if id == &"egg" and Game.has_relic(id):
			_badge(str(Game.egg_left), false, Cfg.GOOD)
		if _is_active():
			if Game.wild_card_used:
				# Used this stage: a dark cover until the next stage.
				draw_rect(r, Color(0, 0, 0, 0.65))
				var t := "used"
				var ts := int(size.y * 0.24)
				var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(ts)).x
				draw_string(font, Vector2((size.x - tw) * 0.5, size.y - 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(ts), Cfg.MUTED)
			elif Game.wild_card_armed:
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 8.0)
				PartDraw._frame(self, r.grow(3), Color(Cfg.GOLD, 0.5 + 0.5 * pulse), 3)


## A small number in a bottom corner. (user, 2026-12-16) no box: Monogram at 2x (32 px), with a
## 1 art-px outline (2 screen px, 8 directions) in the anvil's background colour, whole pixels.
func _badge(text: String, right: bool, col: Color) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var at := Vector2(roundf(size.x - w - 2) if right else 2.0, roundf(size.y - 2))
	for d in [Vector2(-2, -2), Vector2(0, -2), Vector2(2, -2), Vector2(-2, 0), Vector2(2, 0), Vector2(-2, 2), Vector2(0, 2), Vector2(2, 2)]:
		draw_string(font, at + d, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, BADGE_RING)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, col)


func tip_card(_for_text: String) -> Object:
	return TooltipCard.build(TooltipCard.relic_spec(id))
