class_name ColourLockOverlay
extends Control
## Colour Lock: at the start of each stage, pick one of the four colours. It is twice as
## likely for this stage (the chances panel shows it live). Keys 1-4 pick too.

var _shown := false


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = size
	add_child(dim)
	var card := Panel.new()
	card.size = Vector2(620, 300)
	card.position = (size - card.size) * 0.5
	card.add_theme_stylebox_override("panel", Ui.style(Ui.PANEL_FILL, Cfg.TIER_COLORS[Cfg.Tier.RARE].darkened(0.3), 16, 2, 30))
	add_child(card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	v.position = Vector2(30, 0)
	v.size = card.size - Vector2(60, 0)
	card.add_child(v)
	var t := Main.label("Colour Lock", 40, Cfg.TIER_COLORS[Cfg.Tier.RARE])
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := Main.label("Pick a colour: %s times as likely this stage." % Cfg.num(Cfg.COLOUR_LOCK_MULT), 20, Cfg.MUTED)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	for c in 4:
		var b := Button.new()
		b.text = "%d  %s" % [c + 1, Cfg.COLOR_NAMES[c].capitalize()]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(124, 70)
		b.add_theme_font_size_override("font_size", Ui.fs(22))
		b.add_theme_color_override("font_color", Color("141418"))
		b.add_theme_color_override("font_hover_color", Color("141418"))
		Ui.chunky_button(b, Cfg.PART_COLORS[c], Cfg.PART_COLORS[c].darkened(0.4), 10)
		b.pressed.connect(_pick.bind(c))
		row.add_child(b)
	Game.colour_lock_wanted.connect(func() -> void: _shown = true)
	Game.changed.connect(func() -> void:
		if Game.colour_lock >= 0 or not Game.has_relic(&"colour_lock"):
			_shown = false)


func _process(_d: float) -> void:
	# Wait until the stage card and the shop are out of the way.
	visible = _shown and not Game.stage_done and not Game.shop_is_open and not Game.is_won and not Game.lost


func _pick(c: int) -> void:
	_shown = false
	Game.pick_colour_lock(c)


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and (e as InputEventKey).keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
		get_viewport().set_input_as_handled()
		_pick((e as InputEventKey).keycode - KEY_1)
