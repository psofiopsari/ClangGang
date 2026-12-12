class_name ForgeButton
extends Button
## The big Forge button: a chunky ember button. It says what happens when pressed:
## the weapon on the anvil is sold (+N) and the forge costs gold (−N), or it's free.
## A dark fill covers it while the forge cools down, sinking as it gets ready.

var _shake := 0.0
var _base_x := 0.0
var _end_armed := 0.0     # out of forges: the first press arms "End run", a second within 2 s ends it


func _init() -> void:
	text = ""
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(380, 118)
	Ui.chunky_button(self, Ui.EMBER, Ui.EMBER_DARK, 14)
	pressed.connect(func() -> void:
		if Game.out_of_forges() and Game.can_forge():
			if _end_armed > 0.0:
				Game.end_run()
			else:
				_end_armed = 2.0
			return
		if not Game.try_forge():
			if Game.last_guarded:
				return
			if Game.shop_is_open or Game.is_won or Game.stage_done:
				return
			shake())


func shake() -> void:
	_shake = 0.3


func set_base(p: Vector2) -> void:
	_base_x = p.x
	position = p


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta)
	_end_armed = maxf(0.0, _end_armed - delta)
	disabled = Game.shop_is_open or Game.is_won or Game.lost or Game.stage_done
	position.x = roundf(_base_x + sin(_shake * 70.0) * 8.0 * _shake / 0.3) if _shake > 0.0 else _base_x
	queue_redraw()


func _draw() -> void:
	var push := 4.0 if is_pressed() and is_hovered() else 0.0
	var cx := size.x * 0.5
	var ink := Color("fff4e6") if not disabled else Color("6a6672")
	if Game.out_of_forges() and not disabled:
		Ui.text_c(self, cx, 54 + push, "END RUN", 38, ink, 6)
		Ui.text_c(self, cx, 86 + push, "Press again to end the run" if _end_armed > 0.0 else "No forges left  ·  place or strike first", 19, Color(ink, 0.9), 4)
		return
	Ui.text_c(self, cx, 54 + push, "FORGE", 38, ink, 6)
	# What pressing does, in one line under the title.
	var parts: Array[String] = []
	var cost := mini(Game.forge_cost(), Game.gold + (Game.weapon_price() if Game.has_weapon() else 0))
	if Game.has_weapon():
		parts.append("Sell +%d" % Game.weapon_price())
	parts.append("Free" if cost == 0 else "Pay %d" % cost)
	if Game.fit_confirm_waiting():
		# The safety net: one quiet line instead of the price.
		Ui.text_c(self, cx, 86 + push, "Fits a slot  ·  press again", 19, Color("eaffe9"), 4)
	else:
		Ui.text_c(self, cx, 86 + push, "   ·   ".join(parts), 19, Color(ink, 0.9), 4)
	Ui.text_c(self, size.x - 40, 26 + push, "Space", 12, Color(ink, 0.55))
	# Cooldown: a dark cover sinking from the top.
	var k := Game.cooldown_left / Game.forge_cooldown() if Game.forge_cooldown() > 0.0 else 0.0
	if k > 0.0:
		var h := roundf((size.y - 6) * k)
		var cover := Ui.style(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 14, 0)
		if h < size.y - 20:
			cover.corner_radius_bottom_left = 0
			cover.corner_radius_bottom_right = 0
		draw_style_box(cover, Rect2(0, 0, size.x, h))
		draw_rect(Rect2(8, maxf(0.0, h - 2), size.x - 16, 2), Color(1, 0.85, 0.6, 0.35))
