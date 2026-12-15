class_name HelpOverlay
extends Control
## The "?" button's panel: how to play and the keys, so the screen itself needs no hint
## text. Built from Cfg numbers. Esc, Close or a click outside shuts it.


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = size
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			visible = false)
	add_child(dim)
	var card := Panel.new()
	card.size = Vector2(840, 620)
	card.position = ((size - card.size) * 0.5).round()
	card.add_theme_stylebox_override("panel", Ui.style(Ui.PANEL_FILL, Cfg.GOLD.darkened(0.3), 16, 2, 30))
	add_child(card)
	var title := Main.label("How to play", 44, Cfg.GOLD)
	title.position = Vector2(40, 22)
	card.add_child(title)
	var close := Button.new()
	close.text = "Close  (Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", Ui.fs(22))
	close.size = Vector2(200, 52)
	close.position = Vector2(card.size.x - 240, 26)
	close.pressed.connect(func() -> void: visible = false)
	card.add_child(close)
	var y := 110.0
	for row: Array in _rows():
		if row.size() == 1:
			y += 12.0
			var h := Main.label(row[0], 28, Cfg.TEXT)
			h.position = Vector2(40, y)
			card.add_child(h)
			y += 44.0
			continue
		var k := Main.label(row[0], 20, Cfg.GOLD)
		k.position = Vector2(56, y)
		card.add_child(k)
		var t := Main.label(row[1], 20, Cfg.MUTED)
		t.position = Vector2(300, y)
		card.add_child(t)
		y += 32.0


func _rows() -> Array:
	return [
		["Your totem"],
		["Forge", "A new totem: top, middle, bottom"],
		["Shelf", "Fill every slot to clear the stage"],
		["Strikes", "%d free on each new totem, then gold" % Cfg.FREE_CHARGES],
		["Hover", "Chances, relics and slots show more"],
		["Controls"],
		["Click a part", "Strike it"],
		["Drag a part", "Onto another to swap, or to the bench"],
		["Space", "Forge"],
		["Enter", "Next stage"],
		["H", "Hall of Fame"],
		["M  /  C  /  F11", "Mute  /  CRT  /  Fullscreen"],
	]


func open() -> void:
	visible = true


func _input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		visible = false
		get_viewport().set_input_as_handled()
