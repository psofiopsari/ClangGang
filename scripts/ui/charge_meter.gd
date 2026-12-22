class_name ChargeMeter
extends Control
## Free strikes left on this totem: one pip per free strike it started with (Handoff 2: no
## refill timer; a new forge gives fresh ones). Then the price of the next paid strike.

const ICON_X := 96.0   # the first strike icon, just after "Strikes"


func _init() -> void:
	custom_minimum_size = Vector2(340, 44)
	size = custom_minimum_size
	tooltip_text = " "


func _process(_d: float) -> void:
	queue_redraw()


func _get_tooltip(_at: Vector2) -> String:
	return "Free strikes: %d / %d\nAfter that, a strike costs %d gold, more for each paid strike on this totem." % [
		Game.charges, Game.strikes_given, Game.gold_strike_cost()]


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 22), "Strikes", HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(20), Ui.on_sky(Cfg.MUTED, Cfg.DAY_TEXT))
	var x := ICON_X
	var icon := Ui.art("strike_icon_16") != null
	var pips := maxi(Game.strikes_given, Game.charges)
	for i in pips:
		if icon:
			# The user's 16 px strike icon at 1x (true size); a used strike is a dark silhouette.
			var m := Color.WHITE if i < Game.charges else Color(0.16, 0.15, 0.2, 1)
			Ui.draw_art(self, "strike_icon_16", Vector2(x + i * 24, 7), 1, m)
			continue
		var c := Vector2(x + i * 30 + 10, 15)
		draw_circle(c, 10, Color("2a2a34"))
		if i < Game.charges:
			draw_circle(c, 8, Cfg.GOOD)
	# After the pips, on the same line: what the next strike costs once the free ones are gone.
	if Game.has_totem() and Game.charges <= 0:
		var c := Cfg.TEXT if Game.gold >= Game.gold_strike_cost() else Cfg.BAD
		draw_string(font, Vector2(x + pips * (24 if icon else 30) + 12, 22), "Next: %d gold" % Game.gold_strike_cost(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(14), c)


func _make_custom_tooltip(_for_text: String) -> Object:
	return TooltipCard.build({"title": "Free strikes", "color": Cfg.GOOD, "tag": "Strikes",
		"sections": [[
			{"row": ["Free strikes", "%d / %d" % [Game.charges, Game.strikes_given], Cfg.GOOD]},
			{"sub": ["Each new totem", "%d free" % Game.max_charges()]},
		], [{"text": "A strike rerolls one part, swaps two parts of the totem, or moves a part to or from the bench.", "color": TooltipCard.SUB}, {"text": "Free strikes don't refill: a new forge gives fresh ones. After them, a strike costs %d gold; each paid strike on the same totem costs more (%s ...). A new forge resets it." % [Game.gold_strike_cost(), ", ".join(PackedStringArray(Cfg.strike_prices(5, Game.strike_off()).map(func(n: int) -> String: return str(n))))], "color": TooltipCard.SUB}]],
		"controls": [["Click", "A part on the anvil to strike it"], ["Drag", "A part onto another to swap them"]]})
