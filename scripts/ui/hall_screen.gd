class_name HallScreen
extends Control
## The Hall of Fame (button or H): left, your saved flukes, rarest first; right, the album:
## found entries show their weapon, unfound ones a silhouette (the shapes, not the colours
## or rarity), then the cosmetic unlocks. Esc or Close shuts it.

var _flukes: VBoxContainer
var _album: GridContainer
var _unlocks: VBoxContainer
var _count: Label


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = size
	add_child(dim)
	var card := Panel.new()
	card.size = Vector2(1700, 960)
	card.position = (size - card.size) * 0.5
	card.add_theme_stylebox_override("panel", Ui.style(Ui.PANEL_FILL, Cfg.GOLD.darkened(0.3), 16, 2, 30))
	add_child(card)
	var title := Main.label("Hall of Fame", 44, Cfg.GOLD)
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
	# Left: flukes.
	var lh := Main.label("Flukes", 28, Cfg.TEXT)
	lh.position = Vector2(40, 100)
	card.add_child(lh)
	var lsub := Main.label("Straight forges rarer than one in %s, saved by you." % Game.one_in(Cfg.HALL_ODDS), 16, Cfg.MUTED)
	lsub.position = Vector2(40, 138)
	card.add_child(lsub)
	var ls := ScrollContainer.new()
	ls.position = Vector2(40, 172)
	ls.size = Vector2(560, 760)
	card.add_child(ls)
	_flukes = VBoxContainer.new()
	_flukes.add_theme_constant_override("separation", 10)
	ls.add_child(_flukes)
	# Right: the album.
	var rh := Main.label("Album", 28, Cfg.TEXT)
	rh.position = Vector2(660, 100)
	card.add_child(rh)
	_count = Main.label("", 18, Cfg.MUTED)
	_count.position = Vector2(780, 108)
	card.add_child(_count)
	var rsub := Main.label("Named weapons. Only a straight forge fills one. Silhouettes show the shapes, not the recipe.", 16, Cfg.MUTED)
	rsub.position = Vector2(660, 138)
	card.add_child(rsub)
	_album = GridContainer.new()
	_album.columns = 5
	_album.add_theme_constant_override("h_separation", 14)
	_album.add_theme_constant_override("v_separation", 14)
	_album.position = Vector2(660, 176)
	card.add_child(_album)
	_unlocks = VBoxContainer.new()
	_unlocks.add_theme_constant_override("separation", 4)
	_unlocks.position = Vector2(660, 760)
	card.add_child(_unlocks)


func open() -> void:
	_rebuild()
	visible = true


func _rebuild() -> void:
	for box: Node in [_flukes, _album, _unlocks]:
		for c in box.get_children():
			c.queue_free()
	if Hall.flukes().is_empty():
		_flukes.add_child(Main.label("None yet. Forge something wildly unlikely, then save it.", 18, Cfg.MUTED))
	for f: Dictionary in Hall.flukes():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		for d: Dictionary in f.parts:
			row.add_child(PartTile.new("preview", 0, 56, Hall.part_from_dict(d)))
		var t := VBoxContainer.new()
		t.add_child(Main.label("One in %s" % Game.one_in(float(f.odds)), 22, Cfg.GOLD))
		t.add_child(Main.label("%s  -  Run #%d" % [f.date, int(f.get("seed", 0))], 15, Cfg.MUTED))
		row.add_child(t)
		_flukes.add_child(row)
	_count.text = "%d / %d found" % [Hall.found_count(), Hall.combos().size()]
	for c: Dictionary in Hall.combos():
		_album.add_child(AlbumCard.new(c))
	_unlocks.add_child(Main.label("Unlocks (cosmetic)", 20, Cfg.TEXT))
	for u: Dictionary in Hall.unlocks():
		var at := int(u.at)
		var need := Hall.combos().size() if at < 0 else at
		var got := Hall.unlocked(u.id)
		_unlocks.add_child(Main.label("%s  %s  -  %s" % ["✓" if got else "-", u.name, "unlocked" if got else "find %d" % need], 17, Cfg.GOLD if got else Cfg.MUTED))


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		visible = false


## One album entry: its name and weapon when found, a silhouette (shapes in grey, "?" for
## any shape) and "???" when not.
class AlbumCard extends Control:
	var combo: Dictionary

	func _init(c: Dictionary) -> void:
		combo = c
		custom_minimum_size = Vector2(190, 270)
		tooltip_text = " "

	func _get_tooltip(_at: Vector2) -> String:
		var found := Hall.is_found(combo.id)
		return combo.name if found else "Not found yet. Chance per forge: one in %s." % Game.one_in(Hall.combo_odds(combo, Game.mods()))

	func _draw() -> void:
		var found := Hall.is_found(combo.id)
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("1b1a22"))
		PartDraw._frame(self, r, Cfg.GOLD if found else Color("33323e"), 2)
		var font := get_theme_default_font()
		var name: String = combo.name if found else "???"
		var fs := 18
		var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs)).x
		draw_string(font, Vector2((size.x - w) * 0.5, 28), name, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), Cfg.GOLD if found else Cfg.MUTED)
		for i in 3:
			var spec: Dictionary = combo.parts[i]
			var c := Vector2(size.x * 0.5, 72 + i * 68)
			var shape := int(Hall.SHAPES.get(spec.get("shape", "any"), -1))
			if found:
				var col := int(Hall.COLORS.get(spec.get("color", "any"), Cfg.Col.RAINBOW))
				if shape < 0:
					shape = Cfg.Shape.WILD
				PartDraw.draw_shape(self, shape, col, c, 24)
			elif shape < 0:
				var q := "?"
				var qw := font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(36)).x
				draw_string(font, c + Vector2(-qw * 0.5, 12), q, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(36), Color("4a4858"))
			else:
				var pts := PartDraw.shape_points(shape, c, 24)
				draw_colored_polygon(pts, Color("3a3846"))
