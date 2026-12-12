class_name ChargeMeter
extends Control
## Free reroll charges: one pip per charge and a thin bar filling toward the next.


func _init() -> void:
	custom_minimum_size = Vector2(340, 44)
	size = custom_minimum_size
	tooltip_text = " "


func _process(_d: float) -> void:
	queue_redraw()


func _get_tooltip(_at: Vector2) -> String:
	return "Free rerolls: %d / %d\nRefill 1 every %s s\nAfter that, a reroll costs %d gold." % [
		Game.charges, Game.max_charges(), Cfg.num(Game.refill_time()), Game.gold_reroll_cost()]


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 22), "Free rerolls", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Cfg.MUTED)
	var x := 140.0
	for i in Game.max_charges():
		var c := Vector2(x + i * 30 + 10, 15)
		draw_circle(c, 10, Color("2a2a34"))
		if i < Game.charges:
			draw_circle(c, 8, Cfg.GOOD)
	var bar := Rect2(140, 34, 200, 6)
	draw_rect(bar, Color("24242c"))
	var k := 1.0 if Game.charges >= Game.max_charges() else Game.charge_progress / Game.refill_time()
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * k), bar.size.y)), Cfg.GOOD.darkened(0.25))


func _make_custom_tooltip(_for_text: String) -> Object:
	var next := "Full" if Game.charges >= Game.max_charges() else "in %s s" % Cfg.num(ceilf(Game.refill_time() - Game.charge_progress))
	return TooltipCard.build({"title": "Free rerolls", "color": Cfg.GOOD, "tag": "Reroll charges",
		"sections": [[
			{"row": ["Charges", "%d / %d" % [Game.charges, Game.max_charges()], Cfg.GOOD]},
			{"row": ["Next charge", next, Cfg.TEXT]},
			{"sub": ["Refills", "1 every %s s" % Cfg.num(Game.refill_time())]},
		], [{"text": "With no charges left, a reroll costs %d gold." % Game.gold_reroll_cost(), "color": TooltipCard.SUB}]],
		"controls": [["Click", "A part on the anvil to reroll it"]]})
