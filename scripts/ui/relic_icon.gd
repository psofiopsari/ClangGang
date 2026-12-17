class_name RelicIcon
extends Control
## A small square relic badge (initials on a tile framed in its tier colour). Tooltip =
## name, tier, stack, trigger and rule. It flashes when the relic does something
## (Game.relic_fired), shows its count when stacked, a number where it keeps one (Growing
## Anvil), and an active relic (Wild Card) is a button with a once-per-stage cover.
const BADGE_RING := Color("100b16")   # the anvil panel's background colour (count badge outline)

var id: StringName
var _flash := 0.0
var shop_preview := false     # in the shop: no count, no clicks


func _init(relic_id: StringName, px := 56) -> void:
	id = relic_id
	custom_minimum_size = Vector2(px, px)
	size = custom_minimum_size
	tooltip_text = " "
	pivot_offset = size * 0.5


func _ready() -> void:
	Game.relic_fired.connect(func(fired: StringName, _w: String, _t: String) -> void:
		if fired == id and not shop_preview:
			_flash = 0.6)


func _get_tooltip(_at: Vector2) -> String:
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


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var rel := Cfg.relic(id)
	var col: Color = Cfg.TIER_COLORS[int(rel.get("tier", 0))] if rel.has("tier") else Cfg.MUTED
	if rel.has("crayon"):
		col = Cfg.PART_COLORS[int(rel.crayon)]   # the four crayons: one icon, recoloured
	var font := get_theme_default_font()
	var tex := art(id)
	if tex != null:
		# The user's relic art (32 px) at a whole-number scale: 2x when there is room.
		var k := maxi(1, int(size.x / tex.get_width()))
		var sz := tex.get_size() * k
		draw_texture_rect(tex, Rect2(((size - sz) * 0.5).round(), sz), false)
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
		# Count of a stacked relic, or the number a relic keeps (Growing Anvil).
		var badge := ""
		if Game.relic_count(id) > 1:
			badge = "x%d" % Game.relic_count(id)
		elif id == &"growing_anvil":
			badge = "+%d" % Game.growing_bonus
		elif id == &"metronome":
			badge = str(Cfg.METRONOME_EVERY - Game.forges % Cfg.METRONOME_EVERY)   # forges to its next beat
		elif id == &"umbrella" and Game.carry > 0:
			badge = "+%d" % Game.carry   # forges carried into this stage
		if badge != "":
			# (user, 2026-12-16) smaller, no box: Monogram at 2x (32 px, the nearest crisp size to
			# half), with a 1 art-px outline (2 screen px, 8 directions) in the anvil's background
			# colour, all on whole pixels.
			var bfs := 32
			var bw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
			var at := Vector2(roundf(size.x - bw - 2), roundf(size.y - 2))
			for d in [Vector2(-2, -2), Vector2(0, -2), Vector2(2, -2), Vector2(-2, 0), Vector2(2, 0), Vector2(-2, 2), Vector2(0, 2), Vector2(2, 2)]:
				draw_string(font, at + d, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, BADGE_RING)
			draw_string(font, at, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Cfg.GOLD)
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
	if _flash > 0.0:
		var k := _flash / 0.6
		draw_rect(r, Color(1, 1, 1, 0.45 * k))
		PartDraw._frame(self, r.grow(4.0 * (1.0 - k)), Color(col.lightened(0.4), k), 2)


func _make_custom_tooltip(_for_text: String) -> Object:
	return TooltipCard.build(TooltipCard.relic_spec(id))
