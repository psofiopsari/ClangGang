class_name ChargeMeter
extends Control
## Free strike charges: one pip per charge and a thin bar filling toward the next.


func _init() -> void:
	custom_minimum_size = Vector2(340, 44)
	size = custom_minimum_size
	tooltip_text = " "


func _process(_d: float) -> void:
	queue_redraw()


func _get_tooltip(_at: Vector2) -> String:
	return "Free strikes: %d / %d\nRefill 1 every %s s\nAfter that, a strike costs %d gold, more for each paid strike on this weapon." % [
		Game.charges, Game.max_charges(), Cfg.num(Game.refill_time()), Game.gold_strike_cost()]


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 22), "Strikes", HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(20), Cfg.MUTED)
	var x := 110.0
	var icon := Ui.art("strike_icon_16") != null
	for i in Game.max_charges():
		if icon:
			# The user's 16 px strike icon at 1x (true size); a used charge is a dark silhouette.
			var m := Color.WHITE if i < Game.charges else Color(0.16, 0.15, 0.2, 1)
			Ui.draw_art(self, "strike_icon_16", Vector2(x + i * 24, 7), 1, m)
			continue
		var c := Vector2(x + i * 30 + 10, 15)
		draw_circle(c, 10, Color("2a2a34"))
		if i < Game.charges:
			draw_circle(c, 8, Cfg.GOOD)
	var bar := Rect2(110, 34, 230, 6)
	draw_rect(bar, Color("24242c"))
	if Game.out_of_forges():
		# Out of forges: no more refills. The bar stays empty, with a short note on it.
		draw_string(font, Vector2(110, 33), "No refills", HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(14), Cfg.BAD)
		return
	var k := 1.0 if Game.charges >= Game.max_charges() else Game.charge_progress / Game.refill_time()
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * k), bar.size.y)), Cfg.GOOD.darkened(0.25))


func _make_custom_tooltip(_for_text: String) -> Object:
	var next := "None (out of forges)" if Game.out_of_forges() else "Full" if Game.charges >= Game.max_charges() else "in %s s" % Cfg.num(ceilf(Game.refill_time() - Game.charge_progress))
	return TooltipCard.build({"title": "Free strikes", "color": Cfg.GOOD, "tag": "Strike charges",
		"sections": [[
			{"row": ["Charges", "%d / %d" % [Game.charges, Game.max_charges()], Cfg.GOOD]},
			{"row": ["Next charge", next, Cfg.TEXT]},
			{"sub": ["Refills", "1 every %s s" % Cfg.num(Game.refill_time())]},
		], [{"text": "A strike rerolls one part, or moves a part to or from the bench.", "color": TooltipCard.SUB}, {"text": "With no charges left, the next strike costs %d gold; each paid strike on the same weapon costs more (%s ...). A new forge resets it." % [Game.gold_strike_cost(), ", ".join(PackedStringArray(Cfg.strike_prices(5, Game.strike_off()).map(func(n: int) -> String: return str(n))))], "color": TooltipCard.SUB}]],
		"controls": [["Click", "A part on the anvil to strike it"]]})
