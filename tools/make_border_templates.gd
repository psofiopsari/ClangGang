extends SceneTree
## Writes exact-size templates for the user's border art into art/templates/:
## transparent, the box's outer edge in magenta, inner boxes (what sits inside it) in
## cyan, plus a 1920x1080 layout with every box where it is on screen.
## Run: --headless --path . -s res://tools/make_border_templates.gd

const OUT := "res://art/templates/"
const EDGE := Color("ff00ff")
const INNER := Color("00e5ff")
const PART := Color("ffd400")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# name, size, inner boxes [Rect2, colour]
	var slot_inner := [
		[Rect2(12, 10, 172, 104), INNER],   # slot text
		[Rect2(14, 118, 168, 118), INNER],  # well (the weapon sits in it)
		[Rect2(79, 129, 28, 28), PART], [Rect2(79, 163, 28, 28), PART], [Rect2(79, 197, 28, 28), PART],
		[Rect2(0, 236, 196, 54), INNER],    # chance and "1 in N"
	]
	var boxes := [
		["left_panel", Vector2i(664, 1032), []],
		["right_panel", Vector2i(664, 1032), []],
		["top_of_anvil_stats_bar", Vector2i(496, 96), []],
		["anvil_panel", Vector2i(496, 420), [[Rect2(192, 54, 112, 112), PART], [Rect2(192, 176, 112, 112), PART], [Rect2(192, 298, 112, 112), PART]]],
		["anvil_part_tile", Vector2i(112, 112), []],
		["pyramid_slot", Vector2i(196, 290), slot_inner],
		["pyramid_slot_well", Vector2i(168, 118), [[Rect2(65, 11, 28, 28), PART], [Rect2(65, 45, 28, 28), PART], [Rect2(65, 79, 28, 28), PART]]],
		["pyramid_slot_part_cell", Vector2i(28, 28), []],
		["bench_tile", Vector2i(96, 96), []],
		["relic_icon", Vector2i(56, 56), []],
		["hall_of_fame_button", Vector2i(240, 48), []],
	]
	for b: Array in boxes:
		var img := Image.create_empty(b[1].x, b[1].y, false, Image.FORMAT_RGBA8)
		_outline(img, Rect2i(Vector2i.ZERO, b[1]), EDGE)
		for ib: Array in b[2]:
			_outline(img, Rect2i(ib[0]), ib[1])
		img.save_png(OUT + "%s_%dx%d.png" % [b[0], b[1].x, b[1].y])
	# The whole screen.
	var s := Image.create_empty(1920, 1080, false, Image.FORMAT_RGBA8)
	s.fill(Color("0e0d13"))
	for r: Rect2i in [Rect2i(24, 24, 664, 1032), Rect2i(712, 24, 496, 1032), Rect2i(1232, 24, 664, 1032)]:
		_outline(s, r, Color("444055"))
	_outline(s, Rect2i(712, 24, 496, 96), EDGE)
	_outline(s, Rect2i(712, 136, 496, 420), EDGE)
	for i in 3:
		_outline(s, Rect2i(904, 190 + i * 122, 112, 112), PART)
	_outline(s, Rect2i(768, 712, 384, 96), INNER)      # Forge button (art exists)
	_outline(s, Rect2i(24, 24, 664, 1032), EDGE)
	_outline(s, Rect2i(1232, 24, 664, 1032), EDGE)
	var rows := [[Vector2i(234, 0)], [Vector2i(129, 304), Vector2i(339, 304)], [Vector2i(24, 608), Vector2i(234, 608), Vector2i(444, 608)]]
	for row: Array in rows:
		for p: Vector2i in row:
			var o := Vector2i(24, 136) + p
			_outline(s, Rect2i(o, Vector2i(196, 290)), EDGE)
			for ib: Array in slot_inner:
				_outline(s, Rect2i(Rect2(ib[0]).position + Vector2(o), Rect2(ib[0]).size), ib[1])
	s.save_png(OUT + "layout_1920x1080.png")
	print("templates written")
	quit()


func _outline(img: Image, r: Rect2i, c: Color) -> void:
	for x in range(r.position.x, r.end.x):
		img.set_pixel(x, r.position.y, c)
		img.set_pixel(x, r.end.y - 1, c)
	for y in range(r.position.y, r.end.y):
		img.set_pixel(r.position.x, y, c)
		img.set_pixel(r.end.x - 1, y, c)
