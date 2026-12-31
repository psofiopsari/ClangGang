class_name ChargeMeter
extends Control
## Free strikes left on this totem: one pip per free strike it started with (Handoff 2: no
## refill timer; a new forge gives fresh ones). Then the price of the next paid strike.

const ICON_X := 96.0   # the first strike icon, just after "Strikes"
const STEP := 24.0     # from one icon to the next
# A used strike pops (user, 2026-12-27): twice its size, white for a moment, then green, then
# it lifts off and fades. Whole-number scale, so the pixels stay square.
const POP_WHITE := 0.07
const POP_HOLD := 0.12
const POP_FADE := 0.20
const POP_RISE := 12.0

var _pops := {}        # icon index -> seconds since it was used
var _had := 0          # free strikes last frame
var _on_forge := -1    # and the forge they belonged to
static var _white: Texture2D


func _init() -> void:
	custom_minimum_size = Vector2(340, 44)
	size = custom_minimum_size
	tooltip_text = " "


func _process(d: float) -> void:
	for i: int in _pops.keys():
		_pops[i] += d
		if _pops[i] >= POP_WHITE + POP_HOLD + POP_FADE:
			_pops.erase(i)
	if Game.forges != _on_forge or not Game.has_totem():
		_pops.clear()   # a new totem's strikes: nothing was used
	else:
		for i in range(TriggerShow.charges(), _had):
			_pops[i] = 0.0
	_on_forge = Game.forges
	_had = TriggerShow.charges()
	queue_redraw()


func _get_tooltip(_at: Vector2) -> String:
	return "Free strikes: %d / %d\nAfter that, a strike costs %d gold, more for each paid strike on this totem." % [
		Game.charges, Game.strikes_given, Game.gold_strike_cost()]


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 22), "Strikes", HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(20), Ui.on_sky(Cfg.MUTED, Cfg.DAY_TEXT))
	var x := ICON_X
	var icon := Ui.art("strike_icon_16") != null
	var pips := maxi(TriggerShow.strikes_given(), TriggerShow.charges())
	for i in pips:
		if icon:
			# The user's 16 px strike icon at 1x (true size); a used strike is a dark silhouette.
			var m := Color.WHITE if i < TriggerShow.charges() else Color(0.16, 0.15, 0.2, 1)
			Ui.draw_art(self, "strike_icon_16", Vector2(x + i * STEP, 7), 1, m)
			continue
		var c := Vector2(x + i * 30 + 10, 15)
		draw_circle(c, 10, Color("2a2a34"))
		if i < TriggerShow.charges():
			draw_circle(c, 8, Cfg.GOOD)
	if icon:
		for i: int in _pops:
			_draw_pop(Vector2(x + i * STEP, 7), _pops[i])
	# After the pips, on the same line: what the next strike costs once the free ones are gone.
	if Game.has_totem() and TriggerShow.charges() <= 0:
		var c := Cfg.TEXT if Game.gold >= Game.gold_strike_cost() else Cfg.BAD
		draw_string(font, Vector2(x + pips * (STEP if icon else 30.0) + 12, 22), "Next: %d gold" % Game.gold_strike_cost(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(14), c)


## One used icon, `t` seconds after its strike; `at` is where it sat.
func _draw_pop(at: Vector2, t: float) -> void:
	var tex := Ui.art("strike_icon_16")
	var sz := tex.get_size()
	var fade := clampf((t - POP_WHITE - POP_HOLD) / POP_FADE, 0.0, 1.0)
	var r := Rect2(at - sz * 0.5 - Vector2(0, roundf(POP_RISE * fade)), sz * 2.0)
	draw_texture_rect(_white_of(tex) if t < POP_WHITE else tex, r, false, Color(1, 1, 1, 1.0 - fade))


static func _white_of(tex: Texture2D) -> Texture2D:
	if _white == null:
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
		_white = ImageTexture.create_from_image(img)
	return _white


func _make_custom_tooltip(_for_text: String) -> Object:
	return TooltipCard.build({"title": "Free strikes", "color": Cfg.GOOD, "tag": "Strikes",
		"sections": [[
			{"row": ["Free strikes", "%d / %d" % [Game.charges, Game.strikes_given], Cfg.GOOD]},
			{"sub": ["Each new totem", "%d free" % Game.max_charges()]},
		], [{"text": "A strike rerolls one part, swaps two parts of the totem, or moves a part to or from the bench.", "color": TooltipCard.SUB}, {"text": "Free strikes don't refill: a new forge gives fresh ones. After them, a strike costs %d gold; each paid strike on the same totem costs more (%s ...). A new forge resets it." % [Game.gold_strike_cost(), ", ".join(PackedStringArray(Cfg.strike_prices(5, Game.strike_off()).map(func(n: int) -> String: return str(n))))], "color": TooltipCard.SUB}]],
		"controls": [["Click", "A part on the anvil to strike it"], ["Drag", "A part onto another to swap them"]]})
