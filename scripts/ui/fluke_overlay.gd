class_name FlukeOverlay
extends Control
## The halls' pop-ups. A FLUKE (a straight forge rarer than Cfg.HALL_ODDS) gets a party
## sized by its odds (a sparkle burst; fireworks below Cfg.HALL_FIREWORKS; a full-screen
## flash, banner and fanfare below Cfg.HALL_BANNER), then a card with the weapon, "That
## was a one in 50 million forge!" and an optional Save to Hall of Fame. An ALBUM entry
## filled gets its own card. Several queue up. Trophies only.

var _queue: Array = []        # [{kind: "fluke"/"album", ...}]
var _card: Panel
var _box: VBoxContainer
var _flash: ColorRect
var _banner: Label
var _flash_t := 0.0
var _fireworks := 0.0         # seconds of fireworks left
var _next_firework := 0.0
var _save_btn: Button
var _showing := false


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.size = size
	add_child(dim)
	_card = Panel.new()
	_card.size = Vector2(720, 620)
	_card.position = (size - _card.size) * 0.5 + Vector2(0, 30)
	_card.pivot_offset = _card.size * 0.5
	add_child(_card)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 16)
	_box.position = Vector2(36, 0)
	_box.size = _card.size - Vector2(72, 0)
	_card.add_child(_box)
	_banner = Main.label("", 64, Cfg.GOLD)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.size = Vector2(size.x, 90)
	_banner.position = Vector2(0, 90)
	add_child(_banner)
	_flash = ColorRect.new()
	_flash.size = size
	_flash.color = Color(1, 0.95, 0.8, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	Game.fluke.connect(func(w: Array, odds: float) -> void:
		_queue.append({"kind": "fluke", "weapon": w, "odds": odds}))
	Game.album_found.connect(func(list: Array) -> void:
		for c in list:
			_queue.append({"kind": "album", "combo": c, "weapon": Game.anvil.map(func(p: Part) -> Part: return p.copy())}))


func _process(delta: float) -> void:
	if not _showing and not _queue.is_empty() and not Game.shop_is_open:
		_show(_queue.pop_front())
	_flash_t = maxf(0.0, _flash_t - delta)
	_flash.color.a = _flash_t * 1.4
	if _fireworks > 0.0:
		_fireworks -= delta
		_next_firework -= delta
		if _next_firework <= 0.0:
			_next_firework = randf_range(0.12, 0.3)
			var at := Vector2(randf_range(250, size.x - 250), randf_range(120, 520))
			var col: Color = [Cfg.GOLD, Color("ff8a1e"), Color("c45cff"), Color("5f7bff"), Color("ff2a3d")].pick_random()
			Burst.spawn(self, at, col, 40, 1.2)


func _show(item: Dictionary) -> void:
	_showing = true
	visible = true
	for c in _box.get_children():
		c.queue_free()
	var odds: float = item.get("odds", 1.0)
	var gold := Cfg.GOLD
	if item.kind == "fluke":
		var tier := 1
		if odds < Cfg.HALL_FIREWORKS:
			tier = 2
		if odds < Cfg.HALL_BANNER:
			tier = 3
		_card.add_theme_stylebox_override("panel", Ui.style(Ui.PANEL_FILL, gold, 16, 3, 30))
		_add(Main.label("Hall of Fame forge!" if tier < 3 else "A legendary fluke!", 44, gold))
		_weapon(item.weapon)
		_add(Main.label("That was a one in %s forge!" % Game.one_in(odds), 30, Cfg.TEXT))
		_add(Main.label("Straight off the forge, with the odds you had.", 17, Cfg.MUTED))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		_save_btn = _button("Save to Hall of Fame", gold, func() -> void:
			if Game.save_fluke():
				_save_btn.text = "Saved"
				_save_btn.disabled = true)
		row.add_child(_save_btn)
		row.add_child(_button("Keep forging  (Esc)", Color("4a4a56"), _close))
		_box.add_child(row)
		_add(Main.label("Trophies only: it still sells as normal.", 15, Cfg.MUTED))
		Burst.spawn(self, size * 0.5 + Vector2(0, -180), gold, 70, 1.4)
		Sfx.hall_fireworks(tier)
		if tier >= 2:
			_fireworks = 2.5
		if tier >= 3:
			_flash_t = 0.6
			_banner.text = "ONE IN %s" % Game.one_in(odds).to_upper()
		else:
			_banner.text = ""
	else:
		var combo: Dictionary = item.combo
		_banner.text = ""
		_card.add_theme_stylebox_override("panel", Ui.style(Ui.PANEL_FILL, Cfg.GOOD, 16, 3, 30))
		_add(Main.label("New in your album!", 40, Cfg.GOOD))
		_add(Main.label(combo.name, 34, gold))
		_weapon(item.weapon)
		_add(Main.label("%d / %d found" % [Hall.found_count(), Hall.combos().size()], 20, Cfg.TEXT))
		for u: Dictionary in Hall.unlocks():
			var at := int(u.at)
			if (at if at >= 0 else Hall.combos().size()) == Hall.found_count():
				_add(Main.label("Unlocked: %s" % u.name, 20, gold))
		_box.add_child(_button("Nice  (Enter)", Cfg.GOOD, _close))
		Burst.spawn(self, size * 0.5 + Vector2(0, -160), Cfg.GOOD, 60, 1.2)
		Sfx.album_found()
	_card.scale = Vector2.ONE * 0.85
	create_tween().tween_property(_card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _weapon(w: Array) -> void:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for p: Part in w:
		col.add_child(PartTile.new("preview", 0, 68, p))
	_box.add_child(col)


func _add(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)


func _button(t: String, col: Color, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(280, 62)
	b.add_theme_font_size_override("font_size", Ui.fs(22))
	b.add_theme_color_override("font_color", Color("241504"))
	b.add_theme_color_override("font_hover_color", Color("241504"))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Ui.chunky_button(b, col, col.darkened(0.4), 10)
	b.pressed.connect(f)
	return b


func _close() -> void:
	_showing = false
	visible = false
	_banner.text = ""


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and (e as InputEventKey).keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_close()
