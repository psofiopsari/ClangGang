extends SceneTree
## Border templates for the user, at ART size: every box divided by 3 (the game draws
## border art at exactly 3x, so one border pixel = one shape outline pixel on the anvil).
## Magenta = the box edge, cyan = areas inside to keep clear, yellow = part spots.
## Plus layout_1920x1080.png at screen size. Every number must divide by 3.
## Run: --headless --path . -s res://tools/make_border_templates.gd

const OUT := "res://art/templates/"
const EDGE := Color("ff00ff")
const INNER := Color("00e5ff")
const PART := Color("ffd400")
const SLOT_INNER := [
	[Rect2i(12, 9, 171, 105), INNER],     # slot text
	[Rect2i(12, 117, 171, 117), INNER],   # inner box (well)
	[Rect2i(81, 126, 33, 33), PART], [Rect2i(81, 159, 33, 33), PART], [Rect2i(81, 192, 33, 33), PART],
	[Rect2i(0, 234, 195, 57), INNER],     # chance and "1 in N"
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var boxes := [   # name, screen size, inner boxes (screen px)
		["left_panel", Vector2i(663, 1032), []],
		["right_panel", Vector2i(663, 1032), []],
		["top_of_anvil_stats_bar", Vector2i(495, 96), []],
		["anvil_panel", Vector2i(495, 420), [[Rect2i(192, 54, 111, 111), PART], [Rect2i(192, 174, 111, 111), PART], [Rect2i(192, 294, 111, 111), PART]]],
		["anvil_part_tile", Vector2i(111, 111), []],
		["pyramid_box", Vector2i(195, 291), SLOT_INNER],
		["pyramid_inner_box", Vector2i(171, 117), [[Rect2i(69, 9, 33, 33), PART], [Rect2i(69, 42, 33, 33), PART], [Rect2i(69, 75, 33, 33), PART]]],
		["pyramid_part_cell", Vector2i(33, 33), []],
		["bench_tile", Vector2i(96, 96), []],
		["relic_icon", Vector2i(57, 57), []],
		["relic_icon_small", Vector2i(45, 45), []],
		["hall_of_fame_button", Vector2i(240, 48), []],
	]
	for b: Array in boxes:
		var sz: Vector2i = b[1]
		_check(b[0], Rect2i(Vector2i.ZERO, sz))
		var img := Image.create_empty(sz.x / 3, sz.y / 3, false, Image.FORMAT_RGBA8)
		_outline(img, Rect2i(Vector2i.ZERO, sz / 3), EDGE)
		for ib: Array in b[2]:
			var r: Rect2i = ib[0]
			_check(b[0], r)
			_outline(img, Rect2i(r.position / 3, r.size / 3), ib[1])
		img.save_png(OUT + "%s_draw_%dx%d.png" % [b[0], sz.x / 3, sz.y / 3])
	# The whole screen, at screen size.
	var s := Image.create_empty(1920, 1080, false, Image.FORMAT_RGBA8)
	s.fill(Color("0e0d13"))
	for r: Rect2i in [Rect2i(24, 24, 663, 1032), Rect2i(1233, 24, 663, 1032), Rect2i(712, 24, 495, 96), Rect2i(712, 136, 495, 420)]:
		_outline(s, r, EDGE)
	for i in 3:
		_outline(s, Rect2i(904, 190 + i * 120, 111, 111), PART)
	_outline(s, Rect2i(768, 712, 384, 96), INNER)   # Forge button (art exists)
	var rows := [[Vector2i(234, 0)], [Vector2i(129, 306), Vector2i(339, 306)], [Vector2i(24, 612), Vector2i(234, 612), Vector2i(444, 612)]]
	for row: Array in rows:
		for p: Vector2i in row:
			var o := Vector2i(24, 136) + p
			_outline(s, Rect2i(o, Vector2i(195, 291)), EDGE)
			for ib: Array in SLOT_INNER:
				var r: Rect2i = ib[0]
				_outline(s, Rect2i(r.position + o, r.size), ib[1])
	s.save_png(OUT + "layout_1920x1080.png")
	print("templates written")
	quit()


func _check(name: String, r: Rect2i) -> void:
	if r.position.x % 3 or r.position.y % 3 or r.size.x % 3 or r.size.y % 3:
		push_error("%s: %s does not divide by 3" % [name, r])


func _outline(img: Image, r: Rect2i, c: Color) -> void:
	for x in range(r.position.x, r.end.x):
		img.set_pixel(x, r.position.y, c)
		img.set_pixel(x, r.end.y - 1, c)
	for y in range(r.position.y, r.end.y):
		img.set_pixel(r.position.x, y, c)
		img.set_pixel(r.end.x - 1, y, c)
